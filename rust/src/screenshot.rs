use std::ffi::OsString;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::SystemTime;

use crate::util::{has_program, run, trim_newlines, Options, PLAIN};

pub fn is_picture(name: &str) -> bool {
    let lower = name.to_lowercase();
    [".png", ".jpg", ".jpeg", ".webp"]
        .iter()
        .any(|e| lower.ends_with(e))
}

pub fn pick_languages(listing: &str) -> String {
    listing
        .lines()
        .skip(1)
        .filter(|l| *l == "rus" || *l == "eng")
        .collect::<Vec<_>>()
        .join("+")
}

pub fn is_month(name: &str) -> bool {
    let bytes = name.as_bytes();
    bytes.len() == 7
        && bytes.iter().enumerate().all(|(i, b)| {
            if i == 4 {
                *b == b'-'
            } else {
                b.is_ascii_digit()
            }
        })
}

fn pictures_in(dir: &Path, prefix: &str, found: &mut Vec<(SystemTime, String)>) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.filter_map(|e| e.ok()) {
        let name = entry.file_name().to_string_lossy().into_owned();
        if name.starts_with('.') {
            continue;
        }
        if prefix.is_empty() && is_month(&name) && entry.path().is_dir() {
            pictures_in(&entry.path(), &format!("{name}/"), found);
        } else if is_picture(&name) {
            if let Ok(time) = entry.metadata().and_then(|m| m.modified()) {
                found.push((time, format!("{prefix}{name}")));
            }
        }
    }
}

pub fn recent_names(dir: &Path, limit: usize) -> Vec<String> {
    let mut found = Vec::new();
    pictures_in(dir, "", &mut found);
    found.sort_by(|a, b| b.0.cmp(&a.0).then_with(|| a.1.cmp(&b.1)));
    found.into_iter().take(limit).map(|(_, n)| n).collect()
}

fn parent_ready(target: &str, err: &mut dyn Write) -> bool {
    match Path::new(target).parent() {
        Some(parent) if !parent.as_os_str().is_empty() => {
            let made = fs::create_dir_all(parent).is_ok();
            if !made {
                let _ = writeln!(err, "cannot create {}", parent.display());
            }
            made
        }
        _ => true,
    }
}

const SHUTTER: &str = "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga";

pub fn png_size(path: &Path) -> Option<(usize, usize)> {
    let mut head = [0u8; 24];
    fs::File::open(path).ok()?.read_exact(&mut head).ok()?;
    if &head[..8] != b"\x89PNG\r\n\x1a\n" || &head[12..16] != b"IHDR" {
        return None;
    }
    let side = |at: usize| u32::from_be_bytes([head[at], head[at + 1], head[at + 2], head[at + 3]]);
    let (width, height) = (side(16) as usize, side(20) as usize);
    ((1..=32768).contains(&width) && (1..=32768).contains(&height)).then_some((width, height))
}

pub fn reserve(target: &str) -> std::io::Result<String> {
    let (stem, extension) = match target.rsplit_once('.') {
        Some((stem, extension)) if !extension.contains('/') => (stem, format!(".{extension}")),
        _ => (target, String::new()),
    };
    let mut candidate = target.to_string();
    for attempt in 2..1000 {
        match fs::File::options()
            .write(true)
            .create_new(true)
            .mode(0o600)
            .open(&candidate)
        {
            Ok(_) => return Ok(candidate),
            Err(error) if error.kind() == std::io::ErrorKind::AlreadyExists => {
                candidate = format!("{stem}-{attempt}{extension}");
            }
            Err(error) => return Err(error),
        }
    }
    Err(std::io::Error::from(std::io::ErrorKind::AlreadyExists))
}

fn produce(
    program: &str,
    args: &[&str],
    target: &str,
    out: &mut dyn Write,
    err: &mut dyn Write,
) -> i32 {
    if !parent_ready(target, err) {
        return 1;
    }
    let reserved = match reserve(target) {
        Ok(path) => path,
        Err(error) => {
            let _ = writeln!(err, "cannot save {target}: {error}");
            return 1;
        }
    };
    let mut full: Vec<&str> = args.to_vec();
    full.push(&reserved);
    let code = merged(program, &full, &reserved, err);
    if code != 0 {
        let _ = fs::remove_file(&reserved);
        return code;
    }
    let _ = writeln!(out, "{reserved}");
    0
}

fn elements(source: &str, scratch: &str, out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let Some((width, height)) = png_size(Path::new(source)) else {
        let _ = writeln!(err, "not a PNG: {source}");
        return 1;
    };
    let code = merged(
        "ffmpeg",
        &[
            "-loglevel",
            "error",
            "-y",
            "-i",
            source,
            "-f",
            "rawvideo",
            "-pix_fmt",
            "gray",
            scratch,
        ],
        scratch,
        err,
    );
    let gray = fs::read(scratch);
    let _ = fs::remove_file(scratch);
    if code != 0 {
        return code;
    }
    let Ok(gray) = gray else {
        return 1;
    };
    for (x, y, w, h) in crate::shot_elements::detect(&gray, width, height) {
        let _ = writeln!(out, "{x} {y} {w} {h}");
    }
    0
}

pub fn cut_filter(size: (usize, usize), columns: bool, from: usize, to: usize) -> Option<String> {
    let length = if columns { size.0 } else { size.1 };
    let from = from.min(length);
    let to = to.min(length);
    if to <= from || (from == 0 && to == length) {
        return None;
    }
    let part = |start: usize, span: usize| {
        if columns {
            format!("crop={span}:ih:{start}:0")
        } else {
            format!("crop=iw:{span}:0:{start}")
        }
    };
    Some(if from == 0 {
        part(to, length - to)
    } else if to == length {
        part(0, from)
    } else {
        let join = if columns { "hstack" } else { "vstack" };
        format!(
            "split[a][b];[a]{}[c];[b]{}[d];[c][d]{join}",
            part(0, from),
            part(to, length - to)
        )
    })
}

fn pick(out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let done = Command::new("hyprpicker")
        .args(["-f", "hex"])
        .stdin(Stdio::null())
        .output();
    let Ok(done) = done else {
        return 127;
    };
    let _ = out.write_all(&done.stdout);
    let code = done.status.code().unwrap_or(1);
    if code != 0 {
        let log = String::from_utf8_lossy(&done.stderr);
        for line in log.lines().filter(|l| l.contains("ERR")).take(3) {
            let _ = writeln!(err, "{line}");
        }
    }
    code
}

fn work_base() -> String {
    let runtime = ["PROJECT_A_SHOT_DIR", "XDG_RUNTIME_DIR"]
        .iter()
        .find_map(|name| std::env::var(name).ok().filter(|v| !v.is_empty()))
        .unwrap_or_else(|| "/tmp".to_string());
    format!("{runtime}/project-a-shots")
}

fn own_directory(path: &str) -> bool {
    let own = fs::metadata("/proc/self").map(|m| m.uid()).ok();
    match (fs::symlink_metadata(path), own) {
        (Ok(meta), Some(own)) => meta.is_dir() && meta.uid() == own,
        _ => false,
    }
}

fn clear_frames(base: &str) {
    let Ok(entries) = fs::read_dir(base) else {
        return;
    };
    for entry in entries.filter_map(|e| e.ok()) {
        let name = entry.file_name().to_string_lossy().into_owned();
        if !name.starts_with('.') && name.ends_with(".png") {
            let _ = fs::remove_file(entry.path());
        }
    }
}

fn shutter() -> i32 {
    let (program, args): (&str, &[&str]) = if has_program("pw-play") && Path::new(SHUTTER).is_file()
    {
        ("pw-play", &[SHUTTER])
    } else if has_program("canberra-gtk-play") {
        ("canberra-gtk-play", &["-i", "camera-shutter"])
    } else {
        return 3;
    };
    match run(program, args, &PLAIN) {
        Some(done) => done.code.unwrap_or(1),
        None => 127,
    }
}

fn pictures_dir() -> String {
    let home = std::env::var("HOME").unwrap_or_default();
    let mut pictures = std::env::var("XDG_PICTURES_DIR").unwrap_or_default();
    if pictures.is_empty() && has_program("xdg-user-dir") {
        pictures = run("xdg-user-dir", &["PICTURES"], &PLAIN)
            .map(|f| trim_newlines(&f.text).to_string())
            .unwrap_or_default();
    }
    if pictures.is_empty() || pictures == home {
        pictures = format!("{home}/Pictures");
    }
    pictures
}

const CAPTURE_LIMIT: u64 = 15;
const OCR_LIMIT: u64 = 60;

fn merged(program: &str, args: &[&str], target: &str, err: &mut dyn Write) -> i32 {
    let options = Options {
        timeout: Some(CAPTURE_LIMIT),
        merge: true,
        env: &[],
    };
    match run(program, args, &options) {
        Some(done) if done.timed_out => {
            let _ = fs::remove_file(target);
            let _ = writeln!(err, "timed out: {program}");
            1
        }
        Some(done) => {
            let code = done.code.unwrap_or(127);
            if code != 0 {
                let _ = err.write_all(done.text.as_bytes());
            }
            code
        }
        None => 127,
    }
}

fn spawn_input(program: &str, args: &[&str], input: Vec<u8>) -> i32 {
    let Ok(mut child) = Command::new(program)
        .args(args)
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
    else {
        return 127;
    };
    if let Some(mut pipe) = child.stdin.take() {
        let _ = pipe.write_all(&input);
    }
    child.wait().ok().and_then(|s| s.code()).unwrap_or(1)
}

pub fn run_command(
    args: &[OsString],
    input: &mut dyn Read,
    out: &mut dyn Write,
    err: &mut dyn Write,
) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let arg = |i: usize| text.get(i).cloned().unwrap_or_default();
    let action = arg(0);
    let need = |name: &str, err: &mut dyn Write| -> bool {
        if has_program(name) {
            true
        } else {
            let _ = writeln!(err, "missing: {name}");
            false
        }
    };
    match action.as_str() {
        "dir" => {
            let target = format!("{}/Screenshots", pictures_dir());
            if fs::create_dir_all(&target).is_err() {
                let _ = writeln!(err, "cannot create {target}");
                return 1;
            }
            let _ = writeln!(out, "{target}");
            0
        }
        "work" => {
            let base = work_base();
            let made = fs::create_dir_all(&base).is_ok()
                && own_directory(&base)
                && fs::set_permissions(&base, fs::Permissions::from_mode(0o700)).is_ok();
            if !made {
                let _ = writeln!(err, "cannot create {base}");
                return 1;
            }
            clear_frames(&base);
            let _ = writeln!(out, "{base}");
            0
        }
        "clean" => {
            let base = work_base();
            if own_directory(&base) {
                clear_frames(&base);
            }
            0
        }
        "store" => {
            if !parent_ready(&arg(2), err) {
                return 1;
            }
            let saved = fs::read(arg(1)).and_then(|data| {
                let path = reserve(&arg(2))?;
                fs::write(&path, data).inspect_err(|_| {
                    let _ = fs::remove_file(&path);
                })?;
                Ok(path)
            });
            match saved {
                Ok(path) => {
                    let _ = writeln!(out, "{path}");
                    0
                }
                Err(error) => {
                    let _ = writeln!(err, "cannot save {}: {error}", arg(2));
                    1
                }
            }
        }
        "freeze" => {
            if !need("grim", err) {
                return 3;
            }
            let mut i = 1;
            while i + 1 < text.len() {
                let code = merged("grim", &["-o", &text[i], &text[i + 1]], &text[i + 1], err);
                if code != 0 {
                    return 1;
                }
                i += 2;
            }
            0
        }
        "output" => {
            if !need("grim", err) {
                return 3;
            }
            produce("grim", &["-o", &arg(1)], &arg(2), out, err)
        }
        "all" => {
            if !need("grim", err) {
                return 3;
            }
            produce("grim", &[], &arg(1), out, err)
        }
        "crop" => {
            if !need("ffmpeg", err) {
                return 3;
            }
            if text.len() < 7 {
                let _ = writeln!(err, "crop: file x y width height output");
                return 2;
            }
            if !text[1].starts_with('/') || !fs::metadata(&text[1]).is_ok_and(|m| m.is_file()) {
                let _ = writeln!(err, "not a file: {}", text[1]);
                return 1;
            }
            let filter = format!("crop={}:{}:{}:{}", text[4], text[5], text[2], text[3]);
            produce(
                "ffmpeg",
                &[
                    "-loglevel",
                    "error",
                    "-y",
                    "-protocol_whitelist",
                    "file",
                    "-i",
                    &text[1],
                    "-vf",
                    &filter,
                    "-frames:v",
                    "1",
                    "-update",
                    "1",
                ],
                &text[6],
                out,
                err,
            )
        }
        "cut" => {
            if !need("ffmpeg", err) {
                return 3;
            }
            let numbers = (arg(4).parse::<usize>(), arg(5).parse::<usize>());
            let columns = match arg(3).as_str() {
                "columns" => true,
                "rows" => false,
                _ => {
                    let _ = writeln!(err, "cut: file output columns|rows from to");
                    return 2;
                }
            };
            let (Ok(from), Ok(to)) = numbers else {
                let _ = writeln!(err, "cut: file output columns|rows from to");
                return 2;
            };
            let Some(size) = png_size(Path::new(&arg(1))) else {
                let _ = writeln!(err, "not a PNG: {}", arg(1));
                return 1;
            };
            let Some(filter) = cut_filter(size, columns, from, to) else {
                let _ = writeln!(err, "nothing to cut");
                return 1;
            };
            produce(
                "ffmpeg",
                &[
                    "-loglevel",
                    "error",
                    "-y",
                    "-i",
                    &arg(1),
                    "-filter_complex",
                    &filter,
                    "-frames:v",
                    "1",
                    "-update",
                    "1",
                ],
                &arg(2),
                out,
                err,
            )
        }
        "elements" => {
            if !need("ffmpeg", err) {
                return 3;
            }
            elements(&arg(1), &arg(2), out, err)
        }
        "copy" => {
            if !need("wl-copy", err) {
                return 3;
            }
            match fs::read(arg(1)) {
                Ok(data) => spawn_input("wl-copy", &["--type", "image/png"], data),
                Err(_) => 1,
            }
        }
        "text" => {
            if !need("wl-copy", err) {
                return 3;
            }
            let mut data = Vec::new();
            if input.take(8 << 20).read_to_end(&mut data).is_err() {
                return 1;
            }
            if data.last() == Some(&b'\n') {
                data.pop();
            }
            spawn_input("wl-copy", &[], data)
        }
        "ocr" => {
            if !need("tesseract", err) {
                return 3;
            }
            let listing = run("tesseract", &["--list-langs"], &PLAIN)
                .map(|f| f.text)
                .unwrap_or_default();
            let langs = pick_languages(&listing);
            if langs.is_empty() {
                let _ = writeln!(
                    err,
                    "no tesseract languages: install tesseract-data-eng and tesseract-data-rus"
                );
                return 4;
            }
            let limited = Options {
                timeout: Some(OCR_LIMIT),
                merge: false,
                env: &[],
            };
            match run("tesseract", &[&arg(1), "stdout", "-l", &langs], &limited) {
                Some(done) if done.timed_out => {
                    let _ = writeln!(err, "timed out: tesseract");
                    1
                }
                Some(done) => {
                    let _ = out.write_all(done.text.as_bytes());
                    done.code.unwrap_or(1)
                }
                None => 127,
            }
        }
        "pick" => {
            if !need("hyprpicker", err) {
                return 3;
            }
            pick(out, err)
        }
        "shutter" => shutter(),
        "message" => {
            if !need("notify-send", err) {
                return 3;
            }
            match run(
                "notify-send",
                &["-a", "Project A", "--", &arg(1), &arg(2)],
                &Options {
                    timeout: None,
                    merge: true,
                    env: &[],
                },
            ) {
                Some(done) => {
                    let _ = out.write_all(done.text.as_bytes());
                    done.code.unwrap_or(1)
                }
                None => 127,
            }
        }
        "recent" => {
            let dir = arg(1);
            if !Path::new(&dir).is_dir() {
                return 0;
            }
            let limit = match arg(2) {
                v if v.is_empty() => 24,
                v => match v.parse::<usize>() {
                    Ok(n) => n,
                    Err(_) => return 1,
                },
            };
            for name in recent_names(Path::new(&dir), limit) {
                let _ = writeln!(out, "{dir}/{name}");
            }
            0
        }
        _ => {
            let _ = writeln!(
                err,
                "usage: screenshot dir|work|freeze|output|all|crop|cut|elements|copy|text|ocr|pick|shutter|message|recent|clean|store"
            );
            2
        }
    }
}
