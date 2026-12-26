mod common;

use common::{pa, scratch};

#[test]
fn scan_request_helpers() {
    use pa::network::{object_path, wifi_interfaces};
    assert_eq!(
        object_path("o \"/org/freedesktop/NetworkManager/Devices/3\"\n").as_deref(),
        Some("/org/freedesktop/NetworkManager/Devices/3")
    );
    assert_eq!(
        object_path("o \"/org/freedesktop/NetworkManager/Devices/\""),
        None
    );
    assert_eq!(
        object_path("o \"/org/freedesktop/NetworkManager/Devices/3 x\""),
        None
    );
    assert_eq!(object_path("o \"/tmp/evil/Devices/3\""), None);
    assert_eq!(object_path("Failed to call method: Access denied"), None);
    assert_eq!(object_path(""), None);
    let status = "enp1s0:ethernet\nwlan0:wifi\nwlan1:wifi\np2p-dev-wlan0:wifi-p2p\n-evil:wifi\nlo:loopback\n";
    assert_eq!(wifi_interfaces(status), vec!["wlan0", "wlan1"]);
    assert!(wifi_interfaces("").is_empty());
}

#[test]
fn scan_failures_are_told_apart() {
    use pa::network::scan_failure_is_auth;
    assert!(scan_failure_is_auth("Call failed: Access denied"));
    assert!(scan_failure_is_auth(
        "Call failed: Interactive authentication required."
    ));
    assert!(scan_failure_is_auth("Not authorized to control networking"));
    assert!(scan_failure_is_auth("PermissionDenied"));
    assert!(!scan_failure_is_auth(
        "Call failed: Scanning not allowed immediately following previous scan"
    ));
    assert!(!scan_failure_is_auth("Call failed: No such device"));
    assert!(!scan_failure_is_auth(""));
}

#[test]
fn ipv4_validation() {
    use pa::network::ip_ok;
    assert!(ip_ok("1.1.1.1"));
    assert!(ip_ok("255.255.255.0"));
    assert!(!ip_ok("256.1.1.1"));
    assert!(!ip_ok("1.1.1"));
    assert!(!ip_ok("1.1.1.1.1"));
    assert!(!ip_ok("a.b.c.d"));
    assert!(!ip_ok(""));
    assert!(!ip_ok("1..1.1"));
}

#[test]
fn ipv6_validation() {
    use pa::network::ip6_ok;
    assert!(ip6_ok("2606:4700:4700::1111"));
    assert!(ip6_ok("::1"));
    assert!(ip6_ok("fe80::1"));
    assert!(!ip6_ok("zz:zz"));
    assert!(!ip6_ok("1111"));
    assert!(!ip6_ok(":1:2"));
    assert!(!ip6_ok("1:2:"));
    assert!(!ip6_ok("1::::2"));
    assert!(!ip6_ok(""));
}

#[test]
fn uuid_and_device_validation() {
    use pa::network::{dev_ok, uuid_ok};
    assert!(uuid_ok("11111111-1111-1111-1111-111111111111"));
    assert!(!uuid_ok("not-a-uuid"));
    assert!(!uuid_ok("11111111-1111-1111-1111-11111111111g"));
    assert!(dev_ok("wlan0"));
    assert!(dev_ok("br-1:a.b_c"));
    assert!(!dev_ok("bad name"));
    assert!(!dev_ok(""));
}

#[test]
fn nmcli_line_mapping() {
    use pa::network::{pipe2, pipe4};
    assert_eq!(pipe4("a:b:c:d:e"), "a|b|c|d:e");
    assert_eq!(pipe4("*:72:WPA2:PA Home"), "*|72|WPA2|PA Home");
    assert_eq!(pipe4("short"), "short");
    assert_eq!(
        pipe2("ipv4.dns:1.1.1.1,1.0.0.1"),
        "ipv4.dns|1.1.1.1,1.0.0.1"
    );
    assert_eq!(pipe2("plain"), "plain");
}

#[test]
fn network_usage_without_nmcli_is_exit_3_or_usage() {
    let done = pa(&["network", "bogus"], "");
    assert!(done.code == 3 || done.code == 2);
    if done.code == 3 {
        assert_eq!(done.out.trim(), "error nmcli");
    } else {
        assert_eq!(done.out.trim(), "error usage");
    }
}

#[test]
fn theme_name_validation() {
    use pa::system_theme::valid;
    assert!(valid("Adwaita-dark"));
    assert!(valid("My Theme 1.0+x_y"));
    assert!(!valid(""));
    assert!(!valid("a;b"));
    assert!(!valid("a/b"));
    assert!(!valid("a'b"));
}

#[test]
fn ini_key_replacement() {
    use pa::system_theme::set_ini_text;
    let src = "[Settings]\ngtk-theme-name=Old\ngtk-font-name=Sans 11\n";
    assert_eq!(
        set_ini_text(src, "gtk-theme-name", "New"),
        "[Settings]\ngtk-theme-name=New\ngtk-font-name=Sans 11\n"
    );
    assert_eq!(
        set_ini_text(src, "gtk-application-prefer-dark-theme", "1"),
        "[Settings]\ngtk-theme-name=Old\ngtk-font-name=Sans 11\ngtk-application-prefer-dark-theme=1\n"
    );
}

#[test]
fn theme_listings() {
    use pa::system_theme::{list_gtk, list_kvantum};
    let root = scratch("themes");
    for dir in ["A/gtk-3.0", "B/gtk-4.0", "C/other", ".Hidden/gtk-3.0"] {
        std::fs::create_dir_all(root.join(dir)).unwrap();
    }
    std::fs::write(root.join("file"), "x").unwrap();
    assert_eq!(
        list_gtk(&[root.clone(), root.join("missing")]),
        vec!["A", "B"]
    );
    let kv = scratch("kv");
    std::fs::create_dir_all(kv.join("Good")).unwrap();
    std::fs::write(kv.join("Good/Good.kvconfig"), "").unwrap();
    std::fs::create_dir_all(kv.join("Bad")).unwrap();
    assert_eq!(list_kvantum(&[kv]), vec!["Good"]);
}

#[test]
fn system_theme_usage() {
    let done = pa(&["system-theme", "apply", "purple"], "");
    assert_eq!(done.code, 2);
    assert_eq!(done.out.trim(), "error usage");
    let done = pa(&["system-theme"], "");
    assert_eq!(done.code, 2);
}

#[test]
fn locale_code_validation() {
    use pa::locales::{parse_supported, parse_system_locale, valid_code, valid_locale_name};
    assert!(valid_code("de"));
    assert!(valid_code("pt_BR"));
    assert!(valid_code("zh-Hant"));
    assert!(valid_code("fil"));
    assert!(!valid_code("d"));
    assert!(!valid_code("abcd"));
    assert!(!valid_code("../x"));
    assert!(!valid_code("de_"));
    assert!(!valid_code("de_toolongcode"));
    assert!(valid_locale_name("ru_RU.UTF-8"));
    assert!(valid_locale_name("sr_RS@latin"));
    assert!(!valid_locale_name("en;rm"));
    assert_eq!(
        parse_supported("C.UTF-8 UTF-8\nde_DE ISO-8859-1\nde_DE.UTF-8 UTF-8\nbad;name UTF-8\n"),
        vec!["C.UTF-8", "de_DE.UTF-8"]
    );
    assert_eq!(
        parse_system_locale("   System Locale: LANG=en_US.UTF-8\n       VC Keymap: us\n"),
        "en_US.UTF-8"
    );
    assert_eq!(parse_system_locale("nothing"), "");
}

#[test]
fn template_extracts_pairs() {
    use pa::locale_template::{json_string, pairs, unescape};
    let text = r#"
        Text { text: UiState.tr("Привет", "Hello") }
        property var x: str("a", "b")
        { hintRu: "Подсказка", hintEn: "Hint" }
        { "ru": "Да", "en": "Yes" }
        { sectionRu: "Раздел", sectionEn: "Other" }
        { "h": ["Заголовок", "Heading"] }
        tr("A \"q\" b", "A \"q\" b2")
        obj.ru: "x", obj.en: "y"
    "#;
    let found = pairs(text);
    assert!(found.contains(&("Привет".to_string(), "Hello".to_string())));
    assert!(found.contains(&("Подсказка".to_string(), "Hint".to_string())));
    assert!(found.contains(&("Да".to_string(), "Yes".to_string())));
    assert!(found.contains(&("Раздел".to_string(), "Other".to_string())));
    assert!(found.contains(&("Заголовок".to_string(), "Heading".to_string())));
    assert!(found.contains(&("A \"q\" b".to_string(), "A \"q\" b2".to_string())));
    assert!(!found.iter().any(|(r, _)| r == "a"));
    assert!(!found.iter().any(|(r, _)| r == "x"));
    assert_eq!(unescape("a\\nb\\u0416"), "a\nbЖ");
    assert_eq!(unescape("bad\\x"), "bad\\x");
    assert_eq!(unescape("\\ud83d\\ude00"), "😀");
    assert_eq!(json_string("a\"\n\u{1}é"), "\"a\\\"\\n\\u0001é\"");
}

#[test]
fn template_walks_folders_in_order_and_skips() {
    use pa::locale_template::template_text;
    let root = scratch("tpl");
    std::fs::create_dir_all(root.join("b")).unwrap();
    std::fs::create_dir_all(root.join("personal")).unwrap();
    std::fs::write(root.join("z.qml"), "tr(\"р1\", \"One\")").unwrap();
    std::fs::write(
        root.join("a.qml"),
        "tr(\"р2\", \"Two\") tr(\"р3\", \"One\")",
    )
    .unwrap();
    std::fs::write(root.join("b/x.js"), "tr(\"р4\", \"Three\")").unwrap();
    std::fs::write(root.join("personal/p.qml"), "tr(\"р5\", \"Hidden\")").unwrap();
    std::fs::write(root.join("note.txt"), "tr(\"р6\", \"Text\")").unwrap();
    let plain = template_text(&root, &["personal".to_string()], false);
    assert_eq!(
        plain,
        "{\n  \"code\": \"\",\n  \"name\": \"\",\n  \"strings\": {\n    \"Two\": \"\",\n    \"One\": \"\",\n    \"Three\": \"\"\n  }\n}\n"
    );
    let ru = template_text(&root, &["personal".to_string()], true);
    assert!(ru.contains("\"code\": \"ru\"") && ru.contains("\"One\": \"р3\""));
    assert!(template_text(&root.join("empty-none"), &[], false).contains("\"strings\": {}"));
}

#[test]
fn sound_path_rules() {
    use pa::notification_sound::sound_ok;
    let shell = scratch("snd");
    let file = shell.join("ding.wav");
    std::fs::write(&file, "x").unwrap();
    let shell_str = shell.to_string_lossy().into_owned();
    assert!(sound_ok(&file.to_string_lossy(), &shell_str));
    assert!(!sound_ok("/etc/passwd", &shell_str));
    assert!(!sound_ok("relative.wav", &shell_str));
    assert!(!sound_ok(&format!("{shell_str}/../x.wav"), &shell_str));
    assert!(!sound_ok(&format!("{shell_str}/ding.wav;rm"), &shell_str));
    assert!(!sound_ok(&format!("{shell_str}/missing.wav"), &shell_str));
    std::fs::write(shell.join("note.txt"), "x").unwrap();
    assert!(!sound_ok(&format!("{shell_str}/note.txt"), &shell_str));
}

#[test]
fn sound_play_validation() {
    let shell = scratch("snd2");
    let file = shell.join("ding.wav");
    std::fs::write(&file, "x").unwrap();
    let shell_str = shell.to_string_lossy().into_owned();
    let path = file.to_string_lossy().into_owned();
    let done = pa(
        &["notification-sound", &shell_str, "play", &path, "101"],
        "",
    );
    assert_eq!((done.code, done.out.trim()), (2, "error volume"));
    let done = pa(&["notification-sound", &shell_str, "play", &path, "x1"], "");
    assert_eq!((done.code, done.out.trim()), (2, "error volume"));
    let done = pa(
        &["notification-sound", &shell_str, "play", "/etc/passwd", "5"],
        "",
    );
    assert_eq!((done.code, done.out.trim()), (2, "error file"));
    let done = pa(&["notification-sound", &shell_str, "list"], "");
    assert_eq!(
        done.out.lines().next(),
        Some(format!("{path}|ding.wav").as_str())
    );
    let done = pa(&["notification-sound", &shell_str, "bogus"], "");
    assert_eq!(done.code, 2);
}

#[test]
fn json_parser() {
    use pa::json::{parse, Value};
    let v = parse(r#" {"a": [1, -2, 3.5, "x\u00e9\n", true, null], "b": {"c": "d"}} "#).unwrap();
    assert_eq!(
        v.get("b").and_then(|b| b.get("c")).and_then(Value::text),
        Some("d")
    );
    match v.get("a").unwrap() {
        Value::List(list) => {
            assert_eq!(list[0], Value::Int(1));
            assert_eq!(list[1], Value::Int(-2));
            assert_eq!(list[2], Value::Float(3.5));
            assert_eq!(list[3], Value::Text("xé\n".to_string()));
            assert_eq!(list[4], Value::Bool(true));
            assert_eq!(list[5], Value::Null);
        }
        _ => panic!("not a list"),
    }
    assert_eq!(
        parse("\"\\ud83d\\ude00\""),
        Some(Value::Text("😀".to_string()))
    );
    for bad in [
        "",
        "{",
        "[1,]",
        "{\"a\" 1}",
        "\"unterminated",
        "tru",
        "1 2",
        "\"\\x\"",
        "\"a\nb\"",
    ] {
        assert!(parse(bad).is_none(), "{bad}");
    }
    assert!(parse(&"[".repeat(500)).is_none());
}

#[test]
fn notification_names_and_aliases() {
    use pa::notification_open::{normalize, wanted_names};
    assert_eq!(
        normalize("org.Telegram.desktop"),
        "orgtelegramdesktop".replace("desktop", "") + ""
    );
    assert_eq!(normalize("Mozilla Firefox"), "mozillafirefox");
    assert_eq!(normalize("firefox.desktop"), "firefox");
    let names = wanted_names("Telegram Desktop", "org.telegram.desktop");
    assert!(
        names.contains("telegramdesktop")
            && names.contains("telegram")
            && names.contains("orgtelegram")
    );
    let names = wanted_names("", "chromium.desktop");
    assert!(names.contains("chromiumbrowser") && names.contains("chromium"));
    assert!(wanted_names("", "").is_empty());
}

#[test]
fn notification_workspace_selector() {
    use pa::json::parse;
    use pa::notification_open::{escape_selector, safe_entry, workspace_selector};
    let sel = |text: &str| workspace_selector(&parse(text).unwrap());
    assert_eq!(sel(r#"{"workspace": {"id": 3, "name": "3"}}"#), "3");
    assert_eq!(
        sel(r#"{"workspace": {"id": -99, "name": "special:magic"}}"#),
        "special:magic"
    );
    assert_eq!(
        sel(r#"{"workspace": {"id": -1, "name": "work"}}"#),
        "name:work"
    );
    assert_eq!(
        sel(r#"{"workspace": {"id": -1, "name": "name:work"}}"#),
        "name:work"
    );
    assert_eq!(sel(r#"{"workspace": {"id": -1, "name": ""}}"#), "");
    assert_eq!(sel(r#"{}"#), "");
    assert_eq!(escape_selector("name:a\"b\\c\u{1}"), "name:a\\\"b\\\\c");
    assert_eq!(
        safe_entry("signal-desktop.desktop").as_deref(),
        Some("signal-desktop")
    );
    assert_eq!(safe_entry("--evil"), None);
    assert_eq!(safe_entry("a b;rm"), None);
    assert_eq!(safe_entry(""), None);
    assert_eq!(safe_entry(&"a".repeat(121)), None);
}

#[test]
fn steam_manifest_rules() {
    use pa::steam_games::{manifest_from, py_int, render, Game};
    let acf = |id: &str, name: &str, flags: &str| {
        format!("\"AppState\"\n{{\n\t\"appid\"\t\t\"{id}\"\n\t\"name\"\t\t\"{name}\"\n\t\"StateFlags\"\t\t\"{flags}\"\n\t\"SizeOnDisk\"\t\t\"10\"\n\t\"LastPlayed\"\t\t\"7\"\n}}\n")
    };
    let game = manifest_from(&acf("620", "Portal 2", "4")).unwrap();
    assert_eq!(
        game,
        Game {
            id: "620".into(),
            name: "Portal 2".into(),
            size: 10,
            played: 7
        }
    );
    assert!(manifest_from(&acf("620", "Portal 2", "2")).is_none());
    assert!(manifest_from(&acf("x", "Portal 2", "4")).is_none());
    assert!(manifest_from(&acf("12345678901", "Portal 2", "4")).is_none());
    assert!(manifest_from(&acf("1", "Proton 9.0", "4")).is_none());
    assert!(manifest_from(&acf("1", "Steam Linux Runtime 3", "4")).is_none());
    assert!(manifest_from(&acf("1", "Proton", "4")).is_none());
    assert!(manifest_from(&acf("1", "", "4")).is_none());
    assert!(manifest_from(&acf("1", "Game", "abc")).is_none());
    assert!(manifest_from("not vdf").is_none());
    assert_eq!(py_int(" +5 "), Some(5));
    assert_eq!(py_int("-3"), Some(-3));
    assert_eq!(py_int("1.5"), None);
    assert_eq!(render(&[]), "[]");
    assert_eq!(
        render(&[game]),
        "[{\"id\": \"620\", \"name\": \"Portal 2\", \"size\": 10, \"played\": 7}]"
    );
}

#[test]
fn steam_vdf_pairs() {
    use pa::steam_games::{first, pairs};
    let found = pairs("\"a\"\t\"b\"\n\"c\" \"\"\n\"nospace\"\"x\"\n\"d\"\n\t\"e\"");
    assert_eq!(
        found,
        vec![
            ("a".to_string(), "b".to_string()),
            ("c".to_string(), "".to_string()),
            ("x".to_string(), "d".to_string())
        ]
    );
    assert_eq!(
        first("\"k\" \"1\" \"k\" \"2\""),
        vec![("k".to_string(), "1".to_string())]
    );
}

#[test]
fn ppm_header_and_average() {
    use pa::backdrop_sample::{average, parse_header, py_int};
    let mut ok: &[u8] = b"P6\n2 1\n255\nabc";
    assert_eq!(parse_header(&mut ok), Some((2, 1)));
    assert_eq!(ok, b"abc");
    for bad in [
        &b"P5\n1 1\n255\n"[..],
        &b"P6\n1025 1\n255\n"[..],
        &b"P6\n1 1\n65535\n"[..],
        &b"P6\nabc 1\n255\n"[..],
        &b"P6\n0 1\n255\n"[..],
        &b"P6\n1\n"[..],
        &b""[..],
    ] {
        let mut stream = bad;
        assert_eq!(parse_header(&mut stream), None);
    }
    let long = format!("P6\n{} 1\n255\n", "9".repeat(40));
    let mut stream = long.as_bytes();
    assert_eq!(parse_header(&mut stream), None);
    assert_eq!(py_int(b"1_0"), Some(10));
    assert_eq!(py_int(b"+7"), Some(7));
    assert_eq!(py_int(b"1__0"), None);
    assert_eq!(py_int(b"_1"), None);
    assert_eq!(average(&[10, 20, 30, 30, 40, 50]), (20, 30, 40));
    assert_eq!(average(&[255, 0, 0]), (255, 0, 0));
    assert_eq!(average(&[0, 0, 0, 1, 1, 1]), (0, 0, 0));
    assert_eq!(average(&[0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3]), (1, 1, 1));
}

#[test]
fn screenshot_helpers() {
    use pa::screenshot::{is_picture, pick_languages, recent_names};
    assert!(is_picture("a.PNG") && is_picture("b.jpeg") && is_picture("c.webp"));
    assert!(!is_picture("notes.txt") && !is_picture("png"));
    assert_eq!(
        pick_languages("List of available languages in \"/x\" (4):\nosd\neng\nrus\nxxx\n"),
        "eng+rus"
    );
    assert_eq!(pick_languages("List of available languages\nosd\n"), "");
    let dir = scratch("recent");
    for (i, name) in ["a.png", "notes.txt", "b.jpg", ".hidden.png"]
        .iter()
        .enumerate()
    {
        let path = dir.join(name);
        std::fs::write(&path, "x").unwrap();
        let time = std::time::UNIX_EPOCH + std::time::Duration::from_secs(1000 + i as u64);
        std::fs::File::options()
            .write(true)
            .open(&path)
            .unwrap()
            .set_modified(time)
            .unwrap();
    }
    assert_eq!(recent_names(&dir, 5), vec!["b.jpg", "a.png"]);
    assert_eq!(recent_names(&dir, 1), vec!["b.jpg"]);
    std::fs::create_dir_all(dir.join("2026-12")).unwrap();
    std::fs::create_dir_all(dir.join("other")).unwrap();
    std::fs::write(dir.join("2026-12").join("new.png"), "x").unwrap();
    std::fs::write(dir.join("other").join("skipped.png"), "x").unwrap();
    assert_eq!(recent_names(&dir, 1), vec!["2026-12/new.png"]);
    assert_eq!(recent_names(&dir, 9).len(), 3);
    assert!(pa::screenshot::is_month("2026-01"));
    assert!(!pa::screenshot::is_month("2026-1") && !pa::screenshot::is_month("abcd-ef"));
    assert!(recent_names(&dir.join("none"), 5).is_empty());
}

#[test]
fn screenshot_usage_and_files() {
    let done = pa(&["screenshot", "bogus"], "");
    assert_eq!(done.code, 2);
    assert_eq!(pa(&["screenshot"], "").code, 2);
    let dir = scratch("files");
    let file = dir.join("f.png");
    std::fs::write(&file, "x").unwrap();
    let done = pa(
        &[
            "screenshot",
            "recent",
            &dir.join("none").to_string_lossy(),
            "5",
        ],
        "",
    );
    assert_eq!((done.code, done.out.as_str()), (0, ""));
    let done = pa(&["screenshot", "recent", &dir.to_string_lossy(), "x"], "");
    assert_eq!(done.code, 1);
    let done = pa(&["screenshot", "recent", &dir.to_string_lossy()], "");
    assert_eq!(done.out.trim(), format!("{}/f.png", dir.display()));
}

#[test]
fn json_compact_sorted_and_ascii() {
    use pa::json::parse;
    let v = parse(r#"{"b": 1, "a": {"z": [1, 2], "y": "é😀\n"}, "c": null, "d": false}"#).unwrap();
    assert_eq!(
        v.compact_sorted(),
        r#"{"a":{"y":"\u00e9\ud83d\ude00\n","z":[1,2]},"b":1,"c":null,"d":false}"#
    );
}

#[test]
fn frame_snapshot_keeps_the_needed_fields() {
    use pa::frame_watch::slim;
    use pa::json::parse;
    let monitors = parse(r#"[{"id":0,"name":"M","x":0,"y":0,"extra":1,"activeWorkspace":{"id":1,"name":"1"},"specialWorkspace":{"id":0,"name":""}}]"#).unwrap();
    let clients = parse(r#"[{"address":"0xabc","mapped":true,"hidden":false,"fullscreen":0,"at":[100,40],"size":[10,20],"title":"T","workspace":{"id":1,"name":"1"},"monitor":0,"floating":1,"class":"kitty"},{"address":"0x2"}]"#).unwrap();
    let text = slim(&monitors, &clients).unwrap().compact_sorted();
    assert_eq!(
        text,
        concat!(
            r#"{"clients":["#,
            r#"{"address":"0xabc","at":[100,40],"class":"kitty","floating":true,"fullscreen":0,"hidden":false,"mapped":true,"monitor":0,"size":[10,20],"workspace":{"id":1,"name":"1"}},"#,
            r#"{"address":"0x2","at":null,"class":"","floating":false,"fullscreen":0,"hidden":false,"mapped":false,"monitor":null,"size":null,"workspace":{"id":0,"name":""}}],"#,
            r#""monitors":[{"activeWorkspace":{"id":1,"name":"1"},"id":0,"name":"M","specialWorkspace":{"id":0,"name":""},"x":0,"y":0}]}"#
        )
    );
    assert!(slim(&parse("{}").unwrap(), &clients).is_none());
    let sliding = parse(r#"[{"id":0,"name":"M","solitaryBlockedBy":["WINDOWED","OFFSET"]}]"#).unwrap();
    let still = parse(r#"[{"id":0,"name":"M","solitaryBlockedBy":["WINDOWED"]}]"#).unwrap();
    let none = parse("[]").unwrap();
    let text = |m| slim(m, &none).unwrap().compact_sorted();
    assert!(text(&sliding).contains(r#""moving":true"#));
    assert!(!text(&still).contains("moving"));
}

#[test]
fn frame_watch_prints_only_changes() {
    use std::io::{Read, Write};
    use std::os::unix::net::UnixListener;
    use std::sync::atomic::{AtomicI64, Ordering};
    use std::sync::Arc;
    let dir = scratch("sock");
    let path = dir.join(".socket.sock");
    let listener = UnixListener::bind(&path).unwrap();
    let x = Arc::new(AtomicI64::new(5));
    let served = Arc::clone(&x);
    std::thread::spawn(move || {
        for stream in listener.incoming() {
            let Ok(mut stream) = stream else { break };
            let mut buffer = [0u8; 64];
            let n = stream.read(&mut buffer).unwrap_or(0);
            let ask = String::from_utf8_lossy(&buffer[..n]).into_owned();
            let reply = if ask == "j/monitors" {
                format!(
                    r#"[{{"id":0,"name":"M","x":{},"y":0}}]"#,
                    served.load(Ordering::SeqCst)
                )
            } else {
                r#"[{"address":"0xabc","class":"k"}]"#.to_string()
            };
            let _ = stream.write_all(reply.as_bytes());
        }
    });
    let flip = Arc::clone(&x);
    std::thread::spawn(move || {
        std::thread::sleep(std::time::Duration::from_millis(300));
        flip.store(9, Ordering::SeqCst);
    });
    let mut out = Vec::new();
    let code = pa::frame_watch::watch(&path, &mut out, Some(2));
    assert_eq!(code, 0);
    let text = String::from_utf8(out).unwrap();
    let lines: Vec<&str> = text.lines().collect();
    assert_eq!(lines.len(), 2);
    assert!(lines[0].contains("\"x\":5") && lines[1].contains("\"x\":9"));
}

#[test]
fn leading_dash_names_are_refused() {
    assert!(!pa::printers::name_ok("-hevil"));
    assert!(!pa::printers::job_ok("-a-1"));
    assert!(!pa::a11y::theme_ok("-x"));
    assert!(!pa::system_theme::valid("-x"));
    assert!(!pa::network::dev_ok("-x"));
    assert!(pa::printers::name_ok("HP-1"));
}

#[test]
fn a_hung_child_with_an_inherited_pipe_times_out() {
    use pa::util::{run, Options};
    let options = Options {
        timeout: Some(1),
        merge: false,
        env: &[],
    };
    let started = std::time::Instant::now();
    let done = run("sh", &["-c", "sleep 5 & sleep 5"], &options).unwrap();
    assert!(done.timed_out);
    assert!(started.elapsed() < std::time::Duration::from_secs(4));
}
