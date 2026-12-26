use std::ffi::OsString;
use std::fs;
use std::io::Write;

pub fn parse(text: &str, want_section: &str, grp_only: bool) -> Vec<String> {
    let mut section = String::new();
    let mut rows = Vec::new();
    for line in text.lines() {
        let fields: Vec<&str> = line.split_whitespace().collect();
        if line.starts_with("! ") {
            section = fields.get(1).unwrap_or(&"").to_string();
            continue;
        }
        if section != want_section || fields.len() < 2 {
            continue;
        }
        if grp_only && !fields[0].starts_with("grp:") {
            continue;
        }
        rows.push(format!("{}|{}", fields[0], fields[1..].join(" ")));
    }
    rows
}

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    let what = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let path = std::env::var("XKB_RULES_LST")
        .ok()
        .filter(|v| !v.is_empty())
        .unwrap_or_else(|| "/usr/share/X11/xkb/rules/evdev.lst".to_string());
    let Ok(raw) = fs::read(&path) else {
        let _ = writeln!(out, "error missing");
        return 1;
    };
    let text = String::from_utf8_lossy(&raw);
    let rows = match what.as_str() {
        "layouts" => parse(&text, "layout", false),
        "switches" => parse(&text, "option", true),
        _ => {
            let _ = writeln!(out, "error usage");
            return 2;
        }
    };
    for row in rows {
        let _ = writeln!(out, "{row}");
    }
    0
}
