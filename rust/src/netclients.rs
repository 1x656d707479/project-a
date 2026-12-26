use std::ffi::OsString;
use std::io::Write;
use std::process::{Command, Stdio};

use crate::detect_terminal::choose;
use crate::util::{has_program, run, Options, PLAIN};

const SERVICES: [(&str, &str, &str, &str); 9] = [
    ("wireguard", "wg", "wireguard-tools", ""),
    ("openvpn", "openvpn", "openvpn", ""),
    ("xray", "xray", "xray", "xray"),
    ("v2ray", "v2ray", "v2ray", "v2ray"),
    ("sing-box", "sing-box", "sing-box", "sing-box"),
    ("mihomo", "mihomo", "mihomo", "mihomo"),
    ("shadowsocks", "sslocal", "shadowsocks-rust", ""),
    ("tailscale", "tailscale", "tailscale", "tailscaled"),
    ("tor", "tor", "tor", "tor"),
];

pub fn word_ok(word: &str) -> bool {
    !word.is_empty()
        && !word.starts_with('-')
        && word.bytes().all(|b| {
            b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'+' | b'_' | b'.' | b'-')
        })
}

const AUR_ONLY: [(&str, &str); 1] = [("xray", "xray-bin")];

pub fn install_command(words: &[String]) -> String {
    let mut parts = Vec::new();
    let mut official = Vec::new();
    for word in words {
        match AUR_ONLY.iter().find(|(name, _)| name == word) {
            Some((name, aur)) => parts.push(format!(
                "if pacman -Si {name} >/dev/null 2>&1; then sudo pacman -S --needed {name}; elif command -v yay >/dev/null; then yay -S --needed {aur}; elif command -v paru >/dev/null; then paru -S --needed {aur}; else echo \"{name} is in the AUR: install yay or paru, then run: yay -S {aur}\"; fi"
            )),
            None => official.push(word.clone()),
        }
    }
    if !official.is_empty() {
        parts.insert(0, format!("sudo pacman -S --needed {}", official.join(" ")));
    }
    parts.join("; ")
}

pub fn terminal_command(term: &str, full: &str) -> Vec<String> {
    let mut list = vec!["setsid".to_string()];
    match term {
        "xdg-terminal-exec" => list.push("xdg-terminal-exec".into()),
        "wezterm" => {
            list.extend(["wezterm".into(), "start".into(), "--".into()]);
        }
        "xfce4-terminal" | "tilix" | "terminator" => {
            list.extend([term.to_string(), "-x".into()]);
        }
        other => {
            list.extend([other.to_string(), "-e".into()]);
        }
    }
    list.extend(["sh".into(), "-c".into(), full.to_string()]);
    list
}

fn version_of(bin: &str) -> String {
    let options = Options {
        timeout: Some(3),
        merge: false,
        env: &[],
    };
    for flag in ["version", "--version"] {
        let first = run(bin, &[flag], &options)
            .map(|f| f.text.lines().next().unwrap_or("").to_string())
            .unwrap_or_default();
        if !first.is_empty() {
            return first;
        }
    }
    String::new()
}

fn state_of(unit: &str) -> &'static str {
    if run("systemctl", &["is-active", "--quiet", unit], &PLAIN).and_then(|f| f.code) == Some(0) {
        "active"
    } else if run("systemctl", &["is-enabled", "--quiet", unit], &PLAIN).and_then(|f| f.code)
        == Some(0)
    {
        "enabled"
    } else {
        "inactive"
    }
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    match text.first().map(String::as_str).unwrap_or("") {
        "scan" => {
            for (name, bin, pkg, unit) in SERVICES {
                if has_program(bin) {
                    let version = version_of(bin);
                    let state = if !unit.is_empty() && has_program("systemctl") {
                        state_of(unit)
                    } else {
                        ""
                    };
                    let _ = writeln!(out, "{name}|yes|{pkg}|{unit}|{state}|{version}");
                } else {
                    let _ = writeln!(out, "{name}|no|{pkg}|{unit}||");
                }
            }
            0
        }
        "terminal" => {
            if text.len() < 3 {
                let _ = writeln!(out, "error usage");
                return 2;
            }
            let action = text[1].as_str();
            let words = &text[2..];
            if words.iter().any(|w| !word_ok(w)) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let cmd = match action {
                "install" => install_command(words),
                "enable" | "disable" if words.len() == 1 => {
                    format!("sudo systemctl {action} --now {}", words[0])
                }
                _ => {
                    let _ = writeln!(out, "error usage");
                    return 2;
                }
            };
            let env = std::env::var("TERMINAL").ok();
            let Some(term) = choose(env.as_deref(), &|n| has_program(n)) else {
                let _ = writeln!(out, "error no-terminal");
                return 3;
            };
            let full = format!(
                "printf '%s\\n' '$ {cmd}'; {cmd}; printf '\\n'; printf 'Enter - close '; read _"
            );
            let list = terminal_command(&term, &full);
            let _ = Command::new(&list[0])
                .args(&list[1..])
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .spawn();
            let _ = writeln!(out, "ok");
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
