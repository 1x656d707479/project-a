use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::os::unix::fs::OpenOptionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::util::has_program;

const IMAGE_EXTENSIONS: [&str; 10] = [
    "png", "jpg", "jpeg", "webp", "bmp", "tif", "tiff", "avif", "jxl", "gif",
];

pub fn od_lines(data: &[u8]) -> String {
    let mut text = String::with_capacity(data.len() / 3 * 13);
    for pixel in data.as_chunks::<3>().0 {
        for value in pixel {
            text.push_str(&format!(" {value:3}"));
        }
        text.push('\n');
    }
    text
}

pub fn safe_path(path: &str) -> String {
    if path.starts_with('/') {
        path.to_string()
    } else {
        format!("./{path}")
    }
}

pub fn clean_stale_scratch() {
    let Ok(entries) = fs::read_dir(std::env::temp_dir()) else {
        return;
    };
    for entry in entries.flatten() {
        if !entry
            .file_name()
            .to_string_lossy()
            .starts_with("pa-sample.")
        {
            continue;
        }
        let old = entry
            .metadata()
            .and_then(|m| m.modified())
            .ok()
            .and_then(|t| t.elapsed().ok())
            .map(|age| age.as_secs() > 3600)
            .unwrap_or(false);
        if old {
            let _ = fs::remove_file(entry.path());
        }
    }
}

pub fn last_detail(text: &str) -> String {
    text.trim_end_matches('\n')
        .rsplit('\n')
        .next()
        .unwrap_or("")
        .chars()
        .take(200)
        .collect()
}

pub fn is_image_source(src: &str, kind: &str) -> bool {
    match kind {
        "static" | "animated" => true,
        "video" => false,
        _ => {
            let ext = src.rsplit('.').next().unwrap_or(src).to_lowercase();
            ext == "apng" || IMAGE_EXTENSIONS.contains(&ext.as_str())
        }
    }
}

struct Scratch {
    temp: PathBuf,
    errors: PathBuf,
}

impl Scratch {
    fn make() -> Option<Scratch> {
        let stamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_nanos())
            .unwrap_or(0);
        let base = std::env::temp_dir();
        let one = |tag: &str| -> Option<PathBuf> {
            let path = base.join(format!("pa-sample.{}.{stamp}.{tag}", std::process::id()));
            fs::OpenOptions::new()
                .write(true)
                .create_new(true)
                .mode(0o600)
                .open(&path)
                .ok()?;
            Some(path)
        };
        let temp = one("data")?;
        let Some(errors) = one("err") else {
            let _ = fs::remove_file(&temp);
            return None;
        };
        Some(Scratch { temp, errors })
    }

    fn reset_errors(&self) {
        let _ = fs::write(&self.errors, b"");
    }

    fn error_text(&self) -> String {
        fs::read(&self.errors)
            .map(|raw| String::from_utf8_lossy(&raw).into_owned())
            .unwrap_or_default()
    }

    fn temp_size(&self) -> u64 {
        fs::metadata(&self.temp).map(|m| m.len()).unwrap_or(0)
    }
}

impl Drop for Scratch {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.temp);
        let _ = fs::remove_file(&self.errors);
    }
}

struct Job<'a> {
    src: &'a str,
    image: bool,
    kind: &'a str,
    offset: &'a str,
    exit: i32,
}

impl Job<'_> {
    fn ffmpeg_once(
        &self,
        seek: &str,
        filter: &str,
        target: &Path,
        extra: &[&str],
        errors: &Path,
    ) -> i32 {
        let mut command = Command::new("ffmpeg");
        command.args(["-v", "error", "-hide_banner", "-nostdin"]);
        if self.image {
            command.args(["-pattern_type", "none"]);
        }
        if !seek.is_empty() {
            command.args(["-ss", seek]);
        }
        command
            .args([
                "-i",
                self.src,
                "-frames:v",
                "1",
                "-an",
                "-sn",
                "-dn",
                "-vf",
                filter,
            ])
            .args(extra)
            .arg("-y")
            .arg(target);
        let log = fs::OpenOptions::new().append(true).open(errors);
        command.stdin(Stdio::null()).stdout(Stdio::null());
        match log {
            Ok(file) => command.stderr(Stdio::from(file)),
            Err(_) => command.stderr(Stdio::null()),
        };
        match command.status() {
            Ok(status) => status.code().unwrap_or(1),
            Err(_) => 127,
        }
    }

    fn ffmpeg_frame(
        &mut self,
        filter: &str,
        target: &Path,
        extra: &[&str],
        scratch: &Scratch,
    ) -> bool {
        let positive = self.offset.parse::<i64>().map(|n| n > 0).unwrap_or(false);
        let seeks: Vec<&str> = if self.image && self.kind != "animated" {
            vec![""]
        } else if positive {
            vec![self.offset, ""]
        } else {
            vec![""]
        };
        for seek in seeks {
            scratch.reset_errors();
            self.exit = self.ffmpeg_once(seek, filter, target, extra, &scratch.errors);
            let size = fs::metadata(target).map(|m| m.len()).unwrap_or(0);
            if self.exit == 0 && size > 0 {
                return true;
            }
        }
        false
    }
}

fn magick_tool() -> Option<&'static str> {
    if has_program("magick") {
        Some("magick")
    } else if has_program("convert") {
        Some("convert")
    } else {
        None
    }
}

fn run_magick(tool: &str, args: &[String], errors: &Path) -> bool {
    let log = fs::File::create(errors);
    let mut command = Command::new(tool);
    command
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null());
    match log {
        Ok(file) => command.stderr(Stdio::from(file)),
        Err(_) => command.stderr(Stdio::null()),
    };
    command.status().map(|s| s.success()).unwrap_or(false)
}

fn note(label: &str, job: &Job, scratch: &Scratch) -> String {
    let text = scratch.error_text();
    if !text.is_empty() {
        format!("detail {label}: exit={} {}", job.exit, last_detail(&text))
    } else {
        format!(
            "detail {label}: exit={} no stderr, output {} bytes",
            job.exit,
            scratch.temp_size()
        )
    }
}

pub fn run_command(args: &[OsString], out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    let or = |value: String, fallback: &str| {
        if value.is_empty() {
            fallback.to_string()
        } else {
            value
        }
    };
    let mode = or(arg(0), "pixels");
    let src = arg(1);
    let (target, offset, kind, width) = match mode.as_str() {
        "pixels" => (String::new(), or(arg(2), "0"), arg(3), "960".to_string()),
        "preview" => {
            let target = arg(2);
            if target.is_empty() {
                let _ = writeln!(out, "error usage");
                return 2;
            }
            (target, or(arg(3), "0"), String::new(), or(arg(4), "960"))
        }
        _ => {
            let _ = writeln!(out, "error usage");
            return 2;
        }
    };
    let size = std::env::var("WALLPAPER_SAMPLE_SIZE")
        .ok()
        .and_then(|v| v.parse::<usize>().ok())
        .filter(|n| (1..=1024).contains(n))
        .unwrap_or(160);
    if src.is_empty() {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    let source = Path::new(&src);
    if !source.exists() {
        let _ = writeln!(out, "error missing\ndetail path: {src}");
        return 3;
    }
    if !source.is_file() {
        let _ = writeln!(out, "error missing\ndetail not a regular file: {src}");
        return 3;
    }
    if fs::File::open(source).is_err() {
        let _ = writeln!(out, "error unreadable\ndetail no read access: {src}");
        return 3;
    }
    clean_stale_scratch();
    let Some(scratch) = Scratch::make() else {
        let _ = writeln!(out, "error tmp");
        return 1;
    };
    let mut job = Job {
        src: &src,
        image: is_image_source(&src, &kind),
        kind: &kind,
        offset: &offset,
        exit: 0,
    };
    let have_ffmpeg = has_program("ffmpeg");
    if mode == "pixels" {
        pixels(&mut job, &scratch, have_ffmpeg, size, out)
    } else {
        preview(&mut job, &scratch, have_ffmpeg, &target, &width, out)
    }
}

fn pixels(
    job: &mut Job,
    scratch: &Scratch,
    have_ffmpeg: bool,
    size: usize,
    out: &mut dyn Write,
) -> i32 {
    let expected = (size * size * 3) as u64;
    let mut failed = String::new();
    let mut done = false;
    if have_ffmpeg {
        let filter = format!("scale={size}:{size}:flags=area");
        let temp = scratch.temp.clone();
        if job.ffmpeg_frame(
            &filter,
            &temp,
            &["-f", "rawvideo", "-pix_fmt", "rgb24"],
            scratch,
        ) && scratch.temp_size() == expected
        {
            done = true;
        } else {
            failed = "ffmpeg".to_string();
        }
    }
    if !done {
        if let Some(tool) = magick_tool() {
            scratch.reset_errors();
            let args = vec![
                format!("{}[0]", safe_path(job.src)),
                "-resize".to_string(),
                format!("{size}x{size}!"),
                "-depth".to_string(),
                "8".to_string(),
                format!("rgb:{}", scratch.temp.display()),
            ];
            if run_magick(tool, &args, &scratch.errors) && scratch.temp_size() == expected {
                done = true;
            } else {
                failed = format!("{failed} {tool}");
            }
        }
    }
    if !done {
        if !failed.is_empty() {
            let _ = writeln!(out, "error decode");
            let _ = writeln!(out, "{}", note(&failed, job, scratch));
            return 4;
        }
        let _ = writeln!(out, "error no-decoder");
        return 5;
    }
    let data = fs::read(&scratch.temp).unwrap_or_default();
    let _ = out.write_all(od_lines(&data).as_bytes());
    0
}

fn preview(
    job: &mut Job,
    scratch: &Scratch,
    have_ffmpeg: bool,
    target: &str,
    width: &str,
    out: &mut dyn Write,
) -> i32 {
    let safe_target = safe_path(target);
    let target_path = Path::new(&safe_target);
    let parent = target_path.parent().filter(|p| !p.as_os_str().is_empty());
    if let Some(dir) = parent {
        if fs::create_dir_all(dir).is_err() {
            let _ = writeln!(out, "error tmp");
            return 1;
        }
    }
    if have_ffmpeg {
        let filter = format!("scale={width}:-2");
        if job.ffmpeg_frame(&filter, target_path, &["-update", "1"], scratch) {
            let _ = writeln!(out, "ok {target}");
            return 0;
        }
    }
    let ffmpeg_note = if have_ffmpeg {
        last_detail(&scratch.error_text())
    } else {
        String::new()
    };
    let tool = magick_tool();
    if let Some(tool) = tool {
        scratch.reset_errors();
        let args = vec![
            format!("{}[0]", safe_path(job.src)),
            "-resize".to_string(),
            format!("{width}x"),
            safe_path(target),
        ];
        let size = |p: &Path| fs::metadata(p).map(|m| m.len()).unwrap_or(0);
        if run_magick(tool, &args, &scratch.errors) && size(target_path) > 0 {
            let _ = writeln!(out, "ok {target}");
            return 0;
        }
    }
    if have_ffmpeg || tool.is_some() {
        let _ = writeln!(out, "error decode");
        if !ffmpeg_note.is_empty() {
            let _ = writeln!(out, "detail ffmpeg: {ffmpeg_note}");
        }
        let text = scratch.error_text();
        if !text.is_empty() {
            let _ = writeln!(out, "detail {}: {}", tool.unwrap_or(""), last_detail(&text));
        }
        return 4;
    }
    let _ = writeln!(out, "error no-decoder");
    5
}
