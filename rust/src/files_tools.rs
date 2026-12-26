use std::ffi::{CString, OsString};
use std::fs;
use std::io::{BufRead, BufReader, Read, Write};
use std::os::raw::{c_char, c_int};
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{mpsc, Arc, Mutex};
use std::time::{Duration, Instant, UNIX_EPOCH};

use crate::util::{capture, find_program, has_program, run, Options};

extern "C" {
    fn access(path: *const c_char, mode: c_int) -> c_int;
    fn kill(pid: i32, signal: i32) -> i32;
    fn prctl(option: c_int, arg: u64, ...) -> c_int;
}

const ARCHIVE_LIMIT: usize = 20000;
const TOTAL_LIMIT: usize = 5_000_000;
const LINE_LIMIT: u64 = 65536;
const STDERR_LIMIT: usize = 65536;

fn timed(
    seconds: u64,
    merge: bool,
    env: &'static [(&'static str, &'static str)],
) -> Options<'static> {
    Options {
        timeout: Some(seconds),
        merge,
        env,
    }
}

fn arg_at(args: &[OsString], i: usize) -> String {
    args.get(i)
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default()
}

pub fn places(home: &str, data_home: &str, out: &mut dyn Write) -> i32 {
    let _ = writeln!(out, "HOME|||{home}");
    for (key, default) in [
        ("DESKTOP", "Desktop"),
        ("DOCUMENTS", "Documents"),
        ("DOWNLOAD", "Downloads"),
        ("PICTURES", "Pictures"),
        ("MUSIC", "Music"),
        ("VIDEOS", "Videos"),
    ] {
        let mut dir = capture("xdg-user-dir", &[key])
            .map(|d| {
                String::from_utf8_lossy(&d.stdout)
                    .trim_end_matches('\n')
                    .to_string()
            })
            .unwrap_or_default();
        if dir.is_empty() || dir == home {
            dir = format!("{home}/{default}");
        }
        if !dir.contains(['\n', '\r']) && Path::new(&dir).is_dir() {
            let _ = writeln!(out, "{key}|||{dir}");
        }
    }
    let base = if data_home.is_empty() {
        format!("{home}/.local/share")
    } else {
        data_home.to_string()
    };
    let trash = format!("{base}/Trash/files");
    if !trash.contains(['\n', '\r']) && Path::new(&trash).is_dir() {
        let _ = writeln!(out, "TRASH|||{trash}");
    }
    0
}

fn info(path: &str, out: &mut dyn Write) -> i32 {
    if !path.starts_with('/') {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    if fs::symlink_metadata(path).is_err() {
        let _ = writeln!(out, "error missing");
        return 3;
    }
    let name = path
        .rsplit('/')
        .next()
        .unwrap_or("")
        .replace(['\n', '\r'], " ");
    let shown = path.replace(['\n', '\r'], " ");
    let _ = writeln!(out, "name|||{name}\npath|||{shown}");
    let stat = capture("stat", &["-c", "%F\n%y\n%A\n%a\n%U\n%G\n%s", "--", path])
        .map(|d| String::from_utf8_lossy(&d.stdout).into_owned())
        .unwrap_or_default();
    let mut fields = stat.split('\n');
    let mut next = || fields.next().unwrap_or("").to_string();
    let kind = next();
    let modified: String = next().chars().take(19).collect();
    let letters = next();
    let octal = next();
    let user = next();
    let group = next();
    let size = next();
    let _ = writeln!(out, "type|||{kind}");
    let _ = writeln!(out, "modified|||{modified}");
    let _ = writeln!(out, "permissions|||{letters} ({octal})");
    let _ = writeln!(out, "owner|||{user}:{group}");
    if Path::new(path).is_dir() {
        let du = run("du", &["-sb", "--", path], &timed(3, false, &[]))
            .map(|d| d.text.split('\t').next().unwrap_or("").to_string())
            .unwrap_or_default();
        if du.is_empty() {
            let _ = writeln!(out, "size|||unknown");
        } else {
            let _ = writeln!(out, "size|||{du}");
        }
        let count = fs::read_dir(path).map(|e| e.count()).unwrap_or(0);
        let _ = writeln!(out, "items|||{count}");
    } else {
        let _ = writeln!(out, "size|||{size}");
        if has_program("file") {
            let mime = capture("file", &["-b", "--mime-type", "--", path])
                .map(|d| {
                    String::from_utf8_lossy(&d.stdout)
                        .trim_end_matches('\n')
                        .to_string()
                })
                .unwrap_or_default();
            let _ = writeln!(out, "mime|||{mime}");
        }
    }
    0
}

pub fn access_state(path: &str) -> &'static str {
    let owned = path.to_string();
    let (sender, receiver) = mpsc::channel();
    std::thread::spawn(move || {
        let state = match fs::metadata(&owned) {
            Err(_) => "missing",
            Ok(meta) if !meta.is_dir() => "missing",
            Ok(_) => match CString::new(owned.as_bytes()) {
                Ok(c) => {
                    let readable = unsafe { access(c.as_ptr(), 4) } == 0;
                    let enterable = unsafe { access(c.as_ptr(), 1) } == 0;
                    if readable && enterable {
                        "ok"
                    } else {
                        "denied"
                    }
                }
                Err(_) => "missing",
            },
        };
        let _ = sender.send(state);
    });
    receiver
        .recv_timeout(Duration::from_secs(2))
        .unwrap_or("stale")
}

fn devices(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = if args.is_empty() {
        "list".to_string()
    } else {
        arg_at(args, 0)
    };
    match action.as_str() {
        "list" => {
            if !has_program("lsblk") {
                let _ = writeln!(out, "error no-lsblk");
                return 5;
            }
            let columns = |mount: &str| {
                format!("NAME,PATH,LABEL,PARTLABEL,PARTTYPENAME,FSTYPE,RM,HOTPLUG,SIZE,TYPE,{mount},MODEL,RO,TRAN")
            };
            for mount in ["MOUNTPOINTS", "MOUNTPOINT"] {
                let spec = columns(mount);
                if let Some(done) = run("lsblk", &["-J", "-o", &spec], &timed(30, false, &[])) {
                    if done.code == Some(0) {
                        let _ = out.write_all(done.text.as_bytes());
                        return 0;
                    }
                }
            }
            let _ = writeln!(out, "error failed");
            1
        }
        "access" => {
            for path in &args[1..] {
                let text = path.to_string_lossy();
                if !text.starts_with('/') {
                    continue;
                }
                let _ = writeln!(out, "{}\t{text}", access_state(&text));
            }
            0
        }
        "mount" | "unmount" => {
            let dev = arg_at(args, 1);
            if !dev.starts_with("/dev/") {
                let _ = writeln!(out, "error usage");
                return 2;
            }
            if !has_program("udisksctl") {
                let _ = writeln!(out, "error no-udisksctl");
                return 5;
            }
            let options = timed(180, true, &[("LC_ALL", "C")]);
            match run("udisksctl", &[&action, "-b", &dev], &options) {
                Some(done) if done.timed_out => {
                    let _ = writeln!(out, "error timeout");
                    1
                }
                Some(done) => {
                    let _ = out.write_all(done.text.as_bytes());
                    if done.code == Some(0) {
                        0
                    } else {
                        1
                    }
                }
                None => 1,
            }
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}

pub fn cksum(data: &[u8]) -> u32 {
    let mut crc: u32 = 0;
    let mut feed = |byte: u8| {
        crc ^= (byte as u32) << 24;
        for _ in 0..8 {
            crc = if crc & 0x8000_0000 != 0 {
                (crc << 1) ^ 0x04C1_1DB7
            } else {
                crc << 1
            };
        }
    };
    for byte in data {
        feed(*byte);
    }
    let mut length = data.len() as u64;
    while length != 0 {
        feed((length & 0xff) as u8);
        length >>= 8;
    }
    !crc
}

fn non_empty(path: &Path) -> bool {
    fs::metadata(path).map(|m| m.len() > 0).unwrap_or(false)
}

fn sweep_frames(dir: &Path) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        let digit = name
            .as_bytes()
            .first()
            .map(|b| b.is_ascii_digit())
            .unwrap_or(false);
        if !digit || !name.ends_with(".jpg") {
            continue;
        }
        let Ok(meta) = entry.metadata() else {
            continue;
        };
        let old = meta
            .modified()
            .ok()
            .and_then(|t| t.elapsed().ok())
            .map(|age| age.as_secs() >= 8 * 86400)
            .unwrap_or(false);
        if meta.is_file() && old {
            let _ = fs::remove_file(entry.path());
        }
    }
}

fn frame(args: &[OsString], out: &mut dyn Write) -> i32 {
    let path = arg_at(args, 0);
    let outdir = arg_at(args, 1);
    if !path.starts_with('/') || !outdir.starts_with('/') {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    if !fs::metadata(&path).map(|m| m.is_file()).unwrap_or(false) {
        let _ = writeln!(out, "error missing");
        return 3;
    }
    if !has_program("ffmpeg") {
        let _ = writeln!(out, "error no-ffmpeg");
        return 5;
    }
    if fs::create_dir_all(&outdir).is_err() {
        let _ = writeln!(out, "error failed");
        return 1;
    }
    sweep_frames(Path::new(&outdir));
    let stamp = fs::metadata(&path)
        .map(|m| {
            let modified = m
                .modified()
                .ok()
                .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
                .map(|d| d.as_secs())
                .unwrap_or(0);
            format!("{modified}-{}", m.len())
        })
        .unwrap_or_default();
    let key = cksum(format!("{path}|{stamp}").as_bytes());
    let target = PathBuf::from(&outdir).join(format!("{key}.jpg"));
    if !non_empty(&target) {
        let partial = PathBuf::from(&outdir).join(format!("{key}.{}.jpg", std::process::id()));
        let partial_text = partial.to_string_lossy().into_owned();
        for seek in ["1", "0"] {
            let args = [
                "-nostdin",
                "-v",
                "error",
                "-protocol_whitelist",
                "file",
                "-ss",
                seek,
                "-i",
                &path,
                "-frames:v",
                "1",
                "-an",
                "-sn",
                "-vf",
                "scale='min(960,iw)':-2",
                "-y",
                &partial_text,
            ];
            let done = run("ffmpeg", &args, &timed(12, false, &[]));
            let clean = done
                .map(|d| d.code == Some(0) && !d.timed_out)
                .unwrap_or(false);
            if clean && non_empty(&partial) {
                let _ = fs::rename(&partial, &target);
                break;
            }
        }
        let _ = fs::remove_file(&partial);
    }
    if !non_empty(&target) {
        let _ = writeln!(out, "error failed");
        return 1;
    }
    let _ = writeln!(out, "frame|{}", target.display());
    if has_program("ffprobe") {
        let probe = run(
            "ffprobe",
            &[
                "-v",
                "error",
                "-select_streams",
                "v:0",
                "-show_entries",
                "stream=width,height,codec_name:format=duration",
                "-of",
                "default=noprint_wrappers=1",
                "--",
                &path,
            ],
            &timed(8, false, &[]),
        );
        for line in probe.map(|d| d.text).unwrap_or_default().lines() {
            if let Some((key, value)) = line.split_once('=') {
                if ["width", "height", "codec_name", "duration"].contains(&key) {
                    let _ = writeln!(out, "{key}|{value}");
                }
            }
        }
    }
    0
}

fn contains_any(text: &str, words: &[&str]) -> bool {
    let lower = text.to_lowercase();
    words.iter().any(|w| lower.contains(w))
}

pub fn classify_archive_error(errors: &str, timed_out: bool) -> &'static str {
    if contains_any(errors, &["ncrypt", "passphrase", "password"]) {
        "encrypted"
    } else if contains_any(
        errors,
        &[
            "unrecognized archive format",
            "not a recognized",
            "unknown format",
        ],
    ) {
        "unsupported"
    } else if contains_any(
        errors,
        &[
            "truncated",
            "damaged",
            "corrupt",
            "premature",
            "bad ",
            "crc",
            "invalid",
            "checksum",
        ],
    ) {
        "corrupt"
    } else if timed_out {
        "timeout"
    } else {
        "failed"
    }
}

fn skip_fields(line: &str, count: usize) -> String {
    let mut rest = line;
    for _ in 0..count {
        rest = rest.trim_start_matches(' ');
        rest = rest.trim_start_matches(|c| c != ' ');
    }
    rest.trim_start_matches(' ').to_string()
}

pub fn archive_entry(line: &str) -> Option<String> {
    let kind = line.split_whitespace().next()?.chars().next()?;
    if !['-', 'd', 'l', 'h'].contains(&kind) {
        return None;
    }
    let mut name = skip_fields(line, 8);
    if kind == 'l' {
        if let Some(i) = name.find(" -> ") {
            name.truncate(i);
        }
    }
    if kind == 'h' {
        if let Some(i) = name.find(" link to ") {
            name.truncate(i);
        }
    }
    let name = name
        .strip_prefix("./")
        .unwrap_or(&name)
        .trim_end_matches('/')
        .to_string();
    if name.is_empty() || name == "." {
        return None;
    }
    let fields: Vec<&str> = line.split_whitespace().collect();
    let letter = match kind {
        'd' => "d",
        'l' => "l",
        _ => "f",
    };
    Some(format!(
        "entry\t{letter}\t{}\t{} {} {}\t{name}",
        fields.get(4).copied().unwrap_or(""),
        fields.get(5).copied().unwrap_or(""),
        fields.get(6).copied().unwrap_or(""),
        fields.get(7).copied().unwrap_or("")
    ))
}

pub fn escape_pattern(name: &str) -> String {
    let mut text = String::with_capacity(name.len());
    for c in name.chars() {
        if "[]\\*?".contains(c) {
            text.push('\\');
        }
        text.push(c);
    }
    text
}

fn confine_child(command: &mut Command) {
    unsafe {
        command.pre_exec(|| {
            prctl(1, 9);
            Ok(())
        });
    }
}

fn collect_limited(source: impl Read + Send + 'static, limit: usize) -> Arc<Mutex<Vec<u8>>> {
    let store = Arc::new(Mutex::new(Vec::new()));
    let target = Arc::clone(&store);
    std::thread::spawn(move || {
        let mut source = source;
        let mut buffer = [0u8; 4096];
        loop {
            match source.read(&mut buffer) {
                Ok(0) | Err(_) => break,
                Ok(count) => {
                    if let Ok(mut held) = target.lock() {
                        let room = limit.saturating_sub(held.len());
                        held.extend_from_slice(&buffer[..count.min(room)]);
                    }
                }
            }
        }
    });
    store
}

fn held_text(store: &Arc<Mutex<Vec<u8>>>) -> String {
    store
        .lock()
        .map(|held| String::from_utf8_lossy(&held).into_owned())
        .unwrap_or_default()
}

fn encrypted_probe(archive: &str, pattern: &str) -> bool {
    let mut command = Command::new("bsdtar");
    command
        .args(["-xOf", archive, "--", pattern])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::piped());
    confine_child(&mut command);
    let Ok(mut child) = command.spawn() else {
        return false;
    };
    let Some(stderr) = child.stderr.take() else {
        let _ = child.kill();
        let _ = child.wait();
        return false;
    };
    let log = collect_limited(stderr, STDERR_LIMIT);
    let marks = ["ncrypt", "passphrase", "password"];
    let started = Instant::now();
    let mut found = false;
    while started.elapsed() < Duration::from_millis(2500) {
        if contains_any(&held_text(&log), &marks) {
            found = true;
            break;
        }
        if child.try_wait().ok().flatten().is_some() {
            break;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    let _ = child.kill();
    let _ = child.wait();
    std::thread::sleep(Duration::from_millis(20));
    found || contains_any(&held_text(&log), &marks)
}

fn archive(args: &[OsString], out: &mut dyn Write) -> i32 {
    let fail = |out: &mut dyn Write, text: &str, code: i32| {
        let _ = writeln!(out, "error {text}");
        code
    };
    if arg_at(args, 0) != "list" {
        return fail(out, "usage", 2);
    }
    let path = arg_at(args, 1);
    if !path.starts_with('/') {
        return fail(out, "usage", 2);
    }
    if !fs::metadata(&path).map(|m| m.is_file()).unwrap_or(false) {
        return fail(out, "missing", 3);
    }
    if fs::File::open(&path).is_err() {
        return fail(out, "denied", 3);
    }
    if find_program("bsdtar").is_none() {
        return fail(out, "no-archiver", 5);
    }
    let mut command = Command::new("bsdtar");
    command
        .args(["-tvf", &path])
        .env("LC_TIME", "C")
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    confine_child(&mut command);
    let Ok(mut child) = command.spawn() else {
        return fail(out, "failed", 1);
    };
    let (Some(stdout), Some(stderr)) = (child.stdout.take(), child.stderr.take()) else {
        let _ = child.kill();
        let _ = child.wait();
        return fail(out, "failed", 1);
    };
    let errors = collect_limited(stderr, STDERR_LIMIT);
    let pid = child.id() as i32;
    let finished = Arc::new(AtomicBool::new(false));
    let expired = Arc::new(AtomicBool::new(false));
    {
        let (finished, expired) = (Arc::clone(&finished), Arc::clone(&expired));
        std::thread::spawn(move || {
            let started = Instant::now();
            while !finished.load(Ordering::SeqCst) {
                if started.elapsed() > Duration::from_secs(60) {
                    expired.store(true, Ordering::SeqCst);
                    unsafe {
                        kill(pid, 9);
                    }
                    return;
                }
                std::thread::sleep(Duration::from_millis(50));
            }
        });
    }
    let mut lines: Vec<String> = Vec::new();
    let mut total = 0usize;
    let mut overflow = false;
    let mut reader = BufReader::new(stdout);
    let mut raw = Vec::new();
    loop {
        raw.clear();
        let count = (&mut reader)
            .take(LINE_LIMIT)
            .read_until(b'\n', &mut raw)
            .unwrap_or(0);
        if count == 0 {
            break;
        }
        total += 1;
        if lines.len() < ARCHIVE_LIMIT {
            lines.push(
                String::from_utf8_lossy(&raw)
                    .trim_end_matches('\n')
                    .to_string(),
            );
        }
        if total >= TOTAL_LIMIT {
            overflow = true;
            unsafe {
                kill(pid, 9);
            }
            break;
        }
    }
    let status = child.wait();
    finished.store(true, Ordering::SeqCst);
    std::thread::sleep(Duration::from_millis(20));
    let timed_out = expired.load(Ordering::SeqCst);
    let code = match status {
        Ok(status) if overflow => {
            let _ = status;
            0
        }
        Ok(status) => status.code().unwrap_or(if timed_out { 124 } else { 1 }),
        Err(_) => 1,
    };
    if code != 0 {
        return fail(
            out,
            classify_archive_error(&held_text(&errors), timed_out),
            1,
        );
    }
    if total == 0 {
        return fail(out, "empty", 1);
    }
    let _ = writeln!(out, "ok");
    let first = lines.iter().find_map(|line| {
        let kind = line.split_whitespace().next()?.chars().next()?;
        if kind != '-' {
            return None;
        }
        let name = skip_fields(line, 8);
        let name = name.strip_prefix("./").unwrap_or(&name).to_string();
        (!name.is_empty()).then_some(name)
    });
    if let Some(name) = first {
        if encrypted_probe(&path, &escape_pattern(&name)) {
            let _ = writeln!(out, "note encrypted");
        }
    }
    if total > ARCHIVE_LIMIT {
        let _ = writeln!(out, "note truncated {total}");
    }
    for line in &lines {
        if let Some(entry) = archive_entry(line) {
            let _ = writeln!(out, "{entry}");
        }
    }
    0
}

pub fn run_command(name: &str, args: &[OsString], out: &mut dyn Write) -> i32 {
    match name {
        "files-places" => {
            let home = std::env::var("HOME").unwrap_or_default();
            let data = std::env::var("XDG_DATA_HOME").unwrap_or_default();
            places(&home, &data, out)
        }
        "files-info" => info(&arg_at(args, 0), out),
        "files-devices" => devices(args, out),
        "files-preview" => {
            if arg_at(args, 0) == "frame" {
                frame(&args[1..], out)
            } else {
                let _ = writeln!(out, "error usage");
                2
            }
        }
        "files-archive" => archive(args, out),
        _ => 2,
    }
}
