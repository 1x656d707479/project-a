use std::io::{stderr, stdin, stdout, Write};
use std::os::unix::ffi::OsStrExt;

fn main() {
    let mut all = std::env::args_os();
    let program = all.next().unwrap_or_default();
    let args: Vec<std::ffi::OsString> = all.collect();
    let mut out = stdout().lock();
    let mut err = stderr().lock();
    let _ = program;
    let name = std::env::current_exe()
        .ok()
        .and_then(|p| p.file_name().map(|n| n.to_os_string()))
        .map(|n| n.as_bytes().to_vec())
        .unwrap_or_default();
    let code = if name == b"project-a-share-picker" {
        pa::share_picker::run_picker(&args, &mut out, &mut err)
    } else {
        let mut input = stdin().lock();
        pa::run(&args, &mut input, &mut out, &mut err)
    };
    let _ = out.flush();
    std::process::exit(code);
}
