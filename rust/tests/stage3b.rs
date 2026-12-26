mod common;

use common::pa;

#[test]
fn gpu_lines_from_lspci_mm() {
    use pa::system_info::gpu_from_mm;
    let intel = "00:02.0 \"VGA compatible controller\" \"Intel Corporation\" \"Raptor Lake-P [Iris Xe Graphics]\" -r04 -p00 \"X\" \"Device a553\"";
    assert_eq!(
        gpu_from_mm(intel).as_deref(),
        Some("Intel Raptor Lake-P [Iris Xe Graphics]")
    );
    let old = "00:02.0 \"VGA compatible controller\" \"Intel Corporation\" \"HD Graphics 620 Integrated Graphics Controller\"";
    assert_eq!(gpu_from_mm(old).as_deref(), Some("Intel HD Graphics 620"));
    let nvidia = "01:00.0 \"3D controller\" \"NVIDIA Corporation\" \"AD107M [GeForce RTX 4050 Max-Q / Mobile]\" -ra1";
    assert_eq!(
        gpu_from_mm(nvidia).as_deref(),
        Some("NVIDIA GeForce RTX 4050 Max-Q / Mobile")
    );
    let plain =
        "01:00.0 \"VGA compatible controller\" \"NVIDIA Corporation\" \"GP107 GeForce GTX 1050\"";
    assert_eq!(
        gpu_from_mm(plain).as_deref(),
        Some("NVIDIA GeForce GTX 1050")
    );
    let amd = "03:00.0 \"Display controller\" \"Advanced Micro Devices, Inc. [AMD/ATI]\" \"Navi 23 [Radeon RX 6600] Graphics\"";
    assert_eq!(gpu_from_mm(amd).as_deref(), Some("AMD Radeon RX 6600]"));
    let other = "05:00.0 \"VGA compatible controller\" \"Matrox\" \"G200eR2\"";
    assert_eq!(gpu_from_mm(other).as_deref(), Some("Matrox G200eR2"));
    assert_eq!(
        gpu_from_mm("00:00.0 \"Host bridge\" \"Intel Corporation\" \"x\""),
        None
    );
    assert_eq!(gpu_from_mm("00:02.0 \"VGA compatible controller\""), None);
}

#[test]
fn gpu_lines_from_plain_lspci() {
    use pa::system_info::gpu_from_plain;
    assert_eq!(
        gpu_from_plain("00:02.0 VGA compatible controller: Intel Corporation HD Graphics 620 [8086:5916] (rev 02)"),
        "02.0 VGA compatible controller: Intel Corporation HD Graphics 620 (rev 02)"
    );
    assert_eq!(
        gpu_from_plain("x: NVIDIA Corporation GP107"),
        "NVIDIA GP107"
    );
    assert_eq!(
        gpu_from_plain("x: Advanced Micro Devices, Inc. Navi"),
        "AMD Navi"
    );
    assert_eq!(gpu_from_plain("x: AMD Corporation Navi"), "AMD Navi");
}

#[test]
fn os_release_and_versions() {
    use pa::system_info::{first_version, pretty_name};
    assert_eq!(
        pretty_name("NAME=\"Arch\"\nPRETTY_NAME=\"Arch Linux\"\nID=arch\n"),
        "Arch Linux"
    );
    assert_eq!(pretty_name("PRETTY_NAME='Odd \"One\"'\n"), "Odd \"One\"");
    assert_eq!(pretty_name("PRETTY_NAME=Plain\n"), "Plain");
    assert_eq!(pretty_name("PRETTY_NAME=\"A \\\"q\\\" b\"\n"), "A \"q\" b");
    assert_eq!(pretty_name("NAME=x\n"), "");
    assert_eq!(first_version("quickshell 0.3.2 (rev abc)"), "0.3.2");
    assert_eq!(first_version("v1.2 then 10.20.30.40"), "10.20.30");
    assert_eq!(first_version("no digits"), "");
}

#[test]
fn proxy_validation() {
    use pa::proxy::*;
    assert!(host_ok("proxy.local"));
    assert!(host_ok("[::1]".trim_matches(|c| c == '[' || c == ']')));
    assert!(host_ok(""));
    assert!(!host_ok("-x"));
    assert!(!host_ok("a b"));
    assert!(!host_ok("a;b"));
    assert!(port_ok(""));
    assert!(port_ok("65535"));
    assert!(!port_ok("65536"));
    assert!(!port_ok("8o"));
    assert!(!port_ok("99999999999999999999999"));
    assert!(ignore_ok("localhost,127.0.0.0/8,*.lan,::1"));
    assert!(!ignore_ok("a b"));
    assert!(!ignore_ok("a;b"));
    assert!(url_scheme_ok(""));
    assert!(url_scheme_ok("http://x/proxy.pac"));
    assert!(!url_scheme_ok("ftp://x"));
    assert!(url_chars_ok("http://x/p.pac"));
    assert!(!url_chars_ok("http://x/'p"));
    assert!(!url_chars_ok("http://x/ p"));
    assert_eq!(unquote("'manual'"), "manual");
    assert_eq!(unquote("''"), "");
    assert_eq!(
        ignore_display("['localhost', '127.0.0.0/8']"),
        "localhost,127.0.0.0/8"
    );
    assert_eq!(ignore_list("a,,b,"), "['a', 'b']");
    assert_eq!(ignore_list(""), "[]");
}

#[test]
fn printers_validation_and_parsing() {
    use pa::printers::*;
    assert!(name_ok("Brother_HL-1110"));
    assert!(!name_ok(""));
    assert!(!name_ok("a b"));
    assert!(!name_ok(&"a".repeat(128)));
    assert!(name_ok(&"a".repeat(127)));
    assert!(job_ok("Brother-12"));
    assert!(!job_ok("Brother"));
    assert!(!job_ok("Brother-x"));
    assert!(!job_ok("a;b-1"));
    assert_eq!(
        parse_printer("printer HP_1 is idle.  enabled since Mon"),
        Some(("HP_1".into(), "idle"))
    );
    assert_eq!(
        parse_printer("printer HP_1 now printing HP_1-3.  enabled"),
        Some(("HP_1".into(), "printing"))
    );
    assert_eq!(
        parse_printer("printer HP_1 disabled since Mon -"),
        Some(("HP_1".into(), "disabled"))
    );
    assert_eq!(
        parse_printer("printer HP_1 is disabled"),
        Some(("HP_1".into(), "disabled"))
    );
    assert_eq!(parse_printer("scheduler is running"), None);
    assert_eq!(
        parse_job("HP_1-7 user 1024 Mon Nov 15"),
        "HP_1-7|HP_1|user|1024"
    );
    assert_eq!(parse_job("a-b-12 u 5"), "a-b-12|a-b|u|5");
    assert_eq!(parse_job("nodash u 5"), "nodash|nodash|u|5");
    assert_eq!(parse_job(""), "|||");
    assert_eq!(
        pa(&["printers", "default", "bad name"], "").out,
        "error name\n"
    );
    assert_eq!(pa(&["printers", "cancel", "x"], "").out, "error job\n");
    assert_eq!(pa(&["printers", "bogus"], "").code, 2);
}

#[test]
fn netclients_terminal_arguments() {
    use pa::netclients::*;
    assert!(word_ok("tor"));
    assert!(word_ok("libfoo+bar_1.2-x"));
    assert!(!word_ok(""));
    assert!(!word_ok("-S"));
    assert!(!word_ok("Tor"));
    assert!(!word_ok("a;b"));
    assert_eq!(
        terminal_command("kitty", "X"),
        vec!["setsid", "kitty", "-e", "sh", "-c", "X"]
    );
    assert_eq!(
        terminal_command("wezterm", "X"),
        vec!["setsid", "wezterm", "start", "--", "sh", "-c", "X"]
    );
    assert_eq!(
        terminal_command("tilix", "X"),
        vec!["setsid", "tilix", "-x", "sh", "-c", "X"]
    );
    assert_eq!(
        terminal_command("xdg-terminal-exec", "X"),
        vec!["setsid", "xdg-terminal-exec", "sh", "-c", "X"]
    );
    assert_eq!(
        pa(&["netclients", "terminal", "install", "tor;rm"], "").out,
        "error name\n"
    );
    assert_eq!(
        pa(&["netclients", "terminal", "enable", "a", "b"], "").code,
        2
    );
    assert_eq!(pa(&["netclients", "terminal", "install"], "").code, 2);
    assert_eq!(pa(&["netclients", "terminal", "reboot", "x"], "").code, 2);
    assert_eq!(pa(&["netclients", "bogus"], "").code, 2);
}
