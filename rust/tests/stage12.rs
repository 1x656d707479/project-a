mod common;

use common::pa;
use pa::share_picker::{
    parse_screens, parse_windows, parse_workspaces, region_answer, valid_answer,
};

fn field<'a>(value: &'a pa::json::Value, key: &str) -> &'a str {
    value.get(key).and_then(|v| v.text()).unwrap_or("")
}

#[test]
fn share_lists_of_the_portal_are_read() {
    let windows = parse_windows(
        "12[HC>]kitty[HT>]a [x] title[HE>]255[HA>]bad[HC>]x[HT>]y[HE>]1[HA>]7[HC>]zen[HT>]page[HE>]0[HA>]",
    );
    assert_eq!(windows.len(), 2);
    assert_eq!(field(&windows[0], "title"), "a [x] title");
    assert_eq!(field(&windows[0], "address"), "ff");
    assert_eq!(field(&windows[1], "class"), "zen");
    let screens = parse_screens("5:eDP-1:0:0:1920:1200;8:HDMI-A-1:-1920:0:1920:1080;");
    assert_eq!(screens.len(), 2);
    assert_eq!(field(&screens[1], "name"), "HDMI-A-1");
    assert_eq!(screens[1].get("x").and_then(|v| v.int()), Some(-1920));
    let spaces = parse_workspaces("3[HN>]3:a;b[HM>]1:5:eDP-1[HE>]9[HN>]1:9[HM>]0:[HE>]");
    assert_eq!(spaces.len(), 2);
    assert_eq!(field(&spaces[0], "name"), "a;b");
    for broken in ["", "99:x", "5:eDP-1:0:0", "1[HN>]999:x[HM>]"] {
        assert!(parse_windows(broken).is_empty());
        assert!(parse_screens(broken).is_empty());
        assert!(parse_workspaces(broken).is_empty());
    }
}

#[test]
fn share_answers_are_checked() {
    for good in [
        "[SELECTION]/screen:eDP-1",
        "[SELECTION]r/window:4294967295",
        "[SELECTION]/workspace-id:3",
        "[SELECTION]r/region:eDP-1@0,10,200,100",
    ] {
        assert!(valid_answer(good), "{good}");
    }
    for bad in [
        "",
        "screen:eDP-1",
        "[SELECTION]x/screen:eDP-1",
        "[SELECTION]/screen:a b",
        "[SELECTION]/screen:eDP-1\n[SELECTION]/screen:x",
        "[SELECTION]/window:4294967296",
        "[SELECTION]/workspace-id:0",
        "[SELECTION]/region:eDP-1@0,0,0,10",
        "[SELECTION]/region:eDP-1@-1,0,5,10",
    ] {
        assert!(!valid_answer(bad), "{bad}");
    }
    assert_eq!(
        region_answer("eDP-1 5 6 70 80\n").as_deref(),
        Some("region:eDP-1@5,6,70,80")
    );
    assert_eq!(region_answer("eDP-1 5 6 0 80"), None);
    let refused = pa(&["share-picker", "answer", "/etc", ""], "");
    assert_eq!((refused.code, refused.out.as_str()), (1, ""));
    assert_eq!(pa(&["share-picker"], "").code, 2);
}
