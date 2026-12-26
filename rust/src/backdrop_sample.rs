use std::io::{BufReader, Read, Write};
use std::process::{Child, Command, Stdio};
use std::sync::{Arc, Mutex};
use std::time::Duration;

const LIMIT_SIDE: i64 = 1024;
const TIMEOUT: u64 = 4;

fn read_token(stream: &mut dyn Read) -> Option<Vec<u8>> {
    let mut token: Vec<u8> = Vec::new();
    while token.len() <= 16 {
        let mut byte = [0u8; 1];
        match stream.read(&mut byte) {
            Ok(1) => {}
            _ => return Some(token),
        }
        if matches!(byte[0], b' ' | b'\t' | b'\r' | b'\n') {
            if !token.is_empty() {
                return Some(token);
            }
            continue;
        }
        token.push(byte[0]);
    }
    None
}

pub fn py_int(token: &[u8]) -> Option<i64> {
    let text = std::str::from_utf8(token).ok()?.trim();
    let (negative, digits) = match text.strip_prefix('-') {
        Some(rest) => (true, rest),
        None => (false, text.strip_prefix('+').unwrap_or(text)),
    };
    if digits.is_empty()
        || digits.starts_with('_')
        || digits.ends_with('_')
        || digits.contains("__")
        || !digits.bytes().all(|b| b.is_ascii_digit() || b == b'_')
    {
        return None;
    }
    let value: i64 = digits.replace('_', "").parse().ok()?;
    Some(if negative { -value } else { value })
}

pub fn parse_header(stream: &mut dyn Read) -> Option<(usize, usize)> {
    if read_token(stream)? != b"P6" {
        return None;
    }
    let width = py_int(&read_token(stream)?)?;
    let height = py_int(&read_token(stream)?)?;
    let maxval = py_int(&read_token(stream)?)?;
    if width <= 0 || height <= 0 || width > LIMIT_SIDE || height > LIMIT_SIDE || maxval != 255 {
        return None;
    }
    Some((width as usize, height as usize))
}

pub fn average(data: &[u8]) -> (i64, i64, i64) {
    let count = (data.len() / 3) as f64;
    let mut sums = [0u64; 3];
    for (i, byte) in data.iter().enumerate() {
        sums[i % 3] += *byte as u64;
    }
    let part = |n: usize| (sums[n] as f64 / count).round_ties_even() as i64;
    (part(0), part(1), part(2))
}

fn finish(child: &Arc<Mutex<Child>>) {
    if let Ok(mut guard) = child.lock() {
        let _ = guard.kill();
        let _ = guard.wait();
    }
}

pub fn run_command(out: &mut dyn Write, watchdog: bool) -> i32 {
    let spawned = Command::new("grim")
        .args(["-s", "0.05", "-t", "ppm", "-"])
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn();
    let Ok(mut child) = spawned else {
        return 2;
    };
    let Some(stdout) = child.stdout.take() else {
        return 2;
    };
    let child = Arc::new(Mutex::new(child));
    if watchdog {
        let victim = Arc::clone(&child);
        std::thread::spawn(move || {
            std::thread::sleep(Duration::from_secs(TIMEOUT));
            if let Ok(mut guard) = victim.try_lock() {
                let _ = guard.kill();
            }
            std::process::exit(5);
        });
    }
    let mut reader = BufReader::new(stdout);
    let mut code = 4;
    match parse_header(&mut reader) {
        None => code = 3,
        Some((width, height)) => {
            let want = width * height * 3;
            let mut data = Vec::with_capacity(want);
            let _ = (&mut reader).take(want as u64).read_to_end(&mut data);
            if data.len() == want {
                let (r, g, b) = average(&data);
                let _ = writeln!(out, "{r} {g} {b}");
                code = 0;
            }
        }
    }
    drop(reader);
    finish(&child);
    code
}
