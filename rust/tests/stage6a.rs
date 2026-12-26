mod common;

use common::{pa, scratch};
use std::fs;

#[test]
fn cksum_matches_posix_vectors() {
    assert_eq!(pa::files_tools::cksum(b""), 4294967295);
    assert_eq!(pa::files_tools::cksum(b"abc"), 1219131554);
    assert_eq!(pa::files_tools::cksum(b"123456789"), 930766865);
}

#[test]
fn archive_entries_follow_bsdtar_listing() {
    let file = "-rw-r--r--  0 user group      5 Nov 15 12:00 d/f.txt";
    assert_eq!(
        pa::files_tools::archive_entry(file).unwrap(),
        "entry\tf\t5\tNov 15 12:00\td/f.txt"
    );
    let dir = "drwxr-xr-x  0 user group      0 Nov 15 12:00 ./d/";
    assert_eq!(
        pa::files_tools::archive_entry(dir).unwrap(),
        "entry\td\t0\tNov 15 12:00\td"
    );
    let link = "lrwxrwxrwx  0 user group      0 Nov 15 12:00 d/lnk -> f.txt";
    assert_eq!(
        pa::files_tools::archive_entry(link).unwrap(),
        "entry\tl\t0\tNov 15 12:00\td/lnk"
    );
    let hard = "hrw-r--r--  0 user group      0 Nov 15 12:00 d/h link to d/f.txt";
    assert_eq!(
        pa::files_tools::archive_entry(hard).unwrap(),
        "entry\tf\t0\tNov 15 12:00\td/h"
    );
    assert!(pa::files_tools::archive_entry("crw-r--r-- 0 u g 0 Nov 15 12:00 dev").is_none());
    assert!(pa::files_tools::archive_entry("drwxr-xr-x 0 u g 0 Nov 15 12:00 ./").is_none());
}

#[test]
fn archive_error_classification() {
    let classify = pa::files_tools::classify_archive_error;
    assert_eq!(classify("Passphrase required", false), "encrypted");
    assert_eq!(
        classify("Unrecognized archive format", false),
        "unsupported"
    );
    assert_eq!(classify("Truncated input", false), "corrupt");
    assert_eq!(classify("", true), "timeout");
    assert_eq!(classify("whatever", false), "failed");
    assert_eq!(
        pa::files_tools::escape_pattern("a[1]*?\\b"),
        "a\\[1\\]\\*\\?\\\\b"
    );
}

#[test]
fn archive_usage_and_missing() {
    assert_eq!(pa(&["files-archive"], "").out, "error usage\n");
    assert_eq!(pa(&["files-archive", "list", "rel.tar"], "").code, 2);
    let missing = pa(&["files-archive", "list", "/no/such.tar"], "");
    assert_eq!((missing.code, missing.out.as_str()), (3, "error missing\n"));
}

#[test]
fn info_reports_file_and_folder() {
    let dir = scratch("filesinfo");
    let file = dir.join("a.txt");
    fs::write(&file, "hello").unwrap();
    fs::write(dir.join("b.txt"), "x").unwrap();
    let done = pa(&["files-info", file.to_str().unwrap()], "");
    assert_eq!(done.code, 0);
    assert!(done.out.starts_with(&format!(
        "name|||a.txt\npath|||{}\ntype|||regular file\n",
        file.display()
    )));
    assert!(done.out.contains("size|||5\n"));
    let folder = pa(&["files-info", dir.to_str().unwrap()], "");
    assert!(folder.out.contains("type|||directory\n"));
    assert!(folder.out.contains("items|||2\n"));
    assert_eq!(pa(&["files-info", "rel"], "").code, 2);
    assert_eq!(
        pa(&["files-info", "/no/such/path"], "").out,
        "error missing\n"
    );
}

#[test]
fn places_lists_existing_folders() {
    let home = scratch("filesplaces");
    fs::create_dir_all(home.join("Documents")).unwrap();
    fs::create_dir_all(home.join(".local/share/Trash/files")).unwrap();
    let mut out = Vec::new();
    let home_text = home.to_str().unwrap();
    assert_eq!(pa::files_tools::places(home_text, "", &mut out), 0);
    let text = String::from_utf8(out).unwrap();
    assert!(text.starts_with(&format!("HOME|||{home_text}\n")));
    assert!(text
        .lines()
        .any(|l| l.starts_with("DOCUMENTS|||") && l.ends_with("/Documents")));
    assert!(text.contains(&format!("TRASH|||{home_text}/.local/share/Trash/files\n")));
}

#[test]
fn devices_validation_and_access() {
    assert_eq!(
        pa(&["files-devices", "mount", "sda1"], "").out,
        "error usage\n"
    );
    assert_eq!(pa(&["files-devices", "unmount"], "").code, 2);
    assert_eq!(pa(&["files-devices", "bogus"], "").code, 2);
    let dir = scratch("filesaccess");
    let done = pa(
        &[
            "files-devices",
            "access",
            "rel",
            "/no/such/dir",
            dir.to_str().unwrap(),
        ],
        "",
    );
    assert_eq!(
        done.out,
        format!("missing\t/no/such/dir\nok\t{}\n", dir.display())
    );
    assert_eq!(
        pa::files_tools::access_state("/proc/self/environ"),
        "missing"
    );
}

#[test]
fn preview_validation() {
    assert_eq!(pa(&["files-preview", "frame", "rel", "/x"], "").code, 2);
    assert_eq!(pa(&["files-preview", "frame", "/x", "rel"], "").code, 2);
    assert_eq!(
        pa(&["files-preview", "frame", "/no/such.mp4", "/tmp/x"], "").code,
        3
    );
    assert_eq!(pa(&["files-preview", "bogus"], "").code, 2);
}

#[test]
fn places_skips_paths_with_newlines() {
    let home = scratch("filesplaces2");
    let forged = format!("{}/x\nDOWNLOAD|||/etc", home.display());
    fs::create_dir_all(format!("{forged}/Trash/files")).unwrap();
    let mut out = Vec::new();
    assert_eq!(
        pa::files_tools::places(home.to_str().unwrap(), &forged, &mut out),
        0
    );
    let text = String::from_utf8(out).unwrap();
    assert!(!text.lines().any(|l| l == "DOWNLOAD|||/etc"));
    assert!(!text.contains("TRASH|||"));
}
