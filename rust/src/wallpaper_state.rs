use std::ffi::{OsStr, OsString};
use std::fs::{self, File};
use std::io::{Read, Write};
use std::os::unix::ffi::OsStringExt;
use std::path::{Path, PathBuf};

pub fn run(args: &[OsString], out: &mut dyn Write) -> i32 {
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let file = args
        .get(1)
        .map(OsString::as_os_str)
        .unwrap_or(OsStr::new(""));
    if file.is_empty() {
        return 2;
    }
    match action.as_str() {
        "read" => {
            if let Ok(mut handle) = File::open(file) {
                let mut data = Vec::new();
                if handle.read_to_end(&mut data).is_ok() {
                    let _ = out.write_all(&data);
                }
            }
            0
        }
        "write" => {
            if let Some(parent) = Path::new(file).parent() {
                if !parent.as_os_str().is_empty() && fs::create_dir_all(parent).is_err() {
                    return 1;
                }
            }
            let mut name = file.to_os_string();
            name.push(format!(".tmp.{}", std::process::id()));
            let tmp = PathBuf::from(name);
            let text = args.get(2).cloned().unwrap_or_default().into_vec();
            if fs::write(&tmp, text).is_err() || fs::rename(&tmp, file).is_err() {
                let _ = fs::remove_file(&tmp);
                return 1;
            }
            0
        }
        _ => 2,
    }
}
