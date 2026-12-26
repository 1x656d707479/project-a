mod common;

use common::{pa, scratch};
use std::fs;
use std::os::unix::fs::symlink;

fn put(path: &std::path::Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

#[test]
fn icons_resolve_inside_a_sandbox() {
    let root = scratch("icons");
    let home = root.join("home");
    let data = root.join("data");
    let sys = root.join("sys");
    fs::create_dir_all(&home).unwrap();
    std::env::set_var("HOME", &home);
    std::env::set_var("XDG_DATA_HOME", &data);
    std::env::set_var("XDG_DATA_DIRS", &sys);
    std::env::set_var("GTK_ICON_THEME", "Mine");

    put(
        &data.join("icons/Mine/index.theme"),
        "[Icon Theme]\nName=Mine\nInherits=Base, Other\nDirectories=48x48/apps\n",
    );
    put(&data.join("icons/Mine/48x48/apps/alpha.png"), "p");
    put(&data.join("icons/Mine/scalable/apps/alpha.svg"), "s");
    put(
        &sys.join("icons/Base/index.theme"),
        "[Icon Theme]\nDirectories=16x16/apps\n",
    );
    put(&sys.join("icons/Base/16x16/apps/beta.png"), "p");
    put(&sys.join("icons/Base/256x256/apps/beta.png"), "p");
    put(
        &sys.join("icons/Other/index.theme"),
        "[Icon Theme]\nDirectories=x\nFollowsColorScheme=True\n",
    );
    put(
        &sys.join("icons/hicolor/index.theme"),
        "[Icon Theme]\nDirectories=48x48/apps\n",
    );
    put(&sys.join("icons/hicolor/48x48/apps/gamma.xpm"), "x");
    put(&sys.join("icons/Broken/readme.txt"), "no index");
    symlink(
        data.join("icons/Mine/48x48/apps/alpha.png"),
        sys.join("icons/hicolor/48x48/apps/linked.png"),
    )
    .unwrap();

    let current = pa(&["icons", "current"], "");
    assert_eq!(current.code, 0);
    assert_eq!(current.out, "Mine\n");

    let themes = pa(&["icons", "themes"], "");
    assert_eq!(themes.out, "Base\nMine\nOther\nhicolor\n");

    let mono = pa(&["icons", "mono"], "");
    assert_eq!(mono.out, "Other\n");

    let names = pa(
        &[
            "icons",
            "names",
            "alpha",
            "beta",
            "gamma",
            "alpha.png",
            "nope",
            "linked",
            "/abs",
            "file://x",
        ],
        "",
    );
    assert_eq!(names.code, 0);
    let lines: Vec<&str> = names.out.lines().collect();
    assert!(lines.contains(
        &format!(
            "alpha|||{}",
            data.join("icons/Mine/scalable/apps/alpha.svg").display()
        )
        .as_str()
    ));
    assert!(lines.contains(
        &format!(
            "beta|||{}",
            sys.join("icons/Base/256x256/apps/beta.png").display()
        )
        .as_str()
    ));
    assert!(lines.contains(
        &format!(
            "gamma|||{}",
            sys.join("icons/hicolor/48x48/apps/gamma.xpm").display()
        )
        .as_str()
    ));
    assert!(lines.contains(
        &format!(
            "alpha.png|||{}",
            data.join("icons/Mine/scalable/apps/alpha.svg").display()
        )
        .as_str()
    ));
    assert!(!names.out.contains("nope"));
    assert!(!names.out.contains("linked"));
    assert!(!names.out.contains("/abs"));
    assert_eq!(lines.len(), 4);

    assert_eq!(pa(&["icons", "names"], "").code, 2);
    assert_eq!(pa(&["icons", "bogus"], "").code, 2);
    assert_eq!(pa(&["icons"], "").code, 2);
    assert_eq!(pa(&["icons", "names", "/abs"], "").out, "");

    std::env::remove_var("GTK_ICON_THEME");
    std::env::set_var("PATH", &root);
    put(
        &home.join(".config/gtk-3.0/settings.ini"),
        "[Settings]\ngtk-icon-theme-name=  FromIni\n",
    );
    assert_eq!(pa(&["icons", "current"], "").out, "FromIni\n");
    fs::remove_file(home.join(".config/gtk-3.0/settings.ini")).unwrap();
    assert_eq!(pa(&["icons", "current"], "").out, "hicolor\n");

    let _ = fs::remove_dir_all(&root);
}

#[test]
fn current_theme_rules() {
    assert_eq!(pa::icons::current_theme(Some("A"), Some("'B'\n"), &[]), "A");
    assert_eq!(pa::icons::current_theme(None, Some("'B'\n"), &[]), "B");
    assert_eq!(
        pa::icons::current_theme(
            None,
            Some("''\n"),
            &["gtk-icon-theme-name = C\n".to_string()]
        ),
        "C"
    );
    assert_eq!(pa::icons::current_theme(None, None, &[]), "hicolor");
}
