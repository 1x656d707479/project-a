use std::fs;
use std::io::Write;

use crate::util::{has_program, run, trim_newlines, PLAIN};

fn collapse(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn strip_suffix_ws(text: &str, suffix: &str) -> String {
    match text.strip_suffix(suffix) {
        Some(head) if head.ends_with(char::is_whitespace) => head.trim_end().to_string(),
        _ => text.to_string(),
    }
}

fn after_last(text: &str, marker: &str) -> Option<usize> {
    text.rfind(marker).map(|at| at + marker.len())
}

pub fn clean_nvidia(device: &str) -> String {
    let bracket = device.find('[').and_then(|p| {
        let after = &device[p + 1..];
        let g = after.find("GeForce")?;
        after[g + 7..].find(']').map(|_| ())
    });
    if bracket.is_some() {
        let last = device.rfind('[').unwrap_or(0);
        let tail = device[last + 1..].trim_start_matches(' ');
        return match tail.find(']') {
            Some(close) => tail[..close].trim_end_matches(' ').to_string(),
            None => tail.to_string(),
        };
    }
    match after_last(device, "GeForce") {
        Some(end) => format!("GeForce {}", device[end..].trim_start()),
        None => device.to_string(),
    }
}

pub fn clean_intel(device: &str) -> String {
    let once = strip_suffix_ws(device, "Integrated Graphics Controller");
    strip_suffix_ws(&once, "Graphics Controller")
}

pub fn clean_amd(device: &str) -> String {
    let once = strip_suffix_ws(device, "Graphics");
    match after_last(&once, "Radeon") {
        Some(end) => format!("Radeon {}", once[end..].trim_start()),
        None => once,
    }
}

pub fn gpu_from_mm(line: &str) -> Option<String> {
    let matched = [
        "\"VGA compatible controller\"",
        "\"3D controller\"",
        "\"Display controller\"",
    ]
    .iter()
    .any(|c| line.contains(c));
    if !matched {
        return None;
    }
    let fields: Vec<&str> = line.split('"').collect();
    let mut vendor = fields.get(3).copied().unwrap_or("").to_string();
    let mut device = fields.get(5).copied().unwrap_or("").to_string();
    if vendor.contains("NVIDIA") {
        vendor = "NVIDIA".to_string();
        device = clean_nvidia(&device);
    } else if vendor.contains("Intel") {
        vendor = "Intel".to_string();
        device = clean_intel(&device);
    } else if vendor.contains("AMD") || vendor.contains("Advanced Micro Devices") {
        vendor = "AMD".to_string();
        device = clean_amd(&device);
    }
    let device = collapse(&device);
    if !vendor.is_empty() && !device.is_empty() {
        Some(format!("{vendor} {device}"))
    } else if !device.is_empty() {
        Some(device)
    } else {
        None
    }
}

pub fn gpu_from_plain(line: &str) -> String {
    let after_colon = match line.split_once(':') {
        Some((_, rest)) => rest.trim_start(),
        None => line,
    };
    let mut cleaned = String::new();
    let mut rest = after_colon;
    while let Some(open) = rest.find('[') {
        match rest[open..].find(']') {
            Some(close) => {
                cleaned.push_str(rest[..open].trim_end());
                rest = &rest[open + close + 1..];
            }
            None => break,
        }
    }
    cleaned.push_str(rest);
    let gpu = collapse(&cleaned);
    if let Some(tail) = gpu.strip_prefix("NVIDIA Corporation") {
        return format!("NVIDIA{tail}");
    }
    if let Some(tail) = gpu.strip_prefix("Intel Corporation") {
        return format!("Intel{tail}");
    }
    for prefix in ["Advanced Micro Devices, Inc.", "AMD Corporation"] {
        if let Some(tail) = gpu.strip_prefix(prefix) {
            return format!("AMD{tail}");
        }
    }
    gpu
}

pub fn pretty_name(text: &str) -> String {
    let mut found = String::new();
    for line in text.lines() {
        let Some(value) = line.strip_prefix("PRETTY_NAME=") else {
            continue;
        };
        found = if let Some(inner) = value.strip_prefix('"').and_then(|v| v.strip_suffix('"')) {
            let mut result = String::new();
            let mut chars = inner.chars();
            while let Some(c) = chars.next() {
                if c == '\\' {
                    match chars.next() {
                        Some(n) if matches!(n, '"' | '\\' | '$' | '`') => result.push(n),
                        Some(n) => {
                            result.push('\\');
                            result.push(n);
                        }
                        None => result.push('\\'),
                    }
                } else {
                    result.push(c);
                }
            }
            result
        } else if let Some(inner) = value.strip_prefix('\'').and_then(|v| v.strip_suffix('\'')) {
            inner.to_string()
        } else {
            value.to_string()
        };
    }
    found
}

pub fn first_version(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i].is_ascii_digit() {
            let mut j = i;
            let mut parts = 0;
            loop {
                let start = j;
                while j < bytes.len() && bytes[j].is_ascii_digit() {
                    j += 1;
                }
                if j == start {
                    break;
                }
                parts += 1;
                if parts == 3 {
                    return text[i..j].to_string();
                }
                if j < bytes.len() && bytes[j] == b'.' {
                    j += 1;
                } else {
                    break;
                }
            }
            i += 1;
            while i < bytes.len() && bytes[i].is_ascii_digit() {
                i += 1;
            }
        } else {
            i += 1;
        }
    }
    String::new()
}

fn command_text(program: &str, args: &[&str]) -> String {
    run(program, args, &PLAIN)
        .map(|f| f.text)
        .unwrap_or_default()
}

fn or_unknown(text: String) -> String {
    if text.is_empty() {
        "Unknown".to_string()
    } else {
        text
    }
}

pub fn run_command(out: &mut dyn Write) -> i32 {
    let kernel = trim_newlines(&command_text("uname", &["-sr"])).to_string();
    let _ = writeln!(out, "kernel|||{kernel}");
    let os = fs::read_to_string("/etc/os-release").unwrap_or_default();
    let _ = writeln!(out, "distro|||{}", or_unknown(pretty_name(&os)));
    let mut comp = String::new();
    if has_program("hyprctl") {
        comp = command_text("hyprctl", &["version"])
            .lines()
            .next()
            .unwrap_or("")
            .to_string();
    }
    if comp.is_empty() {
        comp = std::env::var("XDG_CURRENT_DESKTOP").unwrap_or_default();
    }
    let _ = writeln!(out, "compositor|||{}", or_unknown(comp));
    let mut cpu = String::new();
    if has_program("lscpu") {
        cpu = command_text("lscpu", &[])
            .lines()
            .find_map(|l| {
                l.strip_prefix("Model name:")
                    .map(|v| v.trim_start().to_string())
            })
            .unwrap_or_default();
    }
    let _ = writeln!(out, "cpu|||{}", or_unknown(cpu));
    let mut gpus: Vec<String> = Vec::new();
    if has_program("lspci") {
        for line in command_text("lspci", &["-mm"]).lines() {
            if let Some(gpu) = gpu_from_mm(line) {
                gpus.push(gpu);
            }
        }
        if gpus.is_empty() {
            for line in command_text("lspci", &[]).lines() {
                let hit = [
                    "VGA compatible controller",
                    "3D controller",
                    "Display controller",
                ]
                .iter()
                .any(|c| line.contains(c));
                if hit {
                    let gpu = gpu_from_plain(line);
                    if !gpu.is_empty() {
                        gpus.push(gpu);
                    }
                }
            }
        }
    }
    if gpus.is_empty() {
        let _ = writeln!(out, "gpu|||Unknown");
    }
    for gpu in gpus {
        let _ = writeln!(out, "gpu|||{gpu}");
    }
    let mut mem = String::new();
    if has_program("free") {
        mem = command_text("free", &["-h"])
            .lines()
            .find(|l| l.starts_with("Mem:"))
            .and_then(|l| l.split_whitespace().nth(1))
            .unwrap_or("")
            .to_string();
    }
    let _ = writeln!(out, "memory|||{}", or_unknown(mem));
    let host = trim_newlines(&command_text("hostname", &[])).to_string();
    let _ = writeln!(out, "hostname|||{host}");
    let user = match std::env::var("USER") {
        Ok(v) if !v.is_empty() => v,
        _ => trim_newlines(&command_text("id", &["-un"])).to_string(),
    };
    let _ = writeln!(out, "username|||{user}");
    let program = if has_program("qs") {
        Some("qs")
    } else if has_program("quickshell") {
        Some("quickshell")
    } else {
        None
    };
    let version = program
        .map(|p| first_version(&command_text(p, &["--version"])))
        .unwrap_or_default();
    let _ = writeln!(out, "quickshell|||{}", or_unknown(version));
    0
}
