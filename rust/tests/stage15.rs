use pa::json::{parse, Value};
use pa::placeholders::{call_arguments, call_render, call_snippet};

const NOW: i64 = 1_800_000_000_000;

fn context(extra: &str) -> Value {
    let mut fields = match parse(extra) {
        Some(Value::Map(items)) => items,
        _ => Vec::new(),
    };
    fields.push(("now".to_string(), Value::Int(NOW)));
    if extra.contains("uuid") {
        fields.retain(|(k, _)| k != "uuid");
        fields.push(("uuid".to_string(), Value::Text("U".to_string())));
    }
    Value::Map(fields)
}

#[test]
fn renders_equal_the_old_javascript() {
    unsafe {
        std::env::set_var("TZ", "UTC");
    }
    let cases: [(&str, &str, &str, &str, i64); 33] = [
        ("https://g/?q={argument}", "{\"args\":{\"argument\":\"a b&c\"},\"encode\":true}", "https://g/?q=a%20b%26c", "https://g/?q=a%20b%26c", 0),
        ("https://g/?q={argument | raw}", "{\"args\":{\"argument\":\"a b&c\"},\"encode\":true}", "https://g/?q=a b&c", "https://g/?q=a b&c", 0),
        ("{argument name=\"Who\" default=\"world\"}", "{\"args\":{}}", "world", "world", 0),
        ("{argument name=\"Who\" default=\"world\"}", "{\"args\":{\"who\":\"me\"}}", "me", "me", 0),
        ("{date}", "{}", "2027-01-15", "2027-01-15", 0),
        ("{time}", "{}", "08:00", "08:00", 0),
        ("{datetime}", "{}", "2027-01-15 08:00", "2027-01-15 08:00", 0),
        ("{date format=\"d.M.yy H:mm:ss\"}", "{}", "15.1.27 8:00:00", "15.1.27 8:00:00", 0),
        ("{date offset=\"1d\"}", "{}", "2027-01-16", "2027-01-16", 0),
        ("{date offset=\"1w\"}", "{}", "2027-01-22", "2027-01-22", 0),
        ("{date offset=\"1M\"}", "{}", "2027-02-15", "2027-02-15", 0),
        ("{date offset=\"-1y\"}", "{}", "2026-01-15", "2026-01-15", 0),
        ("{time offset=\"90m\"}", "{}", "09:30", "09:30", 0),
        ("{clipboard}", "{\"clipboard\":[\"one\",\"two\"]}", "one", "one", 0),
        ("{clipboard offset=\"1\"}", "{\"clipboard\":[\"one\",\"two\"]}", "two", "two", 0),
        ("{clipboard offset=\"5\"}", "{\"clipboard\":[\"one\"]}", "", "", 0),
        ("{argument | uppercase}", "{\"args\":{\"argument\":\"ab\"}}", "AB", "AB", 0),
        ("{argument | trim | lowercase}", "{\"args\":{\"argument\":\"  AB \"}}", "ab", "ab", 0),
        ("{argument | percent-encode}", "{\"args\":{\"argument\":\"a b\"}}", "a%20b", "a%20b", 0),
        ("{argument | json-stringify}", "{\"args\":{\"argument\":\"a\\\"b\\nc\"}}", "a\\\"b\\nc", "a\\\"b\\nc", 0),
        ("{uuid}", "{\"uuid\":\"U\"}", "U", "U", 0),
        ("{nope} {\"a\":1} \\{x\\}", "{}", "{nope} {\"a\":1} {x}", "{nope} {\"a\":1} {x}", 0),
        ("{argument default=\"a}|b\"}", "{}", "a}|b", "a}|b", 0),
        ("https://example.org/a", "{}", "https://example.org/a", "https://example.org/a", 0),
        ("a{cursor}b", "{}", "ab", "ab", 1),
        ("{day}", "{}", "Friday", "Friday", 0),
        ("{day locale=\"ru\"}", "{}", "пятница", "пятница", 0),
        ("{day offset=\"1d\"}", "{\"lang\":\"ru\"}", "суббота", "суббота", 0),
        ("Hi {snippet name=\"FOO\"}", "{\"snippets\":{\"foo\":\"F {argument name=\\\"inner\\\"} {snippet name=\\\"bar\\\"}\",\"bar\":\"B{cursor}\",\"loop\":\"{snippet name=\\\"loop\\\"}\"},\"args\":{\"inner\":\"I\"}}", "Hi F I B", "Hi F I B", 0),
        ("{snippet name=\"loop\"}", "{\"snippets\":{\"foo\":\"F {argument name=\\\"inner\\\"} {snippet name=\\\"bar\\\"}\",\"bar\":\"B{cursor}\",\"loop\":\"{snippet name=\\\"loop\\\"}\"}}", "", "", 0),
        ("c:\\new", "{}", "c:\\new", "c:\new", 0),
        ("a\\nb", "{\"escapes\":true}", "a\nb", "a\nb", 0),
        ("a\\\\nb", "{\"escapes\":true}", "a\\nb", "a\\nb", 0),
    ];
    for (template, ctx, rendered, snippet, back) in cases {
        let args = [Value::Text(template.to_string()), context(ctx)];
        let got = call_render(&args);
        assert_eq!(got.text().unwrap_or(""), rendered, "{template}");
        let snip = call_snippet(&args);
        assert_eq!(
            snip.get("text").and_then(Value::text).unwrap_or(""),
            snippet,
            "{template}"
        );
        assert_eq!(
            snip.get("back").and_then(Value::int).unwrap_or(-1),
            back,
            "{template}"
        );
    }
}

#[test]
fn argument_lists_equal_the_old_javascript() {
    let snippets = parse(r#"{"foo":"F {argument name=\"inner\"} {snippet name=\"bar\"}","bar":"B{cursor}","loop":"{snippet name=\"loop\"}"}"#).unwrap();
    let cases: [(&str, &str); 2] = [
        ("{argument} {argument name=\"Mode\" options=\"a, b\"} {argument name=\"mode\"} {argument name=\"x\"} {argument name=\"y\"}", "[{\"key\":\"argument\",\"name\":\"argument\",\"type\":\"text\",\"options\":[],\"placeholder\":\"argument\",\"optional\":false},{\"key\":\"mode\",\"name\":\"Mode\",\"type\":\"dropdown\",\"options\":[\"a\",\"b\"],\"placeholder\":\"Mode\",\"optional\":false},{\"key\":\"x\",\"name\":\"x\",\"type\":\"text\",\"options\":[],\"placeholder\":\"x\",\"optional\":false}]"),
        ("Hi {snippet name=\"foo\"}", "[{\"key\":\"inner\",\"name\":\"inner\",\"type\":\"text\",\"options\":[],\"placeholder\":\"inner\",\"optional\":false}]"),
    ];
    for (template, want) in cases {
        let got = call_arguments(&[Value::Text(template.to_string()), snippets.clone()]);
        assert_eq!(
            got.compact_sorted(),
            parse(want).unwrap().compact_sorted(),
            "{template}"
        );
    }
}
