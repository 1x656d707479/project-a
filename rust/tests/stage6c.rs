mod common;

use common::{pa, scratch};
use pa::files_op as op;
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;

fn env() -> &'static PathBuf {
    static HOME: OnceLock<PathBuf> = OnceLock::new();
    HOME.get_or_init(|| {
        let home = scratch("f6c-home");
        let stubs = scratch("f6c-stubs");
        let gio = stubs.join("gio");
        fs::write(
            &gio,
            "#!/bin/sh\nshift\nshift\ncase \"$1\" in *bad*) exit 1;; esac\nrm -rf -- \"$1\"\nexit 0\n",
        )
        .unwrap();
        fs::set_permissions(&gio, fs::Permissions::from_mode(0o755)).unwrap();
        let path = std::env::var_os("PATH").unwrap_or_default();
        let mut list = vec![stubs];
        list.extend(std::env::split_paths(&path));
        std::env::set_var("PATH", std::env::join_paths(list).unwrap());
        std::env::set_var("HOME", &home);
        home
    })
}

fn work(name: &str) -> PathBuf {
    env();
    scratch(&format!("f6c-{name}"))
}

fn s(path: &Path) -> String {
    path.to_string_lossy().into_owned()
}

fn run(args: &[&str]) -> (i32, String) {
    env();
    let done = pa(&[&["files-op"], args].concat(), "");
    (done.code, done.out)
}

fn has_bsdtar() -> bool {
    pa::util::has_program("bsdtar")
}

#[test]
fn pure_path_helpers() {
    assert_eq!(op::base_name(b"/a/b/c.txt"), b"c.txt");
    assert_eq!(op::base_name(b"c"), b"c");
    assert_eq!(op::base_name(b"/a/b/"), b"");
    assert_eq!(op::dir_name(b"/a/b/c"), b"/a/b");
    assert_eq!(op::dir_name(b"/a/b/c/"), b"/a/b");
    assert_eq!(op::dir_name(b"/a"), b"/");
    assert_eq!(op::dir_name(b"/"), b"/");
    assert_eq!(op::dir_name(b"a"), b".");
    assert_eq!(op::dir_name(b"//a//b"), b"//a");
    assert_eq!(op::lexical(b"/a/./b/../c//d"), b"/a/c/d");
    assert_eq!(op::lexical(b"/../.."), b"/");
    assert_eq!(op::lexical(b"/"), b"/");
}

#[test]
fn protected_names() {
    assert!(op::protected_with(b"/usr", b"/home/u", None));
    assert!(op::protected_with(b"/usr/", b"/home/u", None));
    assert!(op::protected_with(b"/usr/lib/..", b"/home/u", None));
    assert!(op::protected_with(b"/", b"/home/u", None));
    assert!(op::protected_with(b"/dev", b"/home/u", None));
    assert!(op::protected_with(b"/run", b"/home/u", None));
    assert!(op::protected_with(b"/home/u", b"/home/u", None));
    assert!(op::protected_with(b"/home/u/", b"/home/u", None));
    assert!(!op::protected_with(b"/home/u/doc", b"/home/u", None));
    assert!(!op::protected_with(b"/usr/lib", b"/home/u", None));
    assert!(!op::protected_with(b"/home/v", b"/home/u", None));
    assert!(op::protected_with(
        b"/tmp/link",
        b"/home/u",
        Some(b"/etc".to_vec())
    ));
    assert!(!op::protected_with(
        b"/tmp/link",
        b"/home/u",
        Some(b"/tmp/x".to_vec())
    ));
    assert!(!op::protected_with(
        b"/tmp/link",
        b"/home/u",
        Some(Vec::new())
    ));
}

#[test]
fn name_helpers() {
    assert!(op::valid_name(b"a b"));
    assert!(op::valid_name(b".hidden"));
    assert!(!op::valid_name(b""));
    assert!(!op::valid_name(b"."));
    assert!(!op::valid_name(b".."));
    assert!(!op::valid_name(b"a/b"));
    assert_eq!(op::split_name(b"a.txt"), (b"a".to_vec(), b".txt".to_vec()));
    assert_eq!(
        op::split_name(b"a.tar.gz"),
        (b"a".to_vec(), b".tar.gz".to_vec())
    );
    assert_eq!(op::split_name(b"a.b.c"), (b"a.b".to_vec(), b".c".to_vec()));
    assert_eq!(
        op::split_name(b".bashrc"),
        (b".bashrc".to_vec(), Vec::new())
    );
    assert_eq!(op::split_name(b"plain"), (b"plain".to_vec(), Vec::new()));
    assert_eq!(op::strip_archive_ext(b"x.tar.gz"), b"x");
    assert_eq!(op::strip_archive_ext(b"x.tar.zst"), b"x");
    assert_eq!(op::strip_archive_ext(b"x.y.tar.xz"), b"x.y");
    assert_eq!(op::strip_archive_ext(b"x.zip"), b"x");
    assert_eq!(op::strip_archive_ext(b"x.y.zip"), b"x.y");
    assert_eq!(op::strip_archive_ext(b"x"), b"x");
}

#[test]
fn compress_flag_table() {
    assert_eq!(
        op::compress_flags("zip").unwrap(),
        vec!["--format", "zip", "-cf"]
    );
    assert_eq!(op::compress_flags("tar").unwrap(), vec!["-cf"]);
    assert_eq!(op::compress_flags("tar.gz").unwrap(), vec!["-czf"]);
    assert_eq!(op::compress_flags("tar.xz").unwrap(), vec!["-cJf"]);
    assert_eq!(op::compress_flags("tar.bz2").unwrap(), vec!["-cjf"]);
    assert_eq!(
        op::compress_flags("tar.zst").unwrap(),
        vec!["--zstd", "-cf"]
    );
    assert!(op::compress_flags("rar").is_none());
    assert!(op::compress_flags("").is_none());
}

#[test]
fn unknown_action_and_usage() {
    assert_eq!(
        run(&["bogus"]),
        (2, "error usage\ndetail unknown action\n".into())
    );
    assert_eq!(run(&[]).0, 2);
    assert_eq!(run(&["copy", "/tmp"]).0, 2);
}

#[test]
fn check_reports_kind() {
    let w = work("check");
    fs::write(w.join("f"), "x").unwrap();
    assert_eq!(run(&["check", &s(&w)]), (0, "dir\n".into()));
    assert_eq!(run(&["check", &s(&w.join("f"))]), (0, "file\n".into()));
    assert_eq!(
        run(&["check", &s(&w.join("none"))]),
        (0, "missing\n".into())
    );
    let (code, out) = run(&["check", "rel"]);
    assert_eq!(code, 2);
    assert!(out.starts_with("error usage\n"));
    let locked = w.join("locked");
    fs::create_dir(&locked).unwrap();
    fs::set_permissions(&locked, fs::Permissions::from_mode(0o000)).unwrap();
    let out = run(&["check", &s(&locked)]).1;
    fs::set_permissions(&locked, fs::Permissions::from_mode(0o755)).unwrap();
    assert!(out == "denied\n" || out == "dir\n");
}

#[test]
fn copy_basic_and_collisions() {
    let w = work("copy");
    let src = w.join("src");
    let dst = w.join("dst");
    fs::create_dir_all(&src).unwrap();
    fs::create_dir_all(&dst).unwrap();
    fs::write(src.join("a.txt"), "one").unwrap();
    fs::write(src.join("b.tar.gz"), "two").unwrap();
    let a = s(&src.join("a.txt"));
    let b = s(&src.join("b.tar.gz"));
    let (code, out) = run(&["copy", &s(&dst), &a, &b]);
    assert_eq!(code, 0);
    assert_eq!(
        out,
        format!("item ok {0}/a.txt\nitem ok {0}/b.tar.gz\nok 2 0\n", s(&dst))
    );
    let (code, out) = run(&["copy", &s(&dst), &a, &b]);
    assert_eq!(code, 0);
    assert_eq!(
        out,
        format!(
            "item ok {0}/a (1).txt\nitem ok {0}/b (1).tar.gz\nok 2 0\n",
            s(&dst)
        )
    );
    let out = run(&["copy", &s(&dst), &a]).1;
    assert!(out.contains("a (2).txt"));
    assert_eq!(fs::read_to_string(dst.join("a (2).txt")).unwrap(), "one");
    assert!(src.join("a.txt").exists());
}

#[test]
fn copy_skips() {
    let w = work("copyskip");
    let dst = w.join("dst");
    let dir = w.join("dir");
    fs::create_dir_all(dir.join("inner")).unwrap();
    fs::create_dir_all(&dst).unwrap();
    fs::write(w.join("f"), "x").unwrap();
    let (code, out) = run(&["copy", &s(&dir.join("inner")), &s(&dir)]);
    assert_eq!(code, 1);
    assert_eq!(out, format!("skip into-itself {}\nok 0 1\n", s(&dir)));
    let (code, out) = run(&["copy", &s(&dst), "rel/x", &s(&w.join("none"))]);
    assert_eq!(code, 1);
    assert_eq!(
        out,
        format!(
            "skip relative rel/x\nskip missing {}\nok 0 2\n",
            s(&w.join("none"))
        )
    );
    let dots = format!("{}/..", s(&dir));
    let (code, out) = run(&["copy", &s(&dst), &dots, &s(&w.join("f"))]);
    assert_eq!(code, 0);
    assert!(out.starts_with(&format!("skip missing {dots}\n")));
    assert!(out.ends_with("ok 1 1\n"));
    let slash = format!("{}/", s(&dir));
    let (code, out) = run(&["copy", &s(&dst), &slash]);
    assert_eq!(code, 0);
    assert_eq!(out, format!("item ok {0}/dir\nok 1 0\n", s(&dst)));
    assert!(dst.join("dir/inner").is_dir());
    assert_eq!(run(&["copy", &s(&w.join("nodest")), &s(&w.join("f"))]).0, 3);
    assert_eq!(
        run(&["copy", &s(&w.join("nodest")), &s(&w.join("f"))]).1,
        format!("error missing\ndetail {}\n", s(&w.join("nodest")))
    );
    assert_eq!(run(&["copy", "rel", &s(&w.join("f"))]).0, 2);
    assert_eq!(run(&["copy", &s(&w.join("f")), &s(&w.join("f"))]).0, 3);
}

#[test]
fn move_behaviour() {
    let w = work("move");
    let src = w.join("src");
    let dst = w.join("dst");
    fs::create_dir_all(&src).unwrap();
    fs::create_dir_all(&dst).unwrap();
    fs::write(src.join("a.txt"), "1").unwrap();
    fs::write(dst.join("a.txt"), "old").unwrap();
    let (code, out) = run(&["move", &s(&dst), &s(&src.join("a.txt"))]);
    assert_eq!(code, 0);
    assert_eq!(out, format!("item ok {0}/a (1).txt\nok 1 0\n", s(&dst)));
    assert!(!src.join("a.txt").exists());
    assert_eq!(fs::read_to_string(dst.join("a.txt")).unwrap(), "old");
    fs::write(src.join("b"), "2").unwrap();
    let (code, out) = run(&["move", &s(&src), &s(&src.join("b"))]);
    assert_eq!(code, 1);
    assert_eq!(out, format!("skip same-folder {}/b\nok 0 1\n", s(&src)));
    let home = s(env());
    let (code, out) = run(&["move", &s(&dst), &home, "/usr", "/"]);
    assert_eq!(code, 1);
    assert_eq!(
        out,
        format!("skip protected {home}\nskip protected /usr\nskip protected /\nok 0 3\n")
    );
    assert!(env().exists());
    let dots = format!("{}/..", s(&src));
    let (_, out) = run(&["move", &s(&dst), &dots]);
    assert!(out.contains("skip protected") || out.contains("skip missing"));
    assert!(src.exists());
    fs::create_dir_all(src.join("sub/deeper")).unwrap();
    let (code, out) = run(&["move", &s(&src.join("sub/deeper")), &s(&src.join("sub"))]);
    assert_eq!(code, 1);
    assert!(out.starts_with("skip into-itself"));
    let (code, out) = run(&["move", &s(&dst), &format!("{}/sub/", s(&src))]);
    assert_eq!(code, 0);
    assert_eq!(out, format!("item ok {0}/sub\nok 1 0\n", s(&dst)));
    assert!(dst.join("sub/deeper").is_dir());
}

#[test]
fn trash_with_stub() {
    let w = work("trash");
    fs::write(w.join("a"), "x").unwrap();
    fs::write(w.join("bad1"), "x").unwrap();
    let a = s(&w.join("a"));
    let bad = s(&w.join("bad1"));
    let none = s(&w.join("none"));
    let home = s(env());
    let (code, out) = run(&["trash", &a, &bad, &none, "rel", &home, "/usr"]);
    assert_eq!(code, 0);
    assert_eq!(
        out,
        format!(
            "item ok {a}\nskip failed {bad}\nskip missing {none}\nskip protected {home}\nskip protected /usr\nok 1 5\n"
        )
    );
    assert!(!w.join("a").exists());
    assert!(w.join("bad1").exists());
    assert_eq!(run(&["trash", &none]).0, 1);
    assert_eq!(run(&["trash"]).0, 2);
}

#[test]
fn delete_behaviour() {
    let w = work("delete");
    fs::create_dir_all(w.join("tree/a/b")).unwrap();
    fs::write(w.join("tree/a/b/f"), "x").unwrap();
    fs::create_dir_all(w.join("target")).unwrap();
    fs::write(w.join("target/keep"), "x").unwrap();
    std::os::unix::fs::symlink(w.join("target"), w.join("link")).unwrap();
    fs::write(w.join("file"), "x").unwrap();
    let home = s(env());
    let tree = s(&w.join("tree"));
    let link = s(&w.join("link"));
    let file = s(&w.join("file"));
    let none = s(&w.join("none"));
    let (code, out) = run(&["delete", &tree, &link, &file, &none, "rel", &home, "/etc"]);
    assert_eq!(code, 0);
    assert_eq!(
        out,
        format!(
            "item ok {tree}\nitem ok {link}\nitem ok {file}\nskip missing {none}\nskip relative rel\nskip protected {home}\nskip protected /etc\nok 3 4\n"
        )
    );
    assert!(!w.join("tree").exists());
    assert!(fs::symlink_metadata(w.join("link")).is_err());
    assert!(w.join("target/keep").exists());
    assert!(env().exists());
    assert_eq!(run(&["delete", &none]).0, 1);
    assert_eq!(run(&["delete"]).0, 2);
}

#[test]
fn delete_dangling_symlink_and_dotdot() {
    let w = work("delete2");
    std::os::unix::fs::symlink(w.join("gone"), w.join("dangling")).unwrap();
    let dangling = s(&w.join("dangling"));
    let (code, out) = run(&["delete", &dangling]);
    assert_eq!(code, 0);
    assert_eq!(out, format!("item ok {dangling}\nok 1 0\n"));
    fs::create_dir_all(w.join("x/y")).unwrap();
    let climb = format!("{}/x/y/../..", s(&w));
    let (_, out) = run(&["delete", &climb]);
    assert!(out.contains("skip partial") || out.contains("skip protected"));
    assert!(w.join("x/y").exists());
    assert!(env().exists());
}

#[test]
fn rename_codes() {
    let w = work("rename");
    fs::write(w.join("a"), "x").unwrap();
    fs::write(w.join("b"), "x").unwrap();
    let a = s(&w.join("a"));
    assert_eq!(run(&["rename", "rel", "x"]).0, 2);
    assert_eq!(run(&["rename", &a, ""]), (2, "error bad-name\n".into()));
    assert_eq!(run(&["rename", &a, "."]).0, 2);
    assert_eq!(run(&["rename", &a, ".."]).0, 2);
    assert_eq!(
        run(&["rename", &a, "x/y"]),
        (2, "error bad-name\ndetail x/y\n".into())
    );
    let home = s(env());
    assert_eq!(
        run(&["rename", &home, "x"]),
        (3, format!("error protected\ndetail {home}\n"))
    );
    assert_eq!(run(&["rename", "/usr", "x"]).0, 3);
    let none = s(&w.join("none"));
    assert_eq!(
        run(&["rename", &none, "x"]),
        (3, format!("error missing\ndetail {none}\n"))
    );
    assert_eq!(run(&["rename", &a, "a"]), (0, "ok 0 0\n".into()));
    let b = s(&w.join("b"));
    assert_eq!(
        run(&["rename", &a, "b"]),
        (4, format!("error exists\ndetail {b}\n"))
    );
    let c = s(&w.join("c"));
    assert_eq!(
        run(&["rename", &a, "c"]),
        (0, format!("item ok {c}\nok 1 0\n"))
    );
    assert!(!w.join("a").exists() && w.join("c").exists());
}

#[test]
fn mkdir_and_mkfile() {
    let w = work("create");
    let p = s(&w);
    assert_eq!(
        run(&["mkdir", &p, "d"]),
        (0, format!("item ok {p}/d\nok 1 0\n"))
    );
    assert!(w.join("d").is_dir());
    assert_eq!(
        run(&["mkfile", &format!("{p}/"), "f.txt"]),
        (0, format!("item ok {p}/f.txt\nok 1 0\n"))
    );
    assert!(w.join("f.txt").is_file());
    assert_eq!(fs::metadata(w.join("f.txt")).unwrap().len(), 0);
    assert_eq!(
        run(&["mkdir", &p, "d"]),
        (4, format!("error exists\ndetail {p}/d\n"))
    );
    assert_eq!(run(&["mkfile", &p, "f.txt"]).0, 4);
    assert_eq!(run(&["mkdir", &p, "a/b"]).0, 2);
    assert_eq!(run(&["mkdir", &p, ".."]).0, 2);
    assert_eq!(run(&["mkfile", &p, ""]).0, 2);
    assert_eq!(run(&["mkdir", "rel", "x"]).0, 2);
    assert_eq!(run(&["mkdir", &s(&w.join("nope")), "x"]).0, 3);
    assert_eq!(run(&["mkdir", &s(&w.join("f.txt")), "x"]).0, 3);
    let ro = w.join("ro");
    fs::create_dir(&ro).unwrap();
    fs::set_permissions(&ro, fs::Permissions::from_mode(0o555)).unwrap();
    let writable = fs::write(ro.join("probe"), "x").is_ok();
    let (code, out) = run(&["mkdir", &s(&ro), "x"]);
    fs::set_permissions(&ro, fs::Permissions::from_mode(0o755)).unwrap();
    if !writable {
        assert_eq!(code, 3);
        assert!(out.starts_with("error denied\n"));
    }
}

#[test]
fn compress_formats() {
    if !has_bsdtar() {
        return;
    }
    let w = work("compress");
    let src = w.join("src");
    let out_dir = w.join("out");
    fs::create_dir_all(src.join("dir")).unwrap();
    fs::create_dir_all(&out_dir).unwrap();
    fs::write(src.join("dir/in.txt"), "hello").unwrap();
    fs::write(src.join("f.txt"), "x").unwrap();
    let o = s(&out_dir);
    for format in ["zip", "tar", "tar.gz"] {
        let (code, out) = run(&[
            "compress",
            &o,
            "arc",
            format,
            &s(&src.join("dir")),
            &s(&src.join("f.txt")),
        ]);
        assert_eq!(code, 0, "{format}");
        assert_eq!(out, format!("item ok {o}/arc.{format}\nok 1 0\n"));
        let list = std::process::Command::new("bsdtar")
            .arg("-tf")
            .arg(out_dir.join(format!("arc.{format}")))
            .output()
            .unwrap();
        let text = String::from_utf8_lossy(&list.stdout).into_owned();
        assert!(text.contains("dir/in.txt"), "{format}: {text}");
        assert!(text.contains("f.txt"), "{format}: {text}");
        assert!(!text.contains("src/"), "{format}: {text}");
    }
    let (_, out) = run(&["compress", &o, "arc", "zip", &s(&src.join("f.txt"))]);
    assert_eq!(out, format!("item ok {o}/arc (1).zip\nok 1 0\n"));
}

#[test]
fn compress_edge_cases() {
    if !has_bsdtar() {
        return;
    }
    let w = work("compress2");
    let src = w.join("src");
    let other = w.join("other");
    fs::create_dir_all(src.join("inner")).unwrap();
    fs::create_dir_all(&other).unwrap();
    fs::write(src.join("@weird"), "x").unwrap();
    fs::write(other.join("o.txt"), "x").unwrap();
    let o = s(&other);
    let (code, out) = run(&[
        "compress",
        &o,
        "at",
        "tar",
        &s(&src.join("@weird")),
        &s(&other.join("o.txt")),
        "rel",
        &s(&src.join("none")),
    ]);
    assert_eq!(code, 0);
    assert_eq!(
        out,
        format!(
            "skip other-folder {o}/o.txt\nskip relative rel\nskip missing {}/none\nitem ok {o}/at.tar\nok 1 3\n",
            s(&src)
        )
    );
    let list = std::process::Command::new("bsdtar")
        .arg("-tf")
        .arg(other.join("at.tar"))
        .output()
        .unwrap();
    assert!(String::from_utf8_lossy(&list.stdout).contains("@weird"));
    let (code, out) = run(&[
        "compress",
        &s(&src.join("inner")),
        "x",
        "tar",
        &s(&src.join("inner")),
    ]);
    assert_eq!(code, 1);
    assert!(out.starts_with(&format!("skip into-itself {}/inner\n", s(&src))));
    assert!(out.contains("error failed\n"));
    assert!(!src.join("inner/x.tar").exists());
    assert_eq!(
        run(&["compress", &o, "x", "rar", &s(&src.join("@weird"))]),
        (2, "error usage\ndetail unsupported format rar\n".into())
    );
    assert_eq!(run(&["compress", &o, "a/b", "tar", &s(&src)]).0, 2);
    assert_eq!(
        run(&["compress", &s(&w.join("none")), "x", "tar", &s(&src)]).0,
        3
    );
    assert_eq!(run(&["compress", "rel", "x", "tar", &s(&src)]).0, 2);
    assert_eq!(run(&["compress", &o, "x"]).0, 2);
}

fn make_archive(w: &Path, name: &str) -> PathBuf {
    let tree = w.join("tree");
    fs::create_dir_all(tree.join("sub")).unwrap();
    fs::write(tree.join("sub/in.txt"), "hello").unwrap();
    fs::write(tree.join("top.txt"), "t").unwrap();
    let archive = w.join(name);
    let flag = if name.ends_with("gz") { "-czf" } else { "-cf" };
    let done = std::process::Command::new("bsdtar")
        .arg(flag)
        .arg(&archive)
        .arg("-C")
        .arg(&tree)
        .arg(".")
        .status()
        .unwrap();
    assert!(done.success());
    archive
}

#[test]
fn extract_new_and_here() {
    if !has_bsdtar() {
        return;
    }
    let w = work("extract");
    let archive = make_archive(&w, "pkg.tar.gz");
    let dest = w.join("dest");
    fs::create_dir(&dest).unwrap();
    let a = s(&archive);
    let d = s(&dest);
    assert_eq!(
        run(&["extract", &a, &d, "new"]),
        (0, format!("item ok {d}/pkg\nok 1 0\n"))
    );
    assert_eq!(
        fs::read_to_string(dest.join("pkg/sub/in.txt")).unwrap(),
        "hello"
    );
    assert_eq!(
        run(&["extract", &a, &d]),
        (0, format!("item ok {d}/pkg (1)\nok 1 0\n"))
    );
    assert!(dest.join("pkg (1)/top.txt").is_file());
    assert_eq!(
        run(&["extract", &a, &d, "here"]),
        (0, format!("item ok {d}\nok 1 0\n"))
    );
    assert!(dest.join("top.txt").is_file());
    fs::write(dest.join("top.txt"), "mine").unwrap();
    let (code, out) = run(&["extract", &a, &d, "here"]);
    assert_eq!(code, 0);
    assert!(out.contains(&format!("skip exists {d}/top.txt\n")), "{out}");
    assert!(out.ends_with(&format!("item ok {d}\nok 0 2\n")), "{out}");
    assert_eq!(fs::read_to_string(dest.join("top.txt")).unwrap(), "mine");
}

#[test]
fn extract_errors() {
    if !has_bsdtar() {
        return;
    }
    let w = work("extract2");
    let archive = make_archive(&w, "x.tar");
    let a = s(&archive);
    let d = s(&w);
    assert_eq!(run(&["extract", "rel", &d]).0, 2);
    assert_eq!(run(&["extract", &a, "rel"]).0, 2);
    assert_eq!(run(&["extract", &s(&w.join("none")), &d]).0, 3);
    assert_eq!(run(&["extract", &a, &s(&w.join("nodir"))]).0, 3);
    assert_eq!(
        run(&["extract", &a, &d, "weird"]),
        (2, "error usage\ndetail unknown mode weird\n".into())
    );
    fs::write(w.join("bad.tar"), "not an archive at all").unwrap();
    let (code, out) = run(&["extract", &s(&w.join("bad.tar")), &d]);
    assert_eq!(code, 1);
    assert!(out.contains("error failed\n"));
    assert!(!w.join("bad").exists());
}

#[test]
fn job_wrapper() {
    let w = work("job");
    fs::write(w.join("f"), "x").unwrap();
    let dst = w.join("dst");
    fs::create_dir(&dst).unwrap();
    for bad in ["rel.status", "/abs/path.txt", "", "/x.status.bak"] {
        assert_eq!(
            run(&["job", bad, "copy", &s(&dst), &s(&w.join("f"))]),
            (2, "error usage\n".into()),
            "{bad}"
        );
    }
    assert_eq!(run(&["job"]), (2, "error usage\n".into()));
    let status = w.join("st/run.status");
    let (code, out) = run(&["job", &s(&status), "copy", &s(&dst), &s(&w.join("f"))]);
    assert_eq!(code, 0);
    assert_eq!(out, format!("item ok {}/f\nok 1 0\n", s(&dst)));
    assert!(!status.exists());
    assert!(!w.join("st/run.status.tmp").exists());
    assert!(dst.join("f").exists());
    let (code, out) = run(&["job", &s(&status), "check", &s(&w)]);
    assert_eq!((code, out.as_str()), (0, "dir\n"));
    assert!(!status.exists());
}

#[test]
fn status_action() {
    let w = work("status");
    let file = w.join("big.status");
    fs::write(&file, vec![b'a'; 2 << 20]).unwrap();
    let (code, out) = run(&["status", &s(&file)]);
    assert_eq!(code, 0);
    assert_eq!(out.len(), 1 << 20);
    let small = w.join("small.status");
    fs::write(&small, "state running\n").unwrap();
    assert_eq!(run(&["status", &s(&small)]), (0, "state running\n".into()));
    assert_eq!(
        run(&["status", &s(&w.join("none.status"))]),
        (0, String::new())
    );
    assert_eq!(run(&["status", "rel.status"]), (2, String::new()));
    assert_eq!(
        run(&["status", &s(&w.join("small.txt"))]),
        (2, String::new())
    );
    assert_eq!(run(&["status"]), (2, String::new()));
}
