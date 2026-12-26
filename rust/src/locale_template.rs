use std::collections::HashSet;
use std::fs;
use std::path::Path;

fn is_word(c: char) -> bool {
    c.is_alphanumeric() || c == '_'
}

fn is_space(c: char) -> bool {
    c.is_whitespace() || ('\u{1c}'..='\u{1f}').contains(&c)
}

fn skip_space(t: &[char], mut i: usize) -> usize {
    while i < t.len() && is_space(t[i]) {
        i += 1;
    }
    i
}

fn literal(t: &[char], i: usize) -> Option<(String, usize)> {
    if t.get(i) != Some(&'"') {
        return None;
    }
    let mut j = i + 1;
    let mut text = String::new();
    loop {
        match t.get(j) {
            None => return None,
            Some('"') => return Some((text, j + 1)),
            Some('\\') => {
                let next = t.get(j + 1)?;
                text.push('\\');
                text.push(*next);
                j += 2;
            }
            Some(c) => {
                text.push(*c);
                j += 1;
            }
        }
    }
}

fn expect(t: &[char], i: usize, c: char) -> Option<usize> {
    if t.get(i) == Some(&c) {
        Some(i + 1)
    } else {
        None
    }
}

fn word(t: &[char], i: usize) -> (String, usize) {
    let mut j = i;
    while j < t.len() && is_word(t[j]) {
        j += 1;
    }
    (t[i..j].iter().collect(), j)
}

fn hex4(t: &[char]) -> Option<u32> {
    if t.len() != 4 {
        return None;
    }
    let text: String = t.iter().collect();
    u32::from_str_radix(&text, 16).ok()
}

pub fn unescape(raw: &str) -> String {
    let chars: Vec<char> = raw.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if (c as u32) < 0x20 {
            return raw.to_string();
        }
        if c != '\\' {
            out.push(c);
            i += 1;
            continue;
        }
        let Some(&n) = chars.get(i + 1) else {
            return raw.to_string();
        };
        i += 2;
        match n {
            '"' => out.push('"'),
            '\\' => out.push('\\'),
            '/' => out.push('/'),
            'b' => out.push('\u{8}'),
            'f' => out.push('\u{c}'),
            'n' => out.push('\n'),
            'r' => out.push('\r'),
            't' => out.push('\t'),
            'u' => {
                let Some(high) = chars.get(i..i + 4).and_then(hex4) else {
                    return raw.to_string();
                };
                i += 4;
                if (0xd800..0xdc00).contains(&high) {
                    let low = if chars.get(i) == Some(&'\\') && chars.get(i + 1) == Some(&'u') {
                        chars
                            .get(i + 2..i + 6)
                            .and_then(hex4)
                            .filter(|l| (0xdc00..0xe000).contains(l))
                    } else {
                        None
                    };
                    let Some(low) = low else {
                        return raw.to_string();
                    };
                    i += 6;
                    let code = 0x10000 + ((high - 0xd800) << 10) + (low - 0xdc00);
                    match char::from_u32(code) {
                        Some(ch) => out.push(ch),
                        None => return raw.to_string(),
                    }
                } else {
                    match char::from_u32(high) {
                        Some(ch) => out.push(ch),
                        None => return raw.to_string(),
                    }
                }
            }
            _ => return raw.to_string(),
        }
    }
    out
}

fn partner(key: &str) -> String {
    match key {
        "ru" => "en".to_string(),
        "sr" => "se".to_string(),
        _ => format!("{}En", &key[..key.len() - 2]),
    }
}

fn ru_key(w: &str) -> bool {
    w == "ru"
        || w == "sr"
        || (w.len() >= 3
            && w.ends_with("Ru")
            && w.chars()
                .next()
                .map(|c| c.is_ascii_lowercase())
                .unwrap_or(false))
}

fn en_key(w: &str) -> bool {
    w == "en"
        || w == "se"
        || (w.len() >= 3
            && w.ends_with("En")
            && w.chars()
                .next()
                .map(|c| c.is_ascii_lowercase())
                .unwrap_or(false))
}

fn match_pair(t: &[char], i: usize) -> Option<(String, String, usize)> {
    if t.get(i) != Some(&'t') || t.get(i + 1) != Some(&'r') {
        return None;
    }
    if i > 0 && is_word(t[i - 1]) {
        return None;
    }
    let mut j = expect(t, i + 2, '(')?;
    j = skip_space(t, j);
    let (ru, k) = literal(t, j)?;
    j = skip_space(t, k);
    j = expect(t, j, ',')?;
    j = skip_space(t, j);
    let (en, k) = literal(t, j)?;
    j = skip_space(t, k);
    j = expect(t, j, ')')?;
    Some((ru, en, j))
}

fn match_data(t: &[char], i: usize) -> Option<(String, String, usize)> {
    if i > 0 && (is_word(t[i - 1]) || t[i - 1] == '.') {
        return None;
    }
    let mut j = i;
    if t.get(j) == Some(&'"') {
        j += 1;
    }
    let (key, k) = word(t, j);
    if !ru_key(&key) {
        return None;
    }
    j = k;
    if t.get(j) == Some(&'"') {
        j += 1;
    }
    j = skip_space(t, j);
    j = expect(t, j, ':')?;
    j = skip_space(t, j);
    let (ru, k) = literal(t, j)?;
    j = skip_space(t, k);
    j = expect(t, j, ',')?;
    j = skip_space(t, j);
    if t.get(j) == Some(&'"') {
        j += 1;
    }
    let (key2, k) = word(t, j);
    if !en_key(&key2) {
        return None;
    }
    j = k;
    if t.get(j) == Some(&'"') {
        j += 1;
    }
    j = skip_space(t, j);
    j = expect(t, j, ':')?;
    j = skip_space(t, j);
    let (en, k) = literal(t, j)?;
    if partner(&key) != key2 {
        return Some((String::new(), String::new(), k));
    }
    Some((ru, en, k))
}

fn match_list(t: &[char], i: usize) -> Option<(String, String, usize)> {
    let head = ['"', 'h', '"'];
    if t.get(i..i + 3) != Some(&head[..]) {
        return None;
    }
    let mut j = skip_space(t, i + 3);
    j = expect(t, j, ':')?;
    j = skip_space(t, j);
    j = expect(t, j, '[')?;
    j = skip_space(t, j);
    let (ru, k) = literal(t, j)?;
    j = skip_space(t, k);
    j = expect(t, j, ',')?;
    j = skip_space(t, j);
    let (en, k) = literal(t, j)?;
    j = skip_space(t, k);
    j = expect(t, j, ']')?;
    Some((ru, en, j))
}

type Matcher = fn(&[char], usize) -> Option<(String, String, usize)>;

fn sweep(t: &[char], matcher: Matcher, skip_empty_key: bool, out: &mut Vec<(String, String)>) {
    let mut i = 0;
    while i < t.len() {
        match matcher(t, i) {
            Some((ru, en, end)) => {
                if !(skip_empty_key && ru.is_empty() && en.is_empty()) {
                    out.push((unescape(&ru), unescape(&en)));
                }
                i = end.max(i + 1);
            }
            None => i += 1,
        }
    }
}

pub fn pairs(text: &str) -> Vec<(String, String)> {
    let t: Vec<char> = text.chars().collect();
    let mut out = Vec::new();
    sweep(&t, match_pair, false, &mut out);
    sweep(&t, match_data, true, &mut out);
    sweep(&t, match_list, false, &mut out);
    out
}

fn walk(
    dir: &Path,
    skip: &HashSet<String>,
    found: &mut Vec<(String, String)>,
    seen: &mut HashSet<String>,
) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    let mut dirs = Vec::new();
    let mut files = Vec::new();
    for entry in entries.filter_map(|e| e.ok()) {
        let name = entry.file_name().to_string_lossy().into_owned();
        let is_dir = entry.path().is_dir();
        if is_dir {
            if !skip.contains(&name) {
                dirs.push(name);
            }
        } else {
            files.push(name);
        }
    }
    dirs.sort();
    files.sort();
    for name in files {
        if !(name.ends_with(".qml") || name.ends_with(".js")) {
            continue;
        }
        let Ok(raw) = fs::read(dir.join(&name)) else {
            continue;
        };
        let Ok(text) = String::from_utf8(raw) else {
            continue;
        };
        for (russian, english) in pairs(&text) {
            if !english.is_empty() && seen.insert(english.clone()) {
                found.push((english, russian));
            }
        }
    }
    for name in dirs {
        walk(&dir.join(&name), skip, found, seen);
    }
}

pub fn collect(root: &Path, skip: &HashSet<String>) -> Vec<(String, String)> {
    let mut found = Vec::new();
    let mut seen = HashSet::new();
    walk(root, skip, &mut found, &mut seen);
    found
}

pub fn json_string(text: &str) -> String {
    let mut out = String::from("\"");
    for c in text.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\u{8}' => out.push_str("\\b"),
            '\u{c}' => out.push_str("\\f"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

pub fn render(found: &[(String, String)], russian: bool) -> String {
    let (code, name) = if russian {
        ("ru", "Русский")
    } else {
        ("", "")
    };
    let mut out = format!(
        "{{\n  \"code\": {},\n  \"name\": {},\n  \"strings\": ",
        json_string(code),
        json_string(name)
    );
    if found.is_empty() {
        out.push_str("{}");
    } else {
        out.push_str("{\n");
        let lines: Vec<String> = found
            .iter()
            .map(|(en, ru)| {
                let value = if russian { ru.as_str() } else { "" };
                format!("    {}: {}", json_string(en), json_string(value))
            })
            .collect();
        out.push_str(&lines.join(",\n"));
        out.push_str("\n  }");
    }
    out.push_str("\n}\n");
    out
}

pub fn template_text(root: &Path, skipped: &[String], russian: bool) -> String {
    let skip: HashSet<String> = skipped.iter().cloned().collect();
    render(&collect(root, &skip), russian)
}
