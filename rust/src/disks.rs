use std::ffi::OsString;
use std::io::{Read, Write};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

use crate::util::has_program;

pub fn dev_ok(path: &str) -> bool {
    let Some(rest) = path.strip_prefix("/dev/") else {
        return false;
    };
    let Some(first) = rest.chars().next() else {
        return false;
    };
    first.is_ascii_alphanumeric()
        && rest
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '/' || c == '_' || c == '-')
}

pub fn last_line(text: &str) -> &str {
    text.trim_end_matches('\n')
        .rsplit('\n')
        .next()
        .unwrap_or("")
}

fn list(out: &mut dyn Write) -> i32 {
    if !has_program("lsblk") {
        let _ = writeln!(out, "error lsblk");
        return 3;
    }
    let done = Command::new("lsblk")
        .args([
            "-J",
            "-b",
            "-o",
            "NAME,PATH,LABEL,SIZE,FSTYPE,MOUNTPOINT,RM,HOTPLUG,TYPE,MODEL,RO,TRAN,PKNAME,UUID,FSUSED,FSAVAIL",
        ])
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output();
    match done {
        Ok(result) if result.status.success() => {
            let _ = out.write_all(&result.stdout);
            0
        }
        _ => {
            let _ = writeln!(out, "error lsblk");
            1
        }
    }
}

fn udisks(action: &str, device: &str, out: &mut dyn Write) -> i32 {
    let Ok((mut reader, writer)) = std::io::pipe() else {
        return 1;
    };
    let Ok(second) = writer.try_clone() else {
        return 1;
    };
    let spawned = Command::new("udisksctl")
        .args([action, "-b", device])
        .env("LC_ALL", "C")
        .stdin(Stdio::null())
        .stdout(writer)
        .stderr(second)
        .spawn();
    let Ok(mut child) = spawned else {
        return 1;
    };
    drop(child.stdin.take());
    let reader_thread = std::thread::spawn(move || {
        let mut text = String::new();
        let mut raw = Vec::new();
        let _ = reader.read_to_end(&mut raw);
        text.push_str(&String::from_utf8_lossy(&raw));
        text
    });
    let started = Instant::now();
    loop {
        match child.try_wait() {
            Ok(Some(_)) => break,
            Ok(None) if started.elapsed() > Duration::from_secs(120) => {
                let _ = child.kill();
                let _ = child.wait();
                break;
            }
            Ok(None) => std::thread::sleep(Duration::from_millis(50)),
            Err(_) => {
                let _ = child.kill();
                let _ = child.wait();
                break;
            }
        }
    }
    let text = reader_thread.join().unwrap_or_default();
    let line = last_line(&text);
    if !line.is_empty() {
        let _ = writeln!(out, "{line}");
    }
    0
}

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    match action.as_str() {
        "list" => list(out),
        "mount" | "unmount" | "power-off" => {
            let device = args
                .get(1)
                .map(|a| a.to_string_lossy().into_owned())
                .unwrap_or_default();
            if !dev_ok(&device) {
                let _ = writeln!(out, "error device");
                return 2;
            }
            if !has_program("udisksctl") {
                let _ = writeln!(out, "error udisksctl");
                return 3;
            }
            udisks(&action, &device, out)
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
