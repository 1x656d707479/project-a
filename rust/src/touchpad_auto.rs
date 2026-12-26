use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::PathBuf;

use crate::util::{capture, has_program};

pub fn hyphenate(name: &str) -> String {
    name.chars()
        .map(|c| {
            if c == ' ' {
                '-'
            } else {
                c.to_ascii_lowercase()
            }
        })
        .collect()
}

pub fn has_line(props: &str, wanted: &str) -> bool {
    props.lines().any(|line| line == wanted)
}

pub fn legacy_from(pgrep: &str) -> Option<String> {
    let touch_then = |line: &str, a: &str, b: &str| {
        line.find(a)
            .map(|at| line[at + a.len()..].contains(b))
            .unwrap_or(false)
    };
    pgrep
        .lines()
        .filter(|line| !line.contains("pgrep") && !line.contains("touchpad-auto"))
        .find(|line| {
            let hit = |a: &str, b: &str| touch_then(line, a, b);
            hit("touchpad", "watch")
                || hit("touchpad", "toggle")
                || hit("watch", "touchpad")
                || hit("toggle", "touchpad")
        })
        .map(|line| line.split_once(' ').map(|p| p.1).unwrap_or("").to_string())
}

fn dir_from(var: &str, default: &str) -> PathBuf {
    std::env::var(var)
        .ok()
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(default))
}

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    if action != "status" {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    if !has_program("udevadm") {
        let _ = writeln!(out, "error udevadm");
        return 3;
    }
    let input = dir_from("INPUT_DEV_DIR", "/dev/input");
    let sys = dir_from("SYS_INPUT_DIR", "/sys/class/input");
    let mut events: Vec<String> = fs::read_dir(&input)
        .map(|entries| {
            entries
                .filter_map(|e| e.ok())
                .map(|e| e.file_name().to_string_lossy().into_owned())
                .filter(|n| n.starts_with("event"))
                .collect()
        })
        .unwrap_or_default();
    events.sort();
    let mut external = 0;
    for event in events {
        let device = input.join(&event);
        let name_arg = format!("--name={}", device.display());
        let Some(done) = capture("udevadm", &["info", "--query=property", &name_arg]) else {
            continue;
        };
        if !done.status.success() {
            continue;
        }
        let props = String::from_utf8_lossy(&done.stdout).into_owned();
        let touchpad = has_line(&props, "ID_INPUT_TOUCHPAD=1");
        if touchpad {
            let name = fs::read_to_string(sys.join(&event).join("device/name"))
                .map(|t| t.trim_end_matches('\n').to_string())
                .unwrap_or_default();
            if !name.is_empty() {
                let _ = writeln!(out, "touchpad {}", hyphenate(&name));
            }
        }
        if has_line(&props, "ID_INPUT_MOUSE=1")
            && has_line(&props, "ID_INTEGRATION=external")
            && !touchpad
        {
            external += 1;
        }
    }
    let _ = writeln!(out, "external {external}");
    if let Some(done) = capture(
        "pgrep",
        &["-af", "touchpad.*(watch|toggle)|(watch|toggle).*touchpad"],
    ) {
        if let Some(line) = legacy_from(&String::from_utf8_lossy(&done.stdout)) {
            if !line.is_empty() {
                let _ = writeln!(out, "legacy {line}");
            }
        }
    }
    0
}
