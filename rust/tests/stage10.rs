use pa::path_complete::complete;

fn names() -> Vec<String> {
    ["docs/", "downloads/", "data.json", ".hidden/", "notes.txt"]
        .iter()
        .map(|s| s.to_string())
        .collect()
}

#[test]
fn a_unique_prefix_is_completed() {
    let (text, hint, changed) = complete("~/no", &names());
    assert_eq!(
        (text.as_str(), hint.as_str(), changed),
        ("~/notes.txt", "", true)
    );
}

#[test]
fn several_matches_extend_to_the_common_prefix_and_list_the_rest() {
    let (text, hint, _) = complete("/x/d", &names());
    assert_eq!(text, "/x/d");
    assert!(hint.contains("docs/") && hint.contains("data.json"));
    assert_eq!(complete("/x/do", &names()).0, "/x/do");
    assert_eq!(complete("/x/dow", &names()).0, "/x/downloads/");
}

#[test]
fn hidden_names_appear_only_after_a_dot() {
    assert!(!complete("/x/", &names()).1.contains(".hidden"));
    assert_eq!(complete("/x/.h", &names()).0, "/x/.hidden/");
}

#[test]
fn nothing_matching_leaves_the_text() {
    let (text, hint, changed) = complete("/x/zzz", &names());
    assert_eq!(
        (text.as_str(), hint.as_str(), changed),
        ("/x/zzz", "", false)
    );
}

#[test]
fn a_lone_tilde_becomes_the_home_folder() {
    assert_eq!(complete("~", &[]).0, "~/");
}

#[test]
fn a_long_list_is_cut_after_eight() {
    let many: Vec<String> = (0..12).map(|i| format!("f{i:02}")).collect();
    let (_, hint, _) = complete("/x/f", &many);
    assert!(hint.ends_with("   …") && hint.matches("f").count() == 8);
}

mod rank {
    use pa::json::Value;
    use pa::launcher_rank::*;

    const DAY: f64 = 86_400_000.0;
    const NOW: f64 = 1_800_000_000_000.0;

    fn app(id: &str, title: &str) -> Item {
        Item {
            id: id.into(),
            title: title.into(),
            ..Item::default()
        }
    }

    fn extra(id: &str, title: &str, subtitle: &str, keywords: &str, detail: &str) -> Item {
        Item {
            id: id.into(),
            title: title.into(),
            subtitle: subtitle.into(),
            keywords: keywords.into(),
            detail: detail.into(),
            boost: 0.0,
        }
    }

    fn ctx() -> Ctx {
        Ctx {
            sensitivity: "medium".into(),
            now: NOW,
            ..Ctx::default()
        }
    }

    fn with_sens(s: &str) -> Ctx {
        Ctx {
            sensitivity: s.into(),
            ..ctx()
        }
    }

    fn items() -> Vec<Item> {
        vec![
            extra(
                "fox",
                "Firefox",
                "Web Browser",
                "internet",
                "Browse the web",
            ),
            app("files", "Files"),
            app("messages", "Messages"),
            extra("term", "Alacritty", "Terminal", "", ""),
            extra("vim", "Vim", "Text Editor", "", ""),
            extra("code", "Code - OSS", "Text Editor", "", ""),
            extra("settings", "Project A Settings", "", "preferences", ""),
        ]
    }

    fn ids(list: &[Item], query: &str, c: &Ctx) -> String {
        search(list, query, c)
            .iter()
            .map(|f| list[f.index].id.clone())
            .collect::<Vec<_>>()
            .join(",")
    }

    fn u(count: f64, last: f64, score: f64) -> Usage {
        Usage {
            count,
            last,
            score: Some(score),
        }
    }

    #[test]
    fn match_tiers() {
        let it = items();
        let c = ctx();
        assert_eq!(ids(&it, "files", &c).split(',').next(), Some("files"));
        assert!(score(&it[0], "fire", &c) > score(&it[6], "set", &c));
        assert!(score(&it[6], "settings", &c) >= 700.0 && score(&it[6], "sett", &c) >= 700.0);
        assert_eq!(score(&it[0], "efo", &c), 500.0);
        assert_eq!(score(&it[0], "browser", &c), 300.0);
        assert_eq!(score(&it[0], "internet", &c), 250.0);
        assert_eq!(score(&it[0], "browse the", &c), 150.0);
        assert!(score(&it[1], "files", &c) >= 1000.0);
        assert_eq!(score(&it[0], "zzzz", &c), -1.0);
        assert_eq!(ids(&it, "vim", &c), "vim");
    }

    #[test]
    fn fuzzy_sensitivity() {
        let it = items();
        let c = ctx();
        let s = score(&it[2], "msg", &c);
        assert!((310.0..500.0).contains(&s));
        assert_eq!(score(&it[2], "msg", &with_sens("low")), -1.0);
        assert_eq!(score(&it[2], "ssg", &c), -1.0);
        assert!(score(&it[2], "ssg", &with_sens("high")) >= 310.0);
        assert_eq!(score(&it[6], "pas", &c), -1.0);
        assert!(score(&it[6], "pas", &with_sens("high")) >= 310.0);
        assert_eq!(fuzzy("messages", "m", 2), -1);
        assert_eq!(fuzzy("messages", "gm", 2), -1);
        assert_eq!((level("weird"), level("high"), level("low")), (1, 2, 0));
    }

    #[test]
    fn aliases() {
        let it = items();
        let mut c = ctx();
        c.aliases.insert("vim".into(), "ed".into());
        c.aliases.insert("code".into(), "edit".into());
        assert_eq!(ids(&it, "ed", &c).split(',').next(), Some("vim"));
        assert!(score(&it[5], "ed", &c) >= 1800.0 && score(&it[4], "e", &c) >= 0.0);
        assert_eq!(ids(&it, "ED", &c).split(',').next(), Some("vim"));
        assert!(score(&it[4], "ed", &c) > score(&it[5], "ed", &c));
    }

    #[test]
    fn frecency() {
        let it = items();
        let mut used_ctx = ctx();
        used_ctx.usage.insert("files".into(), u(5.0, NOW, 5.0));
        assert!(score(&it[1], "fi", &used_ctx) > score(&it[1], "fi", &ctx()));
        let mut heavy = ctx();
        heavy.usage.insert("files".into(), u(99.0, NOW, 99.0));
        assert!(score(&it[1], "ile", &heavy) < score(&it[0], "firefox", &ctx()));
        assert_eq!(bonus(Some(&u(999.0, NOW, 999.0)), NOW), 120.0);
        assert!((decayed(Some(&u(0.0, NOW - 14.0 * DAY, 8.0)), NOW) - 4.0).abs() < 1e-9);
        let old = |count: f64| Usage {
            count,
            last: NOW,
            score: None,
        };
        assert_eq!(decayed(Some(&old(100.0)), NOW), 40.0);
        assert_eq!(decayed(Some(&old(3.0)), NOW), 3.0);
    }

    #[test]
    fn bump_and_migrate() {
        let b = bump(Some(&u(2.0, NOW - 14.0 * DAY, 8.0)), NOW);
        assert!(b.count == 3.0 && b.last == NOW && (b.score.unwrap() - 5.0).abs() < 1e-9);
        let fresh = bump(None, NOW);
        assert!(fresh.count == 1.0 && fresh.score == Some(1.0) && fresh.last == NOW);
        let parsed = pa::json::parse(
            r#"{"a":{"count":3,"last":5},"b":{"count":50,"last":1,"score":2},"c":"bad","d":null}"#,
        )
        .unwrap();
        let moved = migrate(&parsed);
        assert_eq!(moved.len(), 2);
        assert_eq!(moved[0].1.score, Some(3.0));
        assert_eq!(moved[1].1.score, Some(2.0));
        assert!(migrate(&Value::Null).is_empty());
        assert!(migrate(&Value::Text("x".into())).is_empty());
    }

    #[test]
    fn empty_query_and_ties() {
        let it = items();
        assert_eq!(
            ids(&it, "", &ctx()),
            "term,code,files,fox,messages,settings,vim"
        );
        let mut c = ctx();
        c.usage.insert("vim".into(), u(2.0, NOW, 2.0));
        c.usage.insert("files".into(), u(9.0, NOW, 9.0));
        c.usage
            .insert("term".into(), u(1.0, NOW - 400.0 * DAY, 1.0));
        assert_eq!(
            ids(&it, "", &c),
            "files,vim,term,code,fox,messages,settings"
        );
        assert!(decayed(c.usage.get("term"), NOW) < 0.01);
        assert_eq!(
            ids(&[app("b", "Beta"), app("a", "Alpha")], "a", &ctx()),
            "a,b"
        );
    }

    #[test]
    fn favorites_and_used() {
        let mut c = ctx();
        c.favorites.insert("files".into());
        let f = app("files", "Files");
        let diff = score(&f, "fi", &c) - score(&f, "fi", &ctx());
        assert_eq!(diff, FAVORITE_BONUS);
        assert!(used(Some(&u(1.0, NOW, 1.0)), NOW));
        assert!(!used(Some(&u(1.0, NOW - 400.0 * DAY, 1.0)), NOW));
        assert!(!used(None, NOW));
    }
}

mod state_file_directory {
    use std::fs;
    use std::os::unix::fs::PermissionsExt;
    use std::process::Command;

    #[test]
    fn reading_a_directory_never_changes_its_mode() {
        let dir = std::env::temp_dir().join(format!("pa-rs-statedir-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        fs::set_permissions(&dir, fs::Permissions::from_mode(0o755)).unwrap();
        let arg = format!("{}/", dir.display());
        for path in [dir.to_str().unwrap(), arg.as_str()] {
            let out = Command::new(env!("CARGO_BIN_EXE_pa"))
                .args(["state-file", "read", path])
                .output()
                .unwrap();
            assert!(out.stdout.is_empty());
            let mode = fs::metadata(&dir).unwrap().permissions().mode() & 0o777;
            assert_eq!(mode, 0o755, "{path}");
        }
        let file = dir.join("f.json");
        fs::write(&file, "{}").unwrap();
        fs::set_permissions(&file, fs::Permissions::from_mode(0o644)).unwrap();
        let out = Command::new(env!("CARGO_BIN_EXE_pa"))
            .args(["state-file", "read", file.to_str().unwrap()])
            .output()
            .unwrap();
        assert_eq!(out.stdout, b"{}");
        assert_eq!(
            fs::metadata(&file).unwrap().permissions().mode() & 0o777,
            0o600
        );
        let _ = fs::remove_dir_all(&dir);
    }
}
