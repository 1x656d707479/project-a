use std::ffi::OsString;
use std::fs;
use std::io::{Read, Write};
use std::path::Path;

use crate::util::{has_program, last_line, run, Options, PLAIN};

pub fn uuid_ok(text: &str) -> bool {
    text.len() == 36 && text.bytes().all(|b| b.is_ascii_hexdigit() || b == b'-')
}

pub fn list_line(line: &str) -> Option<String> {
    let mut parts = line.splitn(4, ':');
    let (kind, active, uuid, name) = (parts.next()?, parts.next()?, parts.next()?, parts.next()?);
    if kind != "vpn" && kind != "wireguard" {
        return None;
    }
    Some(format!("{kind}|{active}|{uuid}|{name}"))
}

pub fn detect_kind(file: &str, text: &str) -> &'static str {
    let known = crate::xray::kind_of(text);
    if known != "unknown" {
        return known;
    }
    let lines: Vec<String> = text
        .lines()
        .map(|l| l.trim().to_lowercase())
        .filter(|l| !l.is_empty() && !l.starts_with('#') && !l.starts_with(';'))
        .collect();
    if lines.iter().any(|l| l == "[interface]") {
        return "wireguard";
    }
    let has = |word: &str| {
        lines
            .iter()
            .any(|l| l == word || l.starts_with(&format!("{word} ")))
    };
    let named = file.to_lowercase().ends_with(".ovpn");
    let tags = lines.iter().any(|l| l == "<ca>" || l == "<connection>");
    if named || tags || (has("remote") && (has("client") || has("dev") || has("proto"))) {
        return "openvpn";
    }
    "unknown"
}

fn tail(program_args: &[&str], timeout: Option<u64>, out: &mut dyn Write) {
    let options = Options {
        timeout,
        merge: true,
        env: &[],
    };
    if let Some(done) = run("nmcli", program_args, &options) {
        let line = last_line(&done.text);
        if !line.is_empty() {
            let _ = writeln!(out, "{line}");
        }
    }
}

fn plugin_names(dirs: &[&str]) -> Vec<String> {
    let mut found = Vec::new();
    for dir in dirs {
        let mut names: Vec<String> = fs::read_dir(dir)
            .map(|entries| {
                entries
                    .filter_map(|e| e.ok())
                    .map(|e| e.file_name().to_string_lossy().into_owned())
                    .filter(|n| n.ends_with(".name") && !n.starts_with('.'))
                    .collect()
            })
            .unwrap_or_default();
        names.sort();
        for name in names {
            if fs::File::open(Path::new(dir).join(&name)).is_ok() {
                found.push(name.trim_end_matches(".name").to_string());
            }
        }
    }
    found
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    if !has_program("nmcli") {
        let _ = writeln!(out, "error nmcli");
        return 3;
    }
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let action = arg(0);
    match action.as_str() {
        "list" => {
            let text = run(
                "nmcli",
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "TYPE,ACTIVE,UUID,NAME",
                    "connection",
                    "show",
                ],
                &PLAIN,
            )
            .map(|f| f.text)
            .unwrap_or_default();
            let mut any = false;
            for line in text.lines() {
                if let Some(row) = list_line(line) {
                    any = true;
                    let _ = writeln!(out, "{row}");
                }
            }
            if any {
                0
            } else {
                1
            }
        }
        "plugins" => {
            for name in plugin_names(&["/usr/lib/NetworkManager/VPN", "/etc/NetworkManager/VPN"]) {
                let _ = writeln!(out, "{name}");
            }
            0
        }
        "up" | "down" | "delete" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            let timeout = if action == "up" { Some(60) } else { None };
            tail(&["connection", &action, "uuid", &uuid], timeout, out);
            0
        }
        "detect" => {
            let file = arg(1);
            if file.is_empty() || file.starts_with('-') || !Path::new(&file).is_file() {
                let _ = writeln!(out, "error file");
                return 2;
            }
            let mut bytes = Vec::new();
            let read = fs::File::open(&file).and_then(|f| f.take(65536).read_to_end(&mut bytes));
            if read.is_err() {
                let _ = writeln!(out, "error file");
                return 2;
            }
            let text = String::from_utf8_lossy(&bytes).into_owned();
            let _ = writeln!(out, "{}", detect_kind(&file, &text));
            0
        }
        "import" => {
            let kind = arg(1);
            if kind != "wireguard" && kind != "openvpn" {
                let _ = writeln!(out, "error type");
                return 2;
            }
            let file = arg(2);
            if file.is_empty() || file.starts_with('-') {
                let _ = writeln!(out, "error file");
                return 2;
            }
            let readable = Path::new(&file).is_file() && fs::File::open(&file).is_ok();
            if !readable {
                let _ = writeln!(out, "error file");
                return 2;
            }
            tail(
                &["connection", "import", "type", &kind, "file", &file],
                None,
                out,
            );
            0
        }
        "autoconnect" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            let value = arg(2);
            if value != "yes" && value != "no" {
                let _ = writeln!(out, "error value");
                return 2;
            }
            tail(
                &[
                    "connection",
                    "modify",
                    "uuid",
                    &uuid,
                    "connection.autoconnect",
                    &value,
                ],
                None,
                out,
            );
            let _ = writeln!(out, "ok");
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
