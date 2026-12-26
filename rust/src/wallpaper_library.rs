use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::Path;

use crate::clipboard::sha256_file;

const EXTENSIONS: [&str; 17] = [
    "png", "jpg", "jpeg", "webp", "bmp", "tif", "tiff", "avif", "jxl", "gif", "apng", "mp4",
    "webm", "mkv", "mov", "avi", "m4v",
];

pub fn valid_id(text: &str) -> bool {
    text.len() == 16
        && text
            .bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

pub fn extension_of(name: &str) -> String {
    match name.rfind('.') {
        Some(i) => name[i + 1..].to_lowercase(),
        None => String::new(),
    }
}

pub fn supported(ext: &str) -> bool {
    !ext.is_empty() && EXTENSIONS.contains(&ext)
}

fn sorted_files(dir: &Path, keep: &dyn Fn(&str) -> bool) -> Vec<String> {
    let Ok(entries) = fs::read_dir(dir) else {
        return Vec::new();
    };
    let mut names: Vec<String> = entries
        .flatten()
        .filter_map(|entry| {
            let name = entry.file_name().to_string_lossy().into_owned();
            if name.starts_with('.') || !keep(&name) {
                return None;
            }
            let regular = fs::metadata(entry.path())
                .map(|m| m.is_file())
                .unwrap_or(false);
            regular.then_some(name)
        })
        .collect();
    names.sort();
    names
}

fn import(lib: &Path, src: &str, out: &mut dyn Write) -> i32 {
    if src.is_empty() {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    let source = Path::new(src);
    if !fs::metadata(source).map(|m| m.is_file()).unwrap_or(false) {
        let _ = writeln!(out, "error missing\ndetail {src}");
        return 3;
    }
    if fs::File::open(source).is_err() {
        let _ = writeln!(out, "error unreadable\ndetail {src}");
        return 3;
    }
    let name = src.rsplit('/').next().unwrap_or(src);
    let ext = extension_of(name);
    if !supported(&ext) {
        let _ = writeln!(out, "error unsupported");
        return 6;
    }
    let Some(sum) = sha256_file(source).map(|h| h[..16].to_string()) else {
        let _ = writeln!(out, "error hash");
        return 7;
    };
    let files = lib.join("files");
    let thumbs = lib.join("thumbs");
    if fs::create_dir_all(&files).is_err() || fs::create_dir_all(&thumbs).is_err() {
        let _ = writeln!(out, "error storage\ndetail {}", lib.display());
        return 1;
    }
    let prefix = format!("{sum}.");
    if let Some(existing) =
        sorted_files(&files, &|n| n.starts_with(&prefix) && !n.contains(".tmp.")).first()
    {
        let _ = writeln!(out, "exists {sum} {}", files.join(existing).display());
        return 0;
    }
    for stale in sorted_files(&files, &|n| n.starts_with(&prefix) && n.contains(".tmp.")) {
        let _ = fs::remove_file(files.join(stale));
    }
    let dest = files.join(format!("{sum}.{ext}"));
    let temp = files.join(format!("{sum}.{ext}.tmp.{}", std::process::id()));
    if fs::copy(source, &temp).is_ok() && fs::rename(&temp, &dest).is_ok() {
        let _ = writeln!(out, "added {sum} {}", dest.display());
        return 0;
    }
    let _ = fs::remove_file(&temp);
    let _ = writeln!(out, "error copy");
    1
}

fn scan(lib: &Path, out: &mut dyn Write) -> i32 {
    for name in sorted_files(&lib.join("files"), &|n| !n.contains(".tmp.")) {
        let _ = writeln!(out, "F {name}");
    }
    for name in sorted_files(&lib.join("thumbs"), &|_| true) {
        let _ = writeln!(out, "T {name}");
    }
    0
}

fn delete(lib: &Path, id: &str, out: &mut dyn Write) -> i32 {
    if !valid_id(id) {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    let prefix = format!("{id}.");
    for sub in ["files", "thumbs"] {
        let dir = lib.join(sub);
        let Ok(entries) = fs::read_dir(&dir) else {
            continue;
        };
        for entry in entries.flatten() {
            let name = entry.file_name().to_string_lossy().into_owned();
            if name.starts_with(&prefix) && !entry.path().is_dir() {
                let _ = fs::remove_file(entry.path());
            }
        }
    }
    let _ = writeln!(out, "deleted {id}");
    0
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let lib = arg(1);
    if lib.is_empty() {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    let lib = Path::new(&lib);
    match arg(0).as_str() {
        "import" => import(lib, &arg(2), out),
        "scan" => scan(lib, out),
        "delete" => delete(lib, &arg(2), out),
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
