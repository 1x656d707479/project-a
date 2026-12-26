use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::path::Path;

use crate::util::{run, trim_newlines, Options, PLAIN};

pub fn valid_zone(zone: &str) -> bool {
    let mut chars = zone.chars();
    let Some(first) = chars.next() else {
        return false;
    };
    (first.is_ascii_alphanumeric() || first == '_' || first == '+')
        && chars.all(|c| c.is_ascii_alphanumeric() || matches!(c, '_' | '+' | '/' | '-'))
}

pub fn zone_from_link(target: &str) -> String {
    match target.rfind("/zoneinfo/") {
        Some(at) => target[at + "/zoneinfo/".len()..].to_string(),
        None => target.to_string(),
    }
}

fn timedatectl(args: &[&str]) -> String {
    run("timedatectl", args, &PLAIN)
        .map(|f| trim_newlines(&f.text).to_string())
        .unwrap_or_default()
}

fn offset(zone: Option<&str>) -> String {
    let env_value;
    let envs: Vec<(&str, &str)> = match zone {
        Some(z) => {
            env_value = z.to_string();
            vec![("TZ", env_value.as_str())]
        }
        None => Vec::new(),
    };
    let options = Options {
        timeout: None,
        merge: false,
        env: &envs,
    };
    run("date", &["+%z"], &options)
        .map(|f| trim_newlines(&f.text).to_string())
        .unwrap_or_default()
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_else(|| "show".to_string());
    match action.as_str() {
        "show" => {
            let mut zone = timedatectl(&["show", "-p", "Timezone", "--value"]);
            if zone.is_empty() {
                zone = fs::read_link("/etc/localtime")
                    .map(|t| zone_from_link(&t.to_string_lossy()))
                    .unwrap_or_default();
            }
            let _ = writeln!(out, "zone {zone}");
            let _ = writeln!(out, "offset {}", offset(None));
            let _ = writeln!(
                out,
                "ntp {}",
                timedatectl(&["show", "-p", "NTP", "--value"])
            );
            0
        }
        "list" => {
            let text = run("timedatectl", &["list-timezones"], &PLAIN)
                .map(|f| f.text)
                .unwrap_or_default();
            let _ = out.write_all(text.as_bytes());
            0
        }
        "offsets" => {
            for zone in args.iter().skip(1) {
                let zone = zone.to_string_lossy().into_owned();
                if zone.starts_with('/') || zone.contains("//") || !valid_zone(&zone) {
                    continue;
                }
                if !Path::new("/usr/share/zoneinfo").join(&zone).is_file() {
                    continue;
                }
                let _ = writeln!(out, "{zone} {}", offset(Some(&zone)));
            }
            0
        }
        "set" => {
            let zone = arg(1);
            if !valid_zone(&zone) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let known = run("timedatectl", &["list-timezones"], &PLAIN)
                .map(|f| f.text.lines().any(|l| l == zone))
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
            let ok = run("timedatectl", &["set-timezone", &zone], &options)
                .map(|f| f.code == Some(0))
                .unwrap_or(false);
            if ok {
                let _ = writeln!(out, "ok zone {zone}");
            } else {
                let _ = writeln!(out, "error set");
            }
            0
        }
        "set-ntp" => {
            let word = arg(1);
            let value = match word.as_str() {
                "yes" => "true",
                "no" => "false",
                _ => {
                    let _ = writeln!(out, "error usage");
                    return 2;
                }
            };
            let options = Options {
                timeout: Some(180),
                merge: false,
                env: &[],
            };
            let ok = run("timedatectl", &["set-ntp", value], &options)
                .map(|f| f.code == Some(0))
                .unwrap_or(false);
            if ok {
                let _ = writeln!(out, "ok ntp {word}");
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
