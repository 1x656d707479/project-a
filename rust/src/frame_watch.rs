use std::ffi::OsString;
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::time::{Duration, Instant};

use crate::json::{parse, Value};

const FAST: Duration = Duration::from_millis(8);
const IDLE: Duration = Duration::from_millis(33);
const HOLD: Duration = Duration::from_millis(500);
const RETRY: Duration = Duration::from_millis(500);
const REPLY_LIMIT: u64 = 64 << 20;

fn request(path: &PathBuf, text: &str) -> Option<Value> {
    let mut stream = UnixStream::connect(path).ok()?;
    let limit = Some(Duration::from_secs(1));
    stream.set_read_timeout(limit).ok()?;
    stream.set_write_timeout(limit).ok()?;
    stream.write_all(text.as_bytes()).ok()?;
    let mut raw = Vec::new();
    stream.take(REPLY_LIMIT).read_to_end(&mut raw).ok()?;
    parse(std::str::from_utf8(&raw).ok()?)
}

fn field(value: &Value, key: &str, default: Value) -> Value {
    value.get(key).cloned().unwrap_or(default)
}

fn flag(value: &Value, key: &str) -> Value {
    Value::Bool(value.get(key).map(Value::truthy).unwrap_or(false))
}

fn label(value: Option<&Value>) -> Value {
    match value {
        Some(map) if map.is_map() => field(map, "name", Value::Text(String::new())),
        _ => Value::Text(String::new()),
    }
}

fn ident(value: Option<&Value>) -> Value {
    match value {
        Some(map) if map.is_map() => field(map, "id", Value::Int(0)),
        _ => Value::Int(0),
    }
}

fn sliding(monitor: &Value) -> bool {
    match monitor.get("solitaryBlockedBy") {
        Some(Value::List(reasons)) => reasons.iter().any(|r| r.text() == Some("OFFSET")),
        _ => false,
    }
}

fn map(items: Vec<(&str, Value)>) -> Value {
    Value::Map(items.into_iter().map(|(k, v)| (k.to_string(), v)).collect())
}

pub fn slim(monitors: &Value, clients: &Value) -> Option<Value> {
    let (Value::List(monitors), Value::List(clients)) = (monitors, clients) else {
        return None;
    };
    let mut mons = Vec::new();
    for m in monitors {
        if !m.is_map() {
            return None;
        }
        let mut fields = vec![
            ("id", field(m, "id", Value::Null)),
            ("name", field(m, "name", Value::Null)),
            ("x", field(m, "x", Value::Null)),
            ("y", field(m, "y", Value::Null)),
            (
                "activeWorkspace",
                map(vec![
                    ("id", ident(m.get("activeWorkspace"))),
                    ("name", label(m.get("activeWorkspace"))),
                ]),
            ),
            (
                "specialWorkspace",
                map(vec![
                    ("id", ident(m.get("specialWorkspace"))),
                    ("name", label(m.get("specialWorkspace"))),
                ]),
            ),
        ];
        if sliding(m) {
            fields.push(("moving", Value::Bool(true)));
        }
        mons.push(map(fields));
    }
    let mut cls = Vec::new();
    for c in clients {
        if !c.is_map() {
            return None;
        }
        let empty = Value::Map(Vec::new());
        let ws = match c.get("workspace") {
            Some(v) if v.truthy() => v,
            _ => &empty,
        };
        cls.push(map(vec![
            ("address", field(c, "address", Value::Null)),
            ("mapped", flag(c, "mapped")),
            ("hidden", flag(c, "hidden")),
            ("fullscreen", field(c, "fullscreen", Value::Int(0))),
            ("at", field(c, "at", Value::Null)),
            ("size", field(c, "size", Value::Null)),
            (
                "workspace",
                map(vec![
                    ("id", field(ws, "id", Value::Int(0))),
                    ("name", field(ws, "name", Value::Text(String::new()))),
                ]),
            ),
            ("monitor", field(c, "monitor", Value::Null)),
            ("floating", flag(c, "floating")),
            ("class", field(c, "class", Value::Text(String::new()))),
        ]));
    }
    Some(map(vec![
        ("monitors", Value::List(mons)),
        ("clients", Value::List(cls)),
    ]))
}

pub fn watch(path: &PathBuf, out: &mut dyn Write, limit: Option<usize>) -> i32 {
    let mut last: Option<String> = None;
    let mut busy = Instant::now();
    let mut printed = 0usize;
    loop {
        let snapshot = request(path, "j/monitors")
            .and_then(|monitors| request(path, "j/clients").map(|clients| (monitors, clients)))
            .and_then(|(monitors, clients)| slim(&monitors, &clients));
        let Some(snapshot) = snapshot else {
            std::thread::sleep(RETRY);
            continue;
        };
        let text = snapshot.compact_sorted();
        let now = Instant::now();
        if last.as_deref() != Some(text.as_str()) {
            busy = now + HOLD;
            if writeln!(out, "{text}").and_then(|_| out.flush()).is_err() {
                return 0;
            }
            last = Some(text);
            printed += 1;
            if limit == Some(printed) {
                return 0;
            }
        }
        std::thread::sleep(if now < busy { FAST } else { IDLE });
    }
}

pub fn run_command(_args: &[OsString], out: &mut dyn Write) -> i32 {
    let runtime = std::env::var("XDG_RUNTIME_DIR").unwrap_or_default();
    let signature = std::env::var("HYPRLAND_INSTANCE_SIGNATURE").unwrap_or_default();
    if runtime.is_empty() || signature.is_empty() {
        return 1;
    }
    let path = PathBuf::from(runtime)
        .join("hypr")
        .join(signature)
        .join(".socket.sock");
    watch(&path, out, None)
}
