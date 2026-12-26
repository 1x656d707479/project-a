mod common;

use common::{pa, scratch};
use std::fs;

#[test]
fn library_import_scan_delete_cycle() {
    let dir = scratch("walllib");
    let lib = dir.join("lib");
    let src = dir.join("Pic.PNG");
    fs::write(&src, b"abc").unwrap();
    let lib_text = lib.to_str().unwrap();
    let added = pa(
        &[
            "wallpaper-library",
            "import",
            lib_text,
            src.to_str().unwrap(),
        ],
        "",
    );
    assert_eq!(added.code, 0);
    let dest = lib.join("files/ba7816bf8f01cfea.png");
    assert_eq!(
        added.out,
        format!("added ba7816bf8f01cfea {}\n", dest.display())
    );
    assert_eq!(fs::read(&dest).unwrap(), b"abc");
    let again = pa(
        &[
            "wallpaper-library",
            "import",
            lib_text,
            src.to_str().unwrap(),
        ],
        "",
    );
    assert_eq!(
        again.out,
        format!("exists ba7816bf8f01cfea {}\n", dest.display())
    );
    fs::write(lib.join("files/x.tmp.1"), "").unwrap();
    fs::write(lib.join("files/.hid"), "").unwrap();
    fs::write(lib.join("thumbs/ba7816bf8f01cfea.jpg"), "").unwrap();
    let scanned = pa(&["wallpaper-library", "scan", lib_text], "");
    assert_eq!(
        scanned.out,
        "F ba7816bf8f01cfea.png\nT ba7816bf8f01cfea.jpg\n"
    );
    let deleted = pa(
        &["wallpaper-library", "delete", lib_text, "ba7816bf8f01cfea"],
        "",
    );
    assert_eq!(deleted.out, "deleted ba7816bf8f01cfea\n");
    assert!(!dest.exists());
    assert!(!lib.join("thumbs/ba7816bf8f01cfea.jpg").exists());
}

#[test]
fn library_errors() {
    let dir = scratch("walllib2");
    let lib = dir.to_str().unwrap();
    let text = dir.join("a.txt");
    fs::write(&text, "x").unwrap();
    assert_eq!(
        pa(
            &["wallpaper-library", "import", lib, text.to_str().unwrap()],
            ""
        )
        .out,
        "error unsupported\n"
    );
    assert_eq!(
        pa(
            &["wallpaper-library", "import", lib, text.to_str().unwrap()],
            ""
        )
        .code,
        6
    );
    let missing = dir.join("none.png");
    let done = pa(
        &[
            "wallpaper-library",
            "import",
            lib,
            missing.to_str().unwrap(),
        ],
        "",
    );
    assert_eq!(done.code, 3);
    assert_eq!(
        done.out,
        format!("error missing\ndetail {}\n", missing.display())
    );
    assert_eq!(
        pa(&["wallpaper-library", "delete", lib, "../etc"], "").code,
        2
    );
    assert_eq!(
        pa(
            &["wallpaper-library", "delete", lib, "ABCDEF0123456789"],
            ""
        )
        .code,
        2
    );
    assert_eq!(pa(&["wallpaper-library", "bogus", lib], "").code, 2);
    assert_eq!(pa(&["wallpaper-library"], "").code, 2);
}

#[test]
fn library_helpers() {
    assert!(pa::wallpaper_library::valid_id("0123456789abcdef"));
    assert!(!pa::wallpaper_library::valid_id("0123456789abcde"));
    assert!(!pa::wallpaper_library::valid_id("0123456789abcdeg"));
    assert_eq!(pa::wallpaper_library::extension_of("a.b.JPG"), "jpg");
    assert_eq!(pa::wallpaper_library::extension_of("noext"), "");
    assert!(pa::wallpaper_library::supported("webm"));
    assert!(!pa::wallpaper_library::supported(""));
    assert!(!pa::wallpaper_library::supported("txt"));
}

#[test]
fn sample_helpers() {
    assert_eq!(
        pa::wallpaper_sample::od_lines(&[1, 22, 255, 0, 0, 7]),
        "   1  22 255\n   0   0   7\n"
    );
    assert_eq!(
        pa::wallpaper_sample::last_detail("a\nlast line\n"),
        "last line"
    );
    assert_eq!(
        pa::wallpaper_sample::last_detail(&"x".repeat(300)).len(),
        200
    );
    assert!(pa::wallpaper_sample::is_image_source("/a/b.PNG", ""));
    assert!(!pa::wallpaper_sample::is_image_source("/a/b.mp4", ""));
    assert!(pa::wallpaper_sample::is_image_source("/a/b.mp4", "static"));
    assert!(!pa::wallpaper_sample::is_image_source("/a/b.png", "video"));
}

#[test]
fn sample_errors() {
    let dir = scratch("wallsample");
    let file = dir.join("t.txt");
    fs::write(&file, "x").unwrap();
    assert_eq!(
        pa(&["wallpaper-sample", "bogus", "x"], "").out,
        "error usage\n"
    );
    assert_eq!(pa(&["wallpaper-sample", "preview"], "").code, 2);
    assert_eq!(pa(&["wallpaper-sample", "pixels"], "").code, 2);
    let missing = pa(&["wallpaper-sample", "pixels", "/no/such/file.png"], "");
    assert_eq!(missing.code, 3);
    assert_eq!(
        missing.out,
        "error missing\ndetail path: /no/such/file.png\n"
    );
    let folder = pa(&["wallpaper-sample", "pixels", dir.to_str().unwrap()], "");
    assert_eq!(folder.code, 3);
    assert!(folder.out.contains("not a regular file"));
}

#[test]
fn backend_normalizes_arguments() {
    let s = pa::wallpaper_backend::normalize("weird", "zzzzzz", "yes", "0", "0", "45");
    assert_eq!(s.fill, "fill");
    assert_eq!(s.color, "000000");
    assert!(!s.sound && !s.looping && !s.autopause);
    assert_eq!(s.fps, 60);
    let t = pa::wallpaper_backend::normalize("fit", "AbCdEf", "1", "1", "1", "30");
    assert_eq!(
        (t.fill.as_str(), t.color.as_str(), t.sound, t.fps),
        ("fit", "AbCdEf", true, 30)
    );
    assert_eq!(
        pa::wallpaper_backend::normalize("fill", "abc", "0", "1", "1", "60").color,
        "000000"
    );
}

#[test]
fn backend_builds_tool_arguments() {
    let s = pa::wallpaper_backend::normalize("center", "112233", "0", "1", "1", "60");
    let swww = pa::wallpaper_backend::swww_arguments("/p.png", &s);
    assert_eq!(swww.join(" "), "img /p.png --resize no --fill-color 112233ff --transition-type fade --transition-duration 0.6");
    assert_eq!(
        pa::wallpaper_backend::video_options(&s),
        "loop no-audio hwdec=auto video-unscaled=yes background=color background-color=#112233"
    );
    let names = vec!["eDP-1".to_string(), "HDMI-A-1".to_string()];
    let engine = pa::wallpaper_backend::engine_arguments(&names, "/w", &s);
    assert_eq!(
        engine.join(" "),
        "--screen-root eDP-1 --screen-root HDMI-A-1 --scaling default --fps 60 --silent --bg /w"
    );
}

#[test]
fn backend_parses_outputs() {
    let hypr = "Monitor eDP-1 (ID 0):\n\t1920x1200@165 at 0x0\nMonitor DP-2 (ID 1):\n";
    assert_eq!(
        pa::wallpaper_backend::parse_hypr_outputs(hypr),
        vec!["eDP-1", "DP-2"]
    );
    let randr = "eDP-1 \"BOE\"\n  Enabled: yes\nHDMI-A-1 \"X\"\n";
    assert_eq!(
        pa::wallpaper_backend::parse_randr_outputs(randr),
        vec!["eDP-1", "HDMI-A-1"]
    );
}

#[test]
fn backend_errors_do_not_touch_wallpaper() {
    assert_eq!(pa(&["wallpaper-backend"], "").out, "error usage\n");
    assert_eq!(pa(&["wallpaper-backend", "static", "rel.png"], "").code, 2);
    assert_eq!(
        pa(&["wallpaper-backend", "static", "/no/such.png"], "").code,
        3
    );
    let dir = scratch("wallbackend");
    let file = dir.join("a.png");
    fs::write(&file, "x").unwrap();
    assert_eq!(
        pa(&["wallpaper-backend", "bogus", file.to_str().unwrap()], "").code,
        2
    );
}

#[test]
fn pids_named_finds_itself_by_comm() {
    let comm = fs::read_to_string("/proc/self/comm").unwrap();
    let pids = pa::wallpaper_backend::pids_named(comm.trim_end());
    assert!(pids.contains(&(std::process::id() as i32)));
    assert!(pa::wallpaper_backend::pids_named("no-such-process-name").is_empty());
}

#[test]
fn library_ignores_and_cleans_stale_temp_files() {
    let dir = scratch("wallstale");
    let lib = dir.join("lib");
    let src = dir.join("a.png");
    fs::write(&src, b"abc").unwrap();
    fs::create_dir_all(lib.join("files")).unwrap();
    let stale = lib.join("files/ba7816bf8f01cfea.png.tmp.1");
    fs::write(&stale, "partial").unwrap();
    let done = pa(
        &[
            "wallpaper-library",
            "import",
            lib.to_str().unwrap(),
            src.to_str().unwrap(),
        ],
        "",
    );
    assert!(done.out.starts_with("added ba7816bf8f01cfea "));
    assert!(!stale.exists());
}

#[test]
fn sample_safe_path_never_starts_with_dash() {
    assert_eq!(pa::wallpaper_sample::safe_path("/a/b.png"), "/a/b.png");
    assert_eq!(pa::wallpaper_sample::safe_path("-write"), "./-write");
    assert_eq!(pa::wallpaper_sample::safe_path("msl:x"), "./msl:x");
}
