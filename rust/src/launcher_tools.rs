use std::ffi::OsString;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::ffi::{OsStrExt, OsStringExt};
use std::os::unix::fs::{FileTypeExt, MetadataExt, PermissionsExt};
use std::os::unix::process::CommandExt;
use std::path::Path;
use std::process::{Command, Stdio};
use std::thread::sleep;
use std::time::Duration;

use crate::util::{capture, find_program, has_program, run, Options};

const PRUNED: [&str; 3] = ["node_modules", "__pycache__", "target"];
const COMPLETE_LIMIT: usize = 2000;
const SCRIPT_HEAD: u64 = 8192;

fn limited(seconds: u64) -> Options<'static> {
    Options {
        timeout: Some(seconds),
        merge: false,
        env: &[],
    }
}

pub fn expand_home(text: &str, home: &str) -> String {
    if text == "~" {
        format!("{home}/")
    } else if let Some(rest) = text.strip_prefix("~/") {
        format!("{home}/{rest}")
    } else {
        text.to_string()
    }
}

pub fn directory_of(text: &str) -> String {
    if text.ends_with('/') {
        return text.to_string();
    }
    match text.rfind('/') {
        None => ".".to_string(),
        Some(0) => "/".to_string(),
        Some(i) => {
            let head = text[..i].trim_end_matches('/');
            if head.is_empty() {
                "/".to_string()
            } else {
                head.to_string()
            }
        }
    }
}

pub fn complete_path(text: &str, home: &str) -> Vec<Vec<u8>> {
    let expanded = expand_home(text, home);
    let dir = directory_of(&expanded);
    let Ok(entries) = fs::read_dir(&dir) else {
        return Vec::new();
    };
    let mut names: Vec<Vec<u8>> = entries
        .flatten()
        .map(|entry| {
            let mut name = entry.file_name().into_vec();
            if entry.file_type().map(|t| t.is_dir()).unwrap_or(false) {
                name.push(b'/');
            }
            name
        })
        .collect();
    names.sort();
    names.truncate(COMPLETE_LIMIT);
    names
}

fn kind_char(kind: fs::FileType) -> char {
    if kind.is_dir() {
        'd'
    } else if kind.is_file() {
        'f'
    } else if kind.is_symlink() {
        'l'
    } else if kind.is_socket() {
        's'
    } else if kind.is_fifo() {
        'p'
    } else if kind.is_block_device() {
        'b'
    } else {
        'c'
    }
}

fn skipped(name: &[u8]) -> bool {
    name.first() == Some(&b'.') || PRUNED.iter().any(|p| p.as_bytes() == name)
}

fn walk(path: &Path, device: u64, depth: u32, left: &mut usize, out: &mut dyn Write) -> bool {
    let Ok(meta) = fs::symlink_metadata(path) else {
        return true;
    };
    if *left == 0 {
        return false;
    }
    *left -= 1;
    let mut line = Vec::new();
    line.push(kind_char(meta.file_type()) as u8);
    line.extend_from_slice(path.as_os_str().as_bytes());
    line.push(b'\n');
    if out.write_all(&line).is_err() {
        return false;
    }
    if !meta.is_dir() || depth >= 6 || meta.dev() != device {
        return true;
    }
    let Ok(entries) = fs::read_dir(path) else {
        return true;
    };
    for entry in entries.flatten() {
        if skipped(entry.file_name().as_bytes()) {
            continue;
        }
        if !walk(&entry.path(), device, depth + 1, left, out) {
            return false;
        }
    }
    true
}

pub fn file_index(root: &Path, limit: usize, out: &mut dyn Write) {
    let Ok(meta) = fs::symlink_metadata(root) else {
        return;
    };
    let mut left = limit;
    walk(root, meta.dev(), 0, &mut left, out);
}

fn collect_scripts(dir: &Path, depth: u32, found: &mut Vec<Vec<u8>>) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let Ok(meta) = fs::symlink_metadata(entry.path()) else {
            continue;
        };
        if meta.is_dir() && depth < 2 {
            collect_scripts(&entry.path(), depth + 1, found);
        } else if meta.is_file()
            && meta.permissions().mode() & 0o100 != 0
            && entry.file_name().as_bytes().first() != Some(&b'.')
        {
            found.push(entry.path().into_os_string().into_vec());
        }
    }
}

pub fn script_scan(dirs: &[OsString], out: &mut dyn Write) {
    for dir in dirs {
        let path = Path::new(dir);
        if !path.is_dir() {
            continue;
        }
        let mut found = Vec::new();
        collect_scripts(path, 1, &mut found);
        found.sort();
        for file in found {
            let _ = out.write_all(b"\x1e");
            let _ = out.write_all(&file);
            let _ = out.write_all(b"\n");
            let mut head = Vec::new();
            if let Ok(handle) = fs::File::open(OsString::from_vec(file)) {
                let _ = handle.take(SCRIPT_HEAD).read_to_end(&mut head);
            }
            head.retain(|b| *b != 0);
            let _ = out.write_all(&head);
        }
    }
}

fn script_run(args: &[OsString]) -> i32 {
    let Some(dir) = args.first() else {
        return 2;
    };
    let Some(program) = args.get(1) else {
        return 2;
    };
    if !dir.is_empty() && std::env::set_current_dir(dir).is_err() {
        return 1;
    }
    let error = Command::new(program).args(&args[2..]).exec();
    let _ = error;
    127
}

fn radio_probe(out: &mut dyn Write) -> i32 {
    let wifi = run("nmcli", &["radio", "wifi"], &limited(3))
        .map(|d| d.text.trim_end_matches('\n').to_string())
        .unwrap_or_default();
    let bluetooth = run("bluetoothctl", &["show"], &limited(3))
        .map(|d| {
            d.text
                .lines()
                .find_map(|l| l.trim_start().strip_prefix("Powered: ").map(str::to_string))
                .unwrap_or_default()
        })
        .unwrap_or_default();
    let mute = run(
        "wpctl",
        &["get-volume", "@DEFAULT_AUDIO_SINK@"],
        &limited(3),
    )
    .map(|d| d.text.contains("MUTED"))
    .unwrap_or(false);
    let _ = writeln!(out, "wifi={wifi}");
    let _ = writeln!(out, "bluetooth={bluetooth}");
    let _ = writeln!(out, "mute={}", if mute { "yes" } else { "no" });
    0
}

fn radio_toggle(which: &str) -> i32 {
    let (program, show, on_text) = match which {
        "wifi" => ("nmcli", vec!["radio", "wifi"], "enabled"),
        "bluetooth" => ("bluetoothctl", vec!["show"], "Powered: yes"),
        _ => return 2,
    };
    let text = run(program, &show, &limited(5))
        .map(|d| d.text)
        .unwrap_or_default();
    let is_on = if which == "wifi" {
        text.trim_end_matches('\n') == on_text
    } else {
        text.contains(on_text)
    };
    let next = if is_on { "off" } else { "on" };
    let args: Vec<&str> = if which == "wifi" {
        vec!["radio", "wifi", next]
    } else {
        vec!["power", next]
    };
    match run(program, &args, &limited(10)) {
        Some(done) => done.code.unwrap_or(1),
        None => 127,
    }
}

fn processes(out: &mut dyn Write) -> i32 {
    let uid = fs::metadata("/proc/self")
        .map(|m| m.uid().to_string())
        .unwrap_or_default();
    if let Some(done) = capture("ps", &["-u", &uid, "-o", "pid=,rss=,comm=", "--sort=-rss"]) {
        let _ = out.write_all(&done.stdout);
    }
    let _ = writeln!(out, "@@");
    if let Some(done) = capture("hyprctl", &["-j", "clients"]) {
        if done.status.success() {
            let _ = out.write_all(&done.stdout);
        }
    }
    0
}

fn hypr_json(args: &[&str], fallback: &str) -> String {
    match capture("hyprctl", args) {
        Some(done) if done.status.success() => String::from_utf8_lossy(&done.stdout).into_owned(),
        _ => fallback.to_string(),
    }
}

fn window_probe(out: &mut dyn Write) -> i32 {
    sleep(Duration::from_millis(120));
    let window = hypr_json(&["-j", "activewindow"], "null");
    let monitors = hypr_json(&["-j", "monitors"], "[]");
    let _ = write!(out, "{{\"window\":{window},\"monitors\":{monitors}}}");
    0
}

fn play_sound(file: &str) -> i32 {
    if file.starts_with('-') {
        return 2;
    }
    let players: [(&str, &[&str]); 4] = [
        ("pw-play", &[]),
        ("paplay", &[]),
        ("aplay", &["-q"]),
        ("canberra-gtk-play", &["-f"]),
    ];
    for (program, flags) in players {
        if has_program(program) {
            let _ = Command::new(program)
                .args(flags)
                .arg(file)
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .status();
            return 0;
        }
    }
    0
}

fn logout() -> i32 {
    if has_program("hyprshutdown") {
        let done = Command::new("hyprshutdown")
            .stdin(Stdio::null())
            .status()
            .map(|s| s.success())
            .unwrap_or(false);
        if done {
            return 0;
        }
    }
    let done = Command::new("hyprctl")
        .args(["dispatch", "hl.dsp.exit()"])
        .stdin(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false);
    if done {
        0
    } else {
        1
    }
}

fn open_dir(path: &str) -> i32 {
    if path.is_empty() || path.starts_with('-') || fs::create_dir_all(path).is_err() {
        return 1;
    }
    match Command::new("xdg-open")
        .arg(path)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
    {
        Ok(status) if status.success() => 0,
        Ok(_) => 1,
        Err(_) => 127,
    }
}

fn which(name: &str, out: &mut dyn Write) -> i32 {
    match find_program(name) {
        Some(path) => {
            let _ = writeln!(out, "{}", path.display());
            0
        }
        None => 1,
    }
}

pub fn has_nvidia_display(devices: &Path) -> bool {
    let Ok(entries) = fs::read_dir(devices) else {
        return false;
    };
    entries.filter_map(|e| e.ok()).any(|entry| {
        let read = |name: &str| fs::read_to_string(entry.path().join(name)).unwrap_or_default();
        read("vendor").trim() == "0x10de" && read("class").starts_with("0x03")
    })
}

fn nvidia_offload() -> i32 {
    if has_program("prime-run") && has_nvidia_display(Path::new("/sys/bus/pci/devices")) {
        0
    } else {
        1
    }
}

pub fn run_command(name: &str, args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    match name {
        "radio" => match arg(0).as_str() {
            "probe" => radio_probe(out),
            "toggle" => radio_toggle(&arg(1)),
            _ => 2,
        },
        "processes" => processes(out),
        "window-probe" => window_probe(out),
        "complete-path" => {
            let home = std::env::var("HOME").unwrap_or_default();
            for line in complete_path(&arg(0), &home) {
                let _ = out.write_all(&line);
                let _ = out.write_all(b"\n");
            }
            0
        }
        "file-index" => {
            let limit = arg(1).parse::<usize>().unwrap_or(100000);
            file_index(Path::new(&arg(0)), limit, out);
            0
        }
        "script-scan" => {
            script_scan(args, out);
            0
        }
        "script-run" => script_run(args),
        "play-sound" => play_sound(&arg(0)),
        "logout" => logout(),
        "which" => which(&arg(0), out),
        "nvidia-offload" => nvidia_offload(),
        "open-dir" => open_dir(&arg(0)),
        _ => 2,
    }
}
