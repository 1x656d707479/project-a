use std::ffi::OsString;
use std::io::Write;
use std::process::{Command, Stdio};

use crate::util::{has_program, last_line, run, Options};

pub fn mac_ok(text: &str) -> bool {
    let parts: Vec<&str> = text.split(':').collect();
    parts.len() == 6
        && parts
            .iter()
            .all(|p| p.len() == 2 && p.bytes().all(|b| b.is_ascii_hexdigit()))
}

pub fn field(text: &str, key: &str) -> String {
    let wanted = format!("{key}: ");
    for line in text.lines() {
        let body = line.trim_start_matches([' ', '\t', '\x0b', '\x0c', '\r']);
        if let Some(value) = body.strip_prefix(&wanted) {
            return value.to_string();
        }
    }
    String::new()
}

pub fn battery(raw: &str) -> String {
    let bytes = raw.as_bytes();
    let mut at = bytes.len();
    while let Some(open) = raw[..at].rfind('(') {
        let digits_end = raw[open + 1..]
            .find(|c: char| !c.is_ascii_digit())
            .map(|n| open + 1 + n)
            .unwrap_or(raw.len());
        if raw[digits_end..].starts_with(')') {
            return raw[open + 1..digits_end].to_string();
        }
        at = open;
    }
    raw.to_string()
}

pub fn flat_name(name: &str) -> String {
    name.chars()
        .map(|c| if c == '|' || c.is_control() { ' ' } else { c })
        .collect()
}

pub fn parse_device(line: &str) -> Option<(String, String)> {
    let trimmed = line.trim_matches([' ', '\t']);
    let mut parts = trimmed.splitn(2, [' ', '\t']);
    let word = parts.next()?;
    if word != "Device" {
        return None;
    }
    let rest = parts.next()?.trim_start_matches([' ', '\t']);
    let (mac, name) = match rest.split_once([' ', '\t']) {
        Some((m, n)) => (m, n.trim_start_matches([' ', '\t'])),
        None => (rest, ""),
    };
    if !mac_ok(mac) {
        return None;
    }
    Some((mac.to_string(), name.to_string()))
}

fn ctl(args: &[&str], timeout: Option<u64>, merge: bool) -> String {
    let options = Options {
        timeout,
        merge,
        env: &[],
    };
    run("bluetoothctl", args, &options)
        .map(|f| f.text)
        .unwrap_or_default()
}

pub fn strip_ansi(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut clean = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == 0x1b && bytes.get(i + 1) == Some(&b'[') {
            let mut j = i + 2;
            while j < bytes.len() && (bytes[j].is_ascii_digit() || bytes[j] == b';') {
                j += 1;
            }
            if bytes.get(j) == Some(&b'm') {
                i = j + 1;
                continue;
            }
        }
        clean.push(bytes[i]);
        i += 1;
    }
    String::from_utf8_lossy(&clean).into_owned()
}

fn quick(args: &[OsString], out: &mut dyn Write) -> Option<i32> {
    let action = args.first()?.to_string_lossy().into_owned();
    let present = has_program("bluetoothctl");
    match action.as_str() {
        "powered" => {
            let on = present && ctl(&["show"], Some(5), false).contains("Powered: yes");
            let _ = writeln!(out, "{}", if on { "on" } else { "off" });
            Some(0)
        }
        "list" => {
            if present {
                let filter = args
                    .get(1)
                    .map(|a| a.to_string_lossy().into_owned())
                    .unwrap_or_default();
                let list: Vec<&str> = match filter.as_str() {
                    "paired" => vec!["devices", "Paired"],
                    "connected" => vec!["devices", "Connected"],
                    _ => vec!["devices"],
                };
                let _ = write!(out, "{}", strip_ansi(&ctl(&list, Some(10), false)));
            }
            Some(0)
        }
        "scan-quick" => {
            if present {
                ctl(&["--timeout", "5", "scan", "on"], Some(10), false);
            }
            Some(0)
        }
        _ => None,
    }
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    if let Some(code) = quick(args, out) {
        return code;
    }
    if !has_program("bluetoothctl") {
        let _ = writeln!(out, "error bluetoothctl");
        return 3;
    }
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let action = arg(0);
    match action.as_str() {
        "status" => {
            let text = ctl(&["show"], None, true);
            if text.is_empty() || text.contains("No default controller") {
                let _ = writeln!(out, "error noadapter");
                return 4;
            }
            for key in ["Powered", "Discoverable", "Pairable", "Discovering"] {
                let _ = writeln!(out, "{key}|{}", field(&text, key));
            }
            let _ = writeln!(out, "Alias|{}", field(&text, "Alias"));
            0
        }
        "devices" => {
            let listing = ctl(&["devices"], None, false);
            for line in listing.lines() {
                let Some((mac, name)) = parse_device(line) else {
                    continue;
                };
                let info = ctl(&["info", &mac], None, false);
                let name = flat_name(&name);
                let _ = writeln!(
                    out,
                    "{mac}|{name}|{}|{}|{}|{}|{}|{}",
                    field(&info, "Paired"),
                    field(&info, "Trusted"),
                    field(&info, "Connected"),
                    field(&info, "Icon"),
                    battery(&field(&info, "Battery Percentage")),
                    field(&info, "Blocked")
                );
            }
            0
        }
        "power" | "discoverable" | "pairable" => {
            let value = arg(1);
            if value != "on" && value != "off" {
                let _ = writeln!(out, "error value");
                return 2;
            }
            let text = ctl(&[&action, &value], None, true);
            let line = last_line(&text);
            if !line.is_empty() {
                let _ = writeln!(out, "{line}");
            }
            0
        }
        "scan" => {
            ctl(&["--timeout", "10", "scan", "on"], Some(15), false);
            let _ = writeln!(out, "ok");
            0
        }
        "pair-connect" => {
            let mac = arg(1);
            if !mac_ok(&mac) {
                let _ = writeln!(out, "error mac");
                return 2;
            }
            let first = run(
                "bluetoothctl",
                &["pair", &mac],
                &Options {
                    timeout: Some(60),
                    merge: false,
                    env: &[],
                },
            );
            if let Some(done) = &first {
                let _ = out.write_all(done.text.as_bytes());
            }
            if first.as_ref().and_then(|d| d.code) != Some(0) {
                return first.and_then(|d| d.code).unwrap_or(1);
            }
            for step in ["trust", "connect"] {
                let done = Command::new("bluetoothctl")
                    .args([step, &mac])
                    .stdin(Stdio::null())
                    .output();
                match done {
                    Ok(result) => {
                        let _ = out.write_all(&result.stdout);
                        if !result.status.success() {
                            return result.status.code().unwrap_or(1);
                        }
                    }
                    Err(_) => return 127,
                }
            }
            0
        }
        "connect" | "disconnect" | "pair" | "trust" | "untrust" | "remove" | "block"
        | "unblock" => {
            let mac = arg(1);
            if !mac_ok(&mac) {
                let _ = writeln!(out, "error mac");
                return 2;
            }
            let text = ctl(&[&action, &mac], Some(30), true);
            let line = last_line(&text);
            if !line.is_empty() {
                let _ = writeln!(out, "{line}");
            }
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
