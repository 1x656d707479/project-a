use std::ffi::OsString;
use std::thread::sleep;
use std::time::Duration;

use crate::util::capture;

const TERMINALS: [&str; 9] = [
    "kitty",
    "alacritty",
    "foot",
    "wezterm",
    "ghostty",
    "konsole",
    "xterm",
    "terminal",
    "tilix",
];

pub fn modifiers(window_json: &str) -> &'static str {
    let class = window_json
        .lines()
        .find(|line| line.contains("\"class\""))
        .unwrap_or("")
        .to_lowercase();
    if TERMINALS.iter().any(|name| class.contains(name)) || class.contains("urxvt") {
        "CTRL SHIFT"
    } else {
        "CTRL"
    }
}

pub fn back_count(text: &str) -> u32 {
    if text.is_empty() || !text.bytes().all(|b| b.is_ascii_digit()) {
        return 0;
    }
    text.parse::<u32>().unwrap_or(0).min(100)
}

fn pause(text: &str) {
    let seconds = text.parse::<f64>().unwrap_or(0.0);
    if seconds.is_finite() && seconds > 0.0 {
        sleep(Duration::from_secs_f64(seconds.min(30.0)));
    }
}

fn dispatch(call: &str) -> bool {
    capture("hyprctl", &["dispatch", call])
        .map(|done| done.status.success())
        .unwrap_or(false)
}

pub fn run(args: &[OsString]) -> i32 {
    let back = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_else(|| "0".to_string());
    let wait = args
        .get(1)
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_else(|| "0.15".to_string());
    pause(&wait);
    let json = capture("hyprctl", &["-j", "activewindow"])
        .map(|done| String::from_utf8_lossy(&done.stdout).into_owned())
        .unwrap_or_default();
    let mods = modifiers(&json);
    let paste = format!("hl.dsp.send_shortcut({{mods=\"{mods}\", key=\"code:55\"}})");
    if !dispatch(&paste) {
        return 1;
    }
    let count = back_count(&back);
    if count == 0 {
        return 0;
    }
    sleep(Duration::from_millis(100));
    for _ in 0..count {
        dispatch("hl.dsp.send_shortcut({mods=\"\", key=\"code:113\"})");
    }
    0
}
