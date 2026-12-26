use std::ffi::OsString;
use std::fs;
use std::io::Write;
use std::os::fd::{AsFd, AsRawFd};
use std::os::unix::fs::MetadataExt;
use std::os::unix::fs::{FileExt, PermissionsExt};
use std::path::PathBuf;
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, Instant};

use wayland_client::globals::{registry_queue_init, GlobalListContents};
use wayland_client::protocol::{wl_buffer, wl_output, wl_registry, wl_shm, wl_shm_pool};
use wayland_client::{Connection, Dispatch, QueueHandle, WEnum};
use wayland_protocols::ext::image_capture_source::v1::client::{
    ext_image_capture_source_v1::ExtImageCaptureSourceV1,
    ext_output_image_capture_source_manager_v1::ExtOutputImageCaptureSourceManagerV1,
};
use wayland_protocols::ext::image_copy_capture::v1::client::{
    ext_image_copy_capture_frame_v1::{self, ExtImageCopyCaptureFrameV1},
    ext_image_copy_capture_manager_v1::{ExtImageCopyCaptureManagerV1, Options},
    ext_image_copy_capture_session_v1::{self, ExtImageCopyCaptureSessionV1},
};

const DEFAULT_RATE: u32 = 30;
const STARTUP: Duration = Duration::from_secs(5);
const TICK: i32 = 200;
const FAILURES: u32 = 100;

static STOP: AtomicBool = AtomicBool::new(false);
static PAUSE: AtomicBool = AtomicBool::new(false);

extern "C" fn on_stop(_: libc::c_int) {
    STOP.store(true, Ordering::SeqCst);
}

extern "C" fn on_pause(_: libc::c_int) {
    PAUSE.store(true, Ordering::SeqCst);
}

fn catch_signals() {
    let handler = on_stop as extern "C" fn(libc::c_int) as libc::sighandler_t;
    let toggle = on_pause as extern "C" fn(libc::c_int) as libc::sighandler_t;
    unsafe {
        libc::signal(libc::SIGTERM, handler);
        libc::signal(libc::SIGINT, handler);
        libc::signal(libc::SIGHUP, handler);
        libc::signal(libc::SIGUSR1, toggle);
    }
}

fn pump(queue: &mut wayland_client::EventQueue<State>, state: &mut State) -> Result<(), String> {
    queue.dispatch_pending(state).map_err(|e| e.to_string())?;
    queue.flush().map_err(|e| e.to_string())?;
    if let Some(guard) = queue.prepare_read() {
        let mut poll = libc::pollfd {
            fd: guard.connection_fd().as_raw_fd(),
            events: libc::POLLIN,
            revents: 0,
        };
        let ready = unsafe { libc::poll(&mut poll, 1, TICK) };
        if ready > 0 {
            match guard.read() {
                Err(wayland_client::backend::WaylandError::Io(e))
                    if e.kind() == std::io::ErrorKind::WouldBlock => {}
                done => {
                    done.map_err(|e| e.to_string())?;
                }
            }
        } else {
            drop(guard);
        }
    }
    queue.dispatch_pending(state).map_err(|e| e.to_string())?;
    Ok(())
}

#[derive(Default)]
struct State {
    names: Vec<(wl_output::WlOutput, String)>,
    width: u32,
    height: u32,
    formats: Vec<wl_shm::Format>,
    session_done: bool,
    stopped: bool,
    frame_ready: bool,
    frame_failed: bool,
}

impl Dispatch<wl_registry::WlRegistry, GlobalListContents> for State {
    fn event(
        _: &mut Self,
        _: &wl_registry::WlRegistry,
        _: wl_registry::Event,
        _: &GlobalListContents,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}

impl Dispatch<wl_output::WlOutput, ()> for State {
    fn event(
        state: &mut Self,
        output: &wl_output::WlOutput,
        event: wl_output::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        if let wl_output::Event::Name { name } = event {
            state.names.push((output.clone(), name));
        }
    }
}

impl Dispatch<ExtImageCopyCaptureSessionV1, ()> for State {
    fn event(
        state: &mut Self,
        _: &ExtImageCopyCaptureSessionV1,
        event: ext_image_copy_capture_session_v1::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        match event {
            ext_image_copy_capture_session_v1::Event::BufferSize { width, height } => {
                state.width = width;
                state.height = height;
            }
            ext_image_copy_capture_session_v1::Event::ShmFormat {
                format: WEnum::Value(format),
            } => state.formats.push(format),
            ext_image_copy_capture_session_v1::Event::Done => state.session_done = true,
            ext_image_copy_capture_session_v1::Event::Stopped => state.stopped = true,
            _ => {}
        }
    }
}

impl Dispatch<ExtImageCopyCaptureFrameV1, ()> for State {
    fn event(
        state: &mut Self,
        _: &ExtImageCopyCaptureFrameV1,
        event: ext_image_copy_capture_frame_v1::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        match event {
            ext_image_copy_capture_frame_v1::Event::Ready => state.frame_ready = true,
            ext_image_copy_capture_frame_v1::Event::Failed { .. } => state.frame_failed = true,
            _ => {}
        }
    }
}

macro_rules! silent {
    ($($proxy:ty),*) => {
        $(impl Dispatch<$proxy, ()> for State {
            fn event(
                _: &mut Self,
                _: &$proxy,
                _: <$proxy as wayland_client::Proxy>::Event,
                _: &(),
                _: &Connection,
                _: &QueueHandle<Self>,
            ) {
            }
        })*
    };
}

silent!(
    wl_shm::WlShm,
    wl_shm_pool::WlShmPool,
    wl_buffer::WlBuffer,
    ExtImageCaptureSourceV1,
    ExtOutputImageCaptureSourceManagerV1,
    ExtImageCopyCaptureManagerV1
);

fn runtime_dir() -> Option<PathBuf> {
    std::env::var_os("XDG_RUNTIME_DIR")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
}

fn pid_file() -> Option<PathBuf> {
    runtime_dir().map(|d| d.join("project-a-record.pid"))
}

fn alive(pid: u32) -> bool {
    let own = fs::metadata("/proc/self").map(|m| m.uid()).ok();
    let owner = fs::metadata(format!("/proc/{pid}")).map(|m| m.uid()).ok();
    let Ok(raw) = fs::read(format!("/proc/{pid}/cmdline")) else {
        return false;
    };
    let words: Vec<&[u8]> = raw.split(|b| *b == 0).collect();
    own.is_some()
        && own == owner
        && words.len() > 2
        && words[1] == b"record"
        && words[2] == b"start"
}

fn running() -> Option<u32> {
    let pid = fs::read_to_string(pid_file()?)
        .ok()?
        .trim()
        .parse::<u32>()
        .ok()?;
    alive(pid).then_some(pid)
}

fn pick_format(formats: &[wl_shm::Format]) -> Option<wl_shm::Format> {
    [wl_shm::Format::Xrgb8888, wl_shm::Format::Argb8888]
        .into_iter()
        .find(|wanted| formats.contains(wanted))
}

type Area = (u32, u32, u32, u32);

fn clamp_area(area: Area, width: u32, height: u32) -> Option<Area> {
    let x = area.0.min(width.saturating_sub(2));
    let y = area.1.min(height.saturating_sub(2));
    let w = area.2.min(width - x) & !1;
    let h = area.3.min(height - y) & !1;
    (w >= 2 && h >= 2).then_some((x, y, w, h))
}

#[allow(clippy::too_many_arguments)]
fn ffmpeg_args(
    width: u32,
    height: u32,
    rate: u32,
    target: &str,
    area: Option<Area>,
    sources: &[String],
    overwrite: bool,
    crf: u32,
) -> Vec<String> {
    let cut = area
        .map(|(x, y, w, h)| format!("crop={w}:{h}:{x}:{y},"))
        .unwrap_or_default();
    let filter = format!("{cut}fps={rate},scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p");
    let mut args: Vec<String> = [
        "-loglevel",
        "error",
        if overwrite { "-y" } else { "-n" },
        "-use_wallclock_as_timestamps",
        "1",
        "-f",
        "rawvideo",
        "-pix_fmt",
        "bgra",
        "-video_size",
    ]
    .iter()
    .map(|s| s.to_string())
    .collect();
    args.push(format!("{width}x{height}"));
    args.push("-i".into());
    args.push("-".into());
    for source in sources {
        for part in ["-fragment_size", "4096", "-f", "pulse", "-i"] {
            args.push(part.into());
        }
        args.push(source.clone());
    }
    if sources.len() == 2 {
        args.push("-filter_complex".into());
        args.push(format!(
            "[0:v]{filter}[v];[1:a][2:a]amix=inputs=2:duration=longest:normalize=0[a]"
        ));
        for part in ["-map", "[v]", "-map", "[a]"] {
            args.push(part.into());
        }
    } else {
        args.push("-vf".into());
        args.push(filter);
        if sources.len() == 1 {
            for part in ["-map", "0:v", "-map", "1:a"] {
                args.push(part.into());
            }
        }
    }
    for part in ["-c:v", "libx264", "-preset", "veryfast", "-crf"] {
        args.push(part.into());
    }
    args.push(crf.to_string());
    if !sources.is_empty() {
        for part in ["-c:a", "aac", "-b:a", "160k"] {
            args.push(part.into());
        }
    }
    if !sources.is_empty() {
        for part in ["-shortest", "-shortest_buf_duration", "1"] {
            args.push(part.into());
        }
    }
    for part in ["-movflags", "frag_keyframe+empty_moov"] {
        args.push(part.into());
    }
    args.push(target.to_string());
    args
}

fn pactl_name(command: &str, fallback: &str, suffix: &str) -> String {
    Command::new("pactl")
        .arg(command)
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_string())
        .filter(|name| !name.is_empty())
        .map(|name| format!("{name}{suffix}"))
        .unwrap_or_else(|| fallback.to_string())
}

fn audio_sources(kind: &str) -> Vec<String> {
    let system = || pactl_name("get-default-sink", "@DEFAULT_MONITOR@", ".monitor");
    let mic = || pactl_name("get-default-source", "@DEFAULT_SOURCE@", "");
    match kind {
        "system" => vec![system()],
        "mic" => vec![mic()],
        "both" => vec![system(), mic()],
        _ => Vec::new(),
    }
}

fn paused_file() -> Option<PathBuf> {
    runtime_dir().map(|dir| dir.join("project-a-record.paused"))
}

fn part_path(target: &str, number: usize) -> String {
    let path = std::path::Path::new(target);
    let stem = path
        .file_stem()
        .map(|s| s.to_string_lossy().into_owned())
        .unwrap_or_default();
    let dir = path.parent().map(|d| d.to_path_buf()).unwrap_or_default();
    dir.join(format!(".{stem}.part{number}.mp4"))
        .to_string_lossy()
        .into_owned()
}

fn spawn_encoder(
    size: (u32, u32),
    rate: u32,
    target: &str,
    area: Option<Area>,
    sources: &[String],
    overwrite: bool,
    crf: u32,
) -> Result<(Child, ChildStdin), String> {
    let mut encoder = Command::new("ffmpeg")
        .args(ffmpeg_args(
            size.0, size.1, rate, target, area, sources, overwrite, crf,
        ))
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::inherit())
        .spawn()
        .map_err(|e| format!("cannot start ffmpeg: {e}"))?;
    let sink = encoder.stdin.take().ok_or("no ffmpeg input")?;
    Ok((encoder, sink))
}

fn finish_encoder(live: (Child, ChildStdin)) -> bool {
    let (mut encoder, sink) = live;
    drop(sink);
    encoder.wait().is_ok_and(|status| status.success())
}

fn join_parts(target: &str, parts: &[String]) -> Result<(), String> {
    let dir = runtime_dir().ok_or("XDG_RUNTIME_DIR is not set")?;
    let list = dir.join(format!("project-a-record-{}.list", std::process::id()));
    let body: String = parts
        .iter()
        .map(|p| format!("file '{}'\n", p.replace('\'', "'\\''")))
        .collect();
    fs::write(&list, body).map_err(|e| e.to_string())?;
    let _ = fs::set_permissions(&list, fs::Permissions::from_mode(0o600));
    let joined = part_path(target, 0);
    let done = Command::new("ffmpeg")
        .args([
            "-loglevel",
            "error",
            "-y",
            "-f",
            "concat",
            "-safe",
            "0",
            "-i",
        ])
        .arg(&list)
        .args(["-c", "copy", "-movflags", "frag_keyframe+empty_moov"])
        .arg(&joined)
        .status()
        .is_ok_and(|s| s.success());
    let _ = fs::remove_file(&list);
    if !done {
        let _ = fs::remove_file(&joined);
        return Err("the parts could not be joined; they stay next to the file".into());
    }
    fs::rename(&joined, target).map_err(|e| e.to_string())?;
    for part in &parts[1..] {
        let _ = fs::remove_file(part);
    }
    Ok(())
}

#[allow(clippy::too_many_arguments)]
fn capture(
    output_name: &str,
    target: &str,
    rate: u32,
    limit: Option<Duration>,
    area: Option<Area>,
    audio: &str,
    window: Option<crate::app_audio::Window>,
    crf: u32,
    err: &mut dyn Write,
) -> Result<(), String> {
    let conn = Connection::connect_to_env().map_err(|e| format!("no Wayland display: {e}"))?;
    let (globals, mut queue) = registry_queue_init::<State>(&conn).map_err(|e| e.to_string())?;
    let qh = queue.handle();
    let mut state = State::default();
    let shm: wl_shm::WlShm = globals
        .bind(&qh, 1..=1, ())
        .map_err(|_| "the compositor has no wl_shm".to_string())?;
    let source_manager: ExtOutputImageCaptureSourceManagerV1 = globals
        .bind(&qh, 1..=1, ())
        .map_err(|_| "the compositor does not offer ext-image-capture-source".to_string())?;
    let copy_manager: ExtImageCopyCaptureManagerV1 = globals
        .bind(&qh, 1..=1, ())
        .map_err(|_| "the compositor does not offer ext-image-copy-capture".to_string())?;
    let outputs: Vec<wl_output::WlOutput> = globals.contents().with_list(|list| {
        list.iter()
            .filter(|g| g.interface == "wl_output" && g.version >= 4)
            .map(|g| {
                globals
                    .registry()
                    .bind::<wl_output::WlOutput, _, _>(g.name, 4, &qh, ())
            })
            .collect()
    });
    queue.roundtrip(&mut state).map_err(|e| e.to_string())?;
    drop(outputs);
    let Some((output, _)) = state.names.iter().find(|(_, name)| name == output_name) else {
        return Err(format!("no output named {output_name}"));
    };
    let source = source_manager.create_source(output, &qh, ());
    let session = copy_manager.create_session(&source, Options::PaintCursors, &qh, ());
    let started = Instant::now();
    while !state.session_done && !state.stopped {
        pump(&mut queue, &mut state)?;
        if STOP.load(Ordering::SeqCst) {
            return Ok(());
        }
        if started.elapsed() > STARTUP {
            return Err("the compositor did not describe the capture buffer".into());
        }
    }
    if state.stopped || state.width == 0 || state.height == 0 {
        return Err("the compositor refused to capture this output".into());
    }
    let Some(format) = pick_format(&state.formats) else {
        return Err("no supported shared-memory pixel format".into());
    };
    let (width, height) = (state.width, state.height);
    let area = match area {
        Some(wanted) => Some(
            clamp_area(wanted, width, height)
                .ok_or_else(|| "the recording area is outside the screen".to_string())?,
        ),
        None => None,
    };
    let stride = width * 4;
    let size = (stride * height) as usize;
    let dir = runtime_dir().ok_or("XDG_RUNTIME_DIR is not set")?;
    let path = dir.join(format!("project-a-record-{}.buf", std::process::id()));
    let file = fs::OpenOptions::new()
        .read(true)
        .write(true)
        .create_new(true)
        .open(&path)
        .map_err(|e| e.to_string())?;
    let _ = fs::set_permissions(&path, fs::Permissions::from_mode(0o600));
    let _ = fs::remove_file(&path);
    file.set_len(size as u64).map_err(|e| e.to_string())?;
    let pool = shm.create_pool(file.as_fd(), size as i32, &qh, ());
    let buffer = pool.create_buffer(
        0,
        width as i32,
        height as i32,
        stride as i32,
        format,
        &qh,
        (),
    );
    let mut sources = audio_sources(audio);
    let tap = match window {
        Some(window) if matches!(audio, "system" | "both") => {
            Some(crate::app_audio::Tap::open(window)?)
        }
        _ => None,
    };
    if let (Some(tap), Some(first)) = (tap.as_ref(), sources.first_mut()) {
        *first = tap.source();
    }
    let mut segments: Vec<String> = vec![target.to_string()];
    let mut live = Some(spawn_encoder(
        (width, height),
        rate,
        target,
        area,
        &sources,
        false,
        crf,
    )?);
    let mut paused = false;
    let mut pixels = vec![0u8; size];
    let begin = Instant::now();
    let period = Duration::from_secs_f64(1.0 / f64::from(rate));
    let mut next = Instant::now();
    let mut failures = 0u32;
    let mut result = Ok(());
    while !STOP.load(Ordering::SeqCst) && limit.is_none_or(|l| begin.elapsed() < l) {
        if PAUSE.swap(false, Ordering::SeqCst) {
            if let Some(file) = paused_file() {
                if paused {
                    let _ = fs::remove_file(&file);
                } else {
                    let _ = fs::write(&file, "paused");
                }
            }
            if paused {
                let part = part_path(target, segments.len());
                match spawn_encoder((width, height), rate, &part, area, &sources, true, crf) {
                    Ok(mut next_live) => {
                        segments.push(part);
                        if next_live.1.write_all(&pixels).is_err() {
                            result = Err("the encoder stopped".into());
                            live = Some(next_live);
                            break;
                        }
                        live = Some(next_live);
                        paused = false;
                        next = Instant::now();
                    }
                    Err(e) => {
                        result = Err(e);
                        break;
                    }
                }
            } else {
                if let Some(old) = live.take() {
                    if !finish_encoder(old) {
                        result = Err("ffmpeg did not finish the file".into());
                        break;
                    }
                }
                paused = true;
            }
        }
        if paused {
            if let Err(e) = pump(&mut queue, &mut state) {
                result = Err(e);
                break;
            }
            continue;
        }
        if let Some(wait) = next.checked_duration_since(Instant::now()) {
            std::thread::sleep(wait);
        }
        next = Instant::now() + period;
        state.frame_ready = false;
        state.frame_failed = false;
        let frame = session.create_frame(&qh, ());
        frame.attach_buffer(&buffer);
        frame.damage_buffer(0, 0, width as i32, height as i32);
        frame.capture();
        while !state.frame_ready
            && !state.frame_failed
            && !state.stopped
            && !STOP.load(Ordering::SeqCst)
            && !PAUSE.load(Ordering::SeqCst)
        {
            if let Err(e) = pump(&mut queue, &mut state) {
                result = Err(e);
                break;
            }
            if limit.is_some_and(|l| begin.elapsed() >= l) {
                break;
            }
        }
        frame.destroy();
        if result.is_err() || state.stopped || STOP.load(Ordering::SeqCst) {
            break;
        }
        if (state.width, state.height) != (width, height) {
            result = Err("the output changed its size; the recording was stopped".into());
            break;
        }
        if state.frame_failed {
            failures += 1;
            if failures > FAILURES {
                result = Err("the compositor keeps failing to give frames".into());
                break;
            }
            std::thread::sleep(Duration::from_millis(50));
            continue;
        }
        if !state.frame_ready {
            continue;
        }
        failures = 0;
        let written = match live.as_mut() {
            Some((_, sink)) => {
                file.read_exact_at(&mut pixels, 0).is_ok() && sink.write_all(&pixels).is_ok()
            }
            None => false,
        };
        if !written {
            let _ = writeln!(err, "the encoder stopped");
            break;
        }
    }
    let finished = live.take().is_none_or(finish_encoder);
    if let Some(file) = paused_file() {
        let _ = fs::remove_file(file);
    }
    if result.is_ok() && !finished {
        result = Err("ffmpeg did not finish the file".into());
    }
    if result.is_ok() && segments.len() > 1 {
        result = join_parts(target, &segments);
    }
    result
}

fn state_word() -> &'static str {
    if running().is_none() {
        "idle"
    } else if paused_file().is_some_and(|f| f.exists()) {
        "paused"
    } else {
        "recording"
    }
}

pub fn run_command(args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let mut audio = String::from("none");
    let mut app_pid = 0i64;
    let mut crf = 23u32;
    let mut app_class = String::new();
    let words: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .filter(|a| match a.strip_prefix("--audio=") {
            Some(kind) => {
                audio = kind.to_string();
                false
            }
            None => {
                if let Some(value) = a.strip_prefix("--crf=") {
                    crf = value.parse().ok().filter(|v| *v <= 51).unwrap_or(23);
                    false
                } else if let Some(pid) = a.strip_prefix("--app-pid=") {
                    app_pid = pid.parse().unwrap_or(0);
                    false
                } else if let Some(class) = a.strip_prefix("--app-class=") {
                    app_class = class.to_string();
                    false
                } else {
                    true
                }
            }
        })
        .collect();
    let arg = |i: usize| words.get(i).cloned().unwrap_or_default();
    match arg(0).as_str() {
        "status" => {
            let _ = writeln!(out, "{}", state_word());
            0
        }
        "pause" => match running() {
            Some(pid) => {
                let before = state_word();
                let sent = Command::new(if std::path::Path::new("/usr/bin/kill").exists() {
                    "/usr/bin/kill"
                } else {
                    "kill"
                })
                .args(["-USR1", "--", &pid.to_string()])
                .status()
                .is_ok_and(|s| s.success());
                if !sent {
                    return 1;
                }
                for _ in 0..40 {
                    if state_word() != before {
                        break;
                    }
                    std::thread::sleep(Duration::from_millis(50));
                }
                let _ = writeln!(out, "{}", state_word());
                0
            }
            None => {
                let _ = writeln!(out, "idle");
                0
            }
        },
        "stop" => match running() {
            Some(pid) => {
                let sent = Command::new(if std::path::Path::new("/usr/bin/kill").exists() {
                    "/usr/bin/kill"
                } else {
                    "kill"
                })
                .args(["-TERM", "--", &pid.to_string()])
                .status()
                .is_ok_and(|s| s.success());
                if sent {
                    0
                } else {
                    1
                }
            }
            None => 0,
        },
        "start" => {
            let (name, target) = (arg(1), arg(2));
            if name.is_empty() || !target.starts_with('/') {
                let _ = writeln!(
                    err,
                    "record start: output /absolute/file.mp4 [seconds] [fps] [x y w h] [--audio=none|system|mic|both] [--app-pid=n] [--app-class=name] [--crf=0..51]"
                );
                return 2;
            }
            if !crate::util::has_program("ffmpeg") {
                let _ = writeln!(err, "ffmpeg is not installed");
                return 3;
            }
            if running().is_some() {
                let _ = writeln!(err, "a recording is already running");
                return 1;
            }
            let limit = arg(3)
                .parse::<u64>()
                .ok()
                .filter(|s| *s > 0)
                .map(Duration::from_secs);
            let rate = arg(4)
                .parse::<u32>()
                .ok()
                .filter(|r| (1..=120).contains(r))
                .unwrap_or(DEFAULT_RATE);
            if let Some(parent) = std::path::Path::new(&target).parent() {
                let _ = fs::create_dir_all(parent);
            }
            catch_signals();
            if let Some(file) = paused_file() {
                let _ = fs::remove_file(file);
            }
            crate::app_audio::drop_stale();
            if let Some(file) = pid_file() {
                let _ = fs::write(&file, std::process::id().to_string());
            }
            let _ = writeln!(out, "{target}");
            let _ = out.flush();
            let given = (5..9).filter(|i| !arg(*i).is_empty()).count();
            let numbers: Vec<u32> = (5..9).filter_map(|i| arg(i).parse().ok()).collect();
            if given != 0 && numbers.len() != 4 {
                let _ = writeln!(
                    err,
                    "record start: the area needs four whole numbers x y w h"
                );
                return 2;
            }
            let area = if numbers.len() == 4 {
                Some((numbers[0], numbers[1], numbers[2], numbers[3]))
            } else {
                None
            };
            let window = (app_pid > 1 || !app_class.is_empty()).then(|| crate::app_audio::Window {
                pid: app_pid,
                class: app_class.clone(),
            });
            let done = capture(&name, &target, rate, limit, area, &audio, window, crf, err);
            if let Some(file) = pid_file() {
                let _ = fs::remove_file(file);
            }
            match done {
                Ok(()) => 0,
                Err(message) => {
                    let _ = writeln!(err, "{message}");
                    1
                }
            }
        }
        _ => {
            let _ = writeln!(err, "record: start|stop|pause|status");
            2
        }
    }
}
