use crate::json::Value;

const TLDS: [&str; 29] = [
    "com", "org", "net", "io", "dev", "app", "ru", "info", "me", "co", "ai", "tv", "xyz", "edu",
    "gov", "de", "uk", "fr", "eu", "su", "by", "ua", "kz", "ly", "sh", "so", "to", "gg", "cc",
];

fn js_space(c: char) -> bool {
    matches!(
        c,
        '\t' | '\n' | '\u{0B}' | '\u{0C}' | '\r' | ' ' | '\u{A0}' | '\u{1680}' | '\u{2000}'
            ..='\u{200A}'
                | '\u{2028}'
                | '\u{2029}'
                | '\u{202F}'
                | '\u{205F}'
                | '\u{3000}'
                | '\u{FEFF}'
    )
}

fn trim(text: &str) -> &str {
    text.trim_matches(js_space)
}

fn has_space(text: &str) -> bool {
    text.chars().any(js_space)
}

fn js_round(x: f64) -> f64 {
    (x + 0.5).floor()
}

fn clamp_byte(n: f64) -> i64 {
    js_round(n).clamp(0.0, 255.0) as i64
}

fn hex2(n: i64) -> String {
    format!("{:02x}", clamp_byte(n as f64))
}

fn hsl(r: i64, g: i64, b: i64) -> [i64; 3] {
    let rr = r as f64 / 255.0;
    let gg = g as f64 / 255.0;
    let bb = b as f64 / 255.0;
    let max = rr.max(gg).max(bb);
    let min = rr.min(gg).min(bb);
    let l = (max + min) / 2.0;
    let mut h = 0.0;
    let mut s = 0.0;
    if max != min {
        let d = max - min;
        s = if l > 0.5 {
            d / (2.0 - max - min)
        } else {
            d / (max + min)
        };
        if max == rr {
            h = (gg - bb) / d + if gg < bb { 6.0 } else { 0.0 };
        } else if max == gg {
            h = (bb - rr) / d + 2.0;
        } else {
            h = (rr - gg) / d + 4.0;
        }
        h *= 60.0;
    }
    [
        (js_round(h) as i64) % 360,
        js_round(s * 100.0) as i64,
        js_round(l * 100.0) as i64,
    ]
}

fn from_hsl(h: i64, s: i64, l: i64) -> [i64; 3] {
    let hh = h.rem_euclid(360) as f64 / 360.0;
    let ss = s as f64 / 100.0;
    let ll = l as f64 / 100.0;
    if ss == 0.0 {
        let v = js_round(ll * 255.0) as i64;
        return [v, v, v];
    }
    let q = if ll < 0.5 {
        ll * (1.0 + ss)
    } else {
        ll + ss - ll * ss
    };
    let p = 2.0 * ll - q;
    let channel = |mut t: f64| -> f64 {
        if t < 0.0 {
            t += 1.0;
        }
        if t > 1.0 {
            t -= 1.0;
        }
        if t < 1.0 / 6.0 {
            return p + (q - p) * 6.0 * t;
        }
        if t < 1.0 / 2.0 {
            return q;
        }
        if t < 2.0 / 3.0 {
            return p + (q - p) * (2.0 / 3.0 - t) * 6.0;
        }
        p
    };
    [
        js_round(channel(hh + 1.0 / 3.0) * 255.0) as i64,
        js_round(channel(hh) * 255.0) as i64,
        js_round(channel(hh - 1.0 / 3.0) * 255.0) as i64,
    ]
}

fn srgb_to_linear(v: i64) -> f64 {
    let c = v as f64 / 255.0;
    if c <= 0.04045 {
        c / 12.92
    } else {
        ((c + 0.055) / 1.055).powf(2.4)
    }
}

fn number_text(x: f64) -> String {
    let x = if x == 0.0 { 0.0 } else { x };
    format!("{x}")
}

fn oklch(r: i64, g: i64, b: i64) -> String {
    let lr = srgb_to_linear(r);
    let lg = srgb_to_linear(g);
    let lb = srgb_to_linear(b);
    let l = (0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb).cbrt();
    let m = (0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb).cbrt();
    let s = (0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb).cbrt();
    let big_l = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s;
    let a = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
    let bb = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
    let c = (a * a + bb * bb).sqrt();
    let h = if c < 0.0001 {
        0.0
    } else {
        (bb.atan2(a) * 180.0 / std::f64::consts::PI + 360.0) % 360.0
    };
    format!(
        "oklch({} {} {})",
        number_text(js_round(big_l * 1000.0) / 1000.0),
        number_text(js_round(c * 1000.0) / 1000.0),
        number_text(js_round(h * 10.0) / 10.0)
    )
}

fn hwb(r: i64, g: i64, b: i64) -> String {
    let h = hsl(r, g, b)[0];
    let w = js_round(r.min(g).min(b) as f64 / 255.0 * 100.0) as i64;
    let k = js_round((1.0 - r.max(g).max(b) as f64 / 255.0) * 100.0) as i64;
    format!("hwb({h} {w}% {k}%)")
}

fn text(s: String) -> Value {
    Value::Text(s)
}

fn color_result(r: i64, g: i64, b: i64) -> Value {
    let hs = hsl(r, g, b);
    Value::Map(vec![
        ("kind".into(), text("color".into())),
        (
            "rgb".into(),
            Value::List(vec![Value::Int(r), Value::Int(g), Value::Int(b)]),
        ),
        (
            "hex".into(),
            text(format!("#{}{}{}", hex2(r), hex2(g), hex2(b))),
        ),
        ("rgbText".into(), text(format!("rgb({r}, {g}, {b})"))),
        (
            "hslText".into(),
            text(format!("hsl({}, {}%, {}%)", hs[0], hs[1], hs[2])),
        ),
        ("hwbText".into(), text(hwb(r, g, b))),
        ("oklchText".into(), text(oklch(r, g, b))),
    ])
}

fn hex_pair(s: &str) -> i64 {
    i64::from_str_radix(s, 16).unwrap_or(0)
}

struct Cursor {
    chars: Vec<char>,
    at: usize,
}

impl Cursor {
    fn new(text: &str) -> Self {
        Cursor {
            chars: text.chars().collect(),
            at: 0,
        }
    }

    fn peek(&self) -> Option<char> {
        self.chars.get(self.at).copied()
    }

    fn spaces(&mut self) {
        while self.peek().is_some_and(js_space) {
            self.at += 1;
        }
    }

    fn keyword(&mut self, word: &str) -> bool {
        let n = word.chars().count();
        if self.at + n > self.chars.len() {
            return false;
        }
        let got: String = self.chars[self.at..self.at + n].iter().collect();
        if got.eq_ignore_ascii_case(word) {
            self.at += n;
            true
        } else {
            false
        }
    }

    fn digits(&mut self) -> Option<i64> {
        let start = self.at;
        while self.at - start < 3 && self.peek().is_some_and(|c| c.is_ascii_digit()) {
            self.at += 1;
        }
        if self.at == start {
            return None;
        }
        let s: String = self.chars[start..self.at].iter().collect();
        s.parse().ok()
    }

    fn separator(&mut self) -> bool {
        let start = self.at;
        let mut commas = 0;
        let mut blank = false;
        while let Some(c) = self.peek() {
            if c == ',' {
                commas += 1;
            } else if js_space(c) {
                if c == ' ' {
                    blank = true;
                }
            } else {
                break;
            }
            self.at += 1;
        }
        self.at > start && commas <= 1 && (commas == 1 || blank)
    }

    fn end(&self) -> bool {
        self.at == self.chars.len()
    }
}

fn parse_functional(t: &str, name: &str, percent: bool) -> Option<[i64; 3]> {
    let mut c = Cursor::new(t);
    if !c.keyword(name) || !c.keyword("(") {
        return None;
    }
    c.spaces();
    let a = c.digits()?;
    if !c.separator() {
        return None;
    }
    let b = c.digits()?;
    if percent && c.peek() == Some('%') {
        c.at += 1;
    }
    if !c.separator() {
        return None;
    }
    let d = c.digits()?;
    if percent && c.peek() == Some('%') {
        c.at += 1;
    }
    c.spaces();
    if !c.keyword(")") || !c.end() {
        return None;
    }
    Some([a, b, d])
}

pub fn parse_color(text: &str) -> Option<Value> {
    let t = trim(text);
    if let Some(body) = t.strip_prefix('#') {
        if body.chars().all(|c| c.is_ascii_hexdigit()) {
            let n = body.chars().count();
            if n == 3 {
                let v: Vec<i64> = body.chars().map(|c| hex_pair(&format!("{c}{c}"))).collect();
                return Some(color_result(v[0], v[1], v[2]));
            }
            if n == 6 || n == 8 {
                return Some(color_result(
                    hex_pair(&body[0..2]),
                    hex_pair(&body[2..4]),
                    hex_pair(&body[4..6]),
                ));
            }
        }
        return None;
    }
    if let Some([r, g, b]) = parse_functional(t, "rgb", false) {
        if r <= 255 && g <= 255 && b <= 255 {
            return Some(color_result(r, g, b));
        }
        return None;
    }
    if let Some([h, s, l]) = parse_functional(t, "hsl", true) {
        if s <= 100 && l <= 100 {
            let rgb = from_hsl(h, s, l);
            return Some(color_result(rgb[0], rgb[1], rgb[2]));
        }
    }
    None
}

fn starts_ci(text: &str, prefix: &str) -> bool {
    text.len() >= prefix.len()
        && text.is_char_boundary(prefix.len())
        && text[..prefix.len()].eq_ignore_ascii_case(prefix)
}

fn is_scheme(t: &str) -> bool {
    for prefix in ["https://", "http://", "ftp://"] {
        if starts_ci(t, prefix) {
            return t.len() > prefix.len() && !has_space(t);
        }
    }
    false
}

fn is_www(t: &str) -> bool {
    if !starts_ci(t, "www.") || has_space(t) {
        return false;
    }
    let rest: Vec<char> = t[4..].chars().collect();
    rest.len() >= 3 && rest[1..rest.len() - 1].contains(&'.')
}

fn digits_only(s: &str) -> bool {
    !s.is_empty() && s.chars().all(|c| c.is_ascii_digit())
}

fn tail_ok(rest: &str) -> bool {
    if rest.is_empty() {
        return true;
    }
    let after_port = if let Some(port) = rest.strip_prefix(':') {
        let end = port.find('/').unwrap_or(port.len());
        if !digits_only(&port[..end]) {
            return false;
        }
        &port[end..]
    } else {
        rest
    };
    after_port.is_empty() || (after_port.starts_with('/') && !has_space(after_port))
}

fn label_ok(label: &str) -> bool {
    let b: Vec<char> = label.chars().collect();
    if b.is_empty() || !b.iter().all(|c| c.is_ascii_alphanumeric() || *c == '-') {
        return false;
    }
    b[0] != '-' && b[b.len() - 1] != '-'
}

fn is_domain(t: &str) -> bool {
    let end = t
        .find(|c: char| !(c.is_ascii_alphanumeric() || c == '.' || c == '-'))
        .unwrap_or(t.len());
    let (host, rest) = t.split_at(end);
    let labels: Vec<&str> = host.split('.').collect();
    if labels.len() < 2 || !labels.iter().all(|l| label_ok(l)) {
        return false;
    }
    let last = labels[labels.len() - 1].to_ascii_lowercase();
    TLDS.contains(&last.as_str()) && tail_ok(rest)
}

fn is_local(t: &str) -> bool {
    starts_ci(t, "localhost") && tail_ok(&t[9..])
}

fn kind_map(kind: &str, key: &str, value: String) -> Value {
    Value::Map(vec![
        ("kind".into(), text(kind.into())),
        (key.into(), text(value)),
    ])
}

fn parse_url(text: &str) -> Option<Value> {
    let t = trim(text);
    if has_space(t) || t.encode_utf16().count() < 4 {
        return None;
    }
    if is_scheme(t) {
        return Some(kind_map("url", "url", t.to_string()));
    }
    if is_www(t) || is_domain(t) {
        return Some(kind_map("url", "url", format!("https://{t}")));
    }
    if is_local(t) {
        return Some(kind_map("url", "url", format!("http://{t}")));
    }
    None
}

fn parse_path(text: &str, home: &str) -> Option<Value> {
    let t = trim(text);
    if t == "~" || t.starts_with("~/") {
        if home.is_empty() {
            return None;
        }
        return Some(kind_map(
            "path",
            "path",
            format!("{}{}", home.trim_end_matches('/'), &t[1..]),
        ));
    }
    let mut chars = t.chars();
    if chars.next() == Some('/') && chars.next().is_some_and(|c| c != '/') {
        return Some(kind_map("path", "path", t.to_string()));
    }
    None
}

pub fn parse(text: &str, home: &str) -> Option<Value> {
    let t = trim(text);
    if t.is_empty() {
        return None;
    }
    parse_color(t)
        .or_else(|| parse_url(t))
        .or_else(|| parse_path(t, home))
}

fn is_email(t: &str) -> bool {
    if has_space(t) || t.matches('@').count() != 1 {
        return false;
    }
    let (local, domain) = t.split_once('@').unwrap_or(("", ""));
    let d: Vec<char> = domain.chars().collect();
    !local.is_empty() && d.len() >= 3 && d[1..d.len() - 1].contains(&'.')
}

pub fn kind_of(text: &str) -> &'static str {
    let t = trim(text);
    if t.is_empty() || t.contains('\n') {
        return "text";
    }
    if parse_color(t).is_some() {
        return "color";
    }
    if is_scheme(t) || is_www(t) {
        return "link";
    }
    if is_email(t) {
        return "email";
    }
    "text"
}

fn arg_text(args: &[Value], at: usize) -> String {
    match args.get(at) {
        Some(Value::Text(t)) => t.clone(),
        Some(Value::Int(n)) => n.to_string(),
        Some(Value::Float(f)) => f.to_string(),
        _ => String::new(),
    }
}

pub fn call_parse(args: &[Value]) -> Value {
    parse(&arg_text(args, 0), &arg_text(args, 1)).unwrap_or(Value::Null)
}

pub fn call_color(args: &[Value]) -> Value {
    parse_color(&arg_text(args, 0)).unwrap_or(Value::Null)
}

pub fn call_kind(args: &[Value]) -> Value {
    Value::Text(kind_of(&arg_text(args, 0)).to_string())
}

pub fn call_classify(args: &[Value]) -> Value {
    let Some(Value::List(texts)) = args.first() else {
        return Value::List(Vec::new());
    };
    Value::List(
        texts
            .iter()
            .map(|entry| {
                let t = match entry {
                    Value::Text(t) => t.as_str(),
                    _ => "",
                };
                let kind = kind_of(t);
                let mut fields = vec![("kind".to_string(), Value::Text(kind.to_string()))];
                if kind == "color" {
                    if let Some(hex) = parse_color(t).as_ref().and_then(|c| c.get("hex")) {
                        fields.push(("hex".to_string(), hex.clone()));
                    }
                }
                Value::Map(fields)
            })
            .collect(),
    )
}
