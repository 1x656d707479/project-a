use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::files_apps::valid_id;
use crate::util::{capture, has_program};

const DESKTOP_ID: &str = "project-a-files.desktop";
const MIME: &str = "inode/directory";

struct Homes {
    data: PathBuf,
    state: PathBuf,
    config: PathBuf,
}

fn homes() -> Homes {
    let home = std::env::var("HOME").unwrap_or_default();
    let pick = |name: &str, tail: &str| {
        let value = std::env::var(name).unwrap_or_default();
        if value.is_empty() {
            PathBuf::from(format!("{home}/{tail}"))
        } else {
            PathBuf::from(value)
        }
    };
    Homes {
        data: pick("XDG_DATA_HOME", ".local/share"),
        state: pick("XDG_STATE_HOME", ".local/state"),
        config: pick("XDG_CONFIG_HOME", ".config"),
    }
}

fn arg_at(args: &[OsString], i: usize) -> String {
    args.get(i)
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default()
}

fn first_line(path: &Path) -> Option<String> {
    let raw = fs::read(path).ok()?;
    Some(
        String::from_utf8_lossy(&raw)
            .lines()
            .next()
            .unwrap_or("")
            .to_string(),
    )
}

fn current_default() -> String {
    if !has_program("xdg-mime") {
        return String::new();
    }
    capture("xdg-mime", &["query", "default", MIME])
        .map(|d| {
            String::from_utf8_lossy(&d.stdout)
                .lines()
                .next()
                .unwrap_or("")
                .to_string()
        })
        .unwrap_or_default()
}

fn set_default(id: &str) -> bool {
    Command::new("xdg-mime")
        .args(["default", id, MIME])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn refresh_database(dir: &Path) {
    if has_program("update-desktop-database") {
        let _ = Command::new("update-desktop-database")
            .arg(dir)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    }
}

pub fn unsafe_path(text: &str) -> bool {
    text.contains(['"', '\\', '$', '`', '%', '\n'])
}

pub fn exec_part(text: &str) -> String {
    let plain = text
        .bytes()
        .all(|b| b.is_ascii_alphanumeric() || b"/._+-:,@=".contains(&b));
    if !plain {
        format!("\"{text}\"")
    } else {
        text.to_string()
    }
}

pub fn desktop_text(program: &str, shell_dir: &str) -> String {
    format!(
        "[Desktop Entry]\nType=Application\nVersion=1.0\nName=Project A Files\nName[ru]=Файлы Project A\nGenericName=File Manager\nGenericName[ru]=Файловый менеджер\nComment=File manager of Project A\nComment[ru]=Файловый менеджер Project A\nExec={} files-open {} %u\nIcon=system-file-manager\nTerminal=false\nStartupNotify=false\nCategories=System;FileTools;FileManager;\nMimeType=inode/directory;\nKeywords=files;folders;explorer;файлы;папки;\n",
        exec_part(program),
        exec_part(shell_dir)
    )
}

pub fn filter_mimeapps(list: &[u8]) -> Option<Vec<u8>> {
    let prefix = format!("{MIME}={DESKTOP_ID}").into_bytes();
    let bare = |line: &[u8]| line.strip_suffix(b"\n").unwrap_or(line).to_vec();
    let matches = list.split_inclusive(|b| *b == b'\n').any(|line| {
        let text = bare(line);
        text == prefix || (text.starts_with(&prefix) && text[prefix.len()..].starts_with(b";"))
    });
    if !matches {
        return None;
    }
    let mut kept = Vec::with_capacity(list.len());
    for line in list.split_inclusive(|b| *b == b'\n') {
        if bare(line) != prefix {
            kept.extend_from_slice(line);
        }
    }
    Some(kept)
}

pub(crate) fn replace_file(path: &Path, content: &[u8]) -> bool {
    let target = fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf());
    let mut temp = target.clone().into_os_string();
    temp.push(".pa-tmp");
    let temp = PathBuf::from(temp);
    let permissions = fs::metadata(&target).map(|m| m.permissions()).ok();
    if fs::write(&temp, content).is_err() {
        let _ = fs::remove_file(&temp);
        return false;
    }
    if let Some(permissions) = permissions {
        let _ = fs::set_permissions(&temp, permissions);
    }
    if fs::rename(&temp, &target).is_err() {
        let _ = fs::remove_file(&temp);
        return false;
    }
    true
}

fn status(out: &mut dyn Write) -> i32 {
    let homes = homes();
    let desktop = homes.data.join("applications").join(DESKTOP_ID);
    let installed = fs::metadata(&desktop).map(|m| m.is_file()).unwrap_or(false);
    let current = current_default();
    let previous =
        first_line(&homes.state.join("project-a/files-default.prev")).unwrap_or_default();
    let pick = |text: &str| {
        if text.is_empty() {
            "none".to_string()
        } else {
            text.to_string()
        }
    };
    let _ = writeln!(out, "desktop|{}", if installed { "yes" } else { "no" });
    let _ = writeln!(out, "default|{}", pick(&current));
    let _ = writeln!(out, "previous|{}", pick(&previous));
    let _ = writeln!(
        out,
        "active|{}",
        if current == DESKTOP_ID { "yes" } else { "no" }
    );
    let owner = if has_program("busctl") {
        capture(
            "busctl",
            &["--user", "status", "org.freedesktop.FileManager1"],
        )
        .map(|d| {
            String::from_utf8_lossy(&d.stdout)
                .lines()
                .find_map(|l| l.strip_prefix("Comm=").map(str::to_string))
                .unwrap_or_default()
        })
        .unwrap_or_default()
    } else {
        String::new()
    };
    let _ = writeln!(out, "dbus|{}", pick(&owner));
    for tool in ["xdg-mime", "gtk-launch", "qs"] {
        let _ = writeln!(
            out,
            "tool|{tool}|{}",
            if has_program(tool) { "yes" } else { "no" }
        );
    }
    0
}

fn install(program: &str, shell_dir: &str, out: &mut dyn Write) -> i32 {
    let say = |out: &mut dyn Write, text: &str, code: i32| {
        let _ = writeln!(out, "{text}");
        code
    };
    if !program.starts_with('/') {
        return say(out, "error usage", 2);
    }
    if unsafe_path(program) {
        return say(out, "error bad-path", 2);
    }
    if !shell_dir.starts_with('/') {
        return say(out, "error usage", 2);
    }
    if unsafe_path(shell_dir) {
        return say(out, "error bad-path", 2);
    }
    if !fs::metadata(program).map(|m| m.is_file()).unwrap_or(false) {
        return say(out, "error missing", 3);
    }
    if !fs::metadata(shell_dir).map(|m| m.is_dir()).unwrap_or(false) {
        return say(out, "error missing", 3);
    }
    if !has_program("xdg-mime") {
        return say(out, "error no-xdg-mime", 5);
    }
    let homes = homes();
    let applications = homes.data.join("applications");
    let state_dir = homes.state.join("project-a");
    if fs::create_dir_all(&applications).is_err() || fs::create_dir_all(&state_dir).is_err() {
        return say(out, "error failed", 1);
    }
    let current = current_default();
    if !current.is_empty() && current != DESKTOP_ID && valid_id(&current) {
        let _ = fs::write(state_dir.join("files-default.prev"), format!("{current}\n"));
    }
    let desktop = applications.join(DESKTOP_ID);
    let temp = applications.join(format!("{DESKTOP_ID}.tmp"));
    if fs::write(&temp, desktop_text(program, shell_dir)).is_err()
        || fs::rename(&temp, &desktop).is_err()
    {
        let _ = fs::remove_file(&temp);
        return say(out, "error failed", 1);
    }
    refresh_database(&applications);
    if !set_default(DESKTOP_ID) {
        return say(out, "error failed", 1);
    }
    say(out, "ok", 0)
}

fn uninstall(out: &mut dyn Write) -> i32 {
    let say = |out: &mut dyn Write, text: &str, code: i32| {
        let _ = writeln!(out, "{text}");
        code
    };
    if !has_program("xdg-mime") {
        return say(out, "error no-xdg-mime", 5);
    }
    let homes = homes();
    let prev_file = homes.state.join("project-a/files-default.prev");
    let current = current_default();
    let previous = first_line(&prev_file).unwrap_or_default();
    if current == DESKTOP_ID
        && !previous.is_empty()
        && valid_id(&previous)
        && previous != DESKTOP_ID
        && !set_default(&previous)
    {
        return say(out, "error failed", 1);
    }
    let list = homes.config.join("mimeapps.list");
    if let Ok(raw) = fs::read(&list) {
        if let Some(kept) = filter_mimeapps(&raw) {
            if !replace_file(&list, &kept) {
                return say(out, "error failed", 1);
            }
        }
    }
    let applications = homes.data.join("applications");
    let _ = fs::remove_file(applications.join(DESKTOP_ID));
    let _ = fs::remove_file(&prev_file);
    refresh_database(&applications);
    say(out, "ok", 0)
}

pub fn run_register(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = if args.is_empty() {
        "status".to_string()
    } else {
        arg_at(args, 0)
    };
    match action.as_str() {
        "status" => status(out),
        "install" => install(&arg_at(args, 1), &arg_at(args, 2), out),
        "uninstall" => uninstall(out),
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}

pub fn percent_decode(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut raw = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%'
            && i + 2 < bytes.len()
            && bytes[i + 1].is_ascii_hexdigit()
            && bytes[i + 2].is_ascii_hexdigit()
        {
            let pair = std::str::from_utf8(&bytes[i + 1..i + 3]).unwrap_or("00");
            raw.push(u8::from_str_radix(pair, 16).unwrap_or(0));
            i += 3;
            continue;
        }
        raw.push(bytes[i]);
        i += 1;
    }
    String::from_utf8_lossy(&raw).into_owned()
}

pub fn normalize_location(arg: &str) -> Result<String, String> {
    if let Some(rest) = arg.strip_prefix("file://localhost/") {
        return Ok(percent_decode(&format!("/{rest}")));
    }
    if let Some(rest) = arg.strip_prefix("file://") {
        return Ok(percent_decode(rest));
    }
    if arg.contains("://") {
        return Err(format!("unsupported location: {arg}"));
    }
    Ok(arg.to_string())
}

pub fn previous_handler(text: &str) -> String {
    let first = text.lines().next().unwrap_or("");
    let ok = first.ends_with(".desktop")
        && first != DESKTOP_ID
        && !first.starts_with('-')
        && first
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"._+-".contains(&b));
    if ok {
        first.to_string()
    } else {
        String::new()
    }
}

pub fn run_open(args: &[OsString]) -> i32 {
    let shell_dir = arg_at(args, 0);
    let mut arg = arg_at(args, 1);
    let home = std::env::var("HOME").unwrap_or_default();
    let mut action = "open";
    if arg.is_empty() {
        arg = home;
        action = "launch";
    }
    arg = match normalize_location(&arg) {
        Ok(path) => path,
        Err(message) => {
            eprintln!("{message}");
            return 2;
        }
    };
    if arg.is_empty() {
        return 2;
    }
    if !arg.starts_with('/') {
        let cwd = std::env::current_dir().unwrap_or_default();
        arg = format!("{}/{arg}", cwd.display());
    }
    let Ok(shell) = fs::canonicalize(&shell_dir) else {
        return 1;
    };
    if has_program("qs") {
        let done = Command::new("qs")
            .args(["-p"])
            .arg(&shell)
            .args(["ipc", "call", "files", action, &arg])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status()
            .map(|s| s.success())
            .unwrap_or(false);
        if done {
            return 0;
        }
    }
    let state = homes().state.join("project-a/files-default.prev");
    let previous = previous_handler(
        &fs::read(&state)
            .map(|raw| String::from_utf8_lossy(&raw).into_owned())
            .unwrap_or_default(),
    );
    if !previous.is_empty() && has_program("gtk-launch") {
        let _ = Command::new("gtk-launch").arg(&previous).arg(&arg).exec();
        return 1;
    }
    eprintln!("Project A is not running and no previous file manager is recorded");
    if has_program("notify-send") {
        let _ = Command::new("notify-send")
            .args(["Project A", "Shell is not running / Оболочка не запущена"])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    }
    1
}
