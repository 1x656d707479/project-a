use std::ffi::OsString;
use std::io::Write;

use crate::util::{has_program, last_line, run, Options, PLAIN};

pub fn dev_ok(path: &str) -> bool {
    let Some(rest) = path.strip_prefix("/dev/video") else {
        return false;
    };
    (1..=2).contains(&rest.len()) && rest.bytes().all(|b| b.is_ascii_digit())
}

pub fn parse_devices(text: &str) -> Vec<(String, String)> {
    let mut name = String::new();
    let mut found = Vec::new();
    for line in text.lines() {
        match line.chars().next() {
            None => {}
            Some('\t') => {
                if let Some(node) = line.strip_prefix('\t') {
                    if node.starts_with("/dev/video") {
                        found.push((name.clone(), node.to_string()));
                    }
                }
            }
            Some(' ') => {}
            Some(_) => {
                name = line.strip_suffix(':').unwrap_or(line).to_string();
            }
        }
    }
    found
}

pub fn can_capture(text: &str) -> bool {
    let mut after = false;
    for line in text.lines() {
        if line.contains("Device Caps") {
            after = true;
        }
        if after && line.contains("Video Capture") {
            return true;
        }
    }
    false
}

pub struct Control {
    pub name: String,
    pub kind: String,
    pub rest: String,
}

pub fn parse_control(line: &str) -> Option<Control> {
    let body = line.trim_start_matches([' ', '\t', '\n', '\r', '\x0b', '\x0c']);
    let name_end = body
        .find(|c: char| !(c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_'))
        .unwrap_or(body.len());
    let name = &body[..name_end];
    let after = body[name_end..].strip_prefix(" 0x")?;
    let hex_end = after
        .find(|c: char| !(c.is_ascii_digit() || ('a'..='f').contains(&c)))
        .unwrap_or(after.len());
    let after = after[hex_end..].strip_prefix(' ')?;
    let (kind, after) = if let Some(r) = after.strip_prefix("(int)") {
        ("int", r)
    } else {
        ("bool", after.strip_prefix("(bool)")?)
    };
    let after = after.trim_start_matches([' ', '\t', '\n', '\r', '\x0b', '\x0c']);
    let rest = after.strip_prefix(':')?;
    Some(Control {
        name: name.to_string(),
        kind: kind.to_string(),
        rest: rest.to_string(),
    })
}

pub fn number_after(rest: &str, key: &str, signed: bool) -> String {
    let Some(at) = rest.rfind(key) else {
        return String::new();
    };
    let tail = &rest[at + key.len()..];
    let mut taken = String::new();
    for (i, c) in tail.chars().enumerate() {
        if c.is_ascii_digit() || (signed && i == 0 && c == '-') {
            taken.push(c);
        } else {
            break;
        }
    }
    taken
}

pub fn control_line(control: &Control) -> String {
    let rest = &control.rest;
    let pick = |key: &str, signed: bool, default: &str| {
        let value = number_after(rest, key, signed);
        if value.is_empty() {
            default.to_string()
        } else {
            value
        }
    };
    let inactive = if rest.contains("inactive") {
        "yes"
    } else {
        "no"
    };
    format!(
        "{}|{}|{}|{}|{}|{}|{}|{}",
        control.name,
        control.kind,
        pick("min=", true, "0"),
        pick("max=", true, "1"),
        pick("step=", false, "1"),
        pick("default=", true, "0"),
        pick("value=", true, "0"),
        inactive
    )
}

pub fn name_ok(name: &str) -> bool {
    !name.is_empty()
        && name
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_')
}

pub fn value_ok(value: &str) -> bool {
    !value.is_empty() && value != "-" && value.bytes().all(|b| b.is_ascii_digit() || b == b'-')
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    match arg(0).as_str() {
        "list" => {
            if !has_program("v4l2-ctl") {
                let _ = writeln!(out, "error v4l2-ctl");
                return 3;
            }
            let listing = run("v4l2-ctl", &["--list-devices"], &PLAIN)
                .map(|f| f.text)
                .unwrap_or_default();
            for (name, node) in parse_devices(&listing) {
                let info = run("v4l2-ctl", &["-d", &node, "-D"], &PLAIN)
                    .map(|f| f.text)
                    .unwrap_or_default();
                if can_capture(&info) {
                    let _ = writeln!(out, "{node}|{name}");
                }
            }
            0
        }
        "controls" => {
            let device = arg(1);
            if !dev_ok(&device) {
                let _ = writeln!(out, "error device");
                return 2;
            }
            let text = run("v4l2-ctl", &["-d", &device, "--list-ctrls"], &PLAIN)
                .map(|f| f.text)
                .unwrap_or_default();
            for line in text.lines() {
                if let Some(control) = parse_control(line) {
                    let _ = writeln!(out, "{}", control_line(&control));
                }
            }
            0
        }
        "set" => {
            let (device, name, value) = (arg(1), arg(2), arg(3));
            if !dev_ok(&device) {
                let _ = writeln!(out, "error device");
                return 2;
            }
            if !name_ok(&name) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            if !value_ok(&value) {
                let _ = writeln!(out, "error value");
                return 2;
            }
            let options = Options {
                timeout: None,
                merge: true,
                env: &[],
            };
            let setting = format!("{name}={value}");
            match run(
                "v4l2-ctl",
                &["-d", &device, "--set-ctrl", &setting],
                &options,
            ) {
                Some(done) if done.code == Some(0) => {
                    let _ = writeln!(out, "ok");
                    0
                }
                Some(done) => {
                    let _ = writeln!(out, "error {}", last_line(&done.text));
                    1
                }
                None => {
                    let _ = writeln!(out, "error v4l2-ctl: command not found");
                    1
                }
            }
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
