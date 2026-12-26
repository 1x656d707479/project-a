use pa::input_recognizer::{kind_of, parse, parse_color};
use pa::json::Value;

fn field(value: &Value, key: &str) -> String {
    value
        .get(key)
        .and_then(Value::text)
        .unwrap_or("")
        .to_string()
}

#[test]
fn colors_in_every_notation() {
    let c = parse_color("#ff8800").unwrap();
    assert_eq!(field(&c, "hex"), "#ff8800");
    assert_eq!(field(&c, "rgbText"), "rgb(255, 136, 0)");
    assert_eq!(field(&c, "hslText"), "hsl(32, 100%, 50%)");
    assert_eq!(field(&c, "hwbText"), "hwb(32 0% 0%)");
    assert_eq!(field(&parse_color("#f80").unwrap(), "hex"), "#ff8800");
    assert_eq!(field(&parse_color("#ff8800cc").unwrap(), "hex"), "#ff8800");
    assert_eq!(field(&parse_color("rgb(1 2 3)").unwrap(), "hex"), "#010203");
    assert_eq!(
        field(&parse_color("RGB( 1 , 2 , 3 )").unwrap(), "hex"),
        "#010203"
    );
    assert_eq!(
        field(&parse_color("hsl(0, 100%, 50%)").unwrap(), "hex"),
        "#ff0000"
    );
    assert_eq!(
        field(&parse_color("hsl(120 100 50)").unwrap(), "hex"),
        "#00ff00"
    );
}

#[test]
fn bad_colors_are_refused() {
    for text in [
        "#12",
        "#12345",
        "#ggg",
        "rgb(256,1,1)",
        "rgb(1,,2,3)",
        "rgb(1,2)",
        "rgb(1\t2\t3)",
        "hsl(10,101%,5%)",
        "hsl(10,20%,30%",
        "",
    ] {
        assert!(parse_color(text).is_none(), "{text}");
    }
}

#[test]
fn links_domains_and_local_hosts() {
    let url = |t: &str| parse(t, "/home/u").map(|v| field(&v, "url"));
    assert_eq!(
        url("https://example.org/x").as_deref(),
        Some("https://example.org/x")
    );
    assert_eq!(url("example.com").as_deref(), Some("https://example.com"));
    assert_eq!(url("WWW.A.B").as_deref(), Some("https://WWW.A.B"));
    assert_eq!(
        url("localhost:3000/a").as_deref(),
        Some("http://localhost:3000/a")
    );
    assert_eq!(url("a.xyz:8080/x").as_deref(), Some("https://a.xyz:8080/x"));
    for text in [
        "a.c", "-a.com", "a..com", "foo.bar", "a.xyz:/x", "ab", "a b.com", "www.a.",
    ] {
        assert!(url(text).is_none(), "{text}");
    }
}

#[test]
fn paths_need_a_home_for_the_tilde() {
    let path = |t: &str, h: &str| parse(t, h).map(|v| field(&v, "path"));
    assert_eq!(path("~/Docs", "/home/u/").as_deref(), Some("/home/u/Docs"));
    assert_eq!(path("~", "/home/u").as_deref(), Some("/home/u"));
    assert_eq!(path("~/x", ""), None);
    assert_eq!(path("/usr/bin", "").as_deref(), Some("/usr/bin"));
    assert_eq!(path("//x", ""), None);
    assert_eq!(path("/", ""), None);
}

#[test]
fn kinds_of_clipboard_text() {
    assert_eq!(kind_of("#fff"), "color");
    assert_eq!(kind_of("https://x.y"), "link");
    assert_eq!(kind_of("www.x.y"), "link");
    assert_eq!(kind_of("a@b.c"), "email");
    assert_eq!(kind_of("a@b"), "text");
    assert_eq!(kind_of("line\nbreak"), "text");
    assert_eq!(kind_of("  "), "text");
    assert_eq!(kind_of("a@@b.c"), "text");
}

#[test]
fn hwb_and_oklch_texts() {
    let blue = parse_color("#0000ff").unwrap();
    assert_eq!(field(&blue, "hwbText"), "hwb(240 0% 0%)");
    assert_eq!(field(&blue, "oklchText"), "oklch(0.452 0.313 264.1)");
    assert_eq!(
        field(&parse_color("#ffffff").unwrap(), "oklchText"),
        "oklch(1 0 0)"
    );
    assert_eq!(kind_of("rgb(1, 2, 3)"), "color");
    assert_eq!(kind_of("https://example.org/a?b=1"), "link");
}
