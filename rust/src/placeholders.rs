use std::collections::HashMap;

use crate::json::Value;

const MAX_ARGUMENTS: usize = 3;
const MAX_DEPTH: i64 = 4;
const CURSOR: char = '\u{1}';
const KNOWN: [&str; 9] = [
    "argument",
    "clipboard",
    "date",
    "time",
    "datetime",
    "uuid",
    "day",
    "cursor",
    "snippet",
];
const DAYS_EN: [&str; 7] = [
    "Sunday",
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday",
    "Saturday",
];
const DAYS_RU: [&str; 7] = [
    "воскресенье",
    "понедельник",
    "вторник",
    "среда",
    "четверг",
    "пятница",
    "суббота",
];

fn js_space(c: char) -> bool {
    c.is_whitespace() || c == '\u{FEFF}'
}

fn trim(s: &str) -> &str {
    s.trim_matches(js_space)
}

#[derive(Clone, Debug)]
struct Node {
    name: String,
    attrs: HashMap<String, String>,
    modifiers: Vec<String>,
}

#[derive(Clone, Debug)]
enum Part {
    Text(String),
    Node(Node),
}

fn split_top(body: &str) -> Vec<String> {
    let mut parts = Vec::new();
    let mut quote: Option<char> = None;
    let mut current = String::new();
    for c in body.chars() {
        if let Some(q) = quote {
            if c == q {
                quote = None;
            }
            current.push(c);
        } else if c == '"' || c == '\'' {
            quote = Some(c);
            current.push(c);
        } else if c == '|' {
            parts.push(trim(&current).to_string());
            current.clear();
        } else {
            current.push(c);
        }
    }
    parts.push(trim(&current).to_string());
    parts
}

fn key_char(c: char) -> bool {
    c.is_ascii_alphabetic() || c == '-'
}

fn parse_body(body: &str) -> Option<Node> {
    let parts = split_top(body);
    let first: Vec<char> = parts[0].chars().collect();
    let mut n = 0;
    while n < first.len() && key_char(first[n]) {
        n += 1;
    }
    if n == 0 {
        return None;
    }
    let name: String = first[..n].iter().collect::<String>().to_lowercase();
    if !KNOWN.contains(&name.as_str()) {
        return None;
    }
    let rest = &first[n..];
    let mut attrs = HashMap::new();
    let mut leftover = String::new();
    let mut i = 0;
    while i < rest.len() {
        if !key_char(rest[i]) {
            leftover.push(rest[i]);
            i += 1;
            continue;
        }
        let mut j = i;
        while j < rest.len() && key_char(rest[j]) {
            j += 1;
        }
        let mut k = j;
        while k < rest.len() && js_space(rest[k]) {
            k += 1;
        }
        let mut matched = None;
        if k < rest.len() && rest[k] == '=' {
            k += 1;
            while k < rest.len() && js_space(rest[k]) {
                k += 1;
            }
            if k < rest.len() && (rest[k] == '"' || rest[k] == '\'') {
                let q = rest[k];
                if let Some(close) = rest[k + 1..].iter().position(|c| *c == q) {
                    let value: String = rest[k + 1..k + 1 + close].iter().collect();
                    matched = Some((value, k + 1 + close + 1));
                }
            }
        }
        match matched {
            Some((value, end)) => {
                let key: String = rest[i..j].iter().collect::<String>().to_lowercase();
                attrs.insert(key, value);
                i = end;
            }
            None => {
                leftover.extend(rest[i..j].iter());
                i = j;
            }
        }
    }
    if !trim(&leftover).is_empty() {
        return None;
    }
    Some(Node {
        name,
        attrs,
        modifiers: parts[1..].iter().map(|p| p.to_lowercase()).collect(),
    })
}

fn parse(template: &str, escapes: bool) -> Vec<Part> {
    let text: Vec<char> = template.chars().collect();
    let mut out = Vec::new();
    let mut literal = String::new();
    let mut i = 0;
    while i < text.len() {
        let c = text[i];
        let next = text.get(i + 1).copied();
        if escapes && c == '\\' && (next == Some('n') || next == Some('t')) {
            literal.push(if next == Some('n') { '\n' } else { '\t' });
            i += 2;
            continue;
        }
        if c == '\\' && matches!(next, Some('{') | Some('}') | Some('\\')) {
            literal.push(next.unwrap_or('\\'));
            i += 2;
            continue;
        }
        if c == '{' {
            let mut quote: Option<char> = None;
            let mut end = None;
            for (j, d) in text.iter().enumerate().skip(i + 1) {
                if let Some(q) = quote {
                    if *d == q {
                        quote = None;
                    }
                } else if *d == '"' || *d == '\'' {
                    quote = Some(*d);
                } else if *d == '}' {
                    end = Some(j);
                    break;
                } else if *d == '{' {
                    break;
                }
            }
            if let Some(end) = end {
                let body: String = text[i + 1..end].iter().collect();
                if let Some(node) = parse_body(&body) {
                    if !literal.is_empty() {
                        out.push(Part::Text(std::mem::take(&mut literal)));
                    }
                    out.push(Part::Node(node));
                    i = end + 1;
                    continue;
                }
            }
        }
        literal.push(c);
        i += 1;
    }
    if !literal.is_empty() {
        out.push(Part::Text(literal));
    }
    out
}

fn attr<'a>(node: &'a Node, key: &str) -> Option<&'a str> {
    node.attrs.get(key).map(String::as_str)
}

fn non_empty<'a>(node: &'a Node, key: &str) -> Option<&'a str> {
    attr(node, key).filter(|v| !v.is_empty())
}

fn argument_key(node: &Node) -> String {
    non_empty(node, "name").unwrap_or("argument").to_lowercase()
}

pub type Snippets = HashMap<String, String>;

fn arguments_inner(template: &str, snippets: Option<&Snippets>, level: i64) -> Vec<Value> {
    let mut seen: Vec<String> = Vec::new();
    let mut list: Vec<Value> = Vec::new();
    for part in parse(template, false) {
        let Part::Node(node) = part else {
            continue;
        };
        if node.name == "snippet" && snippets.is_some() && level < MAX_DEPTH {
            let key = non_empty(&node, "name").unwrap_or("").to_lowercase();
            if let Some(inner) = snippets.and_then(|m| m.get(&key)) {
                for entry in arguments_inner(inner, snippets, level + 1) {
                    let k = entry
                        .get("key")
                        .and_then(Value::text)
                        .unwrap_or("")
                        .to_string();
                    if !seen.contains(&k) {
                        seen.push(k);
                        list.push(entry);
                    }
                }
            }
            continue;
        }
        if node.name != "argument" {
            continue;
        }
        let key = argument_key(&node);
        if seen.contains(&key) {
            continue;
        }
        seen.push(key.clone());
        let options: Vec<Value> = non_empty(&node, "options")
            .map(|o| {
                o.split(',')
                    .map(|x| trim(x).to_string())
                    .filter(|x| !x.is_empty())
                    .map(Value::Text)
                    .collect()
            })
            .unwrap_or_default();
        let name = non_empty(&node, "name").unwrap_or("argument").to_string();
        let mut fields = vec![
            ("key".to_string(), Value::Text(key)),
            ("name".to_string(), Value::Text(name.clone())),
            (
                "type".to_string(),
                Value::Text(
                    if options.is_empty() {
                        "text"
                    } else {
                        "dropdown"
                    }
                    .to_string(),
                ),
            ),
            ("options".to_string(), Value::List(options)),
            ("placeholder".to_string(), Value::Text(name)),
        ];
        if let Some(d) = attr(&node, "default") {
            fields.push(("defaultValue".to_string(), Value::Text(d.to_string())));
        }
        fields.push((
            "optional".to_string(),
            Value::Bool(attr(&node, "default").is_some()),
        ));
        list.push(Value::Map(fields));
    }
    list.truncate(MAX_ARGUMENTS);
    list
}

fn pad(n: i64, width: usize) -> String {
    format!("{n:0width$}")
}

#[derive(Clone, Copy)]
struct Local {
    tm: libc::tm,
}

impl Local {
    fn at(ms: f64) -> Local {
        let secs = (ms / 1000.0).floor() as libc::time_t;
        let mut tm: libc::tm = unsafe { std::mem::zeroed() };
        unsafe {
            libc::localtime_r(&secs, &mut tm);
        }
        Local { tm }
    }

    fn fixed(&mut self) {
        self.tm.tm_isdst = -1;
        let secs = unsafe { libc::mktime(&mut self.tm) };
        let mut tm: libc::tm = unsafe { std::mem::zeroed() };
        unsafe {
            libc::localtime_r(&secs, &mut tm);
        }
        self.tm = tm;
    }

    fn add(&mut self, unit: char, n: i64) {
        let n = n as i32;
        match unit {
            's' => self.tm.tm_sec += n,
            'm' => self.tm.tm_min += n,
            'h' => self.tm.tm_hour += n,
            'd' => self.tm.tm_mday += n,
            'w' => self.tm.tm_mday += 7 * n,
            'M' => self.tm.tm_mon += n,
            'y' => self.tm.tm_year += n,
            _ => return,
        }
        self.fixed();
    }
}

fn shift(ms: f64, offset: &str) -> Local {
    let mut local = Local::at(ms);
    let chars: Vec<char> = offset.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        let start = i;
        let mut j = i;
        if j < chars.len() && (chars[j] == '+' || chars[j] == '-') {
            j += 1;
        }
        let digits_from = j;
        while j < chars.len() && chars[j].is_ascii_digit() {
            j += 1;
        }
        if j > digits_from {
            let number_end = j;
            while j < chars.len() && js_space(chars[j]) {
                j += 1;
            }
            if j < chars.len() && "smhdwMy".contains(chars[j]) {
                let text: String = chars[start..number_end].iter().collect();
                if let Ok(n) = text.trim_start_matches('+').parse::<i64>() {
                    local.add(chars[j], n);
                }
                i = j + 1;
                continue;
            }
        }
        i = start + 1;
    }
    local
}

fn format_date(d: &Local, format: &str) -> String {
    let chars: Vec<char> = format.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    let starts = |at: usize, token: &str| {
        let t: Vec<char> = token.chars().collect();
        chars.len() >= at + t.len() && chars[at..at + t.len()] == t[..]
    };
    while i < chars.len() {
        let year = i64::from(d.tm.tm_year) + 1900;
        let (text, len) = if starts(i, "yyyy") {
            (pad(year, 4), 4)
        } else if starts(i, "yy") {
            (pad(year % 100, 2), 2)
        } else if starts(i, "MM") {
            (pad(i64::from(d.tm.tm_mon) + 1, 2), 2)
        } else if starts(i, "dd") {
            (pad(i64::from(d.tm.tm_mday), 2), 2)
        } else if starts(i, "HH") {
            (pad(i64::from(d.tm.tm_hour), 2), 2)
        } else if starts(i, "mm") {
            (pad(i64::from(d.tm.tm_min), 2), 2)
        } else if starts(i, "ss") {
            (pad(i64::from(d.tm.tm_sec), 2), 2)
        } else if starts(i, "M") {
            ((i64::from(d.tm.tm_mon) + 1).to_string(), 1)
        } else if starts(i, "d") {
            (d.tm.tm_mday.to_string(), 1)
        } else if starts(i, "H") {
            (d.tm.tm_hour.to_string(), 1)
        } else {
            (chars[i].to_string(), 1)
        };
        out.push_str(&text);
        i += len;
    }
    out
}

fn new_uuid() -> String {
    let mut bytes = [0u8; 16];
    if let Ok(mut f) = std::fs::File::open("/dev/urandom") {
        let _ = std::io::Read::read_exact(&mut f, &mut bytes);
    }
    let template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx";
    let mut out = String::new();
    let mut at = 0;
    for c in template.chars() {
        if c == 'x' || c == 'y' {
            let r = (bytes[at % 16] >> 4) & 15;
            at += 1;
            let v = if c == 'x' { r } else { (r & 3) | 8 };
            out.push(char::from_digit(u32::from(v), 16).unwrap_or('0'));
        } else {
            out.push(c);
        }
    }
    out
}

pub fn encode_component(text: &str) -> String {
    let mut out = String::new();
    for b in text.bytes() {
        if b.is_ascii_alphanumeric() || b"-_.!~*'()".contains(&b) {
            out.push(char::from(b));
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

fn json_inner(text: &str) -> String {
    let mut out = String::new();
    for c in text.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\u{8}' => out.push_str("\\b"),
            '\u{c}' => out.push_str("\\f"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

fn apply_modifiers(value: String, modifiers: &[String]) -> (String, bool) {
    let mut text = value;
    let mut raw = false;
    for m in modifiers {
        match m.as_str() {
            "raw" => raw = true,
            "trim" => text = trim(&text).to_string(),
            "uppercase" => text = text.to_uppercase(),
            "lowercase" => text = text.to_lowercase(),
            "percent-encode" => text = encode_component(&text),
            "json-stringify" => text = json_inner(&text),
            _ => {}
        }
    }
    (text, raw)
}

#[derive(Clone, Default)]
pub struct Ctx {
    args: HashMap<String, String>,
    now: f64,
    clipboard: Vec<String>,
    encode: bool,
    escapes: bool,
    cursor: bool,
    snippets: Option<Snippets>,
    depth: i64,
    lang: String,
    uuid: Option<String>,
}

fn text_of(v: &Value) -> String {
    match v {
        Value::Text(t) => t.clone(),
        Value::Int(n) => n.to_string(),
        Value::Float(f) => crate::calc::js_number_text(*f),
        Value::Bool(b) => b.to_string(),
        _ => String::new(),
    }
}

fn snippets_from(value: Option<&Value>) -> Option<Snippets> {
    match value {
        Some(Value::Map(items)) => {
            Some(items.iter().map(|(k, v)| (k.clone(), text_of(v))).collect())
        }
        _ => None,
    }
}

fn ctx_from(value: Option<&Value>) -> Ctx {
    let mut ctx = Ctx {
        now: std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_millis() as f64)
            .unwrap_or(0.0),
        ..Ctx::default()
    };
    let Some(v) = value else {
        return ctx;
    };
    if let Some(Value::Map(items)) = v.get("args") {
        ctx.args = items.iter().map(|(k, v)| (k.clone(), text_of(v))).collect();
    }
    match v.get("now") {
        Some(Value::Int(n)) => ctx.now = *n as f64,
        Some(Value::Float(f)) => ctx.now = *f,
        _ => {}
    }
    if let Some(Value::List(items)) = v.get("clipboard") {
        ctx.clipboard = items.iter().map(text_of).collect();
    }
    ctx.encode = v
        .get("encode")
        .is_some_and(|x| matches!(x, Value::Bool(true)));
    ctx.escapes = v
        .get("escapes")
        .is_some_and(|x| matches!(x, Value::Bool(true)));
    ctx.cursor = v
        .get("cursor")
        .is_some_and(|x| matches!(x, Value::Bool(true)));
    ctx.snippets = snippets_from(v.get("snippets"));
    ctx.depth = v.get("depth").and_then(Value::int).unwrap_or(0);
    ctx.lang = v
        .get("lang")
        .and_then(Value::text)
        .unwrap_or("")
        .to_string();
    ctx.uuid = v.get("uuid").and_then(Value::text).map(str::to_string);
    ctx
}

fn render(template: &str, ctx: &Ctx) -> String {
    let mut out = String::new();
    for part in parse(template, ctx.escapes) {
        let node = match part {
            Part::Text(t) => {
                out.push_str(&t);
                continue;
            }
            Part::Node(n) => n,
        };
        let mut value = String::new();
        let mut dynamic = false;
        match node.name.as_str() {
            "argument" => {
                let key = argument_key(&node);
                value = match ctx.args.get(&key) {
                    Some(given) if !given.is_empty() => given.clone(),
                    _ => attr(&node, "default").unwrap_or("").to_string(),
                };
                dynamic = true;
            }
            "clipboard" => {
                let offset = parse_int(non_empty(&node, "offset").unwrap_or("0"));
                let at = offset.unwrap_or(0);
                value = if at >= 0 {
                    ctx.clipboard.get(at as usize).cloned().unwrap_or_default()
                } else {
                    String::new()
                };
                dynamic = true;
            }
            "uuid" => value = ctx.uuid.clone().unwrap_or_else(new_uuid),
            "cursor" => {
                if ctx.cursor {
                    out.push(CURSOR);
                }
                continue;
            }
            "snippet" => {
                let key = non_empty(&node, "name").unwrap_or("").to_lowercase();
                let found = ctx.snippets.as_ref().and_then(|m| m.get(&key));
                if let Some(found) = found {
                    if ctx.depth < MAX_DEPTH {
                        let mut inner = ctx.clone();
                        inner.depth += 1;
                        inner.cursor = false;
                        value = render(found, &inner);
                    }
                }
            }
            "day" => {
                let base = match non_empty(&node, "offset") {
                    Some(o) => shift(ctx.now, o),
                    None => Local::at(ctx.now),
                };
                let locale: String = non_empty(&node, "locale")
                    .or(if ctx.lang.is_empty() {
                        None
                    } else {
                        Some(ctx.lang.as_str())
                    })
                    .unwrap_or("en")
                    .chars()
                    .take(2)
                    .collect::<String>()
                    .to_lowercase();
                let wd = base.tm.tm_wday as usize;
                value = if locale == "ru" {
                    DAYS_RU[wd]
                } else {
                    DAYS_EN[wd]
                }
                .to_string();
            }
            other => {
                let base = match non_empty(&node, "offset") {
                    Some(o) => shift(ctx.now, o),
                    None => Local::at(ctx.now),
                };
                let default = match other {
                    "date" => "yyyy-MM-dd",
                    "time" => "HH:mm",
                    _ => "yyyy-MM-dd HH:mm",
                };
                value = format_date(&base, non_empty(&node, "format").unwrap_or(default));
            }
        }
        let (text, raw) = apply_modifiers(value, &node.modifiers);
        if ctx.encode && dynamic && !raw {
            out.push_str(&encode_component(&text));
        } else {
            out.push_str(&text);
        }
    }
    out
}

fn parse_int(text: &str) -> Option<i64> {
    let t = text.trim_start_matches(js_space);
    let mut end = 0;
    for (i, c) in t.char_indices() {
        if c.is_ascii_digit() || (i == 0 && (c == '+' || c == '-')) {
            end = i + c.len_utf8();
        } else {
            break;
        }
    }
    t[..end].parse().ok()
}

pub fn call_arguments(args: &[Value]) -> Value {
    let snippets = snippets_from(args.get(1));
    match args.first() {
        Some(Value::List(templates)) => Value::List(
            templates
                .iter()
                .map(|t| Value::List(arguments_inner(&text_of(t), snippets.as_ref(), 0)))
                .collect(),
        ),
        Some(t) => Value::List(arguments_inner(&text_of(t), snippets.as_ref(), 0)),
        None => Value::List(Vec::new()),
    }
}

pub fn call_render(args: &[Value]) -> Value {
    let template = args.first().map(text_of).unwrap_or_default();
    Value::Text(render(&template, &ctx_from(args.get(1))))
}

pub fn call_snippet(args: &[Value]) -> Value {
    let template = args.first().map(text_of).unwrap_or_default();
    let mut ctx = ctx_from(args.get(1));
    ctx.cursor = true;
    ctx.escapes = true;
    let text = render(&template, &ctx);
    let units: Vec<u16> = text.encode_utf16().collect();
    let at = units.iter().position(|u| *u == 1);
    let Some(at) = at else {
        return Value::Map(vec![
            ("text".into(), Value::Text(text)),
            ("back".into(), Value::Int(0)),
        ]);
    };
    let clean: String = text.chars().filter(|c| *c != CURSOR).collect();
    let back = clean.encode_utf16().count() as i64 - at as i64;
    Value::Map(vec![
        ("text".into(), Value::Text(clean)),
        ("back".into(), Value::Int(back)),
    ])
}
