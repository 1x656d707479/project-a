use std::fs;
use std::io::Write;
use std::path::Path;
use std::process::{Command, Stdio};

pub fn first_wireless(root: &Path) -> Option<String> {
    let mut names: Vec<String> = fs::read_dir(root)
        .ok()?
        .filter_map(|entry| entry.ok())
        .map(|entry| entry.file_name().to_string_lossy().into_owned())
        .collect();
    names.sort();
    names.into_iter().find(|name| {
        let dir = root.join(name);
        dir.is_dir() && (dir.join("wireless").is_dir() || dir.join("phy80211").is_dir())
    })
}

pub fn bitrates(text: &str) -> Vec<String> {
    let mut found = Vec::new();
    for line in text.lines() {
        let mut rest = line;
        while let Some(at) = rest.find("tx bitrate: ") {
            rest = &rest[at + "tx bitrate: ".len()..];
            let end = rest
                .find(|c: char| !(c.is_ascii_digit() || c == '.'))
                .unwrap_or(rest.len());
            if end > 0 && rest[end..].starts_with(" MBit/s") {
                found.push(format!("{} MBit/s", &rest[..end]));
            }
        }
    }
    found
}

pub fn run_iface(out: &mut dyn Write) -> i32 {
    if let Some(name) = first_wireless(Path::new("/sys/class/net")) {
        let _ = writeln!(out, "{name}");
    }
    0
}

pub fn run_speed(out: &mut dyn Write) -> i32 {
    let Some(iface) = first_wireless(Path::new("/sys/class/net")) else {
        return 0;
    };
    let Ok(done) = Command::new("iw")
        .args(["dev", &iface, "link"])
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
    else {
        return 0;
    };
    for rate in bitrates(&String::from_utf8_lossy(&done.stdout)) {
        let _ = writeln!(out, "{rate}");
    }
    0
}
