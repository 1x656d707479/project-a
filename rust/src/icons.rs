use std::collections::{BTreeSet, HashMap, HashSet};
use std::ffi::{OsStr, OsString};
use std::fs;
use std::io::Write;
use std::os::unix::ffi::{OsStrExt, OsStringExt};
use std::path::{Path, PathBuf};

use crate::util::{has_program, run, Options};

const SIZES: [&str; 14] = [
    "scalable", "512x512", "256x256", "192x192", "128x128", "96x96", "72x72", "64x64", "48x48",
    "36x36", "32x32", "24x24", "22x22", "16x16",
];

struct Env {
    home: PathBuf,
    data_home: PathBuf,
    data_dirs: Vec<PathBuf>,
}

impl Env {
    fn load() -> Env {
        let home = PathBuf::from(std::env::var_os("HOME").unwrap_or_default());
        let data_home = match std::env::var_os("XDG_DATA_HOME") {
            Some(v) if !v.is_empty() => PathBuf::from(v),
            _ => home.join(".local/share"),
        };
        let raw = match std::env::var_os("XDG_DATA_DIRS") {
            Some(v) if !v.is_empty() => v,
            _ => OsString::from("/usr/local/share:/usr/share"),
        };
        let data_dirs = raw
            .as_bytes()
            .split(|b| *b == b':')
            .map(|p| PathBuf::from(OsString::from_vec(p.to_vec())))
            .filter(|p| p.is_absolute())
            .collect();
        Env {
            home,
            data_home,
            data_dirs,
        }
    }

    fn icon_bases(&self) -> Vec<PathBuf> {
        let mut bases = vec![self.data_home.join("icons"), self.home.join(".icons")];
        for dir in &self.data_dirs {
            bases.push(dir.join("icons"));
        }
        bases
            .into_iter()
            .filter(|b| b.is_absolute() && b.is_dir())
            .collect()
    }

    fn theme_dirs(&self, theme: &OsStr) -> Vec<PathBuf> {
        let mut dirs = vec![self.data_home.join("icons").join(theme)];
        for base in &self.data_dirs {
            dirs.push(base.join("icons").join(theme));
        }
        dirs.push(self.home.join(".icons").join(theme));
        dirs
    }
}

fn setting_value(text: &str) -> Option<String> {
    for line in text.lines() {
        let rest = line.trim_start();
        if let Some(rest) = rest.strip_prefix("gtk-icon-theme-name") {
            let rest = rest.trim_start();
            if let Some(value) = rest.strip_prefix('=') {
                let value = value.trim_start();
                if !value.is_empty() {
                    return Some(value.to_string());
                }
                return None;
            }
        }
    }
    None
}

pub fn current_theme(env_theme: Option<&str>, gsettings: Option<&str>, ini: &[String]) -> String {
    if let Some(theme) = env_theme.filter(|t| !t.is_empty()) {
        return theme.to_string();
    }
    if let Some(raw) = gsettings {
        let theme: String = raw.trim_end_matches('\n').replace('\'', "");
        if !theme.is_empty() {
            return theme;
        }
    }
    for text in ini {
        if let Some(value) = setting_value(text) {
            return value;
        }
    }
    "hicolor".to_string()
}

fn icon_theme(env: &Env) -> String {
    let from_env = std::env::var("GTK_ICON_THEME").ok();
    if from_env.as_deref().is_some_and(|t| !t.is_empty()) {
        return from_env.unwrap_or_default();
    }
    let gsettings = if has_program("gsettings") {
        let options = Options {
            timeout: Some(3),
            merge: false,
            env: &[],
        };
        run(
            "gsettings",
            &["get", "org.gnome.desktop.interface", "icon-theme"],
            &options,
        )
        .filter(|d| d.code == Some(0))
        .map(|d| d.text)
    } else {
        None
    };
    let mut ini = Vec::new();
    for name in ["gtk-4.0", "gtk-3.0"] {
        if let Ok(text) =
            fs::read_to_string(env.home.join(".config").join(name).join("settings.ini"))
        {
            ini.push(text);
        }
    }
    current_theme(None, gsettings.as_deref(), &ini)
}

fn inherits_of(index: &Path) -> Option<String> {
    let text = fs::read_to_string(index).ok()?;
    for line in text.lines() {
        if let Some(rest) = line.strip_prefix("Inherits") {
            let rest = rest.trim_start();
            if let Some(value) = rest.strip_prefix('=') {
                let value = value.trim_start();
                if !value.is_empty() {
                    return Some(value.to_string());
                }
            }
        }
    }
    None
}

fn collect_roots(env: &Env, theme: &OsStr, seen: &mut HashSet<OsString>, roots: &mut Vec<PathBuf>) {
    let bytes = theme.as_bytes();
    if bytes.is_empty() || bytes.contains(&b'/') || bytes == b".." || bytes == b"." {
        return;
    }
    if !seen.insert(theme.to_os_string()) {
        return;
    }
    let mut inherits: Option<String> = None;
    for base in env.theme_dirs(theme) {
        if !base.is_absolute() || !base.is_dir() {
            continue;
        }
        roots.push(base.clone());
        if inherits.is_none() {
            inherits = inherits_of(&base.join("index.theme"));
        }
    }
    if let Some(list) = inherits {
        for parent in list.split(',') {
            let parent = parent.trim();
            if !parent.is_empty() {
                collect_roots(env, OsStr::new(parent), seen, roots);
            }
        }
    }
}

fn walk(dir: &Path, files: &mut Vec<PathBuf>) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        let Ok(meta) = fs::symlink_metadata(&path) else {
            continue;
        };
        if meta.is_dir() {
            walk(&path, files);
        } else if meta.is_file() {
            files.push(path);
        }
    }
}

fn split_ext(base: &[u8]) -> (Vec<u8>, u32) {
    for (ext, penalty) in [(&b".svg"[..], 0), (&b".png"[..], 1), (&b".xpm"[..], 2)] {
        if base.ends_with(ext) {
            return (base[..base.len() - ext.len()].to_vec(), penalty);
        }
    }
    (base.to_vec(), 3)
}

fn size_penalty(path: &[u8]) -> u32 {
    for (i, size) in SIZES.iter().enumerate() {
        let needle = format!("/{size}/");
        if path.windows(needle.len()).any(|w| w == needle.as_bytes()) {
            return i as u32;
        }
    }
    20
}

fn build_map(env: &Env, wanted: &BTreeSet<Vec<u8>>, theme: &OsStr) -> HashMap<Vec<u8>, Vec<u8>> {
    let mut seen = HashSet::new();
    let mut roots = Vec::new();
    collect_roots(env, theme, &mut seen, &mut roots);
    if theme != OsStr::new("hicolor") {
        collect_roots(env, OsStr::new("hicolor"), &mut seen, &mut roots);
    }
    let mut best: HashMap<Vec<u8>, (u64, Vec<u8>)> = HashMap::new();
    for (priority, root) in roots.iter().enumerate() {
        let is_link = fs::symlink_metadata(root)
            .map(|m| m.file_type().is_symlink())
            .unwrap_or(true);
        if is_link {
            continue;
        }
        let mut files = Vec::new();
        walk(root, &mut files);
        for path in files {
            let bytes = path.as_os_str().as_bytes();
            let base = match bytes.iter().rposition(|b| *b == b'/') {
                Some(i) => &bytes[i + 1..],
                None => bytes,
            };
            let (stem, ext_penalty) = split_ext(base);
            if ext_penalty == 3 {
                continue;
            }
            let key = if wanted.contains(&stem) {
                stem
            } else if wanted.contains(base) {
                base.to_vec()
            } else {
                continue;
            };
            let score = priority as u64 * 1000
                + u64::from(size_penalty(bytes)) * 10
                + u64::from(ext_penalty);
            let better = best.get(&key).is_none_or(|(old, _)| score < *old);
            if better {
                best.insert(key, (score, bytes.to_vec()));
            }
        }
    }
    best.into_iter().map(|(k, (_, p))| (k, p)).collect()
}

fn names(args: &[OsString], out: &mut dyn Write) -> i32 {
    if args.is_empty() {
        return 2;
    }
    let mut wanted = BTreeSet::new();
    for name in args {
        let bytes = name.as_bytes();
        if bytes.is_empty()
            || bytes.starts_with(b"/")
            || bytes.starts_with(b"file://")
            || bytes.iter().any(|b| *b == b'\n' || *b == b'\t')
        {
            continue;
        }
        wanted.insert(bytes.to_vec());
    }
    if wanted.is_empty() {
        return 0;
    }
    let env = Env::load();
    let theme = icon_theme(&env);
    let map = build_map(&env, &wanted, OsStr::new(&theme));
    for name in &wanted {
        let (stem, _) = split_ext(name);
        let path = map.get(name).or_else(|| map.get(&stem));
        if let Some(path) = path.filter(|p| !p.contains(&b'\n')) {
            let mut line = name.clone();
            line.extend_from_slice(b"|||");
            line.extend_from_slice(path);
            line.push(b'\n');
            let _ = out.write_all(&line);
        }
    }
    0
}

fn themes(follow_only: bool, out: &mut dyn Write) -> i32 {
    let env = Env::load();
    let mut found: BTreeSet<Vec<u8>> = BTreeSet::new();
    for base in env.icon_bases() {
        let Ok(entries) = fs::read_dir(&base) else {
            continue;
        };
        for entry in entries.flatten() {
            let name = entry.file_name();
            if name.as_bytes().first() == Some(&b'.') {
                continue;
            }
            let dir = entry.path();
            if !dir.is_dir() {
                continue;
            }
            let Ok(text) = fs::read(dir.join("index.theme")) else {
                continue;
            };
            let text = String::from_utf8_lossy(&text);
            let matched = text.lines().any(|line| {
                if follow_only {
                    let lower = line.to_ascii_lowercase();
                    lower
                        .strip_prefix("followscolorscheme")
                        .map(|r| r.trim_start())
                        .and_then(|r| r.strip_prefix('='))
                        .is_some_and(|r| r.trim_start().starts_with("true"))
                } else {
                    line.strip_prefix("Directories")
                        .map(|r| r.trim_start())
                        .is_some_and(|r| r.starts_with('='))
                }
            });
            if matched && !name.as_bytes().contains(&b'\n') {
                found.insert(name.as_bytes().to_vec());
            }
        }
    }
    for name in found {
        let _ = out.write_all(&name);
        let _ = out.write_all(b"\n");
    }
    0
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let Some(mode) = args.first() else {
        return 2;
    };
    match mode.to_string_lossy().as_ref() {
        "themes" => themes(false, out),
        "mono" => themes(true, out),
        "current" => {
            let env = Env::load();
            let _ = writeln!(out, "{}", icon_theme(&env));
            0
        }
        "names" => names(&args[1..], out),
        _ => 2,
    }
}
