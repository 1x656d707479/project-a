mod common;

use common::{pa, scratch};
use std::fs;

#[test]
fn dev_ok_accepts_only_plain_device_paths() {
    use pa::disks::dev_ok;
    assert!(dev_ok("/dev/sda1"));
    assert!(dev_ok("/dev/mapper/vg-root"));
    assert!(dev_ok("/dev/nvme0n1p2"));
    assert!(!dev_ok(""));
    assert!(!dev_ok("/dev/"));
    assert!(!dev_ok("/dev/sda1;rm"));
    assert!(!dev_ok("/dev/sd a"));
    assert!(!dev_ok("/dev/-x"));
    assert!(!dev_ok("/dev/$(id)"));
    assert!(!dev_ok("/tmp/sda1"));
    assert!(!dev_ok("sda1"));
}

#[test]
fn disks_refuses_unsafe_devices_and_unknown_actions() {
    let done = pa(&["disks", "mount", "/dev/sda1;rm"], "");
    assert_eq!((done.code, done.out.as_str()), (2, "error device\n"));
    let done = pa(&["disks", "bogus"], "");
    assert_eq!((done.code, done.out.as_str()), (2, "error usage\n"));
    assert_eq!(pa(&["disks"], "").code, 2);
}

#[test]
fn last_line_takes_the_final_line_only() {
    use pa::disks::last_line;
    assert_eq!(last_line("a\nb\nc\n"), "c");
    assert_eq!(last_line("single"), "single");
    assert_eq!(last_line(""), "");
}

#[test]
fn fonts_keep_the_first_family_sorted_and_unique() {
    let text = "Test Mono,Test Mono Bold\nAnother Mono\nSerif Test,Serif\nTest Mono\n\n";
    let list = pa::fonts::families(text);
    assert_eq!(list, vec!["", "Another Mono", "Serif Test", "Test Mono"]);
    assert_eq!(pa(&["fonts", "bogus"], "").code, 2);
}

#[test]
fn xkb_parse_reads_layouts_and_grp_switches() {
    let text = "! model\n  pc105  Generic\n\n! layout\n  us  English (US)\n  ru\tRussian\n  xx\n\n! option\n  grp  Switching\n  grp:win_space_toggle  Win+Space\n  caps:none  Disable\n";
    assert_eq!(
        pa::xkb_list::parse(text, "layout", false),
        vec!["us|English (US)", "ru|Russian"]
    );
    assert_eq!(
        pa::xkb_list::parse(text, "option", true),
        vec!["grp:win_space_toggle|Win+Space"]
    );
}

#[test]
fn xkb_list_reports_a_missing_file_before_the_action() {
    let dir = scratch("xkb");
    let file = dir.join("evdev.lst");
    fs::write(&file, "! layout\n  us  English\n").unwrap();
    std::env::set_var("XKB_RULES_LST", &file);
    let done = pa(&["xkb-list", "layouts"], "");
    assert_eq!((done.code, done.out.as_str()), (0, "us|English\n"));
    assert_eq!(pa(&["xkb-list", "bogus"], "").code, 2);
    std::env::set_var("XKB_RULES_LST", dir.join("none"));
    let done = pa(&["xkb-list", "layouts"], "");
    assert_eq!((done.code, done.out.as_str()), (1, "error missing\n"));
}

#[test]
fn terminal_choice_follows_the_environment_then_the_list() {
    use pa::detect_terminal::choose;
    let all = |_: &str| true;
    let none = |_: &str| false;
    assert_eq!(
        choose(Some("/usr/bin/foot -e"), &all).as_deref(),
        Some("foot")
    );
    assert_eq!(
        choose(Some("missing"), &|n| n == "xdg-terminal-exec").as_deref(),
        Some("xdg-terminal-exec")
    );
    assert_eq!(
        choose(None, &|n| n == "alacritty" || n == "xterm").as_deref(),
        Some("alacritty")
    );
    assert_eq!(choose(Some(""), &|n| n == "st").as_deref(), Some("st"));
    assert_eq!(choose(None, &none), None);
}

#[test]
fn paste_picks_the_shortcut_by_window_class() {
    use pa::paste_active::{back_count, modifiers};
    assert_eq!(modifiers("  \"class\": \"kitty\",\n"), "CTRL SHIFT");
    assert_eq!(
        modifiers("  \"class\": \"Gnome-Terminal\",\n"),
        "CTRL SHIFT"
    );
    assert_eq!(
        modifiers("  \"class\": \"firefox\",\n  \"title\": \"kitty tips\"\n"),
        "CTRL"
    );
    assert_eq!(modifiers(""), "CTRL");
    assert_eq!(back_count("2"), 2);
    assert_eq!(back_count(""), 0);
    assert_eq!(back_count("-1"), 0);
    assert_eq!(back_count("1x"), 0);
}

#[test]
fn touchpad_helpers() {
    use pa::touchpad_auto::{has_line, hyphenate, legacy_from};
    assert_eq!(hyphenate("SYNA Touchpad 01"), "syna-touchpad-01");
    assert!(has_line(
        "A=1\nID_INPUT_TOUCHPAD=1\n",
        "ID_INPUT_TOUCHPAD=1"
    ));
    assert!(!has_line("ID_INPUT_TOUCHPAD=10\n", "ID_INPUT_TOUCHPAD=1"));
    let ps =
        "10 pgrep -af touchpad.*watch\n20 /usr/bin/touchpad-auto status\n30 sh touchpad-watch.sh\n";
    assert_eq!(legacy_from(ps).as_deref(), Some("sh touchpad-watch.sh"));
    assert_eq!(legacy_from("40 sleep 5\n"), None);
    assert_eq!(pa(&["touchpad-auto", "bogus"], "").code, 2);
}

#[test]
fn pick_dialog_arguments() {
    use pa::pick_file::{theme_args, wallpaper_args};
    let open = theme_args("zenity", "open", "/home/u", "theme.json", "Theme");
    assert_eq!(
        open,
        vec![
            "--file-selection",
            "--title=Theme",
            "--filename=/home/u/",
            "--file-filter=Theme | *.json"
        ]
    );
    let save = theme_args("yad", "save", "/home/u", "mine.json", "Theme");
    assert_eq!(
        save,
        vec![
            "--file",
            "--save",
            "--confirm-overwrite",
            "--title=Theme",
            "--filename=/home/u/mine.json"
        ]
    );
    let kde = theme_args("kdialog", "open", "/home/u", "x", "Language");
    assert_eq!(kde, vec!["--getopenfilename", "/home/u", "*.json|Language"]);
    let vpn = pa::pick_file::files_args("kdialog", "/p", "*.conf *.ovpn", "VPN profile");
    assert_eq!(
        vpn,
        vec!["--getopenfilename", "/p", "*.conf *.ovpn|VPN profile"]
    );
    let wall = wallpaper_args("qarma", "/p", "*.png *.jpg");
    assert_eq!(
        wall,
        vec![
            "--file-selection",
            "--title=Wallpaper",
            "--filename=/p/",
            "--file-filter=Wallpaper | *.png *.jpg"
        ]
    );
    assert_eq!(pa(&["theme-pick", "bogus"], "").code, 2);
}

#[test]
fn first_dialog_prefers_zenity() {
    use pa::pick_file::first_dialog;
    let build = |_: &str| Vec::new();
    assert_eq!(first_dialog(&|_| true, &build).unwrap().program, "zenity");
    assert_eq!(
        first_dialog(&|n| n == "yad" || n == "qarma", &build)
            .unwrap()
            .program,
        "yad"
    );
    assert!(first_dialog(&|_| false, &build).is_none());
}

#[test]
fn camera_name_cleaning_and_filter() {
    use pa::camera_users::{clean_name, skipped};
    assert_eq!(clean_name(b"web|cam\x01\n"), "webcam");
    assert!(skipped(""));
    assert!(skipped("pipewire-pulse"));
    assert!(skipped("wireplumber"));
    assert!(!skipped("firefox"));
}

#[test]
fn camera_users_reads_the_process_table() {
    use std::os::unix::fs::symlink;
    let root = scratch("cam");
    let dev = root.join("dev");
    let procs = root.join("proc");
    fs::create_dir_all(&dev).unwrap();
    fs::create_dir_all(&procs).unwrap();
    let add = |pid: &str, comm: &str, target: &str| {
        let fd = procs.join(pid).join("fd");
        fs::create_dir_all(&fd).unwrap();
        fs::write(procs.join(pid).join("comm"), format!("{comm}\n")).unwrap();
        symlink(target, fd.join("5")).unwrap();
    };
    add("100", "firefox", "/dev/video0");
    add("101", "pipewire", "/dev/video0");
    add("102", "other", "/dev/null");
    add("20", "zoom", "/dev/video2");
    fs::create_dir_all(procs.join("self")).unwrap();
    assert!(pa::camera_users::users(&dev, &procs).is_empty());
    fs::write(dev.join("video0"), "").unwrap();
    assert_eq!(
        pa::camera_users::users(&dev, &procs),
        vec!["100|firefox", "20|zoom"]
    );
}

#[test]
fn wallpaper_tools_lists_every_tool_and_a_manager() {
    let done = pa(&["wallpaper-tools"], "");
    let lines: Vec<&str> = done.out.lines().collect();
    assert_eq!(done.code, 0);
    assert_eq!(lines.len(), 7);
    assert!(lines[..6]
        .iter()
        .all(|l| l.ends_with(" yes") || l.ends_with(" no")));
    assert!(lines[6].starts_with("manager "));
}

#[test]
fn paste_back_count_is_capped() {
    assert_eq!(pa::paste_active::back_count("4000000000"), 100);
    assert_eq!(pa::paste_active::back_count("99999999999999"), 0);
}

#[test]
fn programs_must_be_executable() {
    use std::os::unix::fs::PermissionsExt;
    let dir = scratch("exec");
    let plain = dir.join("pa-plain-tool");
    fs::write(&plain, "x").unwrap();
    let original = std::env::var_os("PATH").unwrap_or_default();
    let mut paths = vec![dir.clone()];
    paths.extend(std::env::split_paths(&original));
    std::env::set_var("PATH", std::env::join_paths(paths).unwrap());
    assert!(!pa::util::has_program("pa-plain-tool"));
    fs::set_permissions(&plain, fs::Permissions::from_mode(0o755)).unwrap();
    assert!(pa::util::has_program("pa-plain-tool"));
    std::env::set_var("PATH", original);
}
