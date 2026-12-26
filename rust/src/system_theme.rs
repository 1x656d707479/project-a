use std::collections::BTreeSet;
use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::PathBuf;

use crate::util::{has_program, run, trim_newlines, PLAIN};

const SCHEMA: &str = "org.gnome.desktop.interface";

pub fn valid(text: &str) -> bool {
    !text.is_empty()
        && !text.starts_with('-')
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'+' | b' ' | b'-'))
}

pub fn set_ini_text(text: &str, key: &str, value: &str) -> String {
    let prefix = format!("{key}=");
    let mut done = false;
    let mut lines: Vec<String> = Vec::new();
    for line in text.lines() {
        if line.starts_with(&prefix) {
            lines.push(format!("{key}={value}"));
            done = true;
        } else {
            lines.push(line.to_string());
        }
    }
    if !done {
        lines.push(format!("{key}={value}"));
    }
    let mut joined = lines.join("\n");
    joined.push('\n');
    joined
}

fn set_ini(file: &PathBuf, key: &str, value: &str) {
    if !file.is_file() {
        return;
    }
    if let Ok(text) = fs::read_to_string(file) {
        let _ = fs::write(file, set_ini_text(&text, key, value));
    }
}

fn gsettings_ok(args: &[&str]) -> bool {
    run("gsettings", args, &PLAIN).and_then(|f| f.code) == Some(0)
}

fn home() -> String {
    std::env::var("HOME").unwrap_or_default()
}

pub fn list_gtk(dirs: &[PathBuf]) -> Vec<String> {
    let mut found = BTreeSet::new();
    for dir in dirs {
        let Ok(entries) = fs::read_dir(dir) else {
            continue;
        };
        for entry in entries.filter_map(|e| e.ok()) {
            let name = entry.file_name().to_string_lossy().into_owned();
            let path = entry.path();
            if name.starts_with('.') || !path.is_dir() {
                continue;
            }
            if path.join("gtk-3.0").is_dir() || path.join("gtk-4.0").is_dir() {
                found.insert(name);
            }
        }
    }
    found.into_iter().collect()
}

pub fn list_kvantum(dirs: &[PathBuf]) -> Vec<String> {
    let mut found = BTreeSet::new();
    for dir in dirs {
        let Ok(entries) = fs::read_dir(dir) else {
            continue;
        };
        for entry in entries.filter_map(|e| e.ok()) {
            let name = entry.file_name().to_string_lossy().into_owned();
            let path = entry.path();
            if name.starts_with('.') || !path.is_dir() {
                continue;
            }
            if path.join(format!("{name}.kvconfig")).is_file() {
                found.insert(name);
            }
        }
    }
    found.into_iter().collect()
}

fn apply(mode: &str, gtk: &str, kvantum: &str, out: &mut dyn Write) {
    if has_program("gsettings") {
        let mut scheme = "default";
        if mode == "dark" {
            scheme = "prefer-dark";
        } else if run("gsettings", &["range", SCHEMA, "color-scheme"], &PLAIN)
            .map(|f| f.text.contains("prefer-light"))
            .unwrap_or(false)
        {
            scheme = "prefer-light";
        }
        if gsettings_ok(&["set", SCHEMA, "color-scheme", scheme]) {
            let _ = writeln!(out, "ok scheme {scheme}");
        } else {
            let _ = writeln!(out, "error scheme gsettings");
        }
    } else {
        let _ = writeln!(out, "error scheme no-gsettings");
    }
    if !gtk.is_empty() {
        if valid(gtk) {
            if has_program("gsettings") && gsettings_ok(&["set", SCHEMA, "gtk-theme", gtk]) {
                let prefer = if mode == "dark" { "1" } else { "0" };
                let base = home();
                for dir in ["gtk-3.0", "gtk-4.0"] {
                    let file = PathBuf::from(format!("{base}/.config/{dir}/settings.ini"));
                    set_ini(&file, "gtk-theme-name", gtk);
                }
                for dir in ["gtk-3.0", "gtk-4.0"] {
                    let file = PathBuf::from(format!("{base}/.config/{dir}/settings.ini"));
                    set_ini(&file, "gtk-application-prefer-dark-theme", prefer);
                }
                let _ = writeln!(out, "ok gtk {gtk}");
            } else {
                let _ = writeln!(out, "error gtk gsettings");
            }
        } else {
            let _ = writeln!(out, "error gtk name");
        }
    }
    if !kvantum.is_empty() {
        if valid(kvantum) && has_program("kvantummanager") {
            if run("kvantummanager", &["--set", kvantum], &PLAIN).and_then(|f| f.code) == Some(0) {
                let _ = writeln!(out, "ok qt {kvantum}");
            } else {
                let _ = writeln!(out, "error qt kvantummanager");
            }
        } else {
            let _ = writeln!(out, "error qt unavailable");
        }
    }
}

fn setting(key: &str) -> String {
    run("gsettings", &["get", SCHEMA, key], &PLAIN)
        .map(|f| trim_newlines(&f.text).replace('\'', ""))
        .unwrap_or_default()
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    match arg(0).as_str() {
        "apply" => {
            let mode = arg(1);
            if mode != "light" && mode != "dark" {
                let _ = writeln!(out, "error usage");
                return 2;
            }
            apply(&mode, &arg(2), &arg(3), out);
            0
        }
        "list-gtk" => {
            let base = home();
            let dirs = [
                format!("{base}/.themes"),
                format!("{base}/.local/share/themes"),
                "/usr/share/themes".to_string(),
                "/usr/local/share/themes".to_string(),
            ]
            .map(PathBuf::from);
            for name in list_gtk(&dirs) {
                let _ = writeln!(out, "{name}");
            }
            0
        }
        "list-qt" => {
            let base = home();
            let dirs = [
                format!("{base}/.config/Kvantum"),
                "/usr/share/Kvantum".to_string(),
                "/usr/local/share/Kvantum".to_string(),
            ]
            .map(PathBuf::from);
            for name in list_kvantum(&dirs) {
                let _ = writeln!(out, "{name}");
            }
            0
        }
        "current" => {
            if has_program("gsettings") {
                let _ = writeln!(out, "scheme {}", setting("color-scheme"));
                let _ = writeln!(out, "gtk {}", setting("gtk-theme"));
            }
            let conf = PathBuf::from(format!("{}/.config/Kvantum/kvantum.kvconfig", home()));
            if conf.is_file() {
                let theme = fs::read_to_string(&conf)
                    .unwrap_or_default()
                    .lines()
                    .find_map(|l| l.strip_prefix("theme=").map(str::to_string))
                    .unwrap_or_default();
                let _ = writeln!(out, "qt {theme}");
            }
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
