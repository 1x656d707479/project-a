use std::collections::BTreeSet;
use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::PathBuf;

use crate::util::{has_program, run, trim_newlines, PLAIN};

const SCHEMA: &str = "org.gnome.desktop.interface";

pub fn theme_ok(theme: &str) -> bool {
    !theme.is_empty()
        && !theme.starts_with('-')
        && theme
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '_' | '.' | ' ' | '-'))
}

pub fn size_ok(size: &str) -> Option<u32> {
    if size.is_empty() || !size.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    size.parse::<u32>().ok().filter(|n| (8..=128).contains(n))
}

pub fn scale_ok(value: &str) -> bool {
    let b = value.as_bytes();
    match b.len() {
        1 => value == "1" || value == "2",
        3 => matches!(b[0], b'0'..=b'2') && b[1] == b'.' && b[2].is_ascii_digit(),
        4 => {
            matches!(b[0], b'0'..=b'2')
                && b[1] == b'.'
                && b[2].is_ascii_digit()
                && b[3].is_ascii_digit()
        }
        _ => false,
    }
}

fn gsettings(args: &[&str]) -> Option<crate::util::Finished> {
    run("gsettings", args, &PLAIN)
}

fn cursor_dirs() -> Vec<PathBuf> {
    let home = std::env::var("HOME").unwrap_or_default();
    vec![
        PathBuf::from(format!("{home}/.icons")),
        PathBuf::from(format!("{home}/.local/share/icons")),
        PathBuf::from("/usr/share/icons"),
        PathBuf::from("/usr/local/share/icons"),
    ]
}

pub fn cursor_themes(dirs: &[PathBuf]) -> Vec<String> {
    let mut found = BTreeSet::new();
    for dir in dirs {
        let Ok(entries) = fs::read_dir(dir) else {
            continue;
        };
        for entry in entries.filter_map(|e| e.ok()) {
            let name = entry.file_name().to_string_lossy().into_owned();
            if name.starts_with('.') {
                continue;
            }
            let path = entry.path();
            if path.is_dir() && path.join("cursors").is_dir() {
                found.insert(name);
            }
        }
    }
    found.into_iter().collect()
}

fn result(done: Option<crate::util::Finished>, out: &mut dyn Write) -> i32 {
    match done {
        Some(f) if f.code == Some(0) => {
            let _ = writeln!(out, "ok");
            0
        }
        Some(f) => f.code.unwrap_or(1),
        None => 127,
    }
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    match arg(0).as_str() {
        "read" => {
            if !has_program("gsettings") {
                let _ = writeln!(out, "error gsettings");
                return 3;
            }
            for key in [
                "cursor-theme",
                "cursor-size",
                "text-scaling-factor",
                "cursor-blink",
            ] {
                let Some(done) = gsettings(&["get", SCHEMA, key]) else {
                    continue;
                };
                if done.code != Some(0) {
                    continue;
                }
                let value = trim_newlines(&done.text).replace('\'', "");
                let _ = writeln!(out, "{key}|{value}");
            }
            0
        }
        "cursors" => {
            for name in cursor_themes(&cursor_dirs()) {
                let _ = writeln!(out, "{name}");
            }
            0
        }
        "set-cursor" => {
            let theme = arg(1);
            let size = arg(2);
            if !theme_ok(&theme) {
                let _ = writeln!(out, "error theme");
                return 2;
            }
            if size_ok(&size).is_none() {
                let _ = writeln!(out, "error size");
                return 2;
            }
            gsettings(&["set", SCHEMA, "cursor-theme", &theme]);
            gsettings(&["set", SCHEMA, "cursor-size", &size]);
            if has_program("hyprctl") {
                run("hyprctl", &["setcursor", &theme, &size], &PLAIN);
            }
            let _ = writeln!(out, "ok");
            0
        }
        "text-scale" => {
            let value = arg(1);
            if !scale_ok(&value) {
                let _ = writeln!(out, "error value");
                return 2;
            }
            result(
                gsettings(&["set", SCHEMA, "text-scaling-factor", &value]),
                out,
            )
        }
        "caret-blink" => {
            let value = arg(1);
            if value != "true" && value != "false" {
                let _ = writeln!(out, "error value");
                return 2;
            }
            result(gsettings(&["set", SCHEMA, "cursor-blink", &value]), out)
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
