use std::collections::HashSet;
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::thread::JoinHandle;
use std::time::Duration;

use crate::json::{self, Value};

const SINK: &str = "project_a_record";
const OUTPUT_STREAM: &str = "Stream/Output/Audio";
const ROUNDS: u32 = 20;

fn props(item: &Value) -> Option<&Value> {
    item.get("info")?.get("props")
}

fn word<'a>(item: &'a Value, key: &str) -> Option<&'a str> {
    props(item)?.get(key)?.text()
}

fn number(item: &Value, key: &str) -> Option<i64> {
    let value = props(item)?.get(key)?;
    value.int().or_else(|| value.text()?.parse().ok())
}

fn kind(item: &Value) -> &str {
    item.get("type").and_then(Value::text).unwrap_or_default()
}

fn streams(items: &[Value]) -> impl Iterator<Item = &Value> {
    items.iter().filter(|item| {
        kind(item).ends_with(":Node") && word(item, "media.class") == Some(OUTPUT_STREAM)
    })
}

pub struct Window {
    pub pid: i64,
    pub class: String,
}

fn plain(name: &str) -> String {
    name.trim_end_matches(".exe")
        .chars()
        .filter(char::is_ascii_alphanumeric)
        .collect::<String>()
        .to_ascii_lowercase()
}

fn parent(pid: i64) -> Option<i64> {
    let stat = std::fs::read_to_string(format!("/proc/{pid}/stat")).ok()?;
    stat.rsplit_once(')')?
        .1
        .split_whitespace()
        .nth(1)?
        .parse()
        .ok()
}

fn descends(mut pid: i64, ancestor: i64) -> bool {
    for _ in 0..32 {
        if pid == ancestor {
            return true;
        }
        match parent(pid) {
            Some(up) if up > 1 => pid = up,
            _ => return false,
        }
    }
    false
}

const SHARED_NAMES: [&str; 3] = ["chromium", "electron", "steam"];

fn named(stream: &Value, class: &str) -> bool {
    let whole = class.trim_end_matches(".exe");
    let last = whole.rsplit('.').next().unwrap_or_default();
    let classes = [plain(whole), plain(last)];
    let binary = word(stream, "application.process.binary").map(plain);
    [
        "application.name",
        "application.process.binary",
        "node.name",
    ]
    .iter()
    .filter_map(|key| word(stream, key))
    .map(plain)
    .filter(|name| name.len() >= 3)
    .filter(|name| !SHARED_NAMES.contains(&name.as_str()) || binary.as_ref() == Some(name))
    .any(|name| classes.contains(&name))
}

fn members<'a>(items: &'a [Value], window: &Window) -> Vec<&'a Value> {
    let by_pid: Vec<&Value> = streams(items)
        .filter(|item| {
            let pid = number(item, "application.process.id");
            window.pid > 1 && pid.is_some_and(|pid| descends(pid, window.pid))
        })
        .collect();
    if !by_pid.is_empty() {
        return by_pid;
    }
    streams(items)
        .filter(|item| named(item, &window.class))
        .collect()
}

fn ports<'a>(
    items: &'a [Value],
    nodes: &'a [i64],
    direction: &'a str,
) -> impl Iterator<Item = (i64, &'a str)> {
    items.iter().filter_map(move |item| {
        let wanted = kind(item).ends_with(":Port")
            && word(item, "port.direction") == Some(direction)
            && number(item, "node.id").is_some_and(|id| nodes.contains(&id));
        if !wanted {
            return None;
        }
        let id = item.get("id")?.int()?;
        Some((id, word(item, "audio.channel").unwrap_or("MONO")))
    })
}

pub fn wanted_links(items: &[Value], window: &Window, sink: &str) -> Vec<(i64, i64)> {
    let node_id = |item: &Value| item.get("id").and_then(Value::int);
    let from: Vec<i64> = members(items, window)
        .into_iter()
        .filter_map(node_id)
        .collect();
    let to: Vec<i64> = items
        .iter()
        .filter(|item| kind(item).ends_with(":Node") && word(item, "node.name") == Some(sink))
        .filter_map(node_id)
        .collect();
    let inputs: Vec<(i64, &str)> = ports(items, &to, "in").collect();
    let mut links = Vec::new();
    for (out, channel) in ports(items, &from, "out") {
        for (input, side) in &inputs {
            if channel == "MONO" || channel == *side {
                links.push((out, *input));
            }
        }
    }
    links
}

fn dump() -> Vec<Value> {
    let output = Command::new("pw-dump").stderr(Stdio::null()).output();
    let text = match output {
        Ok(done) if done.status.success() => String::from_utf8_lossy(&done.stdout).into_owned(),
        _ => return Vec::new(),
    };
    match json::parse(&text) {
        Some(Value::List(items)) => items,
        _ => Vec::new(),
    }
}

fn pactl(args: &[&str]) -> Option<String> {
    let done = Command::new("pactl")
        .args(args)
        .stderr(Stdio::null())
        .output()
        .ok()?;
    done.status
        .success()
        .then(|| String::from_utf8_lossy(&done.stdout).trim().to_string())
}

pub fn drop_stale() {
    let Some(list) = pactl(&["list", "short", "modules"]) else {
        return;
    };
    for line in list.lines() {
        if line.contains(&format!("sink_name={SINK}")) {
            if let Some(id) = line.split_whitespace().next() {
                pactl(&["unload-module", id]);
            }
        }
    }
}

pub struct Tap {
    module: String,
    stop: Arc<AtomicBool>,
    worker: Option<JoinHandle<()>>,
}

impl Tap {
    pub fn open(window: Window) -> Result<Tap, String> {
        let module = pactl(&[
            "load-module",
            "module-null-sink",
            &format!("sink_name={SINK}"),
            "channel_map=front-left,front-right",
        ])
        .ok_or("cannot create the audio output for one application")?;
        let stop = Arc::new(AtomicBool::new(false));
        let flag = Arc::clone(&stop);
        let worker = std::thread::spawn(move || {
            let mut made: HashSet<(i64, i64)> = HashSet::new();
            while !flag.load(Ordering::SeqCst) {
                let wanted = wanted_links(&dump(), &window, SINK);
                made.retain(|link| wanted.contains(link));
                for link in wanted {
                    if made.contains(&link) {
                        continue;
                    }
                    let linked = Command::new("pw-link")
                        .args([link.0.to_string(), link.1.to_string()])
                        .stderr(Stdio::null())
                        .status()
                        .is_ok_and(|s| s.success());
                    if linked {
                        made.insert(link);
                    }
                }
                for _ in 0..ROUNDS {
                    if flag.load(Ordering::SeqCst) {
                        break;
                    }
                    std::thread::sleep(Duration::from_millis(100));
                }
            }
        });
        Ok(Tap {
            module,
            stop,
            worker: Some(worker),
        })
    }

    pub fn source(&self) -> String {
        format!("{SINK}.monitor")
    }
}

impl Drop for Tap {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::SeqCst);
        if let Some(worker) = self.worker.take() {
            let _ = worker.join();
        }
        pactl(&["unload-module", &self.module]);
    }
}
