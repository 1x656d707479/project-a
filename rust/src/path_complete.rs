use crate::json::Value;
use crate::launcher_tools::complete_path;

fn units(text: &str) -> Vec<u16> {
    text.encode_utf16().collect()
}

fn split(text: &str) -> (&str, &str) {
    match text.rfind('/') {
        None => ("", text),
        Some(at) => (&text[..=at], &text[at + 1..]),
    }
}

fn common_prefix(list: &[String]) -> String {
    let Some(first) = list.first() else {
        return String::new();
    };
    let mut prefix: Vec<char> = first.chars().collect();
    for item in &list[1..] {
        let n = prefix
            .iter()
            .zip(item.chars())
            .take_while(|(a, b)| **a == *b)
            .count();
        prefix.truncate(n);
    }
    prefix.into_iter().collect()
}

pub fn complete(text: &str, names: &[String]) -> (String, String, bool) {
    if text == "~" {
        return ("~/".to_string(), String::new(), true);
    }
    let (dir, base) = split(text);
    let mut list: Vec<String> = names
        .iter()
        .filter(|n| !n.is_empty() && n.starts_with(base))
        .cloned()
        .collect();
    if !base.starts_with('.') {
        list.retain(|n| !n.starts_with('.'));
    }
    list.sort_by_key(|n| units(n));
    if list.is_empty() {
        return (text.to_string(), String::new(), false);
    }
    let prefix = if list.len() == 1 {
        list[0].clone()
    } else {
        common_prefix(&list)
    };
    let next = format!("{dir}{prefix}");
    let mut shown = list.iter().take(8).cloned().collect::<Vec<_>>().join("   ");
    if list.len() > 8 {
        shown.push_str("   …");
    }
    let hint = if list.len() > 1 { shown } else { String::new() };
    let changed = next != text;
    (next, hint, changed)
}

pub fn call(args: &[Value]) -> Value {
    let Some(text) = args.first().and_then(Value::text) else {
        return Value::Null;
    };
    let names: Vec<String> = match args.get(1) {
        Some(Value::List(items)) => items
            .iter()
            .filter_map(|v| v.text().map(str::to_string))
            .collect(),
        _ => {
            let home = std::env::var("HOME").unwrap_or_default();
            complete_path(text, &home)
                .into_iter()
                .map(|n| String::from_utf8_lossy(&n).into_owned())
                .collect()
        }
    };
    let (next, hint, changed) = complete(text, &names);
    Value::Map(vec![
        ("text".into(), Value::Text(next)),
        ("hint".into(), Value::Text(hint)),
        ("changed".into(), Value::Bool(changed)),
    ])
}
