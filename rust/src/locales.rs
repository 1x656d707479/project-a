use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};

use crate::locale_template::template_text;
use crate::util::{has_program, run, Options, PLAIN};

const LIMIT: u64 = 4_194_304;

pub fn valid_code(text: &str) -> bool {
    let bytes = text.as_bytes();
    let letters = bytes.iter().take_while(|b| b.is_ascii_alphabetic()).count();
    if !(2..=3).contains(&letters) {
        return false;
    }
    let rest = &bytes[letters..];
    if rest.is_empty() {
        return true;
    }
    (rest[0] == b'_' || rest[0] == b'-')
        && (2..=9).contains(&rest.len())
        && rest[1..].iter().all(|b| b.is_ascii_alphanumeric())
}

pub fn valid_locale_name(text: &str) -> bool {
    !text.is_empty()
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'.' | b'@' | b'-'))
}

pub fn parse_supported(text: &str) -> Vec<String> {
    text.lines()
        .filter(|line| line.ends_with(" UTF-8"))
        .filter_map(|line| line.split_whitespace().next())
        .filter(|name| valid_locale_name(name))
        .map(str::to_string)
        .collect()
}

pub fn parse_system_locale(status: &str) -> String {
    for line in status.lines() {
        let trimmed = line.trim_start_matches(' ');
        if let Some(rest) = trimmed.strip_prefix("System Locale: LANG=") {
            return rest.to_string();
        }
    }
    String::new()
}

fn base_dir() -> PathBuf {
    let data = match std::env::var("XDG_DATA_HOME") {
        Ok(v) if !v.is_empty() => PathBuf::from(v),
        _ => PathBuf::from(std::env::var("HOME").unwrap_or_default()).join(".local/share"),
    };
    data.join("project-a").join("locales")
}

fn readable(path: &str) -> bool {
    let p = Path::new(path);
    p.is_file() && p.metadata().map(|m| m.len() <= LIMIT).unwrap_or(false)
}

fn localectl(args: &[&str]) -> Option<crate::util::Finished> {
    run("localectl", args, &PLAIN)
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let arg = |i: usize| text.get(i).cloned().unwrap_or_default();
    let base = base_dir();
    let action = if text.is_empty() {
        "dump".to_string()
    } else {
        arg(0)
    };
    match action.as_str() {
        "dir" => {
            let _ = fs::create_dir_all(&base);
            let _ = writeln!(out, "{}", base.display());
            0
        }
        "dump" => {
            let mut names: Vec<String> = fs::read_dir(&base)
                .map(|d| {
                    d.filter_map(|e| e.ok())
                        .map(|e| e.file_name().to_string_lossy().into_owned())
                        .filter(|n| n.ends_with(".json") && !n.starts_with('.'))
                        .collect()
                })
                .unwrap_or_default();
            names.sort();
            for name in names {
                let path = base.join(&name);
                if !path.is_file() {
                    continue;
                }
                if let Ok(raw) = fs::read(&path) {
                    let kept: Vec<u8> = raw
                        .into_iter()
                        .filter(|b| *b != b'\n' && *b != b'\r')
                        .collect();
                    let _ = out.write_all(&kept);
                    let _ = out.write_all(b"\n");
                }
            }
            0
        }
        "read" => {
            let src = arg(1);
            if !readable(&src) {
                let _ = writeln!(out, "error file");
                return 2;
            }
            match fs::read(&src) {
                Ok(raw) => {
                    let _ = out.write_all(&raw);
                    0
                }
                Err(_) => 1,
            }
        }
        "install" => {
            let src = arg(1);
            let code = arg(2);
            if !valid_code(&code) || code == "ru" || code == "en" {
                let _ = writeln!(out, "error code");
                return 2;
            }
            if !readable(&src) {
                let _ = writeln!(out, "error file");
                return 2;
            }
            let _ = fs::create_dir_all(&base);
            if fs::copy(&src, base.join(format!("{code}.json"))).is_ok() {
                let _ = writeln!(out, "ok install {code}");
            } else {
                let _ = writeln!(out, "error copy");
            }
            0
        }
        "remove" => {
            let code = arg(1);
            if !valid_code(&code) {
                let _ = writeln!(out, "error code");
                return 2;
            }
            let _ = fs::remove_file(base.join(format!("{code}.json")));
            let _ = writeln!(out, "ok remove {code}");
            0
        }
        "template" => {
            let root = arg(1);
            if root.is_empty() || !Path::new(&root).is_dir() {
                let _ = writeln!(out, "error template");
                return 0;
            }
            let _ = fs::create_dir_all(&base);
            let part = base.join("template.json.part");
            let target = base.join("template.json");
            let body = template_text(Path::new(&root), &[], false);
            if !root.is_empty()
                && Path::new(&root).is_dir()
                && fs::write(&part, body).is_ok()
                && fs::rename(&part, &target).is_ok()
            {
                let _ = writeln!(out, "ok template {}", target.display());
            } else {
                let _ = fs::remove_file(&part);
                let _ = writeln!(out, "error template");
            }
            0
        }
        "system-show" => {
            let mut locale = localectl(&["status"])
                .map(|f| parse_system_locale(&f.text))
                .unwrap_or_default();
            if locale.is_empty() {
                locale = std::env::var("LANG").unwrap_or_default();
            }
            let _ = writeln!(out, "locale {locale}");
            0
        }
        "system-list" => match localectl(&["list-locales"]) {
            Some(done) => {
                let _ = out.write_all(done.text.as_bytes());
                done.code.unwrap_or(1)
            }
            None => 127,
        },
        "system-available" => {
            let list = match std::env::var("PA_I18N_SUPPORTED") {
                Ok(v) if !v.is_empty() => v,
                _ => "/usr/share/i18n/SUPPORTED".to_string(),
            };
            if let Ok(raw) = fs::read(&list) {
                for name in parse_supported(&String::from_utf8_lossy(&raw)) {
                    let _ = writeln!(out, "{name}");
                }
            }
            0
        }
        "system-set" => {
            let locale = arg(1);
            if !valid_locale_name(&locale) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let known = localectl(&["list-locales"])
                .map(|f| f.text.lines().any(|l| l == locale))
                .unwrap_or(false);
            if !known {
                let _ = writeln!(out, "error unknown");
                return 2;
            }
            let options = Options {
                timeout: Some(180),
                merge: false,
                env: &[],
            };
            let value = format!("LANG={locale}");
            let done = has_program("localectl")
                && run("localectl", &["set-locale", &value], &options).and_then(|f| f.code)
                    == Some(0);
            if done {
                let _ = writeln!(out, "ok locale {locale}");
            } else {
                let _ = writeln!(out, "error set");
            }
            0
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}

pub fn run_template(args: &[OsString], out: &mut dyn Write) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let Some(root) = text.first() else {
        return 2;
    };
    let skipped: Vec<String> = text[1..]
        .iter()
        .filter(|a| !a.starts_with("--"))
        .cloned()
        .collect();
    let russian = text[1..].iter().any(|a| a == "--ru");
    let body = template_text(Path::new(root), &skipped, russian);
    let _ = out.write_all(body.as_bytes());
    0
}
