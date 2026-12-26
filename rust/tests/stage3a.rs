mod common;

use common::{pa, scratch};
use std::fs;

#[test]
fn a11y_validation() {
    use pa::a11y::{scale_ok, size_ok, theme_ok};
    assert!(theme_ok("Adwaita"));
    assert!(theme_ok("Bibata Modern-Ice_2.0"));
    assert!(!theme_ok(""));
    assert!(!theme_ok("bad;theme"));
    assert!(!theme_ok("a'b"));
    assert_eq!(size_ok("24"), Some(24));
    assert_eq!(size_ok("8"), Some(8));
    assert_eq!(size_ok("128"), Some(128));
    assert_eq!(size_ok("7"), None);
    assert_eq!(size_ok("129"), None);
    assert_eq!(size_ok("999999999999"), None);
    assert_eq!(size_ok("1x"), None);
    assert_eq!(size_ok(""), None);
    for good in ["1", "2", "0.5", "1.0", "1.25", "2.0", "2.99"] {
        assert!(scale_ok(good), "{good}");
    }
    for bad in ["", "3", "3.0", "5.0", "1.", "1.234", ".5", "a", "1,5", "10"] {
        assert!(!scale_ok(bad), "{bad}");
    }
    assert_eq!(pa(&["a11y", "set-cursor", "bad;theme", "40"], "").code, 2);
    assert_eq!(
        pa(&["a11y", "set-cursor", "Fancy", "999"], "").out,
        "error size\n"
    );
    assert_eq!(pa(&["a11y", "text-scale", "5.0"], "").code, 2);
    assert_eq!(pa(&["a11y", "caret-blink", "maybe"], "").code, 2);
    assert_eq!(pa(&["a11y", "bogus"], "").code, 2);
}

#[test]
fn cursor_themes_need_a_cursors_folder_and_are_unique() {
    let a = scratch("cur-a");
    let b = scratch("cur-b");
    fs::create_dir_all(a.join("Fancy/cursors")).unwrap();
    fs::create_dir_all(a.join("NoCursors/icons")).unwrap();
    fs::create_dir_all(a.join(".hidden/cursors")).unwrap();
    fs::create_dir_all(b.join("Fancy/cursors")).unwrap();
    fs::create_dir_all(b.join("Alpha/cursors")).unwrap();
    fs::write(b.join("file"), "").unwrap();
    let list = pa::a11y::cursor_themes(&[a, b, "/nonexistent/pa".into()]);
    assert_eq!(list, vec!["Alpha", "Fancy"]);
}

#[test]
fn camera_device_and_control_parsing() {
    use pa::cameras::*;
    assert!(dev_ok("/dev/video0"));
    assert!(dev_ok("/dev/video12"));
    assert!(!dev_ok("/dev/video123"));
    assert!(!dev_ok("/dev/video"));
    assert!(!dev_ok("/dev/sda"));
    assert!(!dev_ok("/dev/video0;x"));
    let listing = "Stub Cam (usb-0000:00:14.0-8):\n\t/dev/video0\n\t/dev/video1\n\t/dev/media0\n\nOther:\n\t/dev/video4\n";
    assert_eq!(
        parse_devices(listing),
        vec![
            (
                "Stub Cam (usb-0000:00:14.0-8)".to_string(),
                "/dev/video0".to_string()
            ),
            (
                "Stub Cam (usb-0000:00:14.0-8)".to_string(),
                "/dev/video1".to_string()
            ),
            ("Other".to_string(), "/dev/video4".to_string())
        ]
    );
    assert!(can_capture(
        "Driver Info:\n\tVideo Capture\nDevice Caps      : 0x84a00001\n\t\tVideo Capture\n"
    ));
    assert!(!can_capture(
        "Driver Info:\n\tVideo Capture\nDevice Caps      : 0x0\n\t\tMetadata Capture\n"
    ));
    assert!(!can_capture(""));
    let line = "                     contrast 0x00980901 (int)    : min=0 max=100 step=1 default=32 value=40";
    let control = parse_control(line).unwrap();
    assert_eq!(control_line(&control), "contrast|int|0|100|1|32|40|no");
    let flag =
        "         white_balance_automatic 0x0098090c (bool)   : default=1 value=1 flags=inactive";
    assert_eq!(
        control_line(&parse_control(flag).unwrap()),
        "white_balance_automatic|bool|0|1|1|1|1|yes"
    );
    let negative = "   exposure 0x009a0902 (int)    : min=-5 max=5 step=1 default=-1 value=-2";
    assert_eq!(
        control_line(&parse_control(negative).unwrap()),
        "exposure|int|-5|5|1|-1|-2|no"
    );
    assert!(parse_control("User Controls").is_none());
    assert!(parse_control("menu_ctl 0x1 (menu) : min=0").is_none());
    assert!(name_ok("contrast_2"));
    assert!(!name_ok("Contrast"));
    assert!(!name_ok("a;b"));
    assert!(!name_ok(""));
    assert!(value_ok("55"));
    assert!(value_ok("-3"));
    assert!(!value_ok("-"));
    assert!(!value_ok("1;2"));
    assert!(!value_ok(""));
    assert_eq!(
        pa(&["cameras", "set", "/dev/sda", "contrast", "5"], "").code,
        2
    );
    assert_eq!(
        pa(&["cameras", "controls", "/dev/video0;x"], "").out,
        "error device\n"
    );
}

#[test]
fn bluetooth_parsing() {
    use pa::bluetooth::*;
    assert!(mac_ok("AA:BB:CC:DD:EE:01"));
    assert!(mac_ok("aa:bb:cc:dd:ee:ff"));
    assert!(!mac_ok("AA:BB:CC:DD:EE"));
    assert!(!mac_ok("AA:BB:CC:DD:EE:0G"));
    assert!(!mac_ok("x; touch /tmp/pa-injected"));
    assert!(!mac_ok("AA-BB-CC-DD-EE-01"));
    let info = "Device AA:BB:CC:DD:EE:01 (public)\n\tName: Stub\n\tPaired: yes\n\tBattery Percentage: 0x5a (90)\n";
    assert_eq!(field(info, "Paired"), "yes");
    assert_eq!(field(info, "Missing"), "");
    assert_eq!(field(info, "Battery Percentage"), "0x5a (90)");
    assert_eq!(battery("0x5a (90)"), "90");
    assert_eq!(battery(""), "");
    assert_eq!(battery("n/a"), "n/a");
    assert_eq!(battery("a (b) (7)"), "7");
    assert_eq!(
        parse_device("Device AA:BB:CC:DD:EE:01 Stub Headphones"),
        Some(("AA:BB:CC:DD:EE:01".into(), "Stub Headphones".into()))
    );
    assert_eq!(
        parse_device("Device AA:BB:CC:DD:EE:01"),
        Some(("AA:BB:CC:DD:EE:01".into(), String::new()))
    );
    assert_eq!(parse_device("Controller AA:BB:CC:DD:EE:01 x"), None);
    assert_eq!(parse_device("Device not-a-mac name"), None);
    assert_eq!(parse_device(""), None);
}

#[test]
fn vpn_parsing_and_validation() {
    use pa::vpn::*;
    assert!(uuid_ok("55555555-5555-5555-5555-555555555555"));
    assert!(!uuid_ok("55555555-5555-5555-5555-55555555555"));
    assert!(!uuid_ok("5555555g-5555-5555-5555-555555555555"));
    assert!(!uuid_ok(""));
    assert_eq!(
        list_line("vpn:no:uuid:PA Office").as_deref(),
        Some("vpn|no|uuid|PA Office")
    );
    assert_eq!(
        list_line("wireguard:yes:u:a:b").as_deref(),
        Some("wireguard|yes|u|a:b")
    );
    assert_eq!(list_line("802-11-wireless:yes:u:Home"), None);
    assert_eq!(list_line("vpn:no:uuid"), None);
}

#[test]
fn vpn_profile_kind_is_detected_from_the_file() {
    use pa::vpn::detect_kind;
    let wg = "# my tunnel\n[Interface]\nPrivateKey = abc\nAddress = 10.0.0.2/32\n\n[Peer]\nPublicKey = def\nEndpoint = 1.2.3.4:51820\n";
    assert_eq!(detect_kind("/home/u/office.conf", wg), "wireguard");
    assert_eq!(
        detect_kind("/home/u/office", "  [INTERFACE]  \nx"),
        "wireguard"
    );
    let ovpn = "client\ndev tun\nproto udp\nremote vpn.example.org 1194\n";
    assert_eq!(detect_kind("/home/u/work.conf", ovpn), "openvpn");
    assert_eq!(detect_kind("/home/u/work.ovpn", "anything"), "openvpn");
    assert_eq!(
        detect_kind("/home/u/x.conf", "<ca>\nMIIB\n</ca>\n"),
        "openvpn"
    );
    assert_eq!(
        detect_kind("/home/u/x.conf", "remote vpn.example.org\n"),
        "unknown"
    );
    assert_eq!(
        detect_kind("/home/u/x.conf", "; client\n# remote a\n"),
        "unknown"
    );
    assert_eq!(detect_kind("/home/u/notes.txt", "hello\n"), "unknown");
    assert_eq!(detect_kind("/home/u/empty.conf", ""), "unknown");
}

#[test]
fn tor_validation_and_log_parsing() {
    use pa::tor::*;
    assert!(dir_ok("/home/u/.local/state/tor"));
    assert!(!dir_ok("relative/dir"));
    assert!(!dir_ok("/tmp/a b"));
    assert!(!dir_ok("/tmp/a;b"));
    assert!(!dir_ok(""));
    assert!(port_ok("9050"));
    assert!(port_ok("1024"));
    assert!(port_ok("65535"));
    assert!(!port_ok("1023"));
    assert!(!port_ok("65536"));
    assert!(!port_ok("90a"));
    assert!(!port_ok(""));
    let log = "Nov 15 Bootstrapped 5% (conn)\nNov 15 Bootstrapped 100% (done)\nnoise\n";
    assert_eq!(bootstrap(log), "100");
    assert_eq!(bootstrap("nothing"), "");
    assert_eq!(pid_text("1234\n"), Some(1234));
    assert_eq!(pid_text(""), None);
    assert_eq!(pid_text("12a"), None);
    assert_eq!(
        pa(&["tor", "status", "relative/dir"], "").out,
        "error dir\n"
    );
    assert_eq!(pa(&["tor", "bogus", "/tmp/pa-tor-none"], "").code, 2);
}

#[test]
fn timezone_validation() {
    use pa::timezone::*;
    assert!(valid_zone("Europe/Moscow"));
    assert!(valid_zone("Etc/GMT+3"));
    assert!(valid_zone("America/Port-au-Prince"));
    assert!(!valid_zone(""));
    assert!(!valid_zone("../../etc/passwd;rm"));
    assert!(!valid_zone("/etc/passwd"));
    assert!(!valid_zone("a b"));
    assert_eq!(
        zone_from_link("../usr/share/zoneinfo/Europe/Moscow"),
        "Europe/Moscow"
    );
    assert_eq!(zone_from_link("/etc/other"), "/etc/other");
    assert_eq!(
        pa(&["timezone", "set", "../../etc/passwd;rm"], "").out,
        "error name\n"
    );
    assert_eq!(pa(&["timezone", "set-ntp", "maybe"], "").code, 2);
    assert_eq!(pa(&["timezone", "bogus"], "").code, 2);
}

#[test]
fn a_device_name_cannot_forge_fields() {
    use pa::bluetooth::flat_name;
    assert_eq!(
        flat_name("Fake|yes|yes|audio-headset"),
        "Fake yes yes audio-headset"
    );
    assert_eq!(flat_name("Line\none\tTab"), "Line one Tab");
    assert_eq!(flat_name("Plain Name"), "Plain Name");
}
