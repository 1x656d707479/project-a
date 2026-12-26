use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};

use crate::locale_template::json_string;

const LIMIT: usize = 1 << 20;
const HIDDEN: [&str; 5] = [
    "proton ",
    "proton-",
    "steam linux runtime",
    "steamworks common redistributables",
    "steam runtime",
];

pub fn pairs(text: &str) -> Vec<(String, String)> {
    let chars: Vec<char> = text.chars().collect();
    let mut found = Vec::new();
    let mut i = 0;
    while i < chars.len() {
        match pair_at(&chars, i) {
            Some((key, value, end)) => {
                found.push((key, value));
                i = end;
            }
            None => i += 1,
        }
    }
    found
}

fn quoted(chars: &[char], at: usize, allow_empty: bool) -> Option<(String, usize)> {
    if chars.get(at) != Some(&'"') {
        return None;
    }
    let mut j = at + 1;
    while j < chars.len() && chars[j] != '"' {
        j += 1;
    }
    if j >= chars.len() || (j == at + 1 && !allow_empty) {
        return None;
    }
    Some((chars[at + 1..j].iter().collect(), j + 1))
}

fn pair_at(chars: &[char], i: usize) -> Option<(String, String, usize)> {
    let (key, mut j) = quoted(chars, i, false)?;
    let spaces = j;
    while j < chars.len() && (chars[j].is_whitespace() || ('\u{1c}'..='\u{1f}').contains(&chars[j]))
    {
        j += 1;
    }
    if j == spaces {
        return None;
    }
    let (value, end) = quoted(chars, j, true)?;
    Some((key, value, end))
}

pub fn first(text: &str) -> Vec<(String, String)> {
    let mut data: Vec<(String, String)> = Vec::new();
    for (key, value) in pairs(text) {
        if !data.iter().any(|(k, _)| *k == key) {
            data.push((key, value));
        }
    }
    data
}

fn lookup<'a>(data: &'a [(String, String)], key: &str) -> Option<&'a str> {
    data.iter().find(|(k, _)| k == key).map(|(_, v)| v.as_str())
}

fn read(path: &Path) -> String {
    let Ok(meta) = fs::metadata(path) else {
        return String::new();
    };
    if !meta.is_file() {
        return String::new();
    }
    let Ok(file) = fs::File::open(path) else {
        return String::new();
    };
    let mut raw = Vec::new();
    if file.take((LIMIT * 4) as u64).read_to_end(&mut raw).is_err() {
        return String::new();
    }
    String::from_utf8_lossy(&raw).chars().take(LIMIT).collect()
}

fn real(path: &Path) -> PathBuf {
    fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf())
}

fn roots(home: &str) -> Vec<PathBuf> {
    let mut found: Vec<PathBuf> = Vec::new();
    for candidate in [".local/share/Steam", ".steam/steam"] {
        let path = real(&Path::new(home).join(candidate));
        if path.join("steamapps").is_dir() && !found.contains(&path) {
            found.push(path);
        }
    }
    found
}

fn libraries(root: &Path) -> Vec<PathBuf> {
    let mut paths = vec![root.to_path_buf()];
    let text = read(&root.join("steamapps").join("libraryfolders.vdf"));
    for (key, value) in pairs(&text) {
        let candidate = Path::new(&value);
        if key == "path" && candidate.is_absolute() && candidate.join("steamapps").is_dir() {
            let path = real(candidate);
            if !paths.contains(&path) {
                paths.push(path);
            }
        }
    }
    paths
}

pub fn py_int(text: &str) -> Option<i128> {
    let trimmed = text.trim();
    let (sign, digits) = match trimmed.strip_prefix('-') {
        Some(rest) => (-1, rest),
        None => (1, trimmed.strip_prefix('+').unwrap_or(trimmed)),
    };
    if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    digits.parse::<i128>().ok().map(|n| n * sign)
}

#[derive(Clone, Debug, PartialEq)]
pub struct Game {
    pub id: String,
    pub name: String,
    pub size: i128,
    pub played: i128,
}

pub fn manifest_from(text: &str) -> Option<Game> {
    let data = first(text);
    let appid = lookup(&data, "appid").unwrap_or("");
    let cleaned: String = lookup(&data, "name")
        .unwrap_or("")
        .chars()
        .map(|c| {
            if (c as u32) < 0x20 || c as u32 == 0x7f {
                ' '
            } else {
                c
            }
        })
        .collect();
    let name: String = cleaned.trim().chars().take(200).collect();
    if appid.is_empty()
        || appid.len() > 10
        || !appid.bytes().all(|b| b.is_ascii_digit())
        || name.is_empty()
    {
        return None;
    }
    let lower = name.to_lowercase();
    if lower == "proton" || HIDDEN.iter().any(|p| lower.starts_with(p)) {
        return None;
    }
    let flags = py_int(lookup(&data, "StateFlags").unwrap_or("0"))?;
    let size = py_int(lookup(&data, "SizeOnDisk").unwrap_or("0"))?;
    let played = py_int(lookup(&data, "LastPlayed").unwrap_or("0"))?;
    if flags & 4 == 0 {
        return None;
    }
    Some(Game {
        id: appid.to_string(),
        name,
        size,
        played,
    })
}

pub fn render(games: &[Game]) -> String {
    let rows: Vec<String> = games
        .iter()
        .map(|g| {
            format!(
                "{{\"id\": {}, \"name\": {}, \"size\": {}, \"played\": {}}}",
                json_string(&g.id),
                json_string(&g.name),
                g.size,
                g.played
            )
        })
        .collect();
    format!("[{}]", rows.join(", "))
}

pub fn collect(home: &str) -> Vec<Game> {
    let mut games: Vec<Game> = Vec::new();
    for root in roots(home) {
        for library in libraries(&root) {
            let folder = library.join("steamapps");
            let Ok(entries) = fs::read_dir(&folder) else {
                continue;
            };
            let mut names: Vec<String> = entries
                .filter_map(|e| e.ok())
                .map(|e| e.file_name().to_string_lossy().into_owned())
                .filter(|n| n.starts_with("appmanifest_") && n.ends_with(".acf"))
                .collect();
            names.sort();
            for name in names {
                if let Some(game) = manifest_from(&read(&folder.join(&name))) {
                    match games.iter().position(|g| g.id == game.id) {
                        Some(at) => games[at] = game,
                        None => games.push(game),
                    }
                }
            }
        }
    }
    games.sort_by_key(|g| g.name.to_lowercase());
    games
}

pub fn run_command(out: &mut dyn Write) -> i32 {
    let home = std::env::var("HOME").unwrap_or_default();
    let _ = out.write_all(render(&collect(&home)).as_bytes());
    0
}
