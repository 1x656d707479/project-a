use std::ffi::OsString;
use std::io::Write;

use crate::util::{has_program, run, trim_newlines, PLAIN};

const BASE: &str = "org.gnome.system.proxy";

pub fn host_ok(host: &str) -> bool {
    !host.starts_with('-')
        && host
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b':' | b'_' | b'-'))
}

pub fn port_ok(port: &str) -> bool {
    if port.is_empty() {
        return true;
    }
    port.bytes().all(|b| b.is_ascii_digit())
        && port.parse::<u64>().map(|n| n <= 65535).unwrap_or(false)
}

pub fn ignore_ok(text: &str) -> bool {
    text.bytes().all(|b| {
        b.is_ascii_alphanumeric() || matches!(b, b'.' | b':' | b'/' | b'*' | b'_' | b',' | b'-')
    })
}

pub fn url_scheme_ok(url: &str) -> bool {
    url.is_empty()
        || url.starts_with("http://")
        || url.starts_with("https://")
        || url.starts_with("file://")
}

pub fn url_chars_ok(url: &str) -> bool {
    !url.chars().any(|c| matches!(c, '\'' | '"' | '\\' | ' '))
}

pub fn unquote(text: &str) -> String {
    let text = text.strip_prefix('\'').unwrap_or(text);
    text.strip_suffix('\'').unwrap_or(text).to_string()
}

pub fn ignore_display(raw: &str) -> String {
    let cleaned: String = raw
        .chars()
        .filter(|c| !matches!(c, '[' | ']' | '\''))
        .collect();
    let mut result = String::new();
    let mut chars = cleaned.chars().peekable();
    while let Some(c) = chars.next() {
        result.push(c);
        if c == ',' {
            while chars.peek() == Some(&' ') {
                chars.next();
            }
        }
    }
    result
}

pub fn ignore_list(text: &str) -> String {
    let items: Vec<String> = text
        .split(',')
        .filter(|i| !i.is_empty())
        .map(|i| format!("'{i}'"))
        .collect();
    format!("[{}]", items.join(", "))
}

fn get(schema: &str, key: &str) -> String {
    run("gsettings", &["get", schema, key], &PLAIN)
        .map(|f| trim_newlines(&f.text).to_string())
        .unwrap_or_default()
}

fn set(schema: &str, key: &str, value: &str) {
    run("gsettings", &["set", schema, key, value], &PLAIN);
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    if !has_program("gsettings") {
        let _ = writeln!(out, "error gsettings");
        return 3;
    }
    let known = run("gsettings", &["list-schemas"], &PLAIN)
        .map(|f| f.text.lines().any(|l| l == BASE))
        .unwrap_or(false);
    if !known {
        let _ = writeln!(out, "error schema");
        return 3;
    }
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    match text.first().map(String::as_str).unwrap_or("") {
        "get" => {
            let _ = writeln!(out, "mode|{}", unquote(&get(BASE, "mode")));
            for kind in ["http", "https", "socks"] {
                let schema = format!("{BASE}.{kind}");
                let _ = writeln!(out, "{kind}-host|{}", unquote(&get(&schema, "host")));
                let _ = writeln!(out, "{kind}-port|{}", get(&schema, "port"));
            }
            let _ = writeln!(out, "ignore|{}", ignore_display(&get(BASE, "ignore-hosts")));
            let _ = writeln!(out, "auto-url|{}", unquote(&get(BASE, "autoconfig-url")));
            0
        }
        "set" => {
            let mode = text.get(1).cloned().unwrap_or_default();
            if !matches!(mode.as_str(), "none" | "manual" | "auto") {
                let _ = writeln!(out, "error mode");
                return 2;
            }
            let rest = &text[2..];
            if rest.len() != 8 {
                let _ = writeln!(out, "error usage");
                return 2;
            }
            if ![&rest[0], &rest[2], &rest[4]].iter().all(|h| host_ok(h)) {
                let _ = writeln!(out, "error host");
                return 2;
            }
            if ![&rest[1], &rest[3], &rest[5]].iter().all(|p| port_ok(p)) {
                let _ = writeln!(out, "error port");
                return 2;
            }
            if !ignore_ok(&rest[6]) {
                let _ = writeln!(out, "error ignore");
                return 2;
            }
            if !url_scheme_ok(&rest[7]) || !url_chars_ok(&rest[7]) {
                let _ = writeln!(out, "error url");
                return 2;
            }
            for (i, kind) in ["http", "https", "socks"].into_iter().enumerate() {
                let schema = format!("{BASE}.{kind}");
                let port = if rest[i * 2 + 1].is_empty() {
                    "0"
                } else {
                    &rest[i * 2 + 1]
                };
                set(&schema, "host", &rest[i * 2]);
                set(&schema, "port", port);
            }
            set(BASE, "ignore-hosts", &ignore_list(&rest[6]));
            set(BASE, "autoconfig-url", &rest[7]);
            set(BASE, "mode", &mode);
            let _ = writeln!(out, "ok");
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
