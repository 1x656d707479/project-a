use std::ffi::OsString;
use std::io::{Read, Write};

use crate::util::{has_program, last_line, run, run_stdin, trim_newlines, Options, PLAIN};

pub fn ip_ok(text: &str) -> bool {
    if text.is_empty() || !text.bytes().all(|b| b.is_ascii_digit() || b == b'.') {
        return false;
    }
    let mut parts: Vec<&str> = text.split('.').collect();
    if parts.len() > 1 && parts.last() == Some(&"") {
        parts.pop();
    }
    parts.len() == 4
        && parts
            .iter()
            .all(|p| !p.is_empty() && p.parse::<u64>().map(|n| n <= 255).unwrap_or(false))
}

pub fn uuid_ok(text: &str) -> bool {
    text.len() == 36 && text.bytes().all(|b| b.is_ascii_hexdigit() || b == b'-')
}

pub fn ip6_ok(text: &str) -> bool {
    if text.is_empty() || !text.bytes().all(|b| b.is_ascii_hexdigit() || b == b':') {
        return false;
    }
    if text.matches(':').count() < 2 {
        return false;
    }
    let bytes = text.as_bytes();
    if text.contains("::::") {
        return false;
    }
    if bytes[0] == b':' && bytes.len() > 1 && bytes[1] != b':' {
        return false;
    }
    let n = bytes.len();
    !(n >= 2 && bytes[n - 1] == b':' && bytes[n - 2] != b':')
}

pub fn dev_ok(text: &str) -> bool {
    !text.is_empty()
        && !text.starts_with('-')
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'.' | b':' | b'-'))
}

pub fn pipe4(line: &str) -> String {
    let mut parts = line.splitn(4, ':');
    match (parts.next(), parts.next(), parts.next(), parts.next()) {
        (Some(a), Some(b), Some(c), Some(d)) => format!("{a}|{b}|{c}|{d}"),
        _ => line.to_string(),
    }
}

pub fn pipe2(line: &str) -> String {
    match line.split_once(':') {
        Some((a, b)) => format!("{a}|{b}"),
        None => line.to_string(),
    }
}

fn nmcli(args: &[&str], timeout: Option<u64>, merge: bool) -> String {
    let options = Options {
        timeout,
        merge,
        env: &[],
    };
    run("nmcli", args, &options)
        .map(|f| f.text)
        .unwrap_or_default()
}

fn tail(args: &[&str], timeout: Option<u64>, out: &mut dyn Write) {
    let text = nmcli(args, timeout, true);
    let line = last_line(&text);
    if !line.is_empty() {
        let _ = writeln!(out, "{line}");
    }
}

fn mapped(args: &[&str], map: fn(&str) -> String, out: &mut dyn Write) {
    for line in nmcli(args, None, false).lines() {
        let _ = writeln!(out, "{}", map(line));
    }
}

fn reapply(uuid: &str, out: &mut dyn Write) {
    let active = nmcli(
        &["-t", "-f", "UUID", "connection", "show", "--active"],
        Some(10),
        false,
    );
    if active.lines().any(|line| line.trim() == uuid) {
        tail(&["connection", "up", "uuid", uuid], Some(60), out);
    }
}

fn quiet_code(program: &str, args: &[&str]) -> Option<i32> {
    run(program, args, &PLAIN).and_then(|f| f.code)
}

const NM_DEVICES: &str = "/org/freedesktop/NetworkManager/Devices/";

pub fn object_path(text: &str) -> Option<String> {
    let start = text.find('"')?;
    let end = text.rfind('"')?;
    if end <= start {
        return None;
    }
    let path = &text[start + 1..end];
    let number = path.strip_prefix(NM_DEVICES)?;
    if number.is_empty() || !number.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    Some(path.to_string())
}

pub fn wifi_interfaces(status: &str) -> Vec<String> {
    status
        .lines()
        .filter_map(|line| {
            let mut parts = line.split(':');
            let (name, kind) = (parts.next()?, parts.next()?);
            (kind == "wifi" && dev_ok(name)).then(|| name.to_string())
        })
        .collect()
}

pub fn scan_failure_is_auth(text: &str) -> bool {
    let lower = text.to_lowercase();
    ["authori", "authenti", "denied", "permission"]
        .iter()
        .any(|word| lower.contains(word))
}

fn request_scan(iface: &str) -> &'static str {
    let options = Options {
        timeout: Some(10),
        merge: true,
        env: &[],
    };
    let Some(found) = run(
        "busctl",
        &[
            "--system",
            "--allow-interactive-authorization=no",
            "call",
            "org.freedesktop.NetworkManager",
            "/org/freedesktop/NetworkManager",
            "org.freedesktop.NetworkManager",
            "GetDeviceByIpIface",
            "s",
            iface,
        ],
        &options,
    ) else {
        return "scan";
    };
    let Some(path) = object_path(&found.text) else {
        return "scan";
    };
    let Some(done) = run(
        "busctl",
        &[
            "--system",
            "--allow-interactive-authorization=no",
            "call",
            "org.freedesktop.NetworkManager",
            &path,
            "org.freedesktop.NetworkManager.Device.Wireless",
            "RequestScan",
            "a{sv}",
            "0",
        ],
        &options,
    ) else {
        return "scan";
    };
    if done.code == Some(0) {
        "ok"
    } else if scan_failure_is_auth(&done.text) {
        "auth"
    } else {
        "scan"
    }
}

pub fn run_command(args: &[OsString], input: &mut dyn Read, out: &mut dyn Write) -> i32 {
    if !has_program("nmcli") {
        let _ = writeln!(out, "error nmcli");
        return 3;
    }
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let arg = |i: usize| text.get(i).cloned().unwrap_or_default();
    let action = arg(0);
    match action.as_str() {
        "status" => {
            let all = nmcli(&["radio", "all"], None, false);
            if let Some(line) = all.lines().last() {
                let fields: Vec<&str> = line.split_whitespace().collect();
                let _ = writeln!(out, "wifi {}", fields.get(1).copied().unwrap_or(""));
                let _ = writeln!(out, "wwan {}", fields.get(3).copied().unwrap_or(""));
            }
            0
        }
        "devices" => {
            mapped(
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "DEVICE,TYPE,STATE,CONNECTION",
                    "device",
                    "status",
                ],
                pipe4,
                out,
            );
            0
        }
        "wifi-list" => {
            mapped(
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "IN-USE,SIGNAL,SECURITY,SSID",
                    "device",
                    "wifi",
                    "list",
                    "--rescan",
                    "no",
                ],
                pipe4,
                out,
            );
            0
        }
        "rescan" => {
            let status = run(
                "nmcli",
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "DEVICE,TYPE",
                    "device",
                    "status",
                ],
                &PLAIN,
            )
            .map(|f| f.text)
            .unwrap_or_default();
            let names = wifi_interfaces(&status);
            if !has_program("busctl") || names.is_empty() {
                let _ = writeln!(out, "error nowifi");
                return 0;
            }
            let results: Vec<&str> = names.iter().map(|n| request_scan(n)).collect();
            let line = if results.contains(&"ok") {
                "ok"
            } else if results.contains(&"auth") {
                "error auth"
            } else {
                "error scan"
            };
            let _ = writeln!(out, "{line}");
            0
        }
        "saved" => {
            mapped(
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "TYPE,AUTOCONNECT,UUID,NAME",
                    "connection",
                    "show",
                ],
                pipe4,
                out,
            );
            0
        }
        "details" => {
            let device = arg(1);
            if !dev_ok(&device) {
                let _ = writeln!(out, "error device");
                return 2;
            }
            mapped(
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "GENERAL.HWADDR,GENERAL.CONNECTION,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS",
                    "device",
                    "show",
                    &device,
                ],
                pipe2,
                out,
            );
            0
        }
        "radio" => {
            let value = arg(1);
            if value != "on" && value != "off" {
                let _ = writeln!(out, "error value");
                return 2;
            }
            match quiet_code("nmcli", &["radio", "wifi", &value]) {
                Some(0) => {
                    let _ = writeln!(out, "ok");
                    0
                }
                other => other.unwrap_or(127),
            }
        }
        "airplane" => {
            match arg(1).as_str() {
                "on" => {
                    quiet_code("nmcli", &["radio", "all", "off"]);
                    if has_program("rfkill") {
                        quiet_code("rfkill", &["block", "all"]);
                    }
                }
                "off" => {
                    if has_program("rfkill") {
                        quiet_code("rfkill", &["unblock", "all"]);
                    }
                    quiet_code("nmcli", &["radio", "all", "on"]);
                }
                _ => {
                    let _ = writeln!(out, "error value");
                    return 2;
                }
            }
            let _ = writeln!(out, "ok");
            0
        }
        "connect-saved" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            tail(&["connection", "up", "uuid", &uuid], Some(60), out);
            0
        }
        "connect" => {
            let ssid = arg(1);
            if ssid.is_empty() || ssid.starts_with('-') {
                let _ = writeln!(out, "error ssid");
                return 2;
            }
            if arg(2) == "stdin" {
                let mut raw = Vec::new();
                let _ = input.read_to_end(&mut raw);
                let all = String::from_utf8_lossy(&raw).into_owned();
                let pass = all.split('\n').next().unwrap_or("").to_string();
                if pass.is_empty() {
                    let _ = writeln!(out, "error password");
                    return 2;
                }
                let options = Options {
                    timeout: Some(60),
                    merge: true,
                    env: &[],
                };
                let data = format!("{pass}\n");
                let done = run_stdin(
                    "nmcli",
                    &["--ask", "device", "wifi", "connect", &ssid],
                    &options,
                    Some(data.as_bytes()),
                );
                if let Some(done) = done {
                    let line = last_line(&done.text);
                    if !line.is_empty() {
                        let _ = writeln!(out, "{line}");
                    }
                }
            } else {
                tail(&["device", "wifi", "connect", &ssid], Some(60), out);
            }
            0
        }
        "dev-connect" | "disconnect" => {
            let device = arg(1);
            if !dev_ok(&device) {
                let _ = writeln!(out, "error device");
                return 2;
            }
            let verb = if action == "dev-connect" {
                "connect"
            } else {
                "disconnect"
            };
            let timeout = if action == "dev-connect" {
                Some(60)
            } else {
                None
            };
            tail(&["device", verb, &device], timeout, out);
            0
        }
        "forget" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            tail(&["connection", "delete", "uuid", &uuid], None, out);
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
        "dns" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            let rest: Vec<&str> = text.iter().skip(2).map(String::as_str).collect();
            if rest.first() == Some(&"auto") {
                tail(
                    &[
                        "connection",
                        "modify",
                        "uuid",
                        &uuid,
                        "ipv4.dns",
                        "",
                        "ipv4.ignore-auto-dns",
                        "no",
                        "ipv6.dns",
                        "",
                        "ipv6.ignore-auto-dns",
                        "no",
                    ],
                    None,
                    out,
                );
            } else {
                if rest.is_empty() || rest.len() > 6 {
                    let _ = writeln!(out, "error dns");
                    return 2;
                }
                let mut v4: Vec<&str> = Vec::new();
                let mut v6: Vec<&str> = Vec::new();
                for addr in &rest {
                    if ip_ok(addr) {
                        v4.push(addr);
                    } else if ip6_ok(addr) {
                        v6.push(addr);
                    } else {
                        let _ = writeln!(out, "error dns");
                        return 2;
                    }
                }
                for (family, list) in [("ipv4", v4), ("ipv6", v6)] {
                    let key = format!("{family}.dns");
                    let ignore = format!("{family}.ignore-auto-dns");
                    let joined = list.join(" ");
                    let flag = if list.is_empty() { "no" } else { "yes" };
                    tail(
                        &[
                            "connection",
                            "modify",
                            "uuid",
                            &uuid,
                            &key,
                            &joined,
                            &ignore,
                            flag,
                        ],
                        None,
                        out,
                    );
                }
            }
            reapply(&uuid, out);
            0
        }
        "dns-tls" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            let value = arg(2);
            if !matches!(value.as_str(), "default" | "no" | "opportunistic" | "yes") {
                let _ = writeln!(out, "error value");
                return 2;
            }
            tail(
                &[
                    "connection",
                    "modify",
                    "uuid",
                    &uuid,
                    "connection.dns-over-tls",
                    &value,
                ],
                None,
                out,
            );
            reapply(&uuid, out);
            0
        }
        "dns-info" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            mapped(
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "ipv4.dns,ipv6.dns,connection.dns-over-tls",
                    "connection",
                    "show",
                    "uuid",
                    &uuid,
                ],
                pipe2,
                out,
            );
            let resolved = has_program("systemctl")
                && quiet_code("systemctl", &["is-active", "--quiet", "systemd-resolved"])
                    == Some(0);
            let _ = writeln!(out, "resolved|{}", if resolved { "yes" } else { "no" });
            0
        }
        "wifi-info" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            mapped(
                &[
                    "-t",
                    "--escape",
                    "no",
                    "-f",
                    "802-11-wireless.ssid,802-11-wireless.hidden,802-11-wireless-security.key-mgmt",
                    "connection",
                    "show",
                    "uuid",
                    &uuid,
                ],
                pipe2,
                out,
            );
            0
        }
        "secret" => {
            let uuid = arg(1);
            if !uuid_ok(&uuid) {
                let _ = writeln!(out, "error uuid");
                return 2;
            }
            let text = nmcli(
                &[
                    "-s",
                    "-g",
                    "802-11-wireless-security.psk",
                    "connection",
                    "show",
                    "uuid",
                    &uuid,
                ],
                None,
                false,
            );
            if let Some(first) = trim_newlines(&text).lines().next() {
                let _ = writeln!(out, "{first}");
            }
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
