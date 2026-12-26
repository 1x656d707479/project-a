use std::ffi::OsString;
use std::io::Write;
use std::process::{Command, Stdio};

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let signal = match action.as_str() {
        "stop" => "STOP",
        "cont" => "CONT",
        _ => {
            let _ = writeln!(out, "error usage");
            return 2;
        }
    };
    for name in ["mpvpaper", "linux-wallpaper"] {
        let _ = Command::new("pkill")
            .arg(format!("-{signal}"))
            .arg("-x")
            .arg(name)
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status();
    }
    let _ = writeln!(out, "ok {action}");
    0
}
