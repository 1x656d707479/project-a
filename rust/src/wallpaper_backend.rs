use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::process::{Command, Stdio};
use std::thread::sleep;
use std::time::Duration;

use crate::util::{capture, has_program};

const ENGINE: &str = "linux-wallpaper";
const SIGTERM: i32 = 15;
const SIGCONT: i32 = 18;

extern "C" {
    fn kill(pid: i32, signal: i32) -> i32;
}

pub struct Settings {
    pub fill: String,
    pub color: String,
    pub sound: bool,
    pub looping: bool,
    pub autopause: bool,
    pub fps: u32,
}

pub fn normalize(
    fill: &str,
    color: &str,
    sound: &str,
    looping: &str,
    autopause: &str,
    fps: &str,
) -> Settings {
    let fill = match fill {
        "fill" | "fit" | "stretch" | "center" => fill,
        _ => "fill",
    };
    let hex = color.len() == 6 && color.bytes().all(|b| b.is_ascii_hexdigit());
    Settings {
        fill: fill.to_string(),
        color: if hex {
            color.to_string()
        } else {
            "000000".to_string()
        },
        sound: sound == "1",
        looping: looping != "0",
        autopause: autopause != "0",
        fps: if fps == "30" { 30 } else { 60 },
    }
}

pub fn pids_named(name: &str) -> Vec<i32> {
    let Ok(entries) = fs::read_dir("/proc") else {
        return Vec::new();
    };
    let mut found: Vec<i32> = entries
        .flatten()
        .filter_map(|entry| {
            let pid = entry.file_name().to_string_lossy().parse::<i32>().ok()?;
            let comm = fs::read_to_string(format!("/proc/{pid}/comm")).ok()?;
            (comm.trim_end_matches('\n') == name).then_some(pid)
        })
        .collect();
    found.sort();
    found
}

fn signal(pid: i32, number: i32) {
    if pid > 1 {
        unsafe {
            kill(pid, number);
        }
    }
}

fn stop_named(name: &str) {
    for pid in pids_named(name) {
        signal(pid, SIGCONT);
    }
    for pid in pids_named(name) {
        signal(pid, SIGTERM);
    }
}

fn stop_pids(pids: &[i32]) {
    for pid in pids {
        signal(*pid, SIGCONT);
        signal(*pid, SIGTERM);
    }
}

fn running(name: &str) -> bool {
    !pids_named(name).is_empty()
}

fn detached(program: &str, args: &[String]) -> bool {
    Command::new("setsid")
        .arg("-f")
        .arg(program)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn quiet(program: &str, args: &[String]) -> bool {
    Command::new(program)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn pause(seconds: f64) {
    sleep(Duration::from_secs_f64(seconds));
}

fn stop_video() {
    stop_named("mpvpaper");
    stop_named(ENGINE);
}

pub fn swww_arguments(src: &str, settings: &Settings) -> Vec<String> {
    let resize = match settings.fill.as_str() {
        "fit" => "fit",
        "stretch" => "stretch",
        "center" => "no",
        _ => "crop",
    };
    [
        "img",
        src,
        "--resize",
        resize,
        "--fill-color",
        &format!("{}ff", settings.color),
        "--transition-type",
        "fade",
        "--transition-duration",
        "0.6",
    ]
    .iter()
    .map(|s| s.to_string())
    .collect()
}

fn use_hyprpaper(src: &str) -> bool {
    if src.contains(',') {
        return false;
    }
    let _ = capture("hyprctl", &["hyprpaper", "preload", src]);
    let target = format!(",{src}");
    let Ok(done) = Command::new("hyprctl")
        .args(["hyprpaper", "wallpaper", &target])
        .stdin(Stdio::null())
        .output()
    else {
        return false;
    };
    let mut reply = String::from_utf8_lossy(&done.stdout).into_owned();
    reply.push_str(&String::from_utf8_lossy(&done.stderr));
    reply.trim_end_matches('\n') == "ok"
}

fn use_swaybg(src: &str, settings: &Settings) -> bool {
    let old = pids_named("swaybg");
    let args = vec![
        "-m".to_string(),
        settings.fill.clone(),
        "-c".to_string(),
        format!("#{}", settings.color),
        "-i".to_string(),
        src.to_string(),
    ];
    if !detached("swaybg", &args) {
        return false;
    }
    pause(0.3);
    for pid in old {
        signal(pid, SIGTERM);
    }
    true
}

fn fail(out: &mut dyn Write, text: &str, code: i32) -> i32 {
    let _ = writeln!(out, "error {text}");
    code
}

fn set_static(src: &str, settings: &Settings, out: &mut dyn Write) -> i32 {
    for tool in ["awww", "swww"] {
        if has_program(tool)
            && running(&format!("{tool}-daemon"))
            && quiet(tool, &swww_arguments(src, settings))
        {
            stop_video();
            let _ = writeln!(out, "ok {tool}");
            return 0;
        }
    }
    if has_program("hyprctl") && running("hyprpaper") && use_hyprpaper(src) {
        stop_video();
        let _ = writeln!(out, "ok hyprpaper");
        return 0;
    }
    if has_program("swaybg") && running("swaybg") && use_swaybg(src, settings) {
        stop_video();
        let _ = writeln!(out, "ok swaybg");
        return 0;
    }
    for tool in ["awww", "swww"] {
        let daemon = format!("{tool}-daemon");
        if has_program(tool) && has_program(&daemon) {
            detached(&daemon, &[]);
            pause(1.0);
            if quiet(tool, &swww_arguments(src, settings)) {
                stop_video();
                let _ = writeln!(out, "ok {tool}");
                return 0;
            }
        }
    }
    if has_program("swaybg") && use_swaybg(src, settings) {
        stop_video();
        let _ = writeln!(out, "ok swaybg");
        return 0;
    }
    fail(out, "no-tool", 5)
}

pub fn video_options(settings: &Settings) -> String {
    let extra = match settings.fill.as_str() {
        "fit" => format!(
            "keepaspect=yes background=color background-color=#{}",
            settings.color
        ),
        "stretch" => "keepaspect=no".to_string(),
        "center" => format!(
            "video-unscaled=yes background=color background-color=#{}",
            settings.color
        ),
        _ => "panscan=1.0".to_string(),
    };
    let mut options = format!("hwdec=auto {extra}");
    if !settings.sound {
        options = format!("no-audio {options}");
    }
    if settings.looping {
        options = format!("loop {options}");
    }
    options
}

fn set_video(src: &str, settings: &Settings, out: &mut dyn Write) -> i32 {
    if !has_program("mpvpaper") {
        return fail(out, "backend-unavailable", 5);
    }
    let old = pids_named("mpvpaper");
    let mut args = Vec::new();
    if settings.autopause {
        args.push("-p".to_string());
    }
    args.extend([
        "-o".to_string(),
        video_options(settings),
        "*".to_string(),
        src.to_string(),
    ]);
    if !detached("mpvpaper", &args) {
        return fail(out, "failed", 1);
    }
    pause(0.5);
    stop_pids(&old);
    stop_named(ENGINE);
    let _ = writeln!(out, "ok mpvpaper");
    0
}

pub fn parse_hypr_outputs(text: &str) -> Vec<String> {
    text.lines()
        .filter_map(|line| {
            let rest = line.strip_prefix("Monitor ")?;
            let (name, tail) = rest.split_once(' ')?;
            let _ = tail;
            (!name.is_empty()).then(|| name.to_string())
        })
        .collect()
}

pub fn parse_randr_outputs(text: &str) -> Vec<String> {
    text.lines()
        .filter_map(|line| {
            if line.starts_with(' ') || line.is_empty() {
                return None;
            }
            let (name, tail) = line.split_once(' ')?;
            tail.starts_with('"').then(|| name.to_string())
        })
        .collect()
}

fn outputs() -> Vec<String> {
    if has_program("hyprctl") {
        return capture("hyprctl", &["monitors"])
            .map(|d| parse_hypr_outputs(&String::from_utf8_lossy(&d.stdout)))
            .unwrap_or_default();
    }
    if has_program("wlr-randr") {
        return capture("wlr-randr", &[])
            .map(|d| parse_randr_outputs(&String::from_utf8_lossy(&d.stdout)))
            .unwrap_or_default();
    }
    Vec::new()
}

pub fn engine_arguments(names: &[String], dir: &str, settings: &Settings) -> Vec<String> {
    let scaling = match settings.fill.as_str() {
        "fit" => "fit",
        "stretch" => "stretch",
        "center" => "default",
        _ => "fill",
    };
    let mut args = Vec::new();
    for name in names {
        args.push("--screen-root".to_string());
        args.push(name.clone());
    }
    args.extend([
        "--scaling".to_string(),
        scaling.to_string(),
        "--fps".to_string(),
        settings.fps.to_string(),
    ]);
    if !settings.sound {
        args.push("--silent".to_string());
    }
    if !settings.autopause {
        args.push("--no-fullscreen-pause".to_string());
    }
    args.extend(["--bg".to_string(), dir.to_string()]);
    args
}

fn set_interactive(src: &str, settings: &Settings, out: &mut dyn Write) -> i32 {
    if !has_program("linux-wallpaperengine") {
        return fail(out, "backend-unavailable", 5);
    }
    let dir = match src.rfind('/') {
        Some(0) => "/".to_string(),
        Some(i) => src[..i].to_string(),
        None => ".".to_string(),
    };
    let names = outputs();
    if names.is_empty() {
        return fail(out, "no-output", 7);
    }
    let old = pids_named(ENGINE);
    if !detached(
        "linux-wallpaperengine",
        &engine_arguments(&names, &dir, settings),
    ) {
        return fail(out, "failed", 1);
    }
    pause(0.5);
    stop_pids(&old);
    stop_named("mpvpaper");
    let _ = writeln!(out, "ok linux-wallpaperengine");
    0
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize, fallback: &str| {
        let value = args
            .get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default();
        if value.is_empty() {
            fallback.to_string()
        } else {
            value
        }
    };
    let mode = arg(0, "");
    let src = arg(1, "");
    let settings = normalize(
        &arg(2, "fill"),
        &arg(3, "000000"),
        &arg(4, "0"),
        &arg(5, "1"),
        &arg(6, "1"),
        &arg(7, "60"),
    );
    if mode.is_empty() || src.is_empty() || !src.starts_with('/') {
        return fail(out, "usage", 2);
    }
    if !std::path::Path::new(&src).exists() {
        return fail(out, "missing", 3);
    }
    match mode.as_str() {
        "static" => set_static(&src, &settings, out),
        "video" => set_video(&src, &settings, out),
        "interactive" => set_interactive(&src, &settings, out),
        _ => fail(out, "usage", 2),
    }
}
