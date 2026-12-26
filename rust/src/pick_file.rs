use std::ffi::OsString;
use std::io::Write;
use std::process::{Command, Stdio};

use crate::util::has_program;

pub struct Dialog {
    pub program: &'static str,
    pub args: Vec<String>,
}

pub fn first_dialog(
    have: &dyn Fn(&str) -> bool,
    build: &dyn Fn(&str) -> Vec<String>,
) -> Option<Dialog> {
    ["zenity", "kdialog", "yad", "qarma"]
        .into_iter()
        .find(|name| have(name))
        .map(|program| Dialog {
            program,
            args: build(program),
        })
}

pub fn theme_args(program: &str, mode: &str, dir: &str, name: &str, title: &str) -> Vec<String> {
    let save = mode == "save";
    match program {
        "kdialog" => {
            if save {
                vec![
                    "--getsavefilename".into(),
                    format!("{dir}/{name}"),
                    format!("*.json|{title}"),
                ]
            } else {
                vec![
                    "--getopenfilename".into(),
                    dir.into(),
                    format!("*.json|{title}"),
                ]
            }
        }
        other => {
            let mut list: Vec<String> = Vec::new();
            if other == "yad" {
                list.push("--file".into());
            } else {
                list.push("--file-selection".into());
            }
            if save {
                list.push("--save".into());
                list.push("--confirm-overwrite".into());
                list.push(format!("--title={title}"));
                list.push(format!("--filename={dir}/{name}"));
            } else {
                list.push(format!("--title={title}"));
                list.push(format!("--filename={dir}/"));
                list.push(format!("--file-filter={title} | *.json"));
            }
            list
        }
    }
}

pub fn wallpaper_args(program: &str, dir: &str, patterns: &str) -> Vec<String> {
    files_args(program, dir, patterns, "Wallpaper")
}

pub fn files_args(program: &str, dir: &str, patterns: &str, title: &str) -> Vec<String> {
    match program {
        "kdialog" => vec![
            "--getopenfilename".into(),
            dir.into(),
            format!("{patterns}|{title}"),
        ],
        other => {
            let first = if other == "yad" {
                "--file"
            } else {
                "--file-selection"
            };
            vec![
                first.into(),
                format!("--title={title}"),
                format!("--filename={dir}/"),
                format!("--file-filter={title} | {patterns}"),
            ]
        }
    }
}

fn show(dialog: Option<Dialog>, out: &mut dyn Write) -> i32 {
    let Some(dialog) = dialog else {
        return 2;
    };
    let done = Command::new(dialog.program)
        .args(&dialog.args)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output();
    let Ok(done) = done else {
        return 1;
    };
    let chosen = String::from_utf8_lossy(&done.stdout)
        .trim_end_matches('\n')
        .to_string();
    if done.status.success() && !chosen.is_empty() {
        let _ = writeln!(out, "{chosen}");
        return 0;
    }
    1
}

pub fn run_theme(args: &[OsString], out: &mut dyn Write) -> i32 {
    let text = |i: usize| args.get(i).map(|a| a.to_string_lossy().into_owned());
    let mode = text(0).unwrap_or_else(|| "open".into());
    let mut name = text(1).unwrap_or_else(|| "theme.json".into());
    let title = text(2).unwrap_or_else(|| "Theme".into());
    if mode != "open" && mode != "save" {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    if name.is_empty() || name.contains('/') {
        name = "theme.json".into();
    }
    let dir = std::env::var("HOME").unwrap_or_else(|_| "/".into());
    let dialog = first_dialog(&|n| has_program(n), &|p| {
        theme_args(p, &mode, &dir, &name, &title)
    });
    show(dialog, out)
}

pub fn run_wallpaper(args: &[OsString], out: &mut dyn Write) -> i32 {
    let home = std::env::var("HOME").unwrap_or_default();
    let mut dir = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .filter(|d| !d.is_empty())
        .unwrap_or_else(|| format!("{home}/Pictures"));
    let patterns = args
        .get(1)
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let title = args
        .get(2)
        .map(|a| a.to_string_lossy().into_owned())
        .filter(|t| !t.is_empty())
        .unwrap_or_else(|| "Wallpaper".into());
    if !std::path::Path::new(&dir).is_dir() {
        dir = home;
    }
    let dialog = first_dialog(&|n| has_program(n), &|p| {
        files_args(p, &dir, &patterns, &title)
    });
    show(dialog, out)
}
