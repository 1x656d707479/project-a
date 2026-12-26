mod common;

use common::{pa, scratch};
use std::fs;
use std::os::unix::fs::PermissionsExt;

#[test]
fn base64_matches_known_vectors() {
    assert_eq!(pa::clipboard::base64(b""), "");
    assert_eq!(pa::clipboard::base64(b"f"), "Zg==");
    assert_eq!(pa::clipboard::base64(b"fo"), "Zm8=");
    assert_eq!(pa::clipboard::base64(b"foobar"), "Zm9vYmFy");
}

#[test]
fn sha256_matches_known_vectors() {
    assert_eq!(
        pa::clipboard::sha256_hex(b""),
        "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    );
    assert_eq!(
        pa::clipboard::sha256_hex(b"abc"),
        "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    );
    let long = vec![b'a'; 1000];
    assert_eq!(pa::clipboard::sha256_hex(&long).len(), 64);
}

#[test]
fn mime_and_ocr_choices() {
    assert_eq!(pa::clipboard::mime_for("image/jpeg\n"), "image/jpeg");
    assert_eq!(pa::clipboard::mime_for("text/plain"), "image/png");
    assert_eq!(pa::clipboard::mime_for("image/x y"), "image/png");
    assert_eq!(pa::clipboard::ocr_language("List:\neng\nrus\n"), "rus+eng");
    assert_eq!(pa::clipboard::ocr_language("List:\neng\n"), "eng");
}

#[test]
fn text_watch_encodes_stdin() {
    let done = pa(&["clipboard", "text-watch"], "hello");
    assert_eq!(done.code, 0);
    assert_eq!(done.out, "aGVsbG8=\n");
}

#[test]
fn text_watch_drops_a_text_longer_than_the_shell_keeps() {
    let kept = "a".repeat(1_000_000);
    assert!(pa(&["clipboard", "text-watch"], &kept).out.len() > 1_000_000);
    let long = "a".repeat(1_000_001);
    assert_eq!(pa(&["clipboard", "text-watch"], &long).out, "\n");
}

#[test]
fn image_watch_stores_by_hash_with_private_mode() {
    let dir = scratch("imgwatch");
    let done = pa(&["clipboard", "image-watch", dir.to_str().unwrap()], "abc");
    assert_eq!(done.code, 0);
    let file = dir.join("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad.img");
    assert_eq!(done.out, format!("{}\t3\n", file.display()));
    assert_eq!(fs::read(&file).unwrap(), b"abc");
    assert_eq!(
        fs::metadata(&file).unwrap().permissions().mode() & 0o777,
        0o600
    );
    let empty = pa(&["clipboard", "image-watch", dir.to_str().unwrap()], "");
    assert_eq!(empty.out, "");
    let names: Vec<_> = fs::read_dir(&dir).unwrap().flatten().collect();
    assert_eq!(names.len(), 1);
}

#[test]
fn init_makes_private_directories() {
    let root = scratch("clipinit");
    let data = root.join("data");
    let images = data.join("images");
    fs::create_dir_all(&images).unwrap();
    fs::write(data.join("history.json"), "[]").unwrap();
    fs::write(images.join("x.img"), "x").unwrap();
    let done = pa(
        &[
            "clipboard",
            "init",
            data.to_str().unwrap(),
            images.to_str().unwrap(),
        ],
        "",
    );
    assert_eq!(done.code, 0);
    let mode = |p: &std::path::Path| fs::metadata(p).unwrap().permissions().mode() & 0o777;
    assert_eq!(mode(&data), 0o700);
    assert_eq!(mode(&images), 0o700);
    assert_eq!(mode(&data.join("history.json")), 0o600);
    assert_eq!(mode(&images.join("x.img")), 0o600);
}

#[test]
fn path_helpers() {
    assert_eq!(pa::launcher_tools::expand_home("~", "/h"), "/h/");
    assert_eq!(pa::launcher_tools::expand_home("~/a", "/h"), "/h/a");
    assert_eq!(pa::launcher_tools::expand_home("~a", "/h"), "~a");
    assert_eq!(pa::launcher_tools::directory_of("/a/b"), "/a");
    assert_eq!(pa::launcher_tools::directory_of("/a"), "/");
    assert_eq!(pa::launcher_tools::directory_of("a"), ".");
    assert_eq!(pa::launcher_tools::directory_of("/a/b/"), "/a/b/");
}

#[test]
fn complete_path_lists_with_slashes_and_sorts() {
    let dir = scratch("complete");
    fs::create_dir(dir.join("beta")).unwrap();
    fs::write(dir.join("alpha.txt"), "").unwrap();
    fs::write(dir.join(".hidden"), "").unwrap();
    let text = format!("{}/", dir.display());
    let done = pa(&["complete-path", &text], "");
    assert_eq!(done.out, ".hidden\nalpha.txt\nbeta/\n");
    let partial = format!("{}/al", dir.display());
    assert_eq!(
        pa(&["complete-path", &partial], "").out,
        ".hidden\nalpha.txt\nbeta/\n"
    );
    assert_eq!(pa(&["complete-path", "/definitely/not/here/"], "").out, "");
}

#[test]
fn file_index_prunes_hidden_and_respects_limit() {
    let dir = scratch("index");
    fs::create_dir_all(dir.join("a/b")).unwrap();
    fs::create_dir_all(dir.join(".git")).unwrap();
    fs::create_dir_all(dir.join("node_modules/x")).unwrap();
    fs::write(dir.join("a/b/f.txt"), "").unwrap();
    fs::write(dir.join(".git/c"), "").unwrap();
    let done = pa(&["file-index", dir.to_str().unwrap(), "1000"], "");
    let lines: Vec<&str> = done.out.lines().collect();
    assert!(lines.contains(&format!("d{}", dir.display()).as_str()));
    assert!(lines.contains(&format!("f{}/a/b/f.txt", dir.display()).as_str()));
    assert!(!done.out.contains(".git"));
    assert!(!done.out.contains("node_modules"));
    let few = pa(&["file-index", dir.to_str().unwrap(), "2"], "");
    assert_eq!(few.out.lines().count(), 2);
}

#[test]
fn script_scan_lists_executables_with_headers() {
    let dir = scratch("scan");
    fs::create_dir(dir.join("sub")).unwrap();
    let make = |path: &std::path::Path, body: &str, mode: u32| {
        fs::write(path, body).unwrap();
        fs::set_permissions(path, fs::Permissions::from_mode(mode)).unwrap();
    };
    make(&dir.join("one.sh"), "#!/bin/sh\n# title\n", 0o755);
    make(&dir.join("sub/two.sh"), "two\0x", 0o700);
    make(&dir.join("plain.txt"), "no", 0o644);
    make(&dir.join(".hidden.sh"), "no", 0o755);
    let done = pa(&["script-scan", dir.to_str().unwrap(), "/not/a/dir"], "");
    let expected = format!(
        "\u{1e}{0}/one.sh\n#!/bin/sh\n# title\n\u{1e}{0}/sub/two.sh\ntwox",
        dir.display()
    );
    assert_eq!(done.out, expected);
}

#[test]
fn bluetooth_strip_ansi() {
    assert_eq!(
        pa::bluetooth::strip_ansi("\u{1b}[0;94mDevice\u{1b}[0m AA:BB x"),
        "Device AA:BB x"
    );
}

#[test]
fn which_and_unknown() {
    let found = pa(&["which", "sh"], "");
    assert_eq!(found.code, 0);
    assert!(found.out.trim().ends_with("/sh"));
    assert_eq!(pa(&["which", "no-such-program-xyz"], "").code, 1);
    assert_eq!(pa(&["clipboard", "nope"], "").code, 2);
    assert_eq!(pa(&["radio", "toggle", "x"], "").code, 2);
}

#[test]
fn open_dir_is_dispatched_and_refuses_dash() {
    assert_eq!(pa(&["open-dir", "-x"], "").code, 1);
    assert_eq!(pa(&["open-dir", ""], "").code, 1);
}

#[test]
fn dash_paths_are_refused() {
    assert_eq!(pa(&["clipboard", "copy-image", "-x"], "").code, 2);
    assert_eq!(pa(&["clipboard", "ocr", "-x"], "").code, 2);
    assert_eq!(pa(&["play-sound", "-x"], "").code, 2);
}

#[test]
fn strip_ansi_only_removes_colour_sequences() {
    assert_eq!(pa::bluetooth::strip_ansi("a\u{1b}[1;31mb\u{1b}[0mc"), "abc");
    assert_eq!(pa::bluetooth::strip_ansi("a\u{1b}[Kb"), "a\u{1b}[Kb");
}

fn pci(root: &std::path::Path, slot: &str, vendor: Option<&str>, class: Option<&str>) {
    let device = root.join(slot);
    fs::create_dir_all(&device).unwrap();
    if let Some(value) = vendor {
        fs::write(device.join("vendor"), format!("{value}\n")).unwrap();
    }
    if let Some(value) = class {
        fs::write(device.join("class"), format!("{value}\n")).unwrap();
    }
}

#[test]
fn nvidia_display_is_found_by_vendor_and_display_class() {
    use pa::launcher_tools::has_nvidia_display;
    let base = scratch("nvidia");
    let case = |name: &str, devices: &[(&str, Option<&str>, Option<&str>)]| {
        let root = base.join(name);
        fs::create_dir_all(&root).unwrap();
        for (slot, vendor, class) in devices {
            pci(&root, slot, *vendor, *class);
        }
        has_nvidia_display(&root)
    };
    assert!(case(
        "vga",
        &[("0000:01:00.0", Some("0x10de"), Some("0x030000"))]
    ));
    assert!(case(
        "hybrid",
        &[
            ("0000:00:02.0", Some("0x8086"), Some("0x030000")),
            ("0000:01:00.0", Some("0x10de"), Some("0x030200")),
        ]
    ));
    assert!(!case(
        "audio-only",
        &[("0000:01:00.1", Some("0x10de"), Some("0x040300"))]
    ));
    assert!(!case(
        "other-vendors",
        &[
            ("0000:00:02.0", Some("0x8086"), Some("0x030000")),
            ("0000:05:00.0", Some("0x1002"), Some("0x030000")),
        ]
    ));
    assert!(!case(
        "split",
        &[
            ("0000:00:02.0", Some("0x8086"), Some("0x030000")),
            ("0000:01:00.1", Some("0x10de"), Some("0x040300")),
        ]
    ));
    assert!(!case(
        "incomplete",
        &[
            ("0000:01:00.0", Some("0x10de"), None),
            ("0000:02:00.0", None, Some("0x030000")),
        ]
    ));
    assert!(!case("empty", &[]));
    assert!(!has_nvidia_display(&base.join("missing")));
    fs::remove_dir_all(&base).unwrap();
}
