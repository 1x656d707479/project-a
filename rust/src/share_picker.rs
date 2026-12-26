use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::os::unix::fs::{DirBuilderExt, MetadataExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::thread::sleep;
use std::time::{Duration, Instant};

use crate::json::{parse, Value};

const ITEMS: usize = 200;
const LENGTH: usize = 200;
const WAIT: Duration = Duration::from_secs(600);
const BEAT: Duration = Duration::from_secs(3);
const FALLBACK: &str = "hyprland-share-picker";

fn text(value: &str) -> Value {
    Value::Text(value.chars().take(LENGTH).collect())
}

pub fn parse_windows(list: &str) -> Vec<Value> {
    let mut found = Vec::new();
    let mut rest = list;
    while found.len() < ITEMS {
        let Some((id, after)) = rest.split_once("[HC>]") else {
            break;
        };
        let Some((class, after)) = after.split_once("[HT>]") else {
            break;
        };
        let Some((title, after)) = after.split_once("[HE>]") else {
            break;
        };
        let Some((address, after)) = after.split_once("[HA>]") else {
            break;
        };
        rest = after;
        if id.parse::<u32>().is_err() {
            continue;
        }
        let address = address.parse::<u64>().unwrap_or(0);
        found.push(Value::Map(vec![
            ("id".into(), text(id)),
            ("class".into(), text(class)),
            ("title".into(), text(title)),
            ("address".into(), text(&format!("{address:x}"))),
        ]));
    }
    found
}

fn counted<'a>(rest: &mut &'a str) -> Option<&'a str> {
    let (length, after) = rest.split_once(':')?;
    let length: usize = length.parse().ok()?;
    let value = after.get(..length)?;
    *rest = &after[length..];
    Some(value)
}

fn field<'a>(rest: &mut &'a str, end: char) -> Option<&'a str> {
    let (value, after) = rest.split_once(end)?;
    *rest = after;
    Some(value)
}

pub fn parse_screens(list: &str) -> Vec<Value> {
    let mut found = Vec::new();
    let mut rest = list;
    while found.len() < ITEMS && !rest.is_empty() {
        let Some(name) = counted(&mut rest) else {
            break;
        };
        let Some(after) = rest.strip_prefix(':') else {
            break;
        };
        rest = after;
        let numbers = [':', ':', ':', ';']
            .map(|end| field(&mut rest, end).and_then(|v| v.parse::<i64>().ok()));
        let [Some(x), Some(y), Some(width), Some(height)] = numbers else {
            break;
        };
        found.push(Value::Map(vec![
            ("name".into(), text(name)),
            ("x".into(), Value::Int(x)),
            ("y".into(), Value::Int(y)),
            ("width".into(), Value::Int(width)),
            ("height".into(), Value::Int(height)),
        ]));
    }
    found
}

pub fn parse_workspaces(list: &str) -> Vec<Value> {
    let mut found = Vec::new();
    let mut rest = list;
    while found.len() < ITEMS && !rest.is_empty() {
        let Some((id, after)) = rest.split_once("[HN>]") else {
            break;
        };
        rest = after;
        let Some(name) = counted(&mut rest) else {
            break;
        };
        let Some(after) = rest.strip_prefix("[HM>]") else {
            break;
        };
        rest = after;
        let Some(count) = field(&mut rest, ':').and_then(|v| v.parse::<usize>().ok()) else {
            break;
        };
        let mut outputs = Vec::new();
        for _ in 0..count.min(ITEMS) {
            match counted(&mut rest) {
                Some(output) => outputs.push(text(output)),
                None => break,
            }
        }
        let Some(after) = rest.strip_prefix("[HE>]") else {
            break;
        };
        rest = after;
        if id.parse::<u64>().map_or(true, |n| n == 0) {
            continue;
        }
        found.push(Value::Map(vec![
            ("id".into(), text(id)),
            ("name".into(), text(name)),
            ("outputs".into(), Value::List(outputs)),
        ]));
    }
    found
}

fn digits(value: &str, limit: u64) -> bool {
    !value.is_empty()
        && value.bytes().all(|b| b.is_ascii_digit())
        && value.parse::<u64>().is_ok_and(|n| n <= limit)
}

fn output_name(value: &str) -> bool {
    !value.is_empty()
        && value.len() <= 64
        && value
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || "-_.".contains(c))
}

pub fn valid_answer(line: &str) -> bool {
    let Some(rest) = line.strip_prefix("[SELECTION]") else {
        return false;
    };
    let Some(selection) = rest.strip_prefix("r/").or_else(|| rest.strip_prefix('/')) else {
        return false;
    };
    if let Some(name) = selection.strip_prefix("screen:") {
        return output_name(name);
    }
    if let Some(id) = selection.strip_prefix("window:") {
        return digits(id, u64::from(u32::MAX));
    }
    if let Some(id) = selection.strip_prefix("workspace-id:") {
        return digits(id, u64::MAX) && id != "0";
    }
    let Some(region) = selection.strip_prefix("region:") else {
        return false;
    };
    let Some((name, numbers)) = region.split_once('@') else {
        return false;
    };
    let parts: Vec<&str> = numbers.split(',').collect();
    output_name(name)
        && parts.len() == 4
        && parts.iter().all(|p| digits(p, i32::MAX as u64))
        && parts[2] != "0"
        && parts[3] != "0"
}

pub fn region_answer(slurp: &str) -> Option<String> {
    let parts: Vec<&str> = slurp.split_whitespace().collect();
    if parts.len() != 5 {
        return None;
    }
    let line = format!(
        "[SELECTION]/region:{}@{},{},{},{}",
        parts[0], parts[1], parts[2], parts[3], parts[4]
    );
    valid_answer(&line).then(|| line["[SELECTION]/".len()..].to_string())
}

fn base_dir() -> Option<PathBuf> {
    let base = match std::env::var("PROJECT_A_SHARE_DIR") {
        Ok(own) if !own.is_empty() => PathBuf::from(own),
        _ => PathBuf::from(std::env::var("XDG_RUNTIME_DIR").ok()?).join("project-a-share"),
    };
    let _ = fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(&base);
    let meta = fs::symlink_metadata(&base).ok()?;
    let own = fs::metadata("/proc/self").ok()?.uid();
    if !meta.is_dir() || meta.uid() != own {
        return None;
    }
    fs::set_permissions(&base, fs::Permissions::from_mode(0o700)).ok()?;
    Some(base)
}

fn inside(base: &Path, dir: &str) -> Option<PathBuf> {
    let path = PathBuf::from(dir);
    let name = path.file_name()?.to_str()?;
    if path.parent() != Some(base) || !name.bytes().all(|b| b.is_ascii_digit() || b == b'-') {
        return None;
    }
    fs::symlink_metadata(&path)
        .ok()
        .filter(|m| m.is_dir())
        .map(|_| path)
}

fn shell(function: &str, dir: &Path) -> String {
    let mut command = Command::new("qs");
    if let Ok(config) = std::env::var("PROJECT_A_QS_CONFIG") {
        command.args(["-p", &config]);
    }
    command
        .args(["ipc", "call", "sharepicker", function])
        .arg(dir)
        .stdin(Stdio::null())
        .stderr(Stdio::null());
    command
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .unwrap_or_default()
}

fn fallback(args: &[OsString], err: &mut dyn Write) -> i32 {
    match Command::new(FALLBACK).args(args).status() {
        Ok(status) => status.code().unwrap_or(1),
        Err(error) => {
            let _ = writeln!(err, "{FALLBACK}: {error}");
            1
        }
    }
}

fn request(args: &[OsString]) -> Value {
    let env = |name: &str| std::env::var(name).unwrap_or_default();
    Value::Map(vec![
        (
            "allowToken".into(),
            Value::Bool(args.iter().any(|a| a == "--allow-token")),
        ),
        (
            "windows".into(),
            Value::List(parse_windows(&env("XDPH_WINDOW_SHARING_LIST"))),
        ),
        (
            "screens".into(),
            Value::List(parse_screens(&env("XDPH_OUTPUT_SHARING_LIST"))),
        ),
        (
            "workspaces".into(),
            Value::List(parse_workspaces(&env("XDPH_WORKSPACE_SHARING_LIST_V3"))),
        ),
    ])
}

pub fn run_picker(args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let Some(base) = base_dir() else {
        return fallback(args, err);
    };
    let stamp = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.subsec_nanos());
    let dir = base.join(format!("{}-{stamp}", std::process::id()));
    let made = fs::DirBuilder::new().mode(0o700).create(&dir).is_ok()
        && fs::write(dir.join("request"), request(args).compact_sorted()).is_ok();
    if !made || shell("open", &dir) != "ok" {
        let _ = fs::remove_dir_all(&dir);
        return fallback(args, err);
    }
    let started = Instant::now();
    let mut beat = Instant::now();
    let mut missed = 0;
    let answer = loop {
        if let Ok(line) = fs::read_to_string(dir.join("answer")) {
            break line;
        }
        if started.elapsed() > WAIT {
            shell("close", &dir);
            break String::new();
        }
        if beat.elapsed() > BEAT {
            beat = Instant::now();
            missed = if shell("pending", &dir) == "yes" {
                0
            } else {
                missed + 1
            };
            if missed >= 2 && !dir.join("answer").exists() {
                break String::new();
            }
        }
        sleep(Duration::from_millis(100));
    };
    let _ = fs::remove_dir_all(&dir);
    let line = answer.trim_end_matches('\n');
    if !valid_answer(line) {
        return 1;
    }
    let _ = writeln!(out, "{line}");
    0
}

pub fn run_command(args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    match arg(0).as_str() {
        "run" => run_picker(&args[1..], out, err),
        "region" => {
            let done = Command::new("timeout")
                .args(["60", "slurp", "-f", "%o %X %Y %W %H"])
                .stdin(Stdio::null())
                .stderr(Stdio::null())
                .output();
            let found = done
                .ok()
                .filter(|o| o.status.success())
                .and_then(|o| region_answer(&String::from_utf8_lossy(&o.stdout)));
            match found {
                Some(region) => {
                    let _ = writeln!(out, "{region}");
                    0
                }
                None => 1,
            }
        }
        verb @ ("request" | "answer") => {
            let Some(dir) = base_dir().and_then(|base| inside(&base, &arg(1))) else {
                let _ = writeln!(err, "not a share request");
                return 1;
            };
            if verb == "request" {
                let Ok(body) = fs::read_to_string(dir.join("request")) else {
                    return 1;
                };
                if parse(&body).is_none() {
                    return 1;
                }
                let _ = out.write_all(body.as_bytes());
                return 0;
            }
            let line = arg(2);
            if !line.is_empty() && !valid_answer(&line) {
                let _ = writeln!(err, "not a selection");
                return 2;
            }
            let draft = dir.join("answer.new");
            let saved =
                fs::write(&draft, line).is_ok() && fs::rename(&draft, dir.join("answer")).is_ok();
            i32::from(!saved)
        }
        _ => {
            let _ = writeln!(err, "share-picker: run|region|request|answer");
            2
        }
    }
}
