use pa::json::parse;
use pa::netclients::install_command;
use pa::xray::{
    build_config, confined, from_panel, host_ok, kind_of, links_of, parse_link, slug_ok, slugify,
    unbase64, url_ok,
};

const ID: &str = "11111111-2222-3333-4444-555555555555";
const LINK: &str = "vless://11111111-2222-3333-4444-555555555555@example.org:443?type=tcp&security=reality&encryption=mlkem768x25519plus.native.0rtt.AbC_dE-12&pbk=PublicKey_abc-123&fp=chrome&sni=www.example.com&sid=ab12cd34&spx=%2Fxyz&support-x25519mlkem768=1#My%20Server";

#[test]
fn a_reality_link_becomes_a_profile() {
    let p = parse_link(LINK).unwrap();
    assert_eq!(p.name, "my-server");
    assert_eq!(p.host, "example.org");
    assert_eq!(p.port, 443);
    assert_eq!(p.id, ID);
    assert_eq!(p.security, "reality");
    assert_eq!(p.network, "tcp");
    assert_eq!(p.sni, "www.example.com");
    assert_eq!(p.public_key, "PublicKey_abc-123");
    assert_eq!(p.short_id, "ab12cd34");
    assert_eq!(p.spider_x, "/xyz");
    assert_eq!(p.encryption, "mlkem768x25519plus.native.0rtt.AbC_dE-12");
    assert_eq!(p.flow, "");
}

#[test]
fn bad_links_are_refused() {
    let bad_uuid = LINK.replace(ID, "not-a-uuid");
    assert_eq!(parse_link(&bad_uuid), Err("link"));
    assert_eq!(parse_link(&LINK.replace(":443?", ":0?")), Err("link"));
    assert_eq!(
        parse_link(&LINK.replace("example.org", "ex ample.org")),
        Err("link")
    );
    assert_eq!(
        parse_link(&LINK.replace("type=tcp", "type=xhttp")),
        Err("unsupported")
    );
    assert_eq!(
        parse_link(&LINK.replace("&pbk=PublicKey_abc-123", "")),
        Err("incomplete")
    );
    assert_eq!(
        parse_link(&LINK.replace("sid=ab12cd34", "sid=zz")),
        Err("link")
    );
    assert_eq!(
        parse_link(&LINK.replace("sni=www.example.com", "sni=a%22b")),
        Err("link")
    );
    assert_eq!(parse_link("vmess://abc"), Err("unsupported"));
    assert_eq!(
        parse_link(&LINK.replace("security=reality", "security=xtls")),
        Err("unsupported")
    );
    assert_eq!(
        parse_link(&LINK.replace("&sid=ab12cd34", "&flow=other&sid=ab12cd34")),
        Err("unsupported")
    );
}

#[test]
fn tls_and_websocket_links_are_supported() {
    let link = format!("vless://{ID}@[2001:db8::1]:8443?type=ws&security=tls&sni=cdn.example.com&path=%2Fws&host=front.example.com&alpn=h2,http%2F1.1&fp=firefox#cdn");
    let p = parse_link(&link).unwrap();
    assert_eq!(p.host, "[2001:db8::1]");
    assert_eq!(p.network, "ws");
    assert_eq!(p.path, "/ws");
    assert_eq!(p.host_header, "front.example.com");
    assert_eq!(p.alpn, vec!["h2", "http/1.1"]);
    assert_eq!(p.fingerprint, "firefox");
    let text = build_config(&p).compact_sorted();
    assert!(text.contains("\"wsSettings\""));
    assert!(text.contains("\"tlsSettings\""));
    assert!(!text.contains("realitySettings"));
}

#[test]
fn the_config_has_local_inbounds_and_the_reality_fields() {
    let text = build_config(&parse_link(LINK).unwrap()).compact_sorted();
    for part in [
        "\"port\":10808",
        "\"port\":10809",
        "\"listen\":\"127.0.0.1\"",
        "\"publicKey\":\"PublicKey_abc-123\"",
        "\"shortId\":\"ab12cd34\"",
        "\"serverName\":\"www.example.com\"",
        "\"protocol\":\"vless\"",
        "\"tag\":\"direct\"",
    ] {
        assert!(text.contains(part), "{part}");
    }
    assert!(!text.contains("support-x25519mlkem768"));
    assert!(text.contains("\"access\":\"none\""));
    assert!(parse(&text).is_some());
}

#[test]
fn an_imported_config_is_confined() {
    let given = parse("{\"outbounds\":[{\"protocol\":\"vless\"}],\"inbounds\":[{\"listen\":\"0.0.0.0\",\"port\":1080}],\"log\":{\"access\":\"/tmp/x\"},\"api\":{\"tag\":\"api\"},\"dns\":{}}").unwrap();
    let text = confined(&given).compact_sorted();
    assert!(!text.contains("0.0.0.0"));
    assert!(!text.contains("/tmp/x"));
    assert!(!text.contains("\"api\""));
    assert!(text.contains("\"outbounds\""));
    assert!(text.contains("\"dns\""));
    assert!(text.contains("\"port\":10808"));
}

#[test]
fn files_are_told_apart() {
    assert_eq!(kind_of(LINK), "xray");
    assert_eq!(kind_of("# comment\nvless://x"), "xray");
    assert_eq!(
        kind_of("{\"outbounds\":[{\"protocol\":\"vless\"}]}"),
        "xray"
    );
    assert_eq!(
        kind_of("{\"id\":1,\"port\":443,\"protocol\":\"vless\",\"streamSettings\":{}}"),
        "panel-server"
    );
    assert_eq!(
        kind_of("[{\"client\":{\"id\":\"x\",\"subId\":\"y\"},\"inboundIds\":[1]}]"),
        "panel-clients"
    );
    assert_eq!(kind_of("{\"a\":1}"), "unknown");
    assert_eq!(kind_of("[Interface]\nPrivateKey = x"), "unknown");
    assert_eq!(kind_of(""), "unknown");
}

const SERVER: &str = "{\"id\":1,\"remark\":\"Main\",\"port\":26963,\"protocol\":\"vless\",\"listen\":\"\",\"shareAddr\":\"203.0.113.7\",\"settings\":{\"clients\":[],\"encryption\":\"mlkem768x25519plus.native.0rtt.AbC_dE-12\"},\"streamSettings\":{\"network\":\"tcp\",\"security\":\"reality\",\"realitySettings\":{\"serverNames\":[\"a.example.com\",\"b.example.com\"],\"shortIds\":[\"\",\"ab12\",\"cd34\"],\"settings\":{\"publicKey\":\"PublicKey_abc-123\",\"fingerprint\":\"chrome\",\"serverName\":\"\",\"spiderX\":\"/q\"}}}}";
const CLIENTS: &str = "[{\"client\":{\"id\":\"11111111-2222-3333-4444-555555555555\",\"enable\":true,\"subId\":\"s\"},\"inboundIds\":[1]}]";

#[test]
fn a_panel_pair_becomes_a_profile() {
    let server = parse(SERVER).unwrap();
    let clients = parse(CLIENTS).unwrap();
    let p = from_panel(&server, &clients).unwrap();
    assert_eq!(p.name, "main");
    assert_eq!(p.host, "203.0.113.7");
    assert_eq!(p.port, 26963);
    assert_eq!(p.id, ID);
    assert_eq!(p.sni, "a.example.com");
    assert_eq!(p.short_id, "ab12");
    assert_eq!(p.spider_x, "/q");
    assert_eq!(p.public_key, "PublicKey_abc-123");
    assert!(p.encryption.starts_with("mlkem768x25519plus."));
}

#[test]
fn a_panel_pair_needs_an_enabled_client_of_that_inbound() {
    let server = parse(SERVER).unwrap();
    let other = parse(&CLIENTS.replace("[1]", "[2]")).unwrap();
    assert_eq!(from_panel(&server, &other), Err("noclient"));
    let off = parse(&CLIENTS.replace("\"enable\":true", "\"enable\":false")).unwrap();
    assert_eq!(from_panel(&server, &off), Err("noclient"));
    let tls = parse(&SERVER.replace("\"security\":\"reality\"", "\"security\":\"tls\"")).unwrap();
    assert_eq!(
        from_panel(&tls, &parse(CLIENTS).unwrap()),
        Err("unsupported")
    );
    let no_key = parse(&SERVER.replace("PublicKey_abc-123", "")).unwrap();
    assert_eq!(
        from_panel(&no_key, &parse(CLIENTS).unwrap()),
        Err("incomplete")
    );
}

#[test]
fn a_subscription_body_is_decoded() {
    let plain = format!("{LINK}\nvmess://zzz\n");
    assert_eq!(links_of(&plain).len(), 2);
    assert_eq!(unbase64("aGVsbG8="), Some(b"hello".to_vec()));
    assert_eq!(unbase64("aGVsbG8"), Some(b"hello".to_vec()));
    assert_eq!(unbase64("a-_b"), unbase64("a+/b"));
    assert_eq!(unbase64("a$b"), None);
    let body = "dmxlc3M6Ly9hQGI6MQpzczovL3g=";
    assert_eq!(
        links_of(body),
        vec!["vless://a@b:1".to_string(), "ss://x".to_string()]
    );
    assert!(links_of("nothing here").is_empty());
}

#[test]
fn names_and_addresses_are_checked() {
    assert_eq!(slugify("My Server!"), "my-server");
    assert_eq!(slugify("  --  "), "profile");
    assert_eq!(slugify("Главный"), "profile");
    assert!(slugify(&"a".repeat(80)).len() <= 24);
    assert!(slug_ok("my-server-2"));
    assert!(!slug_ok("-x"));
    assert!(!slug_ok("a/b"));
    assert!(!slug_ok("A"));
    assert!(!slug_ok(""));
    assert!(host_ok("example.org"));
    assert!(host_ok("[::1]"));
    assert!(!host_ok("-bad"));
    assert!(!host_ok("a b"));
    assert!(url_ok("http://203.0.113.7:2096/sub/abc?x=1"));
    assert!(!url_ok("ftp://example.org/x"));
    assert!(!url_ok("http://example.org/a\"b"));
    assert!(!url_ok("http://example.org/a b"));
    assert!(!url_ok("http://example.org/a\\b"));
}

#[test]
fn xray_is_installed_from_the_aur_when_pacman_does_not_have_it() {
    assert_eq!(
        install_command(&["tor".to_string()]),
        "sudo pacman -S --needed tor"
    );
    let one = install_command(&["xray".to_string()]);
    assert!(one.contains("pacman -Si xray"));
    assert!(one.contains("yay -S --needed xray-bin"));
    assert!(one.contains("paru -S --needed xray-bin"));
    let both = install_command(&["tor".to_string(), "xray".to_string()]);
    assert!(both.starts_with("sudo pacman -S --needed tor; if pacman -Si xray"));
}
