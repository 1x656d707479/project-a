mod common;

use common::{pa, scratch};
use std::fs;

#[test]
fn unknown_and_missing_commands_fail_with_two() {
    assert_eq!(pa(&[], "").code, 2);
    assert_eq!(pa(&["nothing"], "").code, 2);
}

#[test]
fn wallpaper_state_round_trips_text() {
    let dir = scratch("wps");
    let file = dir.join("sub/idx.json");
    assert_eq!(
        pa(
            &[
                "wallpaper-state",
                "write",
                file.to_str().unwrap(),
                "{\"a\":1}"
            ],
            ""
        )
        .code,
        0
    );
    let done = pa(&["wallpaper-state", "read", file.to_str().unwrap()], "");
    assert_eq!((done.code, done.out.as_str()), (0, "{\"a\":1}"));
}

#[test]
fn wallpaper_state_validates_its_arguments() {
    assert_eq!(pa(&["wallpaper-state", "read"], "").code, 2);
    assert_eq!(pa(&["wallpaper-state", "bogus", "/tmp/x"], "").code, 2);
    let done = pa(&["wallpaper-state", "read", "/nonexistent/pa/none"], "");
    assert_eq!((done.code, done.out.as_str()), (0, ""));
}

#[test]
fn wallpaper_state_leaves_no_temporary_file() {
    let dir = scratch("wps2");
    let file = dir.join("i.json");
    pa(
        &["wallpaper-state", "write", file.to_str().unwrap(), "x"],
        "",
    );
    assert_eq!(fs::read_dir(&dir).unwrap().count(), 1);
}

#[test]
fn wallpaper_pause_refuses_an_unknown_action() {
    let done = pa(&["wallpaper-pause", "bad"], "");
    assert_eq!((done.code, done.out.as_str()), (2, "error usage\n"));
    assert_eq!(pa(&["wallpaper-pause"], "").code, 2);
}

#[test]
fn input_read_name_filter() {
    assert!(pa::input_read::safe_name("input:kb_layout"));
    assert!(pa::input_read::safe_name("a-b_c:9"));
    assert!(!pa::input_read::safe_name("bad name"));
    assert!(!pa::input_read::safe_name("x;rm"));
    assert!(!pa::input_read::safe_name("$(id)"));
}

#[test]
fn wifi_first_wireless_picks_the_first_sorted_interface() {
    let root = scratch("wifi");
    for name in ["lo", "eth0", "wlp3s0", "wlan1"] {
        fs::create_dir_all(root.join(name)).unwrap();
    }
    fs::create_dir_all(root.join("wlp3s0/wireless")).unwrap();
    fs::create_dir_all(root.join("wlan1/phy80211")).unwrap();
    fs::write(root.join("bonding_masters"), "").unwrap();
    assert_eq!(pa::wifi::first_wireless(&root).as_deref(), Some("wlan1"));
    let wired = scratch("wired");
    fs::create_dir_all(wired.join("eth0")).unwrap();
    assert_eq!(pa::wifi::first_wireless(&wired), None);
    assert_eq!(pa::wifi::first_wireless(&wired.join("missing")), None);
}

#[test]
fn wifi_bitrate_parsing() {
    let text = "Connected to aa:bb\n\tSSID: x\n\trx bitrate: 100.0 MBit/s\n\ttx bitrate: 866.7 MBit/s VHT-MCS 9\n";
    assert_eq!(pa::wifi::bitrates(text), vec!["866.7 MBit/s".to_string()]);
    assert!(pa::wifi::bitrates("tx bitrate: fast MBit/s").is_empty());
    assert!(pa::wifi::bitrates("tx bitrate: 12 Mbps").is_empty());
    assert!(pa::wifi::bitrates("").is_empty());
}

#[test]
fn input_read_rejects_option_like_names() {
    assert!(!pa::input_read::safe_name("--instance"));
    assert!(!pa::input_read::safe_name("-r"));
}

mod shell_keeper_tests {
    use pa::shell_keeper::{keep, next_delay, should_restart};
    use std::ffi::OsString;
    use std::time::Duration;

    #[test]
    fn delay_doubles_up_to_the_limit_and_resets_after_a_healthy_run() {
        let one = Duration::from_secs(1);
        assert_eq!(
            next_delay(one, Duration::from_secs(2)),
            Duration::from_secs(2)
        );
        assert_eq!(
            next_delay(Duration::from_secs(20), Duration::from_secs(2)),
            Duration::from_secs(30)
        );
        assert_eq!(
            next_delay(Duration::from_secs(30), Duration::from_secs(61)),
            one
        );
    }

    #[test]
    fn only_a_failed_start_that_exists_is_restarted() {
        assert!(should_restart(false, false));
        assert!(!should_restart(true, false));
        assert!(!should_restart(false, true));
    }

    #[test]
    fn a_clean_exit_stops_the_keeper_and_a_missing_program_is_reported() {
        assert_eq!(keep(&OsString::from("true"), &[], Some(3)), 0);
        assert_eq!(
            keep(&OsString::from("pa-no-such-program-xyz"), &[], Some(3)),
            127
        );
    }

    #[test]
    fn a_crashing_program_is_started_again_until_the_limit() {
        assert_eq!(keep(&OsString::from("false"), &[], Some(2)), 1);
    }
}

mod shell_keeper_signal {
    use pa::shell_keeper::keep;
    use std::ffi::OsString;

    #[test]
    fn a_program_ended_by_sigterm_is_not_restarted() {
        let args = vec![OsString::from("-c"), OsString::from("kill -TERM $$")];
        assert_eq!(keep(&OsString::from("sh"), &args, Some(3)), 0);
    }
}
