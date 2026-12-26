mod common;

use common::{pa, scratch};
use pa::files_apps as apps;
use pa::files_register as reg;
use std::fs;

#[test]
fn identifiers_are_validated() {
    assert!(apps::valid_mime("text/plain"));
    assert!(apps::valid_mime("application/vnd.x+y_z-1"));
    assert!(!apps::valid_mime("plain"));
    assert!(!apps::valid_mime("text/pl ain"));
    assert!(!apps::valid_mime("text/$x"));
    assert!(!apps::valid_mime("-x/y"));
    assert!(!apps::valid_id("-a.desktop"));
    assert!(apps::valid_id("org.kde.kate.desktop"));
    assert!(!apps::valid_id("kate"));
    assert!(!apps::valid_id("a b.desktop"));
    assert!(!apps::valid_id("a;b.desktop"));
}

#[test]
fn desktop_entries_are_parsed() {
    let text = "[Desktop Action x]\nName=No\n[Desktop Entry]\nName=Real\nName[ru]=Настоящее\nExec=run\nCategories=Utility;TextEditor;\n";
    assert_eq!(apps::entry_name(text), "Real");
    let app = apps::parse_entry("a.desktop", text).unwrap();
    assert_eq!(
        (app.name.as_str(), app.categories.as_str()),
        ("Real", "Utility;TextEditor;")
    );
    assert!(apps::has_text_editor(&app.categories));
    assert!(!apps::has_text_editor("Utility;"));
    assert!(apps::parse_entry(
        "a.desktop",
        "[Desktop Entry]\nName=X\nExec=r\nNoDisplay=true\n"
    )
    .is_none());
    assert!(apps::parse_entry(
        "a.desktop",
        "[Desktop Entry]\nName=X\nHidden=true\nExec=r\n"
    )
    .is_none());
    assert!(apps::parse_entry("a.desktop", "[Desktop Entry]\nName=X\n").is_none());
    assert!(apps::parse_entry("a.desktop", "[Desktop Entry]\nExec=r\nType=Link\n").is_none());
    assert_eq!(
        apps::parse_entry("a.desktop", "[Desktop Entry]\nExec=r\n")
            .unwrap()
            .name,
        "a.desktop"
    );
}

#[test]
fn application_list_dedupes_by_first_directory() {
    let root = scratch("filesapps");
    let first = root.join("one/applications");
    let second = root.join("two/applications");
    fs::create_dir_all(&first).unwrap();
    fs::create_dir_all(&second).unwrap();
    fs::write(
        first.join("a.desktop"),
        "[Desktop Entry]\nName=First\nExec=x\n",
    )
    .unwrap();
    fs::write(
        second.join("a.desktop"),
        "[Desktop Entry]\nName=Second\nExec=x\n",
    )
    .unwrap();
    fs::write(
        second.join("b.desktop"),
        "[Desktop Entry]\nName=Bee\nExec=x\n",
    )
    .unwrap();
    fs::write(
        second.join(".hidden.desktop"),
        "[Desktop Entry]\nName=H\nExec=x\n",
    )
    .unwrap();
    fs::write(
        second.join("bad name.desktop"),
        "[Desktop Entry]\nName=B\nExec=x\n",
    )
    .unwrap();
    let dirs = vec![
        root.join("one").to_string_lossy().into_owned(),
        root.join("two").to_string_lossy().into_owned(),
    ];
    let list = apps::list_all(&dirs);
    let names: Vec<(&str, &str)> = list
        .iter()
        .map(|a| (a.id.as_str(), a.name.as_str()))
        .collect();
    assert_eq!(names, vec![("b.desktop", "Bee"), ("a.desktop", "First")]);
    assert_eq!(
        apps::desktop_file(&dirs, "b.desktop").unwrap(),
        format!("{}/b.desktop", second.display())
    );
    assert!(apps::desktop_file(&dirs, "none.desktop").is_none());
}

#[test]
fn data_dirs_default_and_override() {
    assert_eq!(
        apps::data_dirs("/h", "", ""),
        vec!["/h/.local/share", "/usr/local/share", "/usr/share"]
    );
    assert_eq!(
        apps::data_dirs("/h", "/d", "/a::/b"),
        vec!["/d", "/a", "/b"]
    );
}

#[test]
fn mime_ancestors_and_gio_output() {
    let root = scratch("filesmime");
    fs::create_dir_all(root.join("mime")).unwrap();
    fs::write(
        root.join("mime/subclasses"),
        "application/x-sh application/x-shellscript\napplication/x-shellscript text/plain\ntext/x-python text/plain\n",
    )
    .unwrap();
    let dirs = vec![root.to_string_lossy().into_owned()];
    assert_eq!(
        apps::ancestors(&dirs, "application/x-sh"),
        vec!["application/x-shellscript", "text/plain"]
    );
    assert_eq!(apps::ancestors(&dirs, "text/x-python"), vec!["text/plain"]);
    assert_eq!(apps::ancestors(&dirs, "text/html"), vec!["text/plain"]);
    assert!(apps::ancestors(&dirs, "text/plain").is_empty());
    assert_eq!(
        apps::subclass_parents("a b\na c\nx y\n", "a"),
        vec!["b", "c"]
    );
    let gio = "Registered applications:\n\tkate.desktop\n\tfoo bar.desktop\nRecommended applications:\n  org.x.y.desktop\n.desktop\nnoindent.desktop\n";
    assert_eq!(apps::gio_ids(gio), vec!["kate.desktop", "org.x.y.desktop"]);
}

#[test]
fn lookup_maps_extensions_and_schemes() {
    let globs = "50:application/pdf:*.pdf\n50:text/markdown:*.md\n10:text/x-markdown:*.md\n50:image/png:*.png:cs\n";
    assert_eq!(
        apps::lookup_lines("PDF", globs).unwrap(),
        vec!["mime|application/pdf"]
    );
    assert_eq!(
        apps::lookup_lines(" .md ", globs).unwrap(),
        vec!["mime|text/markdown", "mime|text/x-markdown"]
    );
    assert_eq!(
        apps::lookup_lines("*.png", globs).unwrap(),
        vec!["mime|image/png"]
    );
    assert_eq!(
        apps::lookup_lines("mailto", globs).unwrap(),
        vec!["mime|x-scheme-handler/mailto"]
    );
    assert!(apps::lookup_lines(".xyz", globs).unwrap().is_empty());
    assert_eq!(
        apps::lookup_lines("Text/HTML", globs).unwrap(),
        vec!["mime|text/html"]
    );
    assert!(apps::lookup_lines("a/b c", globs).unwrap().is_empty());
    assert!(apps::lookup_lines("", globs).is_none());
    assert!(apps::lookup_lines("bad ext!", globs).is_none());
}

#[test]
fn apps_commands_validate_arguments() {
    assert_eq!(pa(&["files-apps", "bogus"], "").code, 2);
    assert_eq!(pa(&["files-apps", "mime", "rel"], "").out, "error usage\n");
    assert_eq!(pa(&["files-apps", "mime", "/no/such/file"], "").code, 3);
    assert_eq!(pa(&["files-apps", "default", "plain"], "").code, 2);
    assert_eq!(pa(&["files-apps", "apps", "plain"], "").code, 2);
    assert_eq!(
        pa(&["files-apps", "setdefault", "bad", "x.desktop"], "").code,
        2
    );
    assert_eq!(pa(&["files-apps", "setmany", "x.desktop"], "").code, 2);
    assert_eq!(pa(&["files-apps", "overview"], "").code, 2);
    assert_eq!(pa(&["files-apps", "name", "bad"], "").code, 2);
}

#[test]
fn register_text_helpers() {
    assert!(reg::unsafe_path("/a\"b"));
    assert!(reg::unsafe_path("/a$b"));
    assert!(reg::unsafe_path("/a%b"));
    assert!(reg::unsafe_path("/a\nb"));
    assert!(!reg::unsafe_path("/a b/c"));
    assert_eq!(reg::exec_part("/a b/pa"), "\"/a b/pa\"");
    assert_eq!(reg::exec_part("/a;b/pa"), "\"/a;b/pa\"");
    assert_eq!(reg::exec_part("/a'b"), "\"/a'b\"");
    assert_eq!(reg::exec_part("/a/pa"), "/a/pa");
    let text = reg::desktop_text("/bin/pa", "/my shell");
    assert!(text.contains("Exec=/bin/pa files-open \"/my shell\" %u\n"));
    assert!(text.starts_with("[Desktop Entry]\nType=Application\n"));
    assert!(text.contains("MimeType=inode/directory;\n"));
}

#[test]
fn mimeapps_filter_keeps_other_bytes() {
    let list = b"[Default Applications]\ninode/directory=project-a-files.desktop\ntext/plain=kate.desktop\r\n[Added Associations]\ninode/directory=project-a-files.desktop;other.desktop;\nx=\xe9";
    let kept = reg::filter_mimeapps(list).unwrap();
    assert_eq!(
        kept,
        b"[Default Applications]\ntext/plain=kate.desktop\r\n[Added Associations]\ninode/directory=project-a-files.desktop;other.desktop;\nx=\xe9".to_vec()
    );
    assert!(reg::filter_mimeapps(b"[Default Applications]\ntext/plain=kate.desktop\n").is_none());
}

#[test]
fn open_location_parsing() {
    assert_eq!(reg::percent_decode("/a%20b/%D0%A4"), "/a b/Ф");
    assert_eq!(reg::percent_decode("100%"), "100%");
    assert_eq!(reg::percent_decode("%zz%4"), "%zz%4");
    assert_eq!(reg::percent_decode("é%"), "é%");
    assert_eq!(reg::percent_decode("%+a%-1"), "%+a%-1");
    assert_eq!(
        reg::normalize_location("file:///tmp/a%20b").unwrap(),
        "/tmp/a b"
    );
    assert_eq!(
        reg::normalize_location("file://localhost/tmp/x").unwrap(),
        "/tmp/x"
    );
    assert_eq!(reg::normalize_location("/plain").unwrap(), "/plain");
    assert_eq!(
        reg::normalize_location("sftp://h/x").unwrap_err(),
        "unsupported location: sftp://h/x"
    );
    assert_eq!(
        reg::previous_handler("kitty-open.desktop\nx\n"),
        "kitty-open.desktop"
    );
    assert_eq!(reg::previous_handler("project-a-files.desktop"), "");
    assert_eq!(reg::previous_handler("-evil.desktop"), "");
    assert_eq!(reg::previous_handler("a b.desktop"), "");
    assert_eq!(reg::previous_handler("noext"), "");
}

#[test]
fn register_commands_validate_arguments() {
    assert_eq!(pa(&["files-register", "bogus"], "").code, 2);
    assert_eq!(
        pa(&["files-register", "install", "rel", "/x"], "").out,
        "error usage\n"
    );
    assert_eq!(
        pa(&["files-register", "install", "/a\"b", "/x"], "").out,
        "error bad-path\n"
    );
    assert_eq!(
        pa(&["files-register", "install", "/no/such/pa", "/tmp"], "").code,
        3
    );
}
