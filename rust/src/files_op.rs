use std::ffi::{CString, OsStr, OsString};
use std::fs;
use std::io::Write;
use std::os::raw::{c_char, c_int};
use std::os::unix::ffi::{OsStrExt, OsStringExt};
use std::os::unix::fs::OpenOptionsExt;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::time::Duration;

use crate::util::{find_program, has_program};

extern "C" {
    fn access(path: *const c_char, mode: c_int) -> c_int;
    fn setsid() -> c_int;
}

const PROTECTED: [&str; 14] = [
    "/", "/home", "/usr", "/etc", "/bin", "/sbin", "/lib", "/lib64", "/boot", "/var", "/opt",
    "/root", "/sys", "/proc",
];
const PROTECTED_MORE: [&str; 2] = ["/dev", "/run"];

fn os(bytes: &[u8]) -> OsString {
    OsString::from_vec(bytes.to_vec())
}

fn is_abs(path: &OsStr) -> bool {
    path.as_bytes().first() == Some(&b'/')
}

pub fn base_name(path: &[u8]) -> &[u8] {
    match path.iter().rposition(|b| *b == b'/') {
        Some(i) => &path[i + 1..],
        None => path,
    }
}

pub fn dir_name(path: &[u8]) -> Vec<u8> {
    let mut end = path.len();
    while end > 1 && path[end - 1] == b'/' {
        end -= 1;
    }
    let trimmed = &path[..end];
    if trimmed == b"/" {
        return b"/".to_vec();
    }
    match trimmed.iter().rposition(|b| *b == b'/') {
        None => b".".to_vec(),
        Some(i) => {
            let mut head = &trimmed[..i];
            while head.len() > 1 && head[head.len() - 1] == b'/' {
                head = &head[..head.len() - 1];
            }
            if head.is_empty() {
                b"/".to_vec()
            } else {
                head.to_vec()
            }
        }
    }
}

pub fn lexical(path: &[u8]) -> Vec<u8> {
    let mut parts: Vec<&[u8]> = Vec::new();
    for segment in path.split(|b| *b == b'/') {
        match segment {
            b"" | b"." => {}
            b".." => {
                parts.pop();
            }
            other => parts.push(other),
        }
    }
    let mut text = vec![b'/'];
    text.extend_from_slice(&parts.join(&b'/'));
    text
}

fn protected_name(value: &[u8], home: &[u8]) -> bool {
    let mut end = value.len();
    while end > 1 && value[end - 1] == b'/' {
        end -= 1;
    }
    let value = &value[..end];
    if value == home {
        return true;
    }
    PROTECTED
        .iter()
        .chain(PROTECTED_MORE.iter())
        .any(|name| name.as_bytes() == value)
}

pub fn protected_with(input: &[u8], home: &[u8], physical: Option<Vec<u8>>) -> bool {
    if protected_name(&lexical(input), home) {
        return true;
    }
    if let Some(real) = physical {
        if !real.is_empty() && protected_name(&real, home) {
            return true;
        }
    }
    false
}

fn protected(input: &OsStr) -> bool {
    let home = std::env::var_os("HOME").unwrap_or_default();
    let bytes = input.as_bytes();
    let mut framed = vec![b'/'];
    framed.extend_from_slice(bytes);
    framed.push(b'/');
    let climbing = framed.windows(4).any(|w| w == b"/../");
    let physical = if climbing {
        Command::new("realpath")
            .args(["-m", "--"])
            .arg(input)
            .stdin(Stdio::null())
            .stderr(Stdio::null())
            .output()
            .ok()
            .map(|d| {
                let mut text = d.stdout;
                while text.last() == Some(&b'\n') {
                    text.pop();
                }
                text
            })
    } else {
        None
    };
    protected_with(bytes, home.as_bytes(), physical)
}

pub fn valid_name(name: &[u8]) -> bool {
    !(name.is_empty() || name == b"." || name == b".." || name.contains(&b'/'))
}

fn trim_slash(path: &[u8]) -> &[u8] {
    let mut end = path.len();
    while end > 1 && path[end - 1] == b'/' {
        end -= 1;
    }
    &path[..end]
}

fn present(path: &Path) -> bool {
    fs::symlink_metadata(path).is_ok()
}

fn is_dir(path: &Path) -> bool {
    fs::metadata(path).map(|m| m.is_dir()).unwrap_or(false)
}

fn can(path: &Path, mode: c_int) -> bool {
    match CString::new(path.as_os_str().as_bytes()) {
        Ok(c) => unsafe { access(c.as_ptr(), mode) == 0 },
        Err(_) => false,
    }
}

pub fn split_name(name: &[u8]) -> (Vec<u8>, Vec<u8>) {
    let find = |needle: &[u8]| name.windows(needle.len()).rposition(|w| w == needle);
    if let Some(i) = find(b".tar.") {
        return (name[..i].to_vec(), name[i..].to_vec());
    }
    if let Some(i) = name.iter().rposition(|b| *b == b'.') {
        if i == 0 {
            return (name.to_vec(), Vec::new());
        }
        return (name[..i].to_vec(), name[i..].to_vec());
    }
    (name.to_vec(), Vec::new())
}

fn unique_target(dir: &[u8], name: &[u8]) -> PathBuf {
    let join = |tail: &[u8]| {
        let mut full = dir.to_vec();
        full.push(b'/');
        full.extend_from_slice(tail);
        PathBuf::from(os(&full))
    };
    let first = join(name);
    if !present(&first) {
        return first;
    }
    let (stem, ext) = split_name(name);
    let mut n = 1u64;
    loop {
        let mut tail = stem.clone();
        tail.extend_from_slice(format!(" ({n})").as_bytes());
        tail.extend_from_slice(&ext);
        let candidate = join(&tail);
        if !present(&candidate) {
            return candidate;
        }
        n += 1;
    }
}

pub fn strip_archive_ext(name: &[u8]) -> Vec<u8> {
    let ends = |suffix: &str| name.ends_with(suffix.as_bytes());
    let tar_family = [
        ".tar.gz",
        ".tar.xz",
        ".tar.bz2",
        ".tar.zst",
        ".tar.lz",
        ".tar.lzma",
    ];
    if tar_family.iter().any(|s| ends(s)) {
        if let Some(i) = name.windows(5).rposition(|w| w == b".tar.") {
            return name[..i].to_vec();
        }
    }
    if let Some(i) = name.iter().rposition(|b| *b == b'.') {
        return name[..i].to_vec();
    }
    name.to_vec()
}

fn size_of(path: &Path) -> u64 {
    Command::new("du")
        .args(["-sb", "--"])
        .arg(path)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .ok()
        .and_then(|d| {
            String::from_utf8_lossy(&d.stdout)
                .split('\t')
                .next()
                .and_then(|n| n.trim().parse::<u64>().ok())
        })
        .unwrap_or(0)
}

struct Status {
    path: Option<PathBuf>,
}

impl Status {
    fn report(&self, done: u64, total: u64, index: usize, count: usize, label: &[u8]) {
        let Some(path) = &self.path else {
            return;
        };
        if let Some(parent) = path.parent() {
            let _ = fs::create_dir_all(parent);
        }
        let mut temp = path.clone().into_os_string();
        temp.push(".tmp");
        let temp = PathBuf::from(temp);
        let mut text =
            format!("state running\nprogress {done} {total}\nitem {index} {count}\ncurrent ")
                .into_bytes();
        text.extend_from_slice(label);
        text.push(b'\n');
        if fs::write(&temp, text).is_ok() {
            let _ = fs::rename(&temp, path);
        }
    }
}

impl Drop for Status {
    fn drop(&mut self) {
        if let Some(path) = &self.path {
            let mut temp = path.clone().into_os_string();
            temp.push(".tmp");
            let _ = fs::remove_file(path);
            let _ = fs::remove_file(PathBuf::from(temp));
        }
    }
}

fn watch(
    mut child: Child,
    watched: &Path,
    progress: (u64, u64, usize, usize),
    label: &[u8],
    status: &Status,
) -> bool {
    let (base, total, index, count) = progress;
    loop {
        match child.try_wait() {
            Ok(Some(done)) => return done.success(),
            Ok(None) => {
                let current = if present(watched) {
                    size_of(watched)
                } else {
                    0
                };
                status.report(base + current, total, index, count, label);
                std::thread::sleep(Duration::from_millis(400));
            }
            Err(_) => return false,
        }
    }
}

fn quiet(program: &str) -> Command {
    let mut command = Command::new(program);
    command
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null());
    command
}

fn put(out: &mut dyn Write, prefix: &str, path: &OsStr) {
    let mut line = prefix.as_bytes().to_vec();
    line.extend_from_slice(path.as_bytes());
    line.push(b'\n');
    let _ = out.write_all(&line);
}

fn fail(out: &mut dyn Write, kind: &str, detail: &[u8], code: i32) -> i32 {
    let _ = writeln!(out, "error {kind}");
    if !detail.is_empty() {
        let mut line = b"detail ".to_vec();
        line.extend_from_slice(detail);
        line.push(b'\n');
        let _ = out.write_all(&line);
    }
    code
}

fn summary(out: &mut dyn Write, done: usize, skipped: usize) -> i32 {
    let _ = writeln!(out, "ok {done} {skipped}");
    if done > 0 {
        0
    } else {
        1
    }
}

fn check(args: &[OsString], out: &mut dyn Write) -> i32 {
    let path = args.first().cloned().unwrap_or_default();
    if !is_abs(&path) {
        return fail(out, "usage", b"path must be absolute", 2);
    }
    let path = Path::new(&path);
    let word = if is_dir(path) {
        if can(path, 4) && can(path, 1) {
            "dir"
        } else {
            "denied"
        }
    } else if fs::metadata(path).is_ok() {
        "file"
    } else {
        "missing"
    };
    let _ = writeln!(out, "{word}");
    0
}

fn transfer(action: &str, args: &[OsString], status: &Status, out: &mut dyn Write) -> i32 {
    if args.len() < 2 {
        return fail(out, "usage", b"need destination and sources", 2);
    }
    let dest = &args[0];
    let sources = &args[1..];
    if !is_abs(dest) {
        return fail(out, "usage", b"destination must be absolute", 2);
    }
    let dest_path = Path::new(dest);
    if !is_dir(dest_path) {
        return fail(out, "missing", dest.as_bytes(), 3);
    }
    if !can(dest_path, 2) {
        return fail(out, "denied", dest.as_bytes(), 3);
    }
    let count = sources.len();
    status.report(0, 0, 0, count, b"");
    let mut total = 0u64;
    for src in sources {
        if present(Path::new(src)) {
            total += size_of(Path::new(src));
        }
    }
    status.report(0, total, 0, count, b"");
    let mut done = 0usize;
    let mut skipped = 0usize;
    let mut base = 0u64;
    let dest_trim: &[u8] = {
        let bytes = dest.as_bytes();
        bytes.strip_suffix(b"/").unwrap_or(bytes)
    };
    for (position, src) in sources.iter().enumerate() {
        let index = position + 1;
        let path = Path::new(src);
        if !is_abs(src) {
            skipped += 1;
            put(out, "skip relative ", src);
            continue;
        }
        if !present(path) {
            skipped += 1;
            put(out, "skip missing ", src);
            continue;
        }
        if action == "move" && protected(src) {
            skipped += 1;
            put(out, "skip protected ", src);
            continue;
        }
        if is_dir(path) {
            let mut framed = dest.as_bytes().to_vec();
            framed.push(b'/');
            let src_trim = src.as_bytes().strip_suffix(b"/").unwrap_or(src.as_bytes());
            let mut prefix = src_trim.to_vec();
            prefix.push(b'/');
            if framed.starts_with(&prefix) {
                skipped += 1;
                put(out, "skip into-itself ", src);
                continue;
            }
        }
        let name = base_name(trim_slash(src.as_bytes()));
        if !valid_name(name) {
            skipped += 1;
            put(out, "skip missing ", src);
            continue;
        }
        if action == "move" && dir_name(src.as_bytes()) == dest_trim {
            skipped += 1;
            put(out, "skip same-folder ", src);
            continue;
        }
        let part = size_of(path);
        let target = unique_target(dest_trim, name);
        if present(&target) {
            skipped += 1;
            put(out, "skip failed ", src);
            continue;
        }
        let mut command = if action == "copy" {
            let mut c = quiet("cp");
            c.args(["-a", "--"]);
            c
        } else {
            let mut c = quiet("mv");
            c.arg("--");
            c
        };
        command.arg(src).arg(&target);
        let ok = match command.spawn() {
            Ok(child) => watch(child, &target, (base, total, index, count), name, status),
            Err(_) => false,
        };
        if ok {
            done += 1;
            put(out, "item ok ", target.as_os_str());
        } else {
            if action == "copy" {
                let _ = quiet("rm").args(["-rf", "--"]).arg(&target).status();
            }
            skipped += 1;
            put(out, "skip failed ", src);
        }
        base += part;
        status.report(base, total, index, count, b"");
    }
    summary(out, done, skipped)
}

fn trash_tool() -> Option<&'static str> {
    ["gio", "trash-put", "trash"]
        .into_iter()
        .find(|t| has_program(t))
}

fn trash(args: &[OsString], status: &Status, out: &mut dyn Write) -> i32 {
    if args.is_empty() {
        return fail(out, "usage", b"no files", 2);
    }
    let Some(tool) = trash_tool() else {
        return fail(out, "no-trash-tool", b"install glib (gio) or trash-cli", 5);
    };
    let count = args.len();
    let mut done = 0usize;
    let mut skipped = 0usize;
    for (position, src) in args.iter().enumerate() {
        let index = position + 1;
        status.report(
            index as u64,
            count as u64,
            index,
            count,
            base_name(src.as_bytes()),
        );
        if !is_abs(src) {
            skipped += 1;
            continue;
        }
        if protected(src) {
            skipped += 1;
            put(out, "skip protected ", src);
            continue;
        }
        if !present(Path::new(src)) {
            skipped += 1;
            put(out, "skip missing ", src);
            continue;
        }
        let mut command = quiet(tool);
        if tool == "gio" {
            command.arg("trash");
        }
        command.arg("--").arg(src);
        let ok = command.status().map(|s| s.success()).unwrap_or(false);
        if ok {
            done += 1;
            put(out, "item ok ", src);
        } else {
            skipped += 1;
            put(out, "skip failed ", src);
        }
    }
    summary(out, done, skipped)
}

fn is_mountpoint(path: &Path) -> bool {
    if !has_program("mountpoint") {
        return false;
    }
    quiet("mountpoint")
        .args(["-q", "--"])
        .arg(path)
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn delete(args: &[OsString], status: &Status, out: &mut dyn Write) -> i32 {
    if args.is_empty() {
        return fail(out, "usage", b"no files", 2);
    }
    let count = args.len();
    let mut done = 0usize;
    let mut skipped = 0usize;
    for (position, src) in args.iter().enumerate() {
        let index = position + 1;
        status.report(
            position as u64,
            count as u64,
            index,
            count,
            base_name(src.as_bytes()),
        );
        let path = Path::new(src);
        if !is_abs(src) {
            skipped += 1;
            put(out, "skip relative ", src);
            continue;
        }
        if protected(src) {
            skipped += 1;
            put(out, "skip protected ", src);
            continue;
        }
        if !present(path) {
            skipped += 1;
            put(out, "skip missing ", src);
            continue;
        }
        let is_link = fs::symlink_metadata(path)
            .map(|m| m.file_type().is_symlink())
            .unwrap_or(false);
        if !is_link && is_mountpoint(path) {
            skipped += 1;
            put(out, "skip mountpoint ", src);
            continue;
        }
        let parent = os(&dir_name(src.as_bytes()));
        if !can(Path::new(&parent), 2) {
            skipped += 1;
            put(out, "skip denied ", src);
            continue;
        }
        let _ = quiet("rm")
            .args(["-rf", "--one-file-system", "--"])
            .arg(src)
            .status();
        if present(path) {
            skipped += 1;
            put(out, "skip partial ", src);
        } else {
            done += 1;
            put(out, "item ok ", src);
        }
    }
    summary(out, done, skipped)
}

fn rename(args: &[OsString], out: &mut dyn Write) -> i32 {
    let path = args.first().cloned().unwrap_or_default();
    let newname = args.get(1).cloned().unwrap_or_default();
    if !is_abs(&path) {
        return fail(out, "usage", b"path must be absolute", 2);
    }
    if !valid_name(newname.as_bytes()) {
        return fail(out, "bad-name", newname.as_bytes(), 2);
    }
    if protected(&path) {
        return fail(out, "protected", path.as_bytes(), 3);
    }
    if !present(Path::new(&path)) {
        return fail(out, "missing", path.as_bytes(), 3);
    }
    let mut target = dir_name(path.as_bytes());
    target.push(b'/');
    target.extend_from_slice(newname.as_bytes());
    if target == path.as_bytes() {
        let _ = writeln!(out, "ok 0 0");
        return 0;
    }
    let target = os(&target);
    if present(Path::new(&target)) {
        return fail(out, "exists", target.as_bytes(), 4);
    }
    let moved = quiet("mv")
        .arg("--")
        .arg(&path)
        .arg(&target)
        .status()
        .map(|s| s.success())
        .unwrap_or(false);
    if !moved {
        return fail(out, "failed", path.as_bytes(), 1);
    }
    put(out, "item ok ", &target);
    let _ = writeln!(out, "ok 1 0");
    0
}

fn create(action: &str, args: &[OsString], out: &mut dyn Write) -> i32 {
    let parent = args.first().cloned().unwrap_or_default();
    let name = args.get(1).cloned().unwrap_or_default();
    if !is_abs(&parent) {
        return fail(out, "usage", b"parent must be absolute", 2);
    }
    if !valid_name(name.as_bytes()) {
        return fail(out, "bad-name", name.as_bytes(), 2);
    }
    let parent_path = Path::new(&parent);
    if !is_dir(parent_path) {
        return fail(out, "missing", parent.as_bytes(), 3);
    }
    if !can(parent_path, 2) {
        return fail(out, "denied", parent.as_bytes(), 3);
    }
    let bytes = parent.as_bytes();
    let mut target = bytes.strip_suffix(b"/").unwrap_or(bytes).to_vec();
    target.push(b'/');
    target.extend_from_slice(name.as_bytes());
    let target = os(&target);
    let path = Path::new(&target);
    if present(path) {
        return fail(out, "exists", target.as_bytes(), 4);
    }
    let made = if action == "mkdir" {
        fs::create_dir(path).is_ok()
    } else {
        fs::OpenOptions::new()
            .write(true)
            .create_new(true)
            .mode(0o666)
            .open(path)
            .is_ok()
    };
    if !made {
        return fail(out, "failed", target.as_bytes(), 1);
    }
    put(out, "item ok ", &target);
    let _ = writeln!(out, "ok 1 0");
    0
}

fn archiver() -> Option<&'static str> {
    ["bsdtar", "tar"].into_iter().find(|t| has_program(t))
}

pub fn compress_flags(format: &str) -> Option<Vec<&'static str>> {
    Some(match format {
        "zip" => vec!["--format", "zip", "-cf"],
        "tar" => vec!["-cf"],
        "tar.gz" => vec!["-czf"],
        "tar.xz" => vec!["-cJf"],
        "tar.bz2" => vec!["-cjf"],
        "tar.zst" => vec!["--zstd", "-cf"],
        _ => return None,
    })
}

fn compress(args: &[OsString], status: &Status, out: &mut dyn Write) -> i32 {
    if args.len() < 4 {
        return fail(
            out,
            "usage",
            b"need destination, name, format and sources",
            2,
        );
    }
    let dest = &args[0];
    let name = &args[1];
    let format = args[2].to_string_lossy().into_owned();
    let sources = &args[3..];
    if !is_abs(dest) {
        return fail(out, "usage", b"destination must be absolute", 2);
    }
    if !valid_name(name.as_bytes()) {
        return fail(out, "bad-name", name.as_bytes(), 2);
    }
    let dest_path = Path::new(dest);
    if !is_dir(dest_path) {
        return fail(out, "missing", dest.as_bytes(), 3);
    }
    if !can(dest_path, 2) {
        return fail(out, "denied", dest.as_bytes(), 3);
    }
    let Some(flags) = compress_flags(&format) else {
        return fail(
            out,
            "usage",
            format!("unsupported format {format}").as_bytes(),
            2,
        );
    };
    let Some(tool) = archiver() else {
        return fail(out, "no-archiver", b"install libarchive (bsdtar) or tar", 5);
    };
    if format == "zip" && tool != "bsdtar" {
        return fail(out, "no-archiver", b"zip needs bsdtar (libarchive)", 5);
    }
    let parent = dir_name(sources[0].as_bytes());
    let mut skipped = 0usize;
    let mut entries: Vec<OsString> = Vec::new();
    let dest_trim = dest
        .as_bytes()
        .strip_suffix(b"/")
        .unwrap_or(dest.as_bytes());
    for src in sources {
        if !is_abs(src) {
            skipped += 1;
            put(out, "skip relative ", src);
            continue;
        }
        let path = Path::new(src);
        if !present(path) {
            skipped += 1;
            put(out, "skip missing ", src);
            continue;
        }
        if dir_name(src.as_bytes()) != parent {
            skipped += 1;
            put(out, "skip other-folder ", src);
            continue;
        }
        if is_dir(path) {
            let src_trim = src.as_bytes().strip_suffix(b"/").unwrap_or(src.as_bytes());
            let mut framed = dest_trim.to_vec();
            framed.push(b'/');
            let mut prefix = src_trim.to_vec();
            prefix.push(b'/');
            if framed.starts_with(&prefix) {
                skipped += 1;
                put(out, "skip into-itself ", src);
                continue;
            }
        }
        let entry = base_name(trim_slash(src.as_bytes()));
        if !valid_name(entry) {
            skipped += 1;
            put(out, "skip missing ", src);
            continue;
        }
        let mut text = Vec::new();
        if entry.first() == Some(&b'@') {
            text.extend_from_slice(b"./");
        }
        text.extend_from_slice(entry);
        entries.push(os(&text));
    }
    if entries.is_empty() {
        return fail(out, "failed", b"nothing to archive", 1);
    }
    let mut file = name.as_bytes().to_vec();
    file.push(b'.');
    file.extend_from_slice(format.as_bytes());
    let target = unique_target(dest_trim, &file);
    let label = base_name(target.as_os_str().as_bytes()).to_vec();
    status.report(0, 0, 0, 1, &label);
    let mut command = quiet(tool);
    command
        .args(&flags)
        .arg(&target)
        .arg("-C")
        .arg(os(&parent))
        .arg("--")
        .args(&entries);
    let ok = match command.spawn() {
        Ok(child) => watch(child, &target, (0, 0, 1, 1), &label, status),
        Err(_) => false,
    };
    if !ok {
        let _ = fs::remove_file(&target);
        return fail(out, "failed", target.as_os_str().as_bytes(), 1);
    }
    put(out, "item ok ", target.as_os_str());
    let _ = writeln!(out, "ok 1 {skipped}");
    0
}

fn kept_files(archive: &OsStr, target: &Path, entries: &[OsString]) -> (usize, Vec<PathBuf>) {
    let listed = Command::new("bsdtar")
        .arg("-tf")
        .arg(archive)
        .arg("--")
        .args(entries)
        .env("LC_ALL", "C.UTF-8")
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output();
    let Ok(listed) = listed else {
        return (0, Vec::new());
    };
    let mut total = 0usize;
    let mut kept = Vec::new();
    for mut name in listed.stdout.split(|b| *b == b'\n') {
        while let Some(rest) = name.strip_prefix(b"/").or_else(|| name.strip_prefix(b"./")) {
            name = rest;
        }
        if name.is_empty() || name.ends_with(b"/") || name.split(|b| *b == b'/').any(|p| p == b"..")
        {
            continue;
        }
        total += 1;
        let path = target.join(os(name));
        if present(&path) {
            kept.push(path);
        }
    }
    (total, kept)
}

fn extract(args: &[OsString], status: &Status, out: &mut dyn Write) -> i32 {
    let archive = args.first().cloned().unwrap_or_default();
    let dest = args.get(1).cloned().unwrap_or_default();
    let mode = args
        .get(2)
        .map(|m| m.to_string_lossy().into_owned())
        .unwrap_or_else(|| "new".to_string());
    if !is_abs(&archive) {
        return fail(out, "usage", b"archive must be absolute", 2);
    }
    if !is_abs(&dest) {
        return fail(out, "usage", b"destination must be absolute", 2);
    }
    if !fs::metadata(&archive).map(|m| m.is_file()).unwrap_or(false) {
        return fail(out, "missing", archive.as_bytes(), 3);
    }
    let dest_path = Path::new(&dest);
    if !is_dir(dest_path) {
        return fail(out, "missing", dest.as_bytes(), 3);
    }
    if !can(dest_path, 2) {
        return fail(out, "denied", dest.as_bytes(), 3);
    }
    if find_program("bsdtar").is_none() {
        return fail(out, "no-archiver", b"install libarchive (bsdtar)", 5);
    }
    if mode != "new" && mode != "here" {
        return fail(out, "usage", format!("unknown mode {mode}").as_bytes(), 2);
    }
    let base = base_name(archive.as_bytes()).to_vec();
    let dest_trim = dest
        .as_bytes()
        .strip_suffix(b"/")
        .unwrap_or(dest.as_bytes());
    let target = if mode == "new" {
        let mut stem = strip_archive_ext(&base);
        if stem.is_empty() {
            stem = b"extracted".to_vec();
        }
        let target = unique_target(dest_trim, &stem);
        if fs::create_dir(&target).is_err() {
            return fail(out, "failed", target.as_os_str().as_bytes(), 1);
        }
        target
    } else {
        PathBuf::from(os(dest_trim))
    };
    status.report(0, 0, 0, 1, &base);
    let mut command = quiet("bsdtar");
    command
        .arg("-xf")
        .arg(&archive)
        .arg("-C")
        .arg(&target)
        .arg("--no-same-owner");
    if mode == "here" {
        command.arg("-k");
    }
    command.arg("--").args(args.iter().skip(3));
    let (total, kept) = if mode == "here" {
        kept_files(&archive, &target, args.get(3..).unwrap_or(&[]))
    } else {
        (0, Vec::new())
    };
    unsafe {
        command.pre_exec(|| {
            setsid();
            Ok(())
        });
    }
    let ok = match command.spawn() {
        Ok(child) => watch(child, &target, (0, 0, 1, 1), &base, status),
        Err(_) => false,
    };
    if !ok {
        if mode == "new" {
            let _ = fs::remove_dir(&target);
            if target.is_dir() {
                put(out, "detail partial ", target.as_os_str());
            }
        }
        return fail(out, "failed", archive.as_bytes(), 1);
    }
    for path in &kept {
        put(out, "skip exists ", path.as_os_str());
    }
    put(out, "item ok ", target.as_os_str());
    if kept.is_empty() {
        let _ = writeln!(out, "ok 1 0");
    } else {
        let _ = writeln!(out, "ok {} {}", total - kept.len(), kept.len());
    }
    0
}

fn status_path(text: &OsStr) -> bool {
    let bytes = text.as_bytes();
    bytes.first() == Some(&b'/') && bytes.ends_with(b".status")
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let Some(first) = args.first() else {
        return fail(out, "usage", b"unknown action", 2);
    };
    let mut status = Status { path: None };
    let mut action = first.to_string_lossy().into_owned();
    let mut rest = &args[1..];
    if action == "job" {
        let path = rest.first().cloned().unwrap_or_default();
        if !status_path(&path) {
            let _ = writeln!(out, "error usage");
            return 2;
        }
        status.path = Some(PathBuf::from(path));
        action = rest
            .get(1)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default();
        rest = if rest.len() >= 2 { &rest[2..] } else { &[] };
    }
    match action.as_str() {
        "status" => {
            let file = rest.first().cloned().unwrap_or_default();
            if !status_path(&file) {
                return 2;
            }
            if let Ok(handle) = fs::File::open(&file) {
                let mut raw = Vec::new();
                let _ =
                    std::io::Read::read_to_end(&mut std::io::Read::take(handle, 1 << 20), &mut raw);
                let _ = out.write_all(&raw);
            }
            0
        }
        "check" => check(rest, out),
        "copy" | "move" => transfer(&action, rest, &status, out),
        "trash" => trash(rest, &status, out),
        "delete" => delete(rest, &status, out),
        "rename" => rename(rest, out),
        "mkdir" | "mkfile" => create(&action, rest, out),
        "compress" => compress(rest, &status, out),
        "extract" => extract(rest, &status, out),
        _ => fail(out, "usage", b"unknown action", 2),
    }
}
