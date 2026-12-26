use std::ffi::OsString;
use std::io::Write;
use std::path::{Path, PathBuf};

use crate::util::{has_program, run, PLAIN};

const EXTENSIONS: [&str; 4] = ["wav", "oga", "ogg", "flac"];

fn home() -> String {
    std::env::var("HOME").unwrap_or_default()
}

fn roots(shell: &str) -> Vec<String> {
    vec![
        shell.to_string(),
        format!("{}/.local/share/sounds", home()),
        "/usr/share/sounds".to_string(),
        "/usr/local/share/sounds".to_string(),
    ]
}

pub fn sound_ok(path: &str, shell: &str) -> bool {
    if !path.starts_with('/') || path.contains("..") {
        return false;
    }
    if !path
        .bytes()
        .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'/' | b'+' | b' ' | b'-'))
    {
        return false;
    }
    let lower = path.rsplit('.').next().unwrap_or("");
    if !path.contains('.') || !EXTENSIONS.contains(&lower) {
        return false;
    }
    let inside = roots(shell)
        .iter()
        .filter(|r| !r.is_empty())
        .any(|r| path.starts_with(&format!("{r}/")));
    inside && Path::new(path).is_file()
}

fn find(dir: &Path, depth: usize, found: &mut Vec<String>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for entry in entries.filter_map(|e| e.ok()) {
        let path: PathBuf = entry.path();
        let Ok(kind) = entry.file_type() else {
            continue;
        };
        if kind.is_dir() {
            if depth < 4 {
                find(&path, depth + 1, found);
            }
        } else if kind.is_file() {
            let name = entry.file_name().to_string_lossy().into_owned();
            if name.contains('.') && EXTENSIONS.contains(&name.rsplit('.').next().unwrap_or("")) {
                found.push(path.to_string_lossy().into_owned());
            }
        }
    }
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let arg = |i: usize| text.get(i).cloned().unwrap_or_default();
    let shell = arg(0);
    match arg(1).as_str() {
        "list" => {
            for dir in roots(&shell) {
                if dir.is_empty() || !Path::new(&dir).is_dir() {
                    continue;
                }
                let mut files = Vec::new();
                find(Path::new(&dir), 1, &mut files);
                files.sort();
                files.truncate(40);
                for file in files {
                    if !sound_ok(&file, &shell) {
                        continue;
                    }
                    let base = file.rsplit('/').next().unwrap_or("");
                    let _ = writeln!(out, "{file}|{base}");
                }
            }
            0
        }
        "play" => {
            let file = arg(2);
            let volume = match arg(3) {
                v if v.is_empty() => "70".to_string(),
                v => v,
            };
            if !sound_ok(&file, &shell) {
                let _ = writeln!(out, "error file");
                return 2;
            }
            let volume: u32 = match volume.parse() {
                Ok(v)
                    if !volume.is_empty()
                        && volume.bytes().all(|b| b.is_ascii_digit())
                        && v <= 100 =>
                {
                    v
                }
                _ => {
                    let _ = writeln!(out, "error volume");
                    return 2;
                }
            };
            if has_program("pw-play") {
                let flag = format!("--volume=0.{volume:02}");
                run("pw-play", &[&flag, &file], &PLAIN);
            } else if has_program("paplay") {
                let flag = format!("--volume={}", volume * 655);
                run("paplay", &[&flag, &file], &PLAIN);
            } else if has_program("aplay") {
                run("aplay", &["-q", &file], &PLAIN);
            } else {
                let _ = writeln!(out, "error player");
                return 3;
            }
            let _ = writeln!(out, "ok");
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
