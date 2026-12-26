use std::ffi::OsString;
use std::io::Write;

use crate::util::capture;

pub fn families(text: &str) -> Vec<String> {
    let mut list: Vec<String> = text
        .lines()
        .map(|line| line.split(',').next().unwrap_or("").to_string())
        .collect();
    list.sort();
    list.dedup();
    list
}

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_else(|| "list".to_string());
    let query = match action.as_str() {
        "list" => ":",
        "list-mono" => ":spacing=mono",
        _ => {
            let _ = writeln!(out, "error usage");
            return 2;
        }
    };
    let text = capture("fc-list", &[query, "family"])
        .map(|done| String::from_utf8_lossy(&done.stdout).into_owned())
        .unwrap_or_default();
    for family in families(&text) {
        let _ = writeln!(out, "{family}");
    }
    0
}
