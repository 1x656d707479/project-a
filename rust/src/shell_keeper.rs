use std::ffi::OsString;
use std::os::unix::process::ExitStatusExt;
use std::process::Command;
use std::time::{Duration, Instant};

const FIRST_DELAY: Duration = Duration::from_secs(1);
const LONGEST_DELAY: Duration = Duration::from_secs(30);
const HEALTHY_RUN: Duration = Duration::from_secs(60);

pub fn next_delay(previous: Duration, ran: Duration) -> Duration {
    if ran >= HEALTHY_RUN {
        FIRST_DELAY
    } else {
        (previous * 2).min(LONGEST_DELAY)
    }
}

pub fn should_restart(success: bool, stopped: bool) -> bool {
    !success && !stopped
}

pub fn keep(program: &OsString, args: &[OsString], limit: Option<usize>) -> i32 {
    let mut delay = FIRST_DELAY;
    let mut runs = 0usize;
    loop {
        let started = Instant::now();
        let status = Command::new(program).args(args).status();
        runs += 1;
        let success =
            matches!(&status, Ok(s) if s.success() || matches!(s.signal(), Some(2) | Some(15)));
        let missing = matches!(&status, Err(e) if e.kind() == std::io::ErrorKind::NotFound);
        if !should_restart(success, missing) {
            return if success { 0 } else { 127 };
        }
        if limit.is_some_and(|max| runs >= max) {
            return 1;
        }
        delay = next_delay(delay, started.elapsed());
        std::thread::sleep(delay);
    }
}

pub fn run(args: &[OsString]) -> i32 {
    let Some((program, rest)) = args.split_first() else {
        return 2;
    };
    keep(program, rest, None)
}
