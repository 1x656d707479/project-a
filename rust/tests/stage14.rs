use pa::calc::evaluate;
use pa::json::Value;

const NOW: f64 = 1_800_000_000_000.0;

fn shown(input: &str, lang: &str, comma: bool) -> Option<String> {
    let found = evaluate(input, NOW, lang, comma)?;
    let value = found.get("value").and_then(Value::text)?.to_string();
    let kind = found.get("kind").and_then(Value::text)?.to_string();
    Some(format!("{value}|{kind}"))
}

#[test]
fn answers_equal_the_old_javascript() {
    unsafe {
        std::env::set_var("TZ", "UTC");
    }
    let cases: [(&str, &str, bool, Option<&str>); 66] = [
        ("2+2", "en", false, Some("4|number")),
        ("5", "en", false, None),
        ("sqrt(16)", "en", false, Some("4|number")),
        ("abs(-3)+floor(2.7)", "en", false, Some("5|number")),
        ("2^10", "en", false, Some("1024|number")),
        ("2**3", "en", false, Some("8|number")),
        ("1,5*2", "en", false, Some("3|number")),
        ("=3*3", "en", false, Some("9|number")),
        ("6×7", "en", false, Some("42|number")),
        ("8÷2", "en", false, Some("4|number")),
        ("(1+2)*3", "en", false, Some("9|number")),
        ("pi*2", "en", false, Some("6.28318530718|number")),
        ("1/0", "en", false, None),
        ("2 +", "en", false, None),
        ("sqrt 16", "en", false, None),
        ("0.1+0.2", "en", false, Some("0.3|number")),
        ("52% of 900", "en", false, Some("468|number")),
        ("20% off 80", "en", false, Some("64|number")),
        ("20% on 80", "en", false, Some("96|number")),
        ("200 + 10%", "en", false, Some("220|number")),
        ("200 - 10%", "en", false, Some("180|number")),
        ("50%", "en", false, None),
        ("10 % 3", "en", false, Some("1|number")),
        ("10 mod 3", "en", false, Some("1|number")),
        ("square root of 625", "en", false, Some("25|number")),
        ("2 power 10", "en", false, Some("1024|number")),
        ("3 squared", "en", false, Some("9|number")),
        ("2 cubed", "en", false, Some("8|number")),
        ("10ft in m", "en", false, Some("3.048 m|quantity")),
        ("5 km + 300 m", "en", false, Some("5.3 km|quantity")),
        ("1 mile to km", "en", false, Some("1.609344 km|quantity")),
        ("1 lb to oz", "en", false, Some("16 oz|quantity")),
        ("1 gallon in l", "en", false, Some("3.785411784 l|quantity")),
        ("1.5h in min", "en", false, Some("90 min|quantity")),
        ("2 weeks in days", "en", false, Some("14 d|quantity")),
        (
            "145 mins to timespan",
            "en",
            false,
            Some("2 hours 25 minutes|duration"),
        ),
        ("20 c in f", "en", false, Some("68 °F|quantity")),
        ("212 f in c", "en", false, Some("100 °C|quantity")),
        ("0 c in k", "en", false, Some("273.15 K|quantity")),
        ("2rem in px", "en", false, Some("32 px|quantity")),
        ("2rem in px at 144 ppi", "en", false, Some("32 px|quantity")),
        ("3 kg * 2", "en", false, Some("6 kg|quantity")),
        ("10 km / 2 km", "en", false, Some("5|number")),
        ("10 m + 5 kg", "en", false, None),
        ("10 km", "en", false, None),
        (
            "100 km/h in mph",
            "en",
            false,
            Some("62.1371192237 mi/h|quantity"),
        ),
        ("1/3", "en", false, Some("0.333333333333|number")),
        ("1e3", "en", false, None),
        (
            "10000000000000000000000*10",
            "en",
            false,
            Some("1e+23|number"),
        ),
        ("0.000001*0.1", "en", false, Some("1e-7|number")),
        ("1/3", "en", true, Some("0,333333333333|number")),
        ("tomorrow", "en", false, None),
        (
            "today + 2 weeks",
            "en",
            false,
            Some("Friday, 29 January 2027|date"),
        ),
        (
            "today + 1 month",
            "en",
            false,
            Some("Monday, 15 February 2027|date"),
        ),
        ("31 dec", "en", false, None),
        ("30 feb", "en", false, None),
        ("29 feb 2024", "en", false, None),
        (
            "days until 2030-01-01",
            "en",
            false,
            Some("1082 days|duration"),
        ),
        (
            "weeks until 2030-01-01",
            "en",
            false,
            Some("154.57 weeks|duration"),
        ),
        (
            "days since 2026-12-25",
            "en",
            false,
            Some("21 days|duration"),
        ),
        ("завтра", "ru", false, None),
        ("days until 31 dec", "en", false, Some("350 days|duration")),
        ("monday", "en", false, None),
        ("in 3 days", "en", false, None),
        (
            "today in 3 days",
            "en",
            false,
            Some("Monday, 18 January 2027|date"),
        ),
        (
            "01.02.2030 + 1 month",
            "en",
            false,
            Some("Friday, 1 March 2030|date"),
        ),
    ];
    for (input, lang, comma, want) in cases {
        let got = shown(input, lang, comma);
        assert_eq!(got.as_deref(), want, "{input}");
    }
}

#[test]
fn number_text_follows_javascript() {
    use pa::calc::js_number_text;
    assert_eq!(js_number_text(1e21), "1e+21");
    assert_eq!(
        js_number_text(123456789012345680000.0),
        "123456789012345680000"
    );
    assert_eq!(js_number_text(1e-7), "1e-7");
    assert_eq!(js_number_text(0.000001), "0.000001");
    assert_eq!(js_number_text(-1.5), "-1.5");
    assert_eq!(js_number_text(100.0), "100");
}
