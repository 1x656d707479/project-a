use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::Path;
use std::process::{Command, Stdio};

use crate::util::{has_program, run, PLAIN};

pub fn dir_ok(dir: &str) -> bool {
    dir.starts_with('/')
        && dir
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'/' | b'_' | b'.' | b'-'))
}

pub fn port_ok(text: &str) -> bool {
    !text.is_empty()
        && text.bytes().all(|b| b.is_ascii_digit())
        && text
            .parse::<u32>()
            .map(|n| (1024..=65535).contains(&n))
            .unwrap_or(false)
}

pub fn bootstrap(log: &str) -> String {
    let mut last = String::new();
    for line in log.lines() {
        let mut rest = line;
        while let Some(at) = rest.find("Bootstrapped ") {
            let tail = &rest[at + "Bootstrapped ".len()..];
            let digits_end = tail
                .find(|c: char| !c.is_ascii_digit())
                .unwrap_or(tail.len());
            if tail[digits_end..].starts_with('%') {
                last = tail[..digits_end].to_string();
            }
            rest = tail;
        }
    }
    last
}

pub fn pid_text(raw: &str) -> Option<u32> {
    let text = raw.trim_end_matches('\n');
    if text.is_empty() || !text.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    text.parse().ok()
}

fn alive(pidfile: &Path, proc_root: &Path) -> bool {
    let Ok(raw) = fs::read_to_string(pidfile) else {
        return false;
    };
    let Some(pid) = pid_text(&raw) else {
        return false;
    };
    fs::read_to_string(proc_root.join(pid.to_string()).join("comm"))
        .map(|c| c.trim_end_matches('\n') == "tor")
        .unwrap_or(false)
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let dir = arg(1);
    if !dir_ok(&dir) {
        let _ = writeln!(out, "error dir");
        return 2;
    }
    let pidfile = format!("{dir}/tor.pid");
    let log = format!("{dir}/tor.log");
    let proc_root = Path::new("/proc");
    match arg(0).as_str() {
        "status" => {
            if !has_program("tor") {
                let _ = writeln!(out, "installed|no");
                return 0;
            }
            let _ = writeln!(out, "installed|yes");
            let version = run("tor", &["--version"], &PLAIN)
                .map(|f| f.text.lines().next().unwrap_or("").to_string())
                .unwrap_or_default();
            let _ = writeln!(out, "version|{version}");
            if alive(Path::new(&pidfile), proc_root) {
                let _ = writeln!(out, "running|yes");
                let text = fs::read(&log)
                    .map(|raw| String::from_utf8_lossy(&raw).into_owned())
                    .unwrap_or_default();
                let _ = writeln!(out, "bootstrap|{}", bootstrap(&text));
            } else {
                let _ = writeln!(out, "running|no");
            }
            0
        }
        "start" => {
            if !has_program("tor") {
                let _ = writeln!(out, "error notinstalled");
                return 3;
            }
            let port = {
                let given = arg(2);
                if given.is_empty() {
                    "9050".to_string()
                } else {
                    given
                }
            };
            if !port_ok(&port) {
                let _ = writeln!(out, "error port");
                return 2;
            }
            let data = format!("{dir}/data");
            if fs::create_dir_all(&data).is_ok() {
                let _ =
                    fs::set_permissions(&data, std::os::unix::fs::PermissionsExt::from_mode(0o700));
            }
            if alive(Path::new(&pidfile), proc_root) {
                let _ = writeln!(out, "ok");
                return 0;
            }
            let _ = fs::write(&log, "");
            let socks = format!("127.0.0.1:{port}");
            let notice = format!("notice file {log}");
            let _ = Command::new("tor")
                .args([
                    "--RunAsDaemon",
                    "1",
                    "--PidFile",
                    &pidfile,
                    "--DataDirectory",
                    &data,
                    "--SocksPort",
                    &socks,
                    "--ClientOnly",
                    "1",
                    "--Log",
                    &notice,
                ])
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .stderr(Stdio::null())
                .status();
            let _ = writeln!(out, "ok");
            0
        }
        "stop" => {
            if alive(Path::new(&pidfile), proc_root) {
                if let Ok(raw) = fs::read_to_string(&pidfile) {
                    let pid = raw.trim_end_matches('\n').to_string();
                    run("kill", &[&pid], &PLAIN);
                }
            }
            let _ = writeln!(out, "ok");
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
