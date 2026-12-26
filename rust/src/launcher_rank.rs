use std::cmp::Ordering;
use std::collections::{HashMap, HashSet};

use crate::json::Value;

pub const HALF_LIFE_DAYS: f64 = 14.0;
pub const BONUS_PER_POINT: f64 = 8.0;
pub const BONUS_MAX: f64 = 120.0;
pub const USED_MIN: f64 = 0.01;
pub const OLD_COUNT_CAP: f64 = 40.0;
pub const FAVORITE_BONUS: f64 = 60.0;

#[derive(Clone, Debug, Default)]
pub struct Item {
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub keywords: String,
    pub detail: String,
    pub boost: f64,
}

#[derive(Clone, Copy, Debug)]
pub struct Usage {
    pub count: f64,
    pub last: f64,
    pub score: Option<f64>,
}

#[derive(Clone, Debug, Default)]
pub struct Ctx {
    pub aliases: HashMap<String, String>,
    pub sensitivity: String,
    pub usage: HashMap<String, Usage>,
    pub favorites: HashSet<String>,
    pub now: f64,
}

fn number(value: Option<&Value>) -> Option<f64> {
    match value? {
        Value::Int(n) => Some(*n as f64),
        Value::Float(f) => Some(*f),
        Value::Text(t) => t.trim().parse().ok(),
        Value::Bool(b) => Some(f64::from(u8::from(*b))),
        _ => None,
    }
}

fn text_of(value: Option<&Value>) -> String {
    match value {
        Some(Value::Text(t)) => t.clone(),
        Some(Value::Int(n)) => n.to_string(),
        Some(Value::Float(f)) => f.to_string(),
        _ => String::new(),
    }
}

pub fn usage_from(value: &Value) -> Option<Usage> {
    if !value.is_map() {
        return None;
    }
    Some(Usage {
        count: number(value.get("count")).unwrap_or(0.0),
        last: number(value.get("last")).unwrap_or(0.0),
        score: number(value.get("score")),
    })
}

pub fn item_from(value: &Value) -> Item {
    Item {
        id: text_of(value.get("id")),
        title: text_of(value.get("title")),
        subtitle: text_of(value.get("subtitle")),
        keywords: text_of(value.get("keywords")),
        detail: text_of(value.get("detail")),
        boost: number(value.get("boost")).unwrap_or(0.0),
    }
}

pub fn ctx_from(value: &Value) -> Ctx {
    let mut ctx = Ctx {
        sensitivity: text_of(value.get("sensitivity")),
        now: number(value.get("now")).unwrap_or(0.0),
        ..Ctx::default()
    };
    if let Some(Value::Map(items)) = value.get("aliases") {
        for (k, v) in items {
            if let Value::Text(t) = v {
                ctx.aliases.insert(k.clone(), t.clone());
            }
        }
    }
    if let Some(Value::Map(items)) = value.get("usage") {
        for (k, v) in items {
            if let Some(u) = usage_from(v) {
                ctx.usage.insert(k.clone(), u);
            }
        }
    }
    if let Some(Value::Map(items)) = value.get("favorites") {
        for (k, v) in items {
            if v.truthy() {
                ctx.favorites.insert(k.clone());
            }
        }
    }
    ctx
}

pub fn norm(text: &str) -> String {
    text.to_lowercase()
}

pub fn level(name: &str) -> i32 {
    match name {
        "low" => 0,
        "high" => 2,
        _ => 1,
    }
}

fn at_word_start(text: &[char], index: usize) -> bool {
    index == 0 || " -_./".contains(text[index - 1])
}

pub fn fuzzy(text: &str, q: &str, sensitivity: i32) -> i64 {
    let text: Vec<char> = text.chars().collect();
    let q: Vec<char> = q.chars().collect();
    if sensitivity <= 0 || q.len() < 2 || q.len() > text.len() {
        return -1;
    }
    let mut position: i64 = -1;
    let mut first = 0i64;
    let mut last = 0i64;
    let mut previous: i64 = -2;
    let mut runs = 0i64;
    for (k, ch) in q.iter().enumerate() {
        let from = (position + 1) as usize;
        let Some(found) = text
            .iter()
            .skip(from)
            .position(|c| c == ch)
            .map(|p| p + from)
        else {
            return -1;
        };
        let at = found as i64;
        if k == 0 {
            first = at;
        }
        if at != previous + 1 {
            runs += 1;
        }
        previous = at;
        position = at;
        last = at;
    }
    let span = last - first + 1;
    if sensitivity == 1 && (!at_word_start(&text, first as usize) || span > q.len() as i64 * 3) {
        return -1;
    }
    (420 - (span - q.len() as i64) - (runs - 1) * 5).max(310)
}

pub fn decayed(usage: Option<&Usage>, now: f64) -> f64 {
    let Some(usage) = usage else {
        return 0.0;
    };
    let score = usage
        .score
        .unwrap_or_else(|| usage.count.min(OLD_COUNT_CAP));
    let days = ((now - usage.last) / 86_400_000.0).max(0.0);
    score * 0.5f64.powf(days / HALF_LIFE_DAYS)
}

pub fn used(usage: Option<&Usage>, now: f64) -> bool {
    decayed(usage, now) > USED_MIN
}

pub fn bonus(usage: Option<&Usage>, now: f64) -> f64 {
    (decayed(usage, now) * BONUS_PER_POINT).min(BONUS_MAX)
}

pub fn bump(usage: Option<&Usage>, now: f64) -> Usage {
    let old = usage.copied().unwrap_or(Usage {
        count: 0.0,
        last: 0.0,
        score: None,
    });
    Usage {
        count: old.count + 1.0,
        last: now,
        score: Some(decayed(Some(&old), now) + 1.0),
    }
}

pub fn migrate(items: &Value) -> Vec<(String, Usage)> {
    let mut out = Vec::new();
    if let Value::Map(map) = items {
        for (key, value) in map {
            if let Some(u) = usage_from(value) {
                let score = match number(value.get("score")) {
                    Some(s) => s,
                    None => u.count.min(OLD_COUNT_CAP),
                };
                out.push((
                    key.clone(),
                    Usage {
                        count: u.count,
                        last: u.last,
                        score: Some(score),
                    },
                ));
            }
        }
    }
    out
}

pub fn match_tier(item: &Item, q: &str, ctx: &Ctx) -> i64 {
    let title = norm(&item.title);
    let alias = ctx
        .aliases
        .get(&item.id)
        .map(|a| norm(a))
        .unwrap_or_default();
    if !alias.is_empty() && alias == q {
        return 2000;
    }
    if !alias.is_empty() && alias.starts_with(q) {
        return 1800;
    }
    if title == q {
        return 1000;
    }
    if title.starts_with(q) {
        return 800;
    }
    if title.contains(&format!(" {q}")) {
        return 700;
    }
    if title.contains(q) {
        return 500;
    }
    let loose = fuzzy(&title, q, level(&ctx.sensitivity));
    if loose >= 0 {
        return loose;
    }
    if norm(&item.subtitle).contains(q) {
        return 300;
    }
    if norm(&item.keywords).contains(q) {
        return 250;
    }
    if norm(&item.detail).contains(q) {
        return 150;
    }
    if norm(&item.id).contains(q) {
        return 100;
    }
    -1
}

pub fn score(item: &Item, q: &str, ctx: &Ctx) -> f64 {
    let base = match_tier(item, q, ctx);
    if base < 0 {
        return -1.0;
    }
    let fav = if ctx.favorites.contains(&item.id) {
        FAVORITE_BONUS
    } else {
        0.0
    };
    base as f64 + bonus(ctx.usage.get(&item.id), ctx.now) + item.boost + fav
}

fn class(c: char) -> u8 {
    if c.is_whitespace() {
        0
    } else if c.is_ascii_punctuation() || (!c.is_alphanumeric() && !c.is_whitespace()) {
        1
    } else if c.is_ascii_digit() || c.is_numeric() {
        2
    } else if c.is_ascii_alphabetic() || ('\u{00c0}'..='\u{024f}').contains(&c) {
        3
    } else if ('\u{0370}'..='\u{03ff}').contains(&c) {
        4
    } else if ('\u{0400}'..='\u{04ff}').contains(&c) {
        5
    } else {
        6
    }
}

pub fn title_cmp(a: &str, b: &str) -> Ordering {
    let ka: Vec<(u8, char)> = a.chars().map(|c| (class(c), c)).collect();
    let kb: Vec<(u8, char)> = b.chars().map(|c| (class(c), c)).collect();
    ka.cmp(&kb)
}

pub struct Found {
    pub index: usize,
    pub used: bool,
}

pub fn search(items: &[Item], query: &str, ctx: &Ctx) -> Vec<Found> {
    let q = norm(query).trim().to_string();
    let titles: Vec<String> = items.iter().map(|i| norm(&i.title)).collect();
    let flag = |i: usize| used(ctx.usage.get(&items[i].id), ctx.now);
    if q.is_empty() {
        let mut usedl: Vec<(usize, f64)> = Vec::new();
        let mut rest: Vec<usize> = Vec::new();
        for (i, item) in items.iter().enumerate() {
            let weight = decayed(ctx.usage.get(&item.id), ctx.now);
            if weight > USED_MIN {
                usedl.push((i, weight));
            } else {
                rest.push(i);
            }
        }
        usedl.sort_by(|a, b| {
            b.1.partial_cmp(&a.1)
                .unwrap_or(Ordering::Equal)
                .then_with(|| title_cmp(&titles[a.0], &titles[b.0]))
        });
        rest.sort_by(|a, b| title_cmp(&titles[*a], &titles[*b]));
        return usedl
            .into_iter()
            .map(|(i, _)| i)
            .chain(rest)
            .map(|index| Found {
                index,
                used: flag(index),
            })
            .collect();
    }
    let mut scored: Vec<(usize, f64)> = Vec::new();
    for (i, item) in items.iter().enumerate() {
        let s = score(item, &q, ctx);
        if s >= 0.0 {
            scored.push((i, s));
        }
    }
    scored.sort_by(|a, b| {
        b.1.partial_cmp(&a.1)
            .unwrap_or(Ordering::Equal)
            .then_with(|| title_cmp(&titles[a.0], &titles[b.0]))
    });
    scored
        .into_iter()
        .map(|(index, _)| Found {
            index,
            used: flag(index),
        })
        .collect()
}

fn usage_value(u: &Usage) -> Value {
    let mut fields = vec![
        ("count".to_string(), Value::Float(u.count)),
        ("last".to_string(), Value::Float(u.last)),
    ];
    if let Some(s) = u.score {
        fields.push(("score".to_string(), Value::Float(s)));
    }
    Value::Map(fields)
}

pub fn call_search(args: &[Value]) -> Value {
    let items: Vec<Item> = match args.first() {
        Some(Value::List(list)) => list.iter().map(item_from).collect(),
        _ => Vec::new(),
    };
    let query = text_of(args.get(1));
    let ctx = args.get(2).map(ctx_from).unwrap_or_default();
    let found = search(&items, &query, &ctx);
    Value::Map(vec![
        (
            "order".into(),
            Value::List(found.iter().map(|f| Value::Int(f.index as i64)).collect()),
        ),
        (
            "used".into(),
            Value::List(found.iter().map(|f| Value::Bool(f.used)).collect()),
        ),
    ])
}

pub fn call_bump(args: &[Value]) -> Value {
    let old = args.first().and_then(usage_from);
    let now = number(args.get(1)).unwrap_or(0.0);
    usage_value(&bump(old.as_ref(), now))
}

pub fn call_migrate(args: &[Value]) -> Value {
    let list = args.first().map(migrate).unwrap_or_default();
    Value::Map(
        list.iter()
            .map(|(k, u)| (k.clone(), usage_value(u)))
            .collect(),
    )
}
