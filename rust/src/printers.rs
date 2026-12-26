use std::ffi::OsString;
use std::io::Write;

use crate::util::{forward_ok, has_program, last_line, run, run_stdin, Options, PLAIN};

pub fn name_ok(name: &str) -> bool {
    !name.is_empty()
        && !name.starts_with('-')
        && name.len() <= 127
        && name
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-')
}

pub fn job_ok(job: &str) -> bool {
    let bytes = job.as_bytes();
    let has_dash_digit = bytes
        .windows(2)
        .any(|w| w[0] == b'-' && w[1].is_ascii_digit());
    has_dash_digit
        && !job.starts_with('-')
        && bytes
            .iter()
            .all(|b| b.is_ascii_alphanumeric() || *b == b'_' || *b == b'-')
}

pub fn parse_printer(line: &str) -> Option<(String, &'static str)> {
    let rest = line.strip_prefix("printer ")?;
    let (name, after) = rest.split_once(' ')?;
    if name.is_empty() {
        return None;
    }
    let phrase = ["is idle", "now printing", "is disabled", "disabled"]
        .into_iter()
        .find(|p| after.starts_with(p))?;
    let state = if phrase.contains("idle") {
        "idle"
    } else if phrase.contains("printing") {
        "printing"
    } else {
        "disabled"
    };
    Some((name.to_string(), state))
}

pub fn parse_job(line: &str) -> String {
    let fields: Vec<&str> = line.split_whitespace().collect();
    let id = fields.first().copied().unwrap_or("");
    let cut = id
        .rfind('-')
        .filter(|&at| at + 1 < id.len() && id[at + 1..].bytes().all(|b| b.is_ascii_digit()))
        .unwrap_or(id.len());
    format!(
        "{id}|{}|{}|{}",
        &id[..cut],
        fields.get(1).copied().unwrap_or(""),
        fields.get(2).copied().unwrap_or("")
    )
}

fn lpstat(args: &[&str]) -> String {
    run("lpstat", args, &PLAIN)
        .map(|f| f.text)
        .unwrap_or_default()
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let action = arg(0);
    if matches!(action.as_str(), "status" | "list" | "jobs") && !has_program("lpstat") {
        let _ = writeln!(out, "error cups");
        return 3;
    }
    match action.as_str() {
        "status" => {
            let running = lpstat(&["-r"]).contains("is running");
            let _ = writeln!(out, "scheduler {}", if running { "yes" } else { "no" });
            0
        }
        "list" => {
            let default = lpstat(&["-d"])
                .lines()
                .find_map(|l| {
                    l.strip_prefix("system default destination: ")
                        .map(str::to_string)
                })
                .unwrap_or_default();
            for line in lpstat(&["-p"]).lines() {
                let Some((name, state)) = parse_printer(line) else {
                    continue;
                };
                let uri = lpstat(&["-v", &name])
                    .lines()
                    .find_map(|l| {
                        let rest = l.strip_prefix("device for ")?;
                        let (_, uri) = rest.split_once(": ")?;
                        Some(uri.to_string())
                    })
                    .unwrap_or_default();
                let is_default = if name == default { "yes" } else { "no" };
                let _ = writeln!(out, "{name}|{state}|{is_default}|{uri}");
            }
            0
        }
        "jobs" => {
            for line in lpstat(&["-o"]).lines() {
                let _ = writeln!(out, "{}", parse_job(line));
            }
            0
        }
        "default" => {
            let name = arg(1);
            if !name_ok(&name) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let ok = run("lpoptions", &["-d", &name], &PLAIN).and_then(|f| f.code) == Some(0);
            let _ = writeln!(out, "{}", if ok { "ok" } else { "error failed" });
            0
        }
        "cancel" => {
            let job = arg(1);
            if !job_ok(&job) {
                let _ = writeln!(out, "error job");
                return 2;
            }
            forward_ok("cancel", &[&job], out)
        }
        "cancel-all" => {
            let name = arg(1);
            if !name_ok(&name) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            forward_ok("cancel", &["-a", &name], out)
        }
        "test" => {
            let name = arg(1);
            if !name_ok(&name) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let date = run("date", &[], &PLAIN)
                .map(|f| f.text.trim_end_matches('\n').to_string())
                .unwrap_or_default();
            let page = format!("Project A test page\n\nPrinter: {name}\nDate: {date}\n");
            let options = Options {
                timeout: None,
                merge: true,
                env: &[],
            };
            let done = run_stdin(
                "lp",
                &["-d", &name, "-t", "Project A test page"],
                &options,
                Some(page.as_bytes()),
            );
            if let Some(done) = done {
                let line = last_line(&done.text);
                if !line.is_empty() {
                    let _ = writeln!(out, "{line}");
                }
            }
            0
        }
        "enable" | "disable" => {
            let name = arg(1);
            if !name_ok(&name) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let program = if action == "enable" {
                "cupsenable"
            } else {
                "cupsdisable"
            };
            forward_ok(program, &[&name], out)
        }
        "remove" => {
            let name = arg(1);
            if !name_ok(&name) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            forward_ok("pkexec", &["lpadmin", "-x", &name], out)
        }
        "start-service" => forward_ok(
            "pkexec",
            &[
                "systemctl",
                "enable",
                "--now",
                "cups.socket",
                "cups.service",
            ],
            out,
        ),
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
