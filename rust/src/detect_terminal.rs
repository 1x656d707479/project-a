use std::io::Write;

use crate::util::has_program;

pub const CANDIDATES: [&str; 12] = [
    "kitty",
    "alacritty",
    "foot",
    "wezterm",
    "ghostty",
    "konsole",
    "xfce4-terminal",
    "tilix",
    "terminator",
    "xterm",
    "urxvt",
    "st",
];

pub fn choose(terminal_env: Option<&str>, have: &dyn Fn(&str) -> bool) -> Option<String> {
    if let Some(value) = terminal_env.filter(|v| !v.is_empty()) {
        let first = value.split(' ').next().unwrap_or("");
        if have(first) {
            return Some(first.rsplit('/').next().unwrap_or("").to_string());
        }
    }
    if have("xdg-terminal-exec") {
        return Some("xdg-terminal-exec".to_string());
    }
    CANDIDATES
        .iter()
        .find(|name| have(name))
        .map(|name| name.to_string())
}

pub fn run(out: &mut dyn Write) -> i32 {
    let env = std::env::var("TERMINAL").ok();
    match choose(env.as_deref(), &|name| has_program(name)) {
        Some(name) => {
            let _ = writeln!(out, "{name}");
            0
        }
        None => {
            let _ = writeln!(out, "error no-terminal");
            3
        }
    }
}
