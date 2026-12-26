use std::io::Cursor;
use std::path::PathBuf;

#[allow(dead_code)]
pub fn pa_os(args: &[std::ffi::OsString]) -> Done {
    let mut input = Cursor::new(Vec::new());
    let mut out = Vec::new();
    let mut err = Vec::new();
    let code = pa::run(args, &mut input, &mut out, &mut err);
    Done {
        code,
        out: String::from_utf8_lossy(&out).into_owned(),
    }
}

pub struct Done {
    pub code: i32,
    pub out: String,
}

pub fn pa(args: &[&str], stdin: &str) -> Done {
    let list: Vec<std::ffi::OsString> = args.iter().map(std::ffi::OsString::from).collect();
    let mut input = Cursor::new(stdin.as_bytes().to_vec());
    let mut out = Vec::new();
    let mut err = Vec::new();
    let code = pa::run(&list, &mut input, &mut out, &mut err);
    Done {
        code,
        out: String::from_utf8_lossy(&out).into_owned(),
    }
}

#[allow(dead_code)]
pub fn scratch(name: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("pa-rs-{}-{}", name, std::process::id()));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    dir
}
