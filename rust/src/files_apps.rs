use std::collections::HashSet;
use std::ffi::{CString, OsString};
use std::fs;
use std::io::Write;
use std::os::raw::{c_char, c_int};
use std::process::{Command, Stdio};

use crate::util::{capture, has_program, run, Options};

extern "C" {
    fn setlocale(category: c_int, locale: *const c_char) -> *mut c_char;
    fn strcoll(a: *const c_char, b: *const c_char) -> c_int;
}

const LC_ALL: c_int = 6;

pub fn collate(a: &str, b: &str) -> std::cmp::Ordering {
    match (CString::new(a), CString::new(b)) {
        (Ok(x), Ok(y)) => unsafe { strcoll(x.as_ptr(), y.as_ptr()) }.cmp(&0),
        _ => a.cmp(b),
    }
}

fn arg_at(args: &[OsString], i: usize) -> String {
    args.get(i)
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default()
}

pub fn valid_mime(text: &str) -> bool {
    !text.starts_with('-')
        && text.contains('/')
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"./+_-".contains(&b))
}

pub fn valid_id(text: &str) -> bool {
    !text.starts_with('-')
        && text.ends_with(".desktop")
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"._+-".contains(&b))
}

pub fn data_dirs(home: &str, data_home: &str, data_dirs: &str) -> Vec<String> {
    let first = if data_home.is_empty() {
        format!("{home}/.local/share")
    } else {
        data_home.to_string()
    };
    let rest = if data_dirs.is_empty() {
        "/usr/local/share:/usr/share"
    } else {
        data_dirs
    };
    let mut dirs = vec![first];
    dirs.extend(
        rest.split(':')
            .filter(|d| !d.is_empty())
            .map(str::to_string),
    );
    dirs
}

fn current_dirs() -> Vec<String> {
    data_dirs(
        &std::env::var("HOME").unwrap_or_default(),
        &std::env::var("XDG_DATA_HOME").unwrap_or_default(),
        &std::env::var("XDG_DATA_DIRS").unwrap_or_default(),
    )
}

pub fn desktop_file(dirs: &[String], id: &str) -> Option<String> {
    dirs.iter()
        .map(|d| format!("{d}/applications/{id}"))
        .find(|p| fs::metadata(p).map(|m| m.is_file()).unwrap_or(false))
}

pub fn entry_name(content: &str) -> String {
    let mut inside = false;
    for line in content.lines() {
        if line.starts_with('[') {
            inside = line == "[Desktop Entry]";
        } else if inside {
            if let Some(name) = line.strip_prefix("Name=") {
                return name.to_string();
            }
        }
    }
    String::new()
}

fn app_name(dirs: &[String], id: &str) -> String {
    let Some(path) = desktop_file(dirs, id) else {
        return id.to_string();
    };
    let content = fs::read(&path)
        .map(|raw| String::from_utf8_lossy(&raw).into_owned())
        .unwrap_or_default();
    let name = entry_name(&content);
    if name.is_empty() {
        id.to_string()
    } else {
        name
    }
}

pub struct App {
    pub id: String,
    pub name: String,
    pub categories: String,
}

pub fn parse_entry(id: &str, content: &str) -> Option<App> {
    let mut inside = false;
    let mut name = String::new();
    let mut hidden = false;
    let mut kind = String::new();
    let mut has_exec = false;
    let mut categories = String::new();
    for line in content.lines() {
        if line.starts_with('[') {
            inside = line == "[Desktop Entry]";
            continue;
        }
        if !inside {
            continue;
        }
        if line.starts_with("Name=") && name.is_empty() {
            name = line[5..].to_string();
        }
        if line.starts_with("NoDisplay=true") || line.starts_with("Hidden=true") {
            hidden = true;
        }
        if let Some(value) = line.strip_prefix("Type=") {
            kind = value.to_string();
        }
        if line.starts_with("Exec=") {
            has_exec = true;
        }
        if let Some(value) = line.strip_prefix("Categories=") {
            categories = value.to_string();
        }
    }
    if hidden || !has_exec || !(kind.is_empty() || kind == "Application") {
        return None;
    }
    Some(App {
        id: id.to_string(),
        name: if name.is_empty() {
            id.to_string()
        } else {
            name
        },
        categories,
    })
}

pub fn list_all(dirs: &[String]) -> Vec<App> {
    let mut seen = HashSet::new();
    let mut apps = Vec::new();
    for dir in dirs {
        let folder = format!("{dir}/applications");
        let Ok(entries) = fs::read_dir(&folder) else {
            continue;
        };
        let mut names: Vec<String> = entries
            .flatten()
            .map(|e| e.file_name().to_string_lossy().into_owned())
            .filter(|n| n.ends_with(".desktop") && !n.starts_with('.'))
            .collect();
        names.sort();
        for id in names {
            let path = format!("{folder}/{id}");
            if !valid_id(&id) || !fs::metadata(&path).map(|m| m.is_file()).unwrap_or(false) {
                continue;
            }
            let Ok(raw) = fs::read(&path) else {
                continue;
            };
            if let Some(app) = parse_entry(&id, &String::from_utf8_lossy(&raw)) {
                if seen.insert(app.id.clone()) {
                    apps.push(app);
                }
            }
        }
    }
    let empty = CString::default();
    unsafe {
        setlocale(LC_ALL, empty.as_ptr());
    }
    apps.sort_by(|a, b| {
        collate(&a.name.to_uppercase(), &b.name.to_uppercase())
            .then_with(|| collate(&a.id, &b.id))
            .then_with(|| {
                format!("app|{}|{}|{}", a.id, a.name, a.categories)
                    .cmp(&format!("app|{}|{}|{}", b.id, b.name, b.categories))
            })
    });
    apps
}

pub fn subclass_parents(content: &str, kind: &str) -> Vec<String> {
    content
        .lines()
        .filter_map(|line| {
            let mut fields = line.split_whitespace();
            (fields.next()? == kind).then(|| fields.next().map(str::to_string))?
        })
        .collect()
}

pub fn ancestors(dirs: &[String], kind: &str) -> Vec<String> {
    let mut seen = vec![kind.to_string()];
    let mut queue = vec![kind.to_string()];
    let mut found = Vec::new();
    while !queue.is_empty() {
        let head = queue.remove(0);
        let mut parents = Vec::new();
        for dir in dirs {
            if let Ok(raw) = fs::read(format!("{dir}/mime/subclasses")) {
                parents.extend(subclass_parents(&String::from_utf8_lossy(&raw), &head));
            }
        }
        if head != "text/plain" && head.starts_with("text/") {
            parents.push("text/plain".to_string());
        }
        for parent in parents {
            if !valid_mime(&parent) || seen.contains(&parent) {
                continue;
            }
            seen.push(parent.clone());
            queue.push(parent.clone());
            found.push(parent);
        }
    }
    found
}

pub fn gio_ids(output: &str) -> Vec<String> {
    output
        .lines()
        .filter_map(|line| {
            let rest = line.trim_start_matches([' ', '\t']);
            let indented = rest.len() < line.len();
            (indented
                && rest.len() >= 9
                && rest.ends_with(".desktop")
                && rest
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b"._+-".contains(&b)))
            .then(|| rest.to_string())
        })
        .collect()
}

fn gio_mime(kind: &str) -> Vec<String> {
    run(
        "gio",
        &["mime", kind],
        &Options {
            timeout: Some(20),
            merge: false,
            env: &[],
        },
    )
    .map(|d| gio_ids(&d.text))
    .unwrap_or_default()
}

pub fn has_text_editor(categories: &str) -> bool {
    categories.split(';').any(|c| c == "TextEditor")
}

fn candidate_ids(dirs: &[String], kind: &str) -> Vec<String> {
    let mut ids = gio_mime(kind);
    let parents = ancestors(dirs, kind);
    for parent in &parents {
        ids.extend(gio_mime(parent));
    }
    if kind == "text/plain" || parents.iter().any(|p| p == "text/plain") {
        for app in list_all(dirs) {
            if has_text_editor(&app.categories) {
                ids.push(app.id);
            }
        }
    }
    ids
}

fn unique(list: Vec<String>) -> Vec<String> {
    let mut seen = HashSet::new();
    list.into_iter()
        .filter(|x| seen.insert(x.clone()))
        .collect()
}

fn xdg_default(kind: &str) -> String {
    capture("xdg-mime", &["query", "default", kind])
        .map(|d| {
            String::from_utf8_lossy(&d.stdout)
                .lines()
                .next()
                .unwrap_or("")
                .to_string()
        })
        .unwrap_or_default()
}

fn xdg_set(id: &str, kind: &str) -> bool {
    Command::new("xdg-mime")
        .args(["default", id, kind])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn content_type(path: &str) -> String {
    let mut kind = String::new();
    if has_program("gio") {
        let text = capture("gio", &["info", "-a", "standard::content-type", "--", path])
            .map(|d| String::from_utf8_lossy(&d.stdout).into_owned())
            .unwrap_or_default();
        kind = text
            .lines()
            .find_map(|l| {
                l.trim_start_matches(' ')
                    .strip_prefix("standard::content-type: ")
                    .map(str::to_string)
            })
            .unwrap_or_default();
    }
    if kind.is_empty() && has_program("file") {
        kind = capture("file", &["-b", "--mime-type", "--", path])
            .map(|d| {
                String::from_utf8_lossy(&d.stdout)
                    .trim_end_matches('\n')
                    .to_string()
            })
            .unwrap_or_default();
    }
    if kind.is_empty() && has_program("xdg-mime") {
        kind = capture("xdg-mime", &["query", "filetype", path])
            .map(|d| {
                String::from_utf8_lossy(&d.stdout)
                    .trim_end_matches('\n')
                    .to_string()
            })
            .unwrap_or_default();
    }
    kind
}

pub fn lookup_lines(text: &str, globs: &str) -> Option<Vec<String>> {
    let lowered: String = text.to_ascii_lowercase();
    let text = lowered.trim_matches(|c: char| c.is_whitespace());
    if text.is_empty() {
        return None;
    }
    let mut lines = Vec::new();
    if text.contains('/') {
        if valid_mime(text) {
            lines.push(format!("mime|{text}"));
        }
        return Some(lines);
    }
    let ext = text.strip_prefix('.').unwrap_or(text);
    let ext = ext.strip_prefix("*.").unwrap_or(ext);
    if ext.is_empty()
        || !ext
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b"+_.-".contains(&b))
    {
        return None;
    }
    let want = format!("*.{ext}");
    let mut kinds: Vec<String> = Vec::new();
    for line in globs.lines() {
        let mut fields = line.split(':');
        let (_, kind, glob) = (fields.next(), fields.next(), fields.next());
        if let (Some(kind), Some(glob)) = (kind, glob) {
            if glob == want && !kinds.iter().any(|k| k == kind) {
                kinds.push(kind.to_string());
            }
        }
    }
    kinds.truncate(5);
    let found = !kinds.is_empty();
    for kind in kinds {
        lines.push(format!("mime|{kind}"));
    }
    if !(text.starts_with('.') || text.contains('.')) && !found {
        lines.push(format!("mime|x-scheme-handler/{ext}"));
    }
    Some(lines)
}

fn app_line(dirs: &[String], id: &str) -> String {
    format!("app|{id}|{}", app_name(dirs, id))
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let dirs = current_dirs();
    let action = arg_at(args, 0);
    let say = |out: &mut dyn Write, text: &str, code: i32| {
        let _ = writeln!(out, "{text}");
        code
    };
    match action.as_str() {
        "mime" => {
            let path = arg_at(args, 1);
            if !path.starts_with('/') {
                return say(out, "error usage", 2);
            }
            if fs::metadata(&path).is_err() {
                return say(out, "error missing", 3);
            }
            let kind = content_type(&path);
            if !valid_mime(&kind) {
                return say(out, "error unknown", 1);
            }
            say(out, &format!("mime|{kind}"), 0)
        }
        "default" => {
            let kind = arg_at(args, 1);
            if !valid_mime(&kind) {
                return say(out, "error usage", 2);
            }
            if !has_program("xdg-mime") {
                return say(out, "error no-xdg-mime", 5);
            }
            let id = xdg_default(&kind);
            if !id.is_empty() && valid_id(&id) {
                say(out, &app_line(&dirs, &id), 0)
            } else {
                say(out, "none", 0)
            }
        }
        "apps" => {
            let kind = arg_at(args, 1);
            if !valid_mime(&kind) {
                return say(out, "error usage", 2);
            }
            if !has_program("gio") {
                return say(out, "error no-gio", 5);
            }
            for id in unique(candidate_ids(&dirs, &kind)) {
                let _ = writeln!(out, "{}", app_line(&dirs, &id));
            }
            0
        }
        "all" => {
            for app in list_all(&dirs) {
                let _ = writeln!(out, "app|{}|{}", app.id, app.name);
            }
            0
        }
        "setdefault" => {
            let (kind, id) = (arg_at(args, 1), arg_at(args, 2));
            if !valid_mime(&kind) || !valid_id(&id) {
                return say(out, "error usage", 2);
            }
            if desktop_file(&dirs, &id).is_none() {
                return say(out, "error missing", 3);
            }
            if !has_program("xdg-mime") {
                return say(out, "error no-xdg-mime", 5);
            }
            if !xdg_set(&id, &kind) {
                return say(out, "error failed", 1);
            }
            say(out, "ok", 0)
        }
        "overview" => {
            if args.len() < 2 {
                return say(out, "error usage", 2);
            }
            if !has_program("xdg-mime") {
                return say(out, "error no-xdg-mime", 5);
            }
            let everyone: Vec<String> = list_all(&dirs).into_iter().map(|a| a.id).collect();
            let gio = has_program("gio");
            for kind in &args[1..] {
                let kind = kind.to_string_lossy();
                if !valid_mime(&kind) {
                    continue;
                }
                let _ = writeln!(out, "type|{kind}");
                let id = xdg_default(&kind);
                if !id.is_empty() && valid_id(&id) {
                    let _ = writeln!(out, "default|{id}|{}", app_name(&dirs, &id));
                } else {
                    let _ = writeln!(out, "default|none");
                }
                if gio {
                    let mut all = candidate_ids(&dirs, &kind);
                    all.extend(everyone.iter().cloned());
                    for id in unique(all) {
                        let _ = writeln!(out, "{}", app_line(&dirs, &id));
                    }
                }
            }
            0
        }
        "setmany" => {
            let id = arg_at(args, 1);
            if !valid_id(&id) || args.len() < 3 {
                return say(out, "error usage", 2);
            }
            if desktop_file(&dirs, &id).is_none() {
                return say(out, "error missing", 3);
            }
            if !has_program("xdg-mime") {
                return say(out, "error no-xdg-mime", 5);
            }
            let mut count = 0;
            for kind in &args[2..] {
                let kind = kind.to_string_lossy();
                if valid_mime(&kind) && xdg_set(&id, &kind) {
                    let _ = writeln!(out, "set|{kind}");
                    count += 1;
                }
            }
            say(out, &format!("ok {count}"), 0)
        }
        "lookup" => {
            let globs_path = std::env::var("PA_GLOBS_FILE")
                .ok()
                .filter(|p| !p.is_empty())
                .unwrap_or_else(|| "/usr/share/mime/globs2".to_string());
            let globs = fs::read(&globs_path)
                .map(|raw| String::from_utf8_lossy(&raw).into_owned())
                .unwrap_or_default();
            match lookup_lines(&arg_at(args, 1), &globs) {
                Some(lines) => {
                    for line in lines {
                        let _ = writeln!(out, "{line}");
                    }
                    0
                }
                None => say(out, "error usage", 2),
            }
        }
        "name" => {
            let id = arg_at(args, 1);
            if !valid_id(&id) {
                return say(out, "error usage", 2);
            }
            say(out, &app_line(&dirs, &id), 0)
        }
        _ => say(out, "error usage", 2),
    }
}
