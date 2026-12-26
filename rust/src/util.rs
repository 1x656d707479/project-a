use std::os::unix::fs::PermissionsExt;
use std::path::PathBuf;
use std::process::{Command, Output, Stdio};

pub fn has_program(name: &str) -> bool {
    find_program(name).is_some()
}

pub fn find_program(name: &str) -> Option<PathBuf> {
    let path = std::env::var_os("PATH")?;
    std::env::split_paths(&path)
        .map(|dir| dir.join(name))
        .find(|candidate| {
            candidate
                .metadata()
                .map(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
                .unwrap_or(false)
        })
}

pub fn capture(program: &str, args: &[&str]) -> Option<Output> {
    Command::new(program)
        .args(args)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .ok()
}

pub struct Finished {
    pub code: Option<i32>,
    pub text: String,
    pub timed_out: bool,
}

pub struct Options<'a> {
    pub timeout: Option<u64>,
    pub merge: bool,
    pub env: &'a [(&'a str, &'a str)],
}

pub const PLAIN: Options = Options {
    timeout: None,
    merge: false,
    env: &[],
};

pub fn run(program: &str, args: &[&str], options: &Options) -> Option<Finished> {
    run_stdin(program, args, options, None)
}

pub fn run_stdin(
    program: &str,
    args: &[&str],
    options: &Options,
    input: Option<&[u8]>,
) -> Option<Finished> {
    let (mut reader, writer) = std::io::pipe().ok()?;
    let second = writer.try_clone().ok()?;
    let mut command = Command::new(program);
    command.args(args);
    command.stdin(if input.is_some() {
        Stdio::piped()
    } else {
        Stdio::null()
    });
    for (key, value) in options.env {
        command.env(key, value);
    }
    if options.merge {
        command.stdout(writer).stderr(second);
    } else {
        command.stdout(writer).stderr(Stdio::null());
        drop(second);
    }
    let mut child = command.spawn().ok()?;
    drop(command);
    if let (Some(data), Some(mut pipe)) = (input, child.stdin.take()) {
        let owned = data.to_vec();
        std::thread::spawn(move || {
            let _ = std::io::Write::write_all(&mut pipe, &owned);
        });
    }
    let thread = std::thread::spawn(move || {
        let mut raw = Vec::new();
        let _ = std::io::Read::read_to_end(&mut reader, &mut raw);
        String::from_utf8_lossy(&raw).into_owned()
    });
    let started = std::time::Instant::now();
    let mut timed_out = false;
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Some(status),
            Ok(None) => {
                if let Some(limit) = options.timeout {
                    if started.elapsed() > std::time::Duration::from_secs(limit) {
                        let _ = child.kill();
                        let _ = child.wait();
                        timed_out = true;
                        break None;
                    }
                }
                std::thread::sleep(std::time::Duration::from_millis(20));
            }
            Err(_) => {
                let _ = child.kill();
                let _ = child.wait();
                break None;
            }
        }
    };
    let text = if timed_out {
        String::new()
    } else {
        thread.join().unwrap_or_default()
    };
    Some(Finished {
        code: status.and_then(|s| s.code()),
        text,
        timed_out,
    })
}

pub fn last_line(text: &str) -> &str {
    text.trim_end_matches('\n')
        .rsplit('\n')
        .next()
        .unwrap_or("")
}

pub fn trim_newlines(text: &str) -> &str {
    text.trim_end_matches('\n')
}

pub fn forward_ok(program: &str, args: &[&str], out: &mut dyn std::io::Write) -> i32 {
    let options = Options {
        timeout: None,
        merge: true,
        env: &[],
    };
    match run(program, args, &options) {
        Some(done) => {
            let _ = out.write_all(done.text.as_bytes());
            if done.code == Some(0) {
                let _ = writeln!(out, "ok");
                0
            } else {
                done.code.unwrap_or(1)
            }
        }
        None => 127,
    }
}
