use std::collections::HashSet;
use std::ffi::OsString;
use std::os::unix::process::CommandExt;
use std::process::{Command, Stdio};

use crate::json::{parse, Value};
use crate::util::{run, Options, PLAIN};

const ALIASES: [&[&str]; 4] = [
    &["org.telegram.desktop", "telegramdesktop", "telegram"],
    &["firefox", "mozilla firefox"],
    &["chromium", "chromium-browser"],
    &["google-chrome", "googlechrome"],
];

pub fn normalize(value: &str) -> String {
    let lower = value.to_lowercase();
    let trimmed = lower.strip_suffix(".desktop").unwrap_or(&lower);
    trimmed
        .chars()
        .filter(|c| c.is_ascii_digit() || c.is_ascii_lowercase())
        .collect()
}

pub fn wanted_names(app_name: &str, desktop_entry: &str) -> HashSet<String> {
    let app = normalize(app_name);
    let desktop = normalize(desktop_entry);
    let mut names: Vec<String> = [desktop.clone(), app.clone()]
        .into_iter()
        .filter(|n| !n.is_empty())
        .collect();
    for group in ALIASES {
        let normalized: Vec<String> = group.iter().map(|c| normalize(c)).collect();
        if normalized.contains(&app) || normalized.contains(&desktop) {
            names.extend(normalized);
            break;
        }
    }
    names.into_iter().filter(|n| !n.is_empty()).collect()
}

fn scalar_text(value: Option<&Value>) -> String {
    match value {
        Some(Value::Text(s)) => s.clone(),
        Some(Value::Int(n)) if *n != 0 => n.to_string(),
        Some(Value::Bool(true)) => "True".to_string(),
        _ => String::new(),
    }
}

pub fn workspace_selector(window: &Value) -> String {
    let empty = Value::Map(Vec::new());
    let workspace = match window.get("workspace") {
        Some(v) if v.truthy() => v,
        _ => &empty,
    };
    let name = scalar_text(workspace.get("name"));
    if name.starts_with("special:") {
        return name;
    }
    if let Some(id) = workspace.get("id").and_then(|v| v.int()) {
        if id > 0 {
            return id.to_string();
        }
    }
    if !name.is_empty() {
        return if name.starts_with("name:") {
            name
        } else {
            format!("name:{name}")
        };
    }
    String::new()
}

pub fn escape_selector(selector: &str) -> String {
    selector
        .chars()
        .filter(|c| (*c as u32) >= 32)
        .collect::<String>()
        .replace('\\', "\\\\")
        .replace('"', "\\\"")
}

pub fn safe_entry(entry: &str) -> Option<String> {
    let name = entry.strip_suffix(".desktop").unwrap_or(entry);
    let ok = !name.is_empty()
        && name.chars().count() <= 120
        && name
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'_' | b'-'))
        && !name.starts_with('-');
    if ok {
        Some(name.to_string())
    } else {
        None
    }
}

fn clients() -> Vec<Value> {
    let options = Options {
        timeout: Some(5),
        merge: false,
        env: &[],
    };
    let Some(done) = run("hyprctl", &["-j", "clients"], &options) else {
        return Vec::new();
    };
    match parse(&done.text) {
        Some(Value::List(list)) => list,
        _ => Vec::new(),
    }
}

fn find_window(wanted: &HashSet<String>) -> Option<Value> {
    if wanted.is_empty() {
        return None;
    }
    clients().into_iter().find(|window| {
        window.is_map()
            && window.get("address").map(Value::truthy).unwrap_or(false)
            && (wanted.contains(&normalize(&scalar_text(window.get("class"))))
                || wanted.contains(&normalize(&scalar_text(window.get("initialClass")))))
    })
}

fn dispatch(expression: &str) {
    run("hyprctl", &["dispatch", expression], &PLAIN);
}

fn focus(window: &Value) {
    let selector = workspace_selector(window);
    if !selector.is_empty() {
        dispatch(&format!(
            "hl.dsp.focus({{ workspace = \"{}\" }})",
            escape_selector(&selector)
        ));
        std::thread::sleep(std::time::Duration::from_millis(80));
    }
    let mut address = scalar_text(window.get("address"));
    if !address.starts_with("0x") {
        address = format!("0x{address}");
    }
    dispatch(&format!(
        "hl.dsp.focus({{ window = \"address:{address}\" }})"
    ));
}

fn launch(entry: &str) {
    let Some(name) = safe_entry(entry) else {
        return;
    };
    let _ = Command::new("gtk-launch")
        .arg(name)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .process_group(0)
        .spawn();
}

pub fn run_command(args: &[OsString]) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let app = text.first().cloned().unwrap_or_default();
    let desktop = text.get(1).cloned().unwrap_or_default();
    match find_window(&wanted_names(&app, &desktop)) {
        Some(window) => focus(&window),
        None if !desktop.is_empty() => launch(&desktop),
        None => {}
    }
    0
}
