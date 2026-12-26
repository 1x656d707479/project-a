use std::fs;
use std::io::Write;
use std::os::unix::ffi::OsStrExt;
use std::path::Path;

pub fn clean_name(raw: &[u8]) -> String {
    let kept: Vec<u8> = raw
        .iter()
        .copied()
        .filter(|b| *b >= 0x20 && *b != b'|')
        .collect();
    String::from_utf8_lossy(&kept).into_owned()
}

pub fn skipped(comm: &str) -> bool {
    comm.is_empty() || comm.starts_with("pipewire") || comm.starts_with("wireplumber")
}

pub fn has_video_device(dev: &Path) -> bool {
    fs::read_dir(dev)
        .map(|entries| {
            entries
                .filter_map(|e| e.ok())
                .any(|e| e.file_name().as_bytes().starts_with(b"video"))
        })
        .unwrap_or(false)
}

pub fn users(dev: &Path, proc_root: &Path) -> Vec<String> {
    if !has_video_device(dev) {
        return Vec::new();
    }
    let mut lines = Vec::new();
    let Ok(entries) = fs::read_dir(proc_root) else {
        return lines;
    };
    for entry in entries.filter_map(|e| e.ok()) {
        let name = entry.file_name().to_string_lossy().into_owned();
        if name.is_empty() || !name.bytes().all(|b| b.is_ascii_digit()) {
            continue;
        }
        let Ok(fds) = fs::read_dir(entry.path().join("fd")) else {
            continue;
        };
        let uses_camera = fds.filter_map(|f| f.ok()).any(|fd| {
            fs::read_link(fd.path())
                .map(|target| target.as_os_str().as_bytes().starts_with(b"/dev/video"))
                .unwrap_or(false)
        });
        if !uses_camera {
            continue;
        }
        let comm = fs::read(entry.path().join("comm"))
            .map(|raw| clean_name(&raw))
            .unwrap_or_default();
        if skipped(&comm) {
            continue;
        }
        lines.push(format!("{name}|{comm}"));
    }
    lines.sort();
    lines.dedup();
    lines
}

pub fn run(out: &mut dyn Write) -> i32 {
    for line in users(Path::new("/dev"), Path::new("/proc")) {
        let _ = writeln!(out, "{line}");
    }
    0
}
