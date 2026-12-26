use std::ffi::OsString;
use std::io::Write;
use std::process::{Command, Stdio};

use crate::util::has_program;

pub fn safe_name(name: &str) -> bool {
    !name.starts_with('-')
        && name
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '_' || c == ':' || c == '-')
}

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    if !has_program("hyprctl") {
        let _ = writeln!(out, "error hyprctl");
        return 3;
    }
    for raw in args {
        let Some(name) = raw.to_str() else {
            continue;
        };
        if !safe_name(name) {
            continue;
        }
        let result = Command::new("hyprctl")
            .args(["getoption", name, "-j"])
            .stdin(Stdio::null())
            .stderr(Stdio::null())
            .output();
        let text = match result {
            Ok(done) => String::from_utf8_lossy(&done.stdout).replace('\n', ""),
            Err(_) => String::new(),
        };
        let _ = writeln!(out, "{text}");
    }
    0
}
