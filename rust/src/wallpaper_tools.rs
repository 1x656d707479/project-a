use std::io::Write;

use crate::util::has_program;

pub fn run(out: &mut dyn Write) -> i32 {
    for tool in [
        "awww",
        "swww",
        "hyprpaper",
        "swaybg",
        "mpvpaper",
        "linux-wallpaperengine",
    ] {
        let _ = writeln!(
            out,
            "{tool} {}",
            if has_program(tool) { "yes" } else { "no" }
        );
    }
    let manager = ["pacman", "apt", "dnf", "zypper"]
        .into_iter()
        .find(|name| has_program(name))
        .unwrap_or("none");
    let _ = writeln!(out, "manager {manager}");
    0
}
