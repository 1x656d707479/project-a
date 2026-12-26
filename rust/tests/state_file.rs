mod common;

use common::{pa, scratch};
use std::fs;
use std::os::unix::fs::PermissionsExt;

fn mode(path: &std::path::Path) -> u32 {
    fs::metadata(path).unwrap().permissions().mode() & 0o777
}

#[test]
fn missing_file_argument_is_a_usage_error() {
    assert_eq!(pa(&["state-file", "read"], "").code, 2);
    assert_eq!(pa(&["state-file", "write", ""], "").code, 2);
}

#[test]
fn unknown_action_is_a_usage_error() {
    assert_eq!(pa(&["state-file", "bogus", "/tmp/x"], "").code, 2);
}

#[test]
fn write_creates_folders_and_a_private_file() {
    let dir = scratch("write");
    let file = dir.join("deep/er/state.json");
    let done = pa(
        &[
            "state-file",
            "write",
            file.to_str().unwrap(),
            "{\"version\":1}",
        ],
        "",
    );
    assert_eq!(done.code, 0);
    assert_eq!(fs::read_to_string(&file).unwrap(), "{\"version\":1}");
    assert_eq!(mode(&file), 0o600);
}

#[test]
fn write_without_text_reads_standard_input() {
    let dir = scratch("stdin");
    let file = dir.join("big.json");
    let big = "x".repeat(300_000);
    let done = pa(&["state-file", "write", file.to_str().unwrap()], &big);
    assert_eq!(done.code, 0);
    assert_eq!(fs::read_to_string(&file).unwrap(), big);
    assert_eq!(mode(&file), 0o600);
}

#[test]
fn write_with_an_empty_text_argument_writes_an_empty_file() {
    let dir = scratch("empty");
    let file = dir.join("e.json");
    let done = pa(
        &["state-file", "write", file.to_str().unwrap(), ""],
        "ignored",
    );
    assert_eq!(done.code, 0);
    assert_eq!(fs::read_to_string(&file).unwrap(), "");
}

#[test]
fn write_leaves_no_temporary_file() {
    let dir = scratch("tmp");
    let file = dir.join("s.json");
    pa(&["state-file", "write", file.to_str().unwrap(), "a"], "");
    let names: Vec<String> = fs::read_dir(&dir)
        .unwrap()
        .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
        .collect();
    assert_eq!(names, vec!["s.json".to_string()]);
}

#[test]
fn write_new_refuses_to_replace() {
    let dir = scratch("new");
    let file = dir.join("n.json");
    assert_eq!(
        pa(
            &["state-file", "write-new", file.to_str().unwrap(), "one"],
            ""
        )
        .code,
        0
    );
    assert_eq!(
        pa(
            &["state-file", "write-new", file.to_str().unwrap(), "two"],
            ""
        )
        .code,
        3
    );
    assert_eq!(fs::read_to_string(&file).unwrap(), "one");
}

#[test]
fn read_prints_the_file_and_tightens_its_mode() {
    let dir = scratch("read");
    let file = dir.join("r.json");
    fs::write(&file, "data").unwrap();
    fs::set_permissions(&file, fs::Permissions::from_mode(0o644)).unwrap();
    let done = pa(&["state-file", "read", file.to_str().unwrap()], "");
    assert_eq!((done.code, done.out.as_str()), (0, "data"));
    assert_eq!(mode(&file), 0o600);
}

#[test]
fn read_of_a_missing_file_is_silent() {
    let done = pa(&["state-file", "read", "/nonexistent/pa/file"], "");
    assert_eq!((done.code, done.out.as_str()), (0, ""));
}

#[test]
fn quarantine_moves_the_file_aside_and_keeps_the_content() {
    let dir = scratch("quar");
    let file = dir.join("settings.json");
    fs::write(&file, "broken").unwrap();
    assert_eq!(
        pa(&["state-file", "quarantine", file.to_str().unwrap()], "").code,
        0
    );
    assert!(!file.exists());
    let kept: Vec<_> = fs::read_dir(&dir)
        .unwrap()
        .map(|e| e.unwrap().path())
        .collect();
    assert_eq!(kept.len(), 1);
    assert!(kept[0]
        .file_name()
        .unwrap()
        .to_string_lossy()
        .starts_with("settings.json.corrupt."));
    assert_eq!(fs::read_to_string(&kept[0]).unwrap(), "broken");
    assert_eq!(mode(&kept[0]), 0o600);
}

#[test]
fn quarantine_of_a_missing_file_is_not_an_error() {
    assert_eq!(
        pa(&["state-file", "quarantine", "/nonexistent/pa/none"], "").code,
        0
    );
}

#[test]
fn new_parent_folders_are_private() {
    let dir = scratch("dirmode");
    let file = dir.join("a/b/s.json");
    assert_eq!(
        pa(&["state-file", "write", file.to_str().unwrap(), "x"], "").code,
        0
    );
    assert_eq!(mode(&dir.join("a")), 0o700);
    assert_eq!(mode(&dir.join("a/b")), 0o700);
}

#[test]
fn quarantine_copy_is_private_even_for_an_open_source() {
    let dir = scratch("quarmode");
    let file = dir.join("s.json");
    fs::write(&file, "x").unwrap();
    fs::set_permissions(&file, fs::Permissions::from_mode(0o644)).unwrap();
    pa(&["state-file", "quarantine", file.to_str().unwrap()], "");
    for entry in fs::read_dir(&dir).unwrap() {
        assert_eq!(mode(&entry.unwrap().path()), 0o600);
    }
}

#[test]
fn write_new_does_not_replace_a_dangling_link() {
    let dir = scratch("dangling");
    let file = dir.join("l.json");
    std::os::unix::fs::symlink(dir.join("nowhere"), &file).unwrap();
    assert_eq!(
        pa(
            &["state-file", "write-new", file.to_str().unwrap(), "x"],
            ""
        )
        .code,
        3
    );
    assert!(fs::symlink_metadata(&file)
        .unwrap()
        .file_type()
        .is_symlink());
}

#[test]
fn paths_that_are_not_utf8_work() {
    use std::ffi::OsString;
    use std::os::unix::ffi::OsStringExt;
    let dir = scratch("nonutf8");
    let mut name = dir.into_os_string().into_vec();
    name.extend_from_slice(b"/\xff.json");
    let file = OsString::from_vec(name);
    let write = common::pa_os(&[
        OsString::from("state-file"),
        OsString::from("write"),
        file.clone(),
        OsString::from("v"),
    ]);
    assert_eq!(write.code, 0);
    let read = common::pa_os(&[OsString::from("state-file"), OsString::from("read"), file]);
    assert_eq!(read.out, "v");
}
