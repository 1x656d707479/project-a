use crate::json::Value;

const LENGTH: [(&str, f64); 16] = [
    ("m", 1.0),
    ("km", 1000.0),
    ("cm", 0.01),
    ("mm", 0.001),
    ("um", 1e-6),
    ("nm", 1e-9),
    ("mi", 1609.344),
    ("yd", 0.9144),
    ("ft", 0.3048),
    ("inch", 0.0254),
    ("nmi", 1852.0),
    ("px", 0.0),
    ("pt", 0.0254 / 72.0),
    ("pc", 0.0254 / 6.0),
    ("rem", 0.0),
    ("em", 0.0),
];
const MASS: [(&str, f64); 7] = [
    ("kg", 1.0),
    ("g", 0.001),
    ("mg", 1e-6),
    ("t", 1000.0),
    ("lb", 0.45359237),
    ("oz", 0.028349523125),
    ("st", 6.35029318),
];
const VOLUME: [(&str, f64); 11] = [
    ("l", 1.0),
    ("ml", 0.001),
    ("cl", 0.01),
    ("m3", 1000.0),
    ("gal", 3.785411784),
    ("qt", 0.946352946),
    ("pint", 0.473176473),
    ("cup", 0.2365882365),
    ("floz", 0.0295735295625),
    ("tbsp", 0.01478676478125),
    ("tsp", 0.00492892159375),
];
const AREA: [(&str, f64); 7] = [
    ("m2", 1.0),
    ("km2", 1e6),
    ("cm2", 1e-4),
    ("ha", 10000.0),
    ("acre", 4046.8564224),
    ("ft2", 0.09290304),
    ("mi2", 2589988.110336),
];
const SPEED: [(&str, f64); 5] = [
    ("m/s", 1.0),
    ("km/h", 1.0 / 3.6),
    ("mi/h", 0.44704),
    ("ft/s", 0.3048),
    ("kn", 1852.0 / 3600.0),
];
const TIME: [(&str, f64); 8] = [
    ("s", 1.0),
    ("ms", 0.001),
    ("min", 60.0),
    ("h", 3600.0),
    ("d", 86400.0),
    ("wk", 604800.0),
    ("mo", 2629800.0),
    ("yr", 31557600.0),
];
const DATA: [(&str, f64); 10] = [
    ("bit", 0.125),
    ("byte", 1.0),
    ("kb", 1e3),
    ("mb", 1e6),
    ("gb", 1e9),
    ("tb", 1e12),
    ("kib", 1024.0),
    ("mib", 1048576.0),
    ("gib", 1073741824.0),
    ("tib", 1099511627776.0),
];
const ANGLE: [(&str, f64); 4] = [
    ("deg", 1.0),
    ("rad", 180.0 / std::f64::consts::PI),
    ("turn", 360.0),
    ("grad", 0.9),
];
const TEMP: [(&str, f64); 3] = [("c", 1.0), ("f", 1.0), ("k", 1.0)];

const ALIASES: &[(&str, &str)] = &[
    ("meter", "m"),
    ("meters", "m"),
    ("metre", "m"),
    ("metres", "m"),
    ("kilometer", "km"),
    ("kilometers", "km"),
    ("kilometre", "km"),
    ("kilometres", "km"),
    ("centimeter", "cm"),
    ("centimeters", "cm"),
    ("millimeter", "mm"),
    ("millimeters", "mm"),
    ("micron", "um"),
    ("mile", "mi"),
    ("miles", "mi"),
    ("yard", "yd"),
    ("yards", "yd"),
    ("foot", "ft"),
    ("feet", "ft"),
    ("inches", "inch"),
    ("inch", "inch"),
    ("nauticalmile", "nmi"),
    ("gram", "g"),
    ("grams", "g"),
    ("kilogram", "kg"),
    ("kilograms", "kg"),
    ("milligram", "mg"),
    ("tonne", "t"),
    ("tonnes", "t"),
    ("pound", "lb"),
    ("pounds", "lb"),
    ("lbs", "lb"),
    ("ounce", "oz"),
    ("ounces", "oz"),
    ("stone", "st"),
    ("liter", "l"),
    ("liters", "l"),
    ("litre", "l"),
    ("litres", "l"),
    ("milliliter", "ml"),
    ("milliliters", "ml"),
    ("gallon", "gal"),
    ("gallons", "gal"),
    ("quart", "qt"),
    ("quarts", "qt"),
    ("pints", "pint"),
    ("cups", "cup"),
    ("tablespoon", "tbsp"),
    ("tablespoons", "tbsp"),
    ("teaspoon", "tsp"),
    ("teaspoons", "tsp"),
    ("hectare", "ha"),
    ("hectares", "ha"),
    ("acres", "acre"),
    ("sqft", "ft2"),
    ("sqm", "m2"),
    ("sqkm", "km2"),
    ("sqmi", "mi2"),
    ("kmh", "km/h"),
    ("kph", "km/h"),
    ("mph", "mi/h"),
    ("knot", "kn"),
    ("knots", "kn"),
    ("kt", "kn"),
    ("second", "s"),
    ("seconds", "s"),
    ("sec", "s"),
    ("secs", "s"),
    ("minute", "min"),
    ("minutes", "min"),
    ("mins", "min"),
    ("hour", "h"),
    ("hours", "h"),
    ("hr", "h"),
    ("hrs", "h"),
    ("day", "d"),
    ("days", "d"),
    ("week", "wk"),
    ("weeks", "wk"),
    ("wks", "wk"),
    ("month", "mo"),
    ("months", "mo"),
    ("year", "yr"),
    ("years", "yr"),
    ("yrs", "yr"),
    ("millisecond", "ms"),
    ("milliseconds", "ms"),
    ("bits", "bit"),
    ("bytes", "byte"),
    ("kilobyte", "kb"),
    ("kilobytes", "kb"),
    ("megabyte", "mb"),
    ("megabytes", "mb"),
    ("gigabyte", "gb"),
    ("gigabytes", "gb"),
    ("terabyte", "tb"),
    ("terabytes", "tb"),
    ("degree", "deg"),
    ("degrees", "deg"),
    ("radian", "rad"),
    ("radians", "rad"),
    ("turns", "turn"),
    ("gradian", "grad"),
    ("pixel", "px"),
    ("pixels", "px"),
    ("point", "pt"),
    ("points", "pt"),
    ("pica", "pc"),
    ("celsius", "c"),
    ("centigrade", "c"),
    ("fahrenheit", "f"),
    ("kelvin", "k"),
];

const COMPOUND: [&str; 4] = ["km/h", "mi/h", "m/s", "ft/s"];
const KEYWORDS: [&str; 8] = ["in", "to", "as", "of", "off", "on", "at", "ppi"];
const MONTHS_EN: [&str; 12] = [
    "january",
    "february",
    "march",
    "april",
    "may",
    "june",
    "july",
    "august",
    "september",
    "october",
    "november",
    "december",
];
const MONTHS_RU_GEN: [&str; 12] = [
    "января",
    "февраля",
    "марта",
    "апреля",
    "мая",
    "июня",
    "июля",
    "августа",
    "сентября",
    "октября",
    "ноября",
    "декабря",
];
const MONTHS_RU: [&str; 12] = [
    "янв", "фев", "мар", "апр", "ма", "июн", "июл", "авг", "сен", "окт", "ноя", "дек",
];
const DAYS_EN: [&str; 7] = [
    "sunday",
    "monday",
    "tuesday",
    "wednesday",
    "thursday",
    "friday",
    "saturday",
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
const DAYS_RU_PREFIX: [&str; 7] = ["воскр", "поне", "втор", "сред", "четв", "пятн", "субб"];
const OBJECT_NAMES: [&str; 12] = [
    "constructor",
    "__defineGetter__",
    "__defineSetter__",
    "hasOwnProperty",
    "__lookupGetter__",
    "__lookupSetter__",
    "isPrototypeOf",
    "propertyIsEnumerable",
    "toString",
    "valueOf",
    "__proto__",
    "toLocaleString",
];

#[derive(Clone, Copy, PartialEq, Debug)]
enum Dim {
    Length,
    Mass,
    Volume,
    Area,
    Speed,
    Time,
    Data,
    Angle,
    Temp,
}

#[derive(Clone, Debug)]
struct Unit {
    dim: Dim,
    f: f64,
    name: String,
}

impl Unit {
    fn display(&self) -> &str {
        match self.name.as_str() {
            "inch" => "in",
            "c" => "°C",
            "f" => "°F",
            "k" => "K",
            other => other,
        }
    }
}

fn base_unit(word: &str) -> Option<Unit> {
    let tables: [(Dim, &[(&str, f64)]); 9] = [
        (Dim::Length, &LENGTH),
        (Dim::Mass, &MASS),
        (Dim::Volume, &VOLUME),
        (Dim::Area, &AREA),
        (Dim::Speed, &SPEED),
        (Dim::Time, &TIME),
        (Dim::Data, &DATA),
        (Dim::Angle, &ANGLE),
        (Dim::Temp, &TEMP),
    ];
    let mut found = None;
    for (dim, table) in tables {
        for (name, f) in table {
            if *name == word {
                found = Some(Unit {
                    dim,
                    f: *f,
                    name: word.to_string(),
                });
            }
        }
    }
    found
}

fn unit_of(word: &str) -> Option<Unit> {
    let w: String = word.to_lowercase().replace('°', "");
    if let Some(u) = base_unit(&w) {
        return Some(u);
    }
    for (alias, target) in ALIASES.iter() {
        if !alias.is_empty() && *alias == w {
            return base_unit(target);
        }
    }
    None
}

fn js_round(x: f64) -> f64 {
    (x + 0.5).floor()
}

fn px_factor(ppi: f64) -> f64 {
    0.0254 / ppi
}

fn factor(unit: &Unit, ppi: f64) -> f64 {
    if unit.name == "px" {
        return px_factor(ppi);
    }
    if unit.name == "rem" || unit.name == "em" {
        return 16.0 * px_factor(ppi);
    }
    unit.f
}

fn to_kelvin(n: f64, name: &str) -> f64 {
    match name {
        "c" => n + 273.15,
        "f" => (n - 32.0) * 5.0 / 9.0 + 273.15,
        _ => n,
    }
}

fn from_kelvin(n: f64, name: &str) -> f64 {
    match name {
        "c" => n - 273.15,
        "f" => (n - 273.15) * 9.0 / 5.0 + 32.0,
        _ => n,
    }
}

#[derive(Clone, Debug)]
struct Q {
    n: f64,
    u: Option<Unit>,
    pct: bool,
    text: Option<String>,
}

fn plain(n: f64) -> Q {
    Q {
        n,
        u: None,
        pct: false,
        text: None,
    }
}

fn convert(q: &Q, unit: &Unit, ppi: f64) -> Option<Q> {
    let from = q.u.as_ref()?;
    if from.dim != unit.dim {
        return None;
    }
    if unit.dim == Dim::Temp {
        return Some(Q {
            n: from_kelvin(to_kelvin(q.n, &from.name), &unit.name),
            u: Some(unit.clone()),
            pct: false,
            text: None,
        });
    }
    Some(Q {
        n: q.n * factor(from, ppi) / factor(unit, ppi),
        u: Some(unit.clone()),
        pct: false,
        text: None,
    })
}

fn digits_text(n: f64) -> (String, i32) {
    let s = format!("{:.40e}", n.abs());
    let (mantissa, exp) = s.split_once('e').unwrap_or((&s, "0"));
    let digits: String = mantissa.chars().filter(|c| c.is_ascii_digit()).collect();
    (digits, exp.parse().unwrap_or(0))
}

fn to_precision_12(n: f64) -> f64 {
    if n == 0.0 || !n.is_finite() {
        return n;
    }
    let (digits, mut exp) = digits_text(n);
    let mut keep: Vec<u8> = digits.bytes().take(12).map(|b| b - b'0').collect();
    let next = digits.as_bytes().get(12).map(|b| b - b'0').unwrap_or(0);
    if next >= 5 {
        let mut i = 11;
        loop {
            if keep[i] == 9 {
                keep[i] = 0;
                if i == 0 {
                    keep.insert(0, 1);
                    keep.pop();
                    exp += 1;
                    break;
                }
                i -= 1;
            } else {
                keep[i] += 1;
                break;
            }
        }
    }
    let body: String = keep.iter().map(|d| char::from(b'0' + d)).collect();
    let text = format!("{}.{}e{}", &body[..1], &body[1..], exp);
    let value: f64 = text.parse().unwrap_or(n.abs());
    if n < 0.0 {
        -value
    } else {
        value
    }
}

pub fn js_number_text(n: f64) -> String {
    if n.is_nan() {
        return "NaN".to_string();
    }
    if n == 0.0 {
        return "0".to_string();
    }
    if n.is_infinite() {
        return if n < 0.0 { "-Infinity" } else { "Infinity" }.to_string();
    }
    let sign = if n < 0.0 { "-" } else { "" };
    let sci = format!("{:e}", n.abs());
    let (mantissa, exp) = sci.split_once('e').unwrap_or((&sci, "0"));
    let digits: String = mantissa.chars().filter(|c| c.is_ascii_digit()).collect();
    let k = digits.len() as i32;
    let e: i32 = exp.parse().unwrap_or(0);
    let point = e + 1;
    let body = if k <= point && point <= 21 {
        format!("{}{}", digits, "0".repeat((point - k) as usize))
    } else if 0 < point && point <= 21 {
        format!(
            "{}.{}",
            &digits[..point as usize],
            &digits[point as usize..]
        )
    } else if -6 < point && point <= 0 {
        format!("0.{}{}", "0".repeat((-point) as usize), digits)
    } else {
        let sign_e = if point - 1 < 0 { "-" } else { "+" };
        let rest = if k == 1 {
            digits.clone()
        } else {
            format!("{}.{}", &digits[..1], &digits[1..])
        };
        format!("{}e{}{}", rest, sign_e, (point - 1).abs())
    };
    format!("{sign}{body}")
}

fn fmt(n: f64) -> String {
    let mut r = to_precision_12(n);
    if r == 0.0 {
        r = 0.0;
    }
    js_number_text(r)
}

fn plural(n: i64, one: &str, many: &str) -> String {
    format!("{} {}", n, if n == 1 { one } else { many })
}

fn timespan(seconds: f64) -> String {
    let total = js_round(seconds.abs()) as i64;
    let mut parts = Vec::new();
    let d = total / 86400;
    let h = (total % 86400) / 3600;
    let m = (total % 3600) / 60;
    let s = total % 60;
    if d != 0 {
        parts.push(plural(d, "day", "days"));
    }
    if h != 0 {
        parts.push(plural(h, "hour", "hours"));
    }
    if m != 0 {
        parts.push(plural(m, "minute", "minutes"));
    }
    if s != 0 || parts.is_empty() {
        parts.push(plural(s, "second", "seconds"));
    }
    format!(
        "{}{}",
        if seconds < 0.0 { "-" } else { "" },
        parts.join(" ")
    )
}

fn display(q: &Q) -> String {
    let mut text = if q.pct {
        format!("{}%", fmt(q.n))
    } else {
        fmt(q.n)
    };
    if let Some(u) = &q.u {
        text.push(' ');
        text.push_str(u.display());
    }
    text
}

fn is_ru_word(w: &str) -> bool {
    !w.is_empty() && w.chars().all(|c| ('а'..='я').contains(&c) || c == 'ё')
}

fn all_digits(w: &str, min: usize, max: usize) -> bool {
    let n = w.chars().count();
    n >= min && n <= max && w.chars().all(|c| c.is_ascii_digit())
}

fn month_index(word: &str) -> i32 {
    let w = word.strip_suffix('.').unwrap_or(word);
    let len = w.encode_utf16().count();
    if len >= 3 {
        for (i, m) in MONTHS_EN.iter().enumerate() {
            if m.starts_with(w) {
                return i as i32;
            }
        }
        for i in 0..12 {
            if MONTHS_RU_GEN[i] == w
                || (MONTHS_RU[i].chars().count() >= 2
                    && w.starts_with(MONTHS_RU[i])
                    && len <= 8
                    && is_ru_word(w))
            {
                return i as i32;
            }
        }
    }
    -1
}

fn weekday_index(word: &str) -> i32 {
    let len = word.encode_utf16().count();
    for i in 0..7 {
        if (len >= 3 && DAYS_EN[i].starts_with(word)) || DAYS_RU[i] == word {
            return i as i32;
        }
    }
    for (i, prefix) in DAYS_RU_PREFIX.iter().enumerate() {
        if len >= 4 && word.starts_with(prefix) && is_ru_word(word) {
            return i as i32;
        }
    }
    -1
}

#[derive(Clone, Copy, PartialEq, PartialOrd, Debug)]
struct Date {
    y: i64,
    m: i64,
    d: i64,
}

fn days_from_civil(y: i64, m: i64, d: i64) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = y - era * 400;
    let mp = (m + 9) % 12;
    let doy = (153 * mp + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146097 + doe - 719468
}

fn civil_from_days(z: i64) -> Date {
    let z = z + 719468;
    let era = if z >= 0 { z } else { z - 146096 } / 146097;
    let doe = z - era * 146097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    Date {
        y: if m <= 2 { y + 1 } else { y },
        m,
        d,
    }
}

fn days_in_month(y: i64, m: i64) -> i64 {
    match m {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        _ => {
            if (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 {
                29
            } else {
                28
            }
        }
    }
}

fn js_year(y: i64) -> i64 {
    if (0..=99).contains(&y) {
        y + 1900
    } else {
        y
    }
}

fn make_date(y: i64, month0: i64, d: i64) -> Date {
    let y = js_year(y);
    let total = y * 12 + month0;
    let yy = total.div_euclid(12);
    let mm = total.rem_euclid(12) + 1;
    civil_from_days(days_from_civil(yy, mm, 1) + d - 1)
}

fn weekday(date: Date) -> i64 {
    (days_from_civil(date.y, date.m, date.d) + 4).rem_euclid(7)
}

fn add_days(date: Date, n: i64) -> Date {
    civil_from_days(days_from_civil(date.y, date.m, date.d) + n)
}

fn add_months(date: Date, n: i64) -> Date {
    let total = date.y * 12 + (date.m - 1) + n;
    let yy = total.div_euclid(12);
    let mm = total.rem_euclid(12) + 1;
    Date {
        y: yy,
        m: mm,
        d: date.d.min(days_in_month(yy, mm)),
    }
}

fn local_today(now_ms: f64) -> Date {
    let secs = (now_ms / 1000.0).floor() as libc::time_t;
    let mut tm: libc::tm = unsafe { std::mem::zeroed() };
    unsafe {
        libc::localtime_r(&secs, &mut tm);
    }
    Date {
        y: i64::from(tm.tm_year) + 1900,
        m: i64::from(tm.tm_mon) + 1,
        d: i64::from(tm.tm_mday),
    }
}

struct Parsed {
    date: Date,
    next: usize,
}

fn parse_date(words: &[String], i: usize, today: Date, upcoming: bool) -> Option<Parsed> {
    let w = words.get(i)?.as_str();
    if w == "today" || w == "now" || w == "сегодня" {
        return Some(Parsed {
            date: today,
            next: i + 1,
        });
    }
    if w == "tomorrow" || w == "завтра" {
        return Some(Parsed {
            date: add_days(today, 1),
            next: i + 1,
        });
    }
    if w == "yesterday" || w == "вчера" {
        return Some(Parsed {
            date: add_days(today, -1),
            next: i + 1,
        });
    }
    let wd = weekday_index(w);
    if wd >= 0 {
        let diff = (i64::from(wd) - weekday(today) + 7) % 7;
        return Some(Parsed {
            date: add_days(today, diff),
            next: i + 1,
        });
    }
    let parts: Vec<&str> = w.split('-').collect();
    if parts.len() == 3
        && all_digits(parts[0], 4, 4)
        && all_digits(parts[1], 2, 2)
        && all_digits(parts[2], 2, 2)
    {
        let n: Vec<i64> = parts.iter().map(|p| p.parse().unwrap_or(0)).collect();
        return Some(Parsed {
            date: make_date(n[0], n[1] - 1, n[2]),
            next: i + 1,
        });
    }
    let dots: Vec<&str> = w.split('.').collect();
    if dots.len() == 3
        && all_digits(dots[0], 1, 2)
        && all_digits(dots[1], 1, 2)
        && all_digits(dots[2], 4, 4)
    {
        let n: Vec<i64> = dots.iter().map(|p| p.parse().unwrap_or(0)).collect();
        return Some(Parsed {
            date: make_date(n[2], n[1] - 1, n[0]),
            next: i + 1,
        });
    }
    let day;
    let month;
    let mut at;
    let following = words.get(i + 1).map(String::as_str);
    if all_digits(w, 1, 2) && following.is_some_and(|f| month_index(f) >= 0) {
        day = w.parse::<i64>().unwrap_or(0);
        month = i64::from(month_index(following.unwrap_or("")));
        at = i + 2;
    } else if month_index(w) >= 0 && all_digits(following.unwrap_or(""), 1, 2) {
        month = i64::from(month_index(w));
        day = following.unwrap_or("").parse::<i64>().unwrap_or(0);
        at = i + 2;
    } else {
        return None;
    }
    if !(1..=31).contains(&day) || month < 0 {
        return None;
    }
    let mut year = today.y;
    let mut explicit = false;
    if all_digits(words.get(at).map(String::as_str).unwrap_or(""), 4, 4) {
        year = words[at].parse().unwrap_or(0);
        explicit = true;
        at += 1;
    }
    let mut date = make_date(year, month, day);
    if date.m - 1 != month {
        return None;
    }
    if upcoming && !explicit && date < today {
        date = make_date(year + 1, month, day);
    }
    Some(Parsed { date, next: at })
}

fn capital(word: &str) -> String {
    let mut chars = word.chars();
    match chars.next() {
        Some(c) => c.to_uppercase().collect::<String>() + chars.as_str(),
        None => String::new(),
    }
}

fn format_date(date: Date, lang: &str) -> String {
    let y = js_year(date.y);
    let wd = weekday(date) as usize;
    if lang == "ru" {
        return format!(
            "{}, {} {} {}",
            DAYS_RU[wd],
            date.d,
            MONTHS_RU_GEN[(date.m - 1) as usize],
            y
        );
    }
    format!(
        "{}, {} {} {}",
        capital(DAYS_EN[wd]),
        date.d,
        capital(MONTHS_EN[(date.m - 1) as usize]),
        y
    )
}

fn span_unit(word: &str) -> Option<char> {
    match word {
        "day" | "days" | "день" | "дня" | "дней" => Some('d'),
        "week" | "weeks" | "неделя" | "недели" | "недель" => Some('w'),
        "month" | "months" | "месяц" | "месяца" | "месяцев" => Some('m'),
        "year" | "years" | "год" | "года" | "лет" => Some('y'),
        other if OBJECT_NAMES.contains(&other) => Some('d'),
        _ => None,
    }
}

fn shift_date(date: Date, n: i64, unit: char) -> Date {
    match unit {
        'w' => add_days(date, n * 7),
        'm' => add_months(date, n),
        'y' => add_months(date, n * 12),
        _ => add_days(date, n),
    }
}

struct Outcome {
    value: String,
    plain: String,
    kind: &'static str,
}

fn is_plain_number(w: &str) -> bool {
    let mut parts = w.splitn(2, '.');
    let a = parts.next().unwrap_or("");
    let b = parts.next();
    !a.is_empty()
        && a.chars().all(|c| c.is_ascii_digit())
        && b.is_none_or(|b| !b.is_empty() && b.chars().all(|c| c.is_ascii_digit()))
}

fn collapse(input: &str) -> String {
    let spaced = input.to_lowercase().trim().replace('+', " + ");
    let mut out = String::new();
    let mut blank = false;
    for c in spaced.chars() {
        if is_js_space(c) {
            if !blank {
                out.push(' ');
            }
            blank = true;
        } else {
            out.push(c);
            blank = false;
        }
    }
    out
}

fn is_js_space(c: char) -> bool {
    c.is_whitespace() || c == '\u{FEFF}'
}

fn date_forms(input: &str, now: f64, lang: &str) -> Option<Outcome> {
    let s = collapse(input);
    let today = local_today(now);
    let words: Vec<String> = s.split(' ').map(str::to_string).collect();
    let lead = matches!(words[0].as_str(), "days" | "weeks" | "дней" | "недель");
    let head = words[..(if lead { 2 } else { 1 }).min(words.len())].join(" ");
    let (group, key) = match head.split_once(' ') {
        Some((g, k)) if matches!(g, "days" | "weeks" | "дней" | "недель") => (Some(g), k),
        _ => (None, head.as_str()),
    };
    if matches!(key, "until" | "till" | "since" | "from" | "до" | "с")
        && (group.is_some() || !head.contains(' '))
    {
        let skip = if group.is_some() { 2 } else { 1 };
        let back = key == "since" || key == "с";
        let found = parse_date(&words, skip, today, !back)?;
        if found.next != words.len() {
            return None;
        }
        let mut span = days_from_civil(found.date.y, found.date.m, found.date.d)
            - days_from_civil(today.y, today.m, today.d);
        if back {
            span = -span;
        }
        let weeks = matches!(group, Some("weeks") | Some("недель"));
        let count = if weeks {
            js_round(span as f64 / 7.0 * 100.0) / 100.0
        } else {
            span as f64
        };
        let shown = js_number_text(count);
        let text = if lang == "ru" {
            format!("{}{}", shown, if weeks { " нед." } else { " дн." })
        } else if count == 1.0 {
            format!("{}{}", shown, if weeks { " week" } else { " day" })
        } else {
            format!("{}{}", shown, if weeks { " weeks" } else { " days" })
        };
        return Some(Outcome {
            value: text.clone(),
            plain: text,
            kind: "duration",
        });
    }
    let first = parse_date(&words, 0, today, false)?;
    let rest = &words[first.next..];
    let mut date = None;
    if rest.len() >= 2 && (rest[0] == "+" || rest[0] == "-") && is_plain_number(&rest[1]) {
        let unit = if rest.len() == 3 {
            span_unit(&rest[2])
        } else if rest.len() == 2 {
            Some('d')
        } else {
            None
        };
        if let Some(unit) = unit {
            let n = js_round(rest[1].parse::<f64>().unwrap_or(0.0)) as i64;
            date = Some(shift_date(
                first.date,
                if rest[0] == "-" { -n } else { n },
                unit,
            ));
        }
    } else if rest.len() == 3
        && (rest[0] == "in" || rest[0] == "через")
        && all_digits(&rest[1], 1, usize::MAX)
    {
        if let Some(unit) = span_unit(&rest[2]) {
            date = Some(shift_date(
                first.date,
                rest[1].parse::<i64>().unwrap_or(0),
                unit,
            ));
        }
    }
    let date = date?;
    let out = format_date(date, lang);
    Some(Outcome {
        value: out.clone(),
        plain: out,
        kind: "date",
    })
}

fn is_word_char(c: char) -> bool {
    c.is_ascii_alphanumeric() || c == '_'
}

fn replace_word(s: &str, phrase: &str, with: &str) -> String {
    let chars: Vec<char> = s.chars().collect();
    let target: Vec<char> = phrase.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    while i < chars.len() {
        let hit = i + target.len() <= chars.len()
            && chars[i..i + target.len()] == target[..]
            && (i == 0 || !is_word_char(chars[i - 1]))
            && (i + target.len() == chars.len() || !is_word_char(chars[i + target.len()]));
        if hit {
            out.push_str(with);
            i += target.len();
        } else {
            out.push(chars[i]);
            i += 1;
        }
    }
    out
}

fn word_forms(s: &str) -> String {
    let steps = [
        ("square root of", "sqrt of"),
        ("to the power of", "^"),
        ("divided by", "/"),
        ("multiplied by", "*"),
        ("plus", "+"),
        ("minus", "-"),
        ("times", "*"),
        ("over", "/"),
        ("mod", "%"),
        ("power", "^"),
        ("squared", "^2"),
        ("cubed", "^3"),
    ];
    let mut text = s.to_string();
    for (phrase, with) in steps {
        text = replace_word(&text, phrase, with);
    }
    text
}

#[derive(Clone, Debug)]
enum Tok {
    Num(f64),
    Id(String),
    Op(char),
    Open,
    Close,
}

fn is_letter(c: char) -> bool {
    c.is_ascii_lowercase()
}

fn tokenize(s: &str) -> Option<(Vec<Tok>, bool)> {
    let chars: Vec<char> = s.chars().collect();
    let mut tokens = Vec::new();
    let mut meaningful = false;
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if c == ' ' {
            i += 1;
            continue;
        }
        if c.is_ascii_digit() || c == '.' {
            let mut j = i;
            while j < chars.len() && (chars[j].is_ascii_digit() || chars[j] == '.') {
                j += 1;
            }
            let text: String = chars[i..j].iter().collect();
            let n: f64 = text.parse().ok()?;
            tokens.push(Tok::Num(n));
            i = j;
        } else if is_letter(c) || c == '°' {
            let rest: String = chars[i..].iter().collect();
            let mut compound = None;
            for word in COMPOUND {
                if let Some(tail) = rest.strip_prefix(word) {
                    if !tail.chars().next().is_some_and(is_letter) {
                        compound = Some(word);
                    }
                }
            }
            if let Some(word) = compound {
                tokens.push(Tok::Id(word.to_string()));
                i += word.chars().count();
                continue;
            }
            let mut e = i + 1;
            while e < chars.len() {
                let letter = is_letter(chars[e]);
                let digit = chars[e].is_ascii_digit()
                    && is_letter(chars[e - 1])
                    && unit_of(&chars[i..=e].iter().collect::<String>()).is_some();
                if !(letter || digit) {
                    break;
                }
                e += 1;
            }
            tokens.push(Tok::Id(chars[i..e].iter().collect()));
            i = e;
        } else if c == '*' && chars.get(i + 1) == Some(&'*') {
            tokens.push(Tok::Op('^'));
            meaningful = true;
            i += 2;
        } else if "+-*/^%".contains(c) {
            tokens.push(Tok::Op(c));
            if c != '%' {
                meaningful = true;
            }
            i += 1;
        } else if c == '(' {
            tokens.push(Tok::Open);
            i += 1;
        } else if c == ')' {
            tokens.push(Tok::Close);
            i += 1;
        } else {
            return None;
        }
    }
    Some((tokens, meaningful))
}

fn constant(name: &str) -> Option<f64> {
    match name {
        "pi" => Some(std::f64::consts::PI),
        "e" => Some(std::f64::consts::E),
        _ => None,
    }
}

fn function(name: &str, x: f64) -> Option<f64> {
    Some(match name {
        "sqrt" => x.sqrt(),
        "abs" => x.abs(),
        "sin" => x.sin(),
        "cos" => x.cos(),
        "tan" => x.tan(),
        "asin" => x.asin(),
        "acos" => x.acos(),
        "atan" => x.atan(),
        "ln" => x.ln(),
        "log" => x.log10(),
        "exp" => x.exp(),
        "floor" => x.floor(),
        "ceil" => x.ceil(),
        "round" => js_round(x),
        _ => return None,
    })
}

fn is_function(name: &str) -> bool {
    function(name, 1.0).is_some()
}

fn js_pow(base: f64, ex: f64) -> f64 {
    if ex.is_nan() || (base.abs() == 1.0 && ex.is_infinite()) {
        return f64::NAN;
    }
    base.powf(ex)
}

struct Parser {
    tokens: Vec<Tok>,
    pos: usize,
    failed: bool,
    ppi: f64,
    meaningful: bool,
}

impl Parser {
    fn peek(&self) -> Option<&Tok> {
        self.tokens.get(self.pos)
    }

    fn peek_op(&self, op: char) -> bool {
        matches!(self.peek(), Some(Tok::Op(c)) if *c == op)
    }

    fn peek_id(&self, name: &str) -> bool {
        matches!(self.peek(), Some(Tok::Id(v)) if v == name)
    }

    fn fail(&mut self) -> Q {
        self.failed = true;
        plain(0.0)
    }

    fn combine(&mut self, a: Q, b: Q, op: char) -> Q {
        if op == '+' || op == '-' {
            let sign = if op == '+' { 1.0 } else { -1.0 };
            if b.pct && !a.pct {
                return Q {
                    n: a.n * (1.0 + sign * b.n / 100.0),
                    u: a.u,
                    pct: false,
                    text: None,
                };
            }
            if a.u.is_none() && b.u.is_none() {
                return Q {
                    n: a.n + sign * b.n,
                    u: None,
                    pct: a.pct && b.pct,
                    text: None,
                };
            }
            if let (Some(au), Some(bu)) = (&a.u, &b.u) {
                if au.dim == bu.dim && au.dim != Dim::Temp {
                    if let Some(conv) = convert(&b, au, self.ppi) {
                        return Q {
                            n: a.n + sign * conv.n,
                            u: a.u.clone(),
                            pct: false,
                            text: None,
                        };
                    }
                }
            }
            return self.fail();
        }
        if op == '*' {
            if b.pct && !a.pct {
                return Q {
                    n: a.n * b.n / 100.0,
                    u: a.u,
                    pct: false,
                    text: None,
                };
            }
            if a.u.is_some() && b.u.is_some() {
                return self.fail();
            }
            return Q {
                n: a.n * b.n,
                u: a.u.or(b.u),
                pct: false,
                text: None,
            };
        }
        if op == '/' {
            if let (Some(au), Some(bu)) = (&a.u, &b.u) {
                if au.dim == bu.dim && au.dim != Dim::Temp {
                    return plain(a.n * factor(au, self.ppi) / (b.n * factor(bu, self.ppi)));
                }
            }
            if b.u.is_some() {
                return self.fail();
            }
            return Q {
                n: a.n / b.n,
                u: a.u,
                pct: false,
                text: None,
            };
        }
        if a.u.is_some() || b.u.is_some() {
            return self.fail();
        }
        self.meaningful = true;
        plain(a.n % b.n)
    }

    fn conv(&mut self) -> Q {
        let mut v = self.expr();
        while !self.failed && (self.peek_id("in") || self.peek_id("to") || self.peek_id("as")) {
            self.pos += 1;
            let target = match self.tokens.get(self.pos).cloned() {
                Some(Tok::Id(t)) => {
                    self.pos += 1;
                    t
                }
                _ => {
                    self.pos += 1;
                    return self.fail();
                }
            };
            if self.peek_id("at") {
                if let (Some(Tok::Num(n)), Some(Tok::Id(p))) =
                    (self.tokens.get(self.pos + 1), self.tokens.get(self.pos + 2))
                {
                    if p == "ppi" {
                        self.ppi = *n;
                        self.pos += 3;
                    }
                }
            }
            self.meaningful = true;
            if target == "timespan" {
                let Some(u) = v.u.clone() else {
                    return self.fail();
                };
                if u.dim != Dim::Time {
                    return self.fail();
                }
                let secs = v.n * u.f;
                return Q {
                    n: secs,
                    u: None,
                    pct: false,
                    text: Some(timespan(secs)),
                };
            }
            let Some(unit) = unit_of(&target) else {
                return self.fail();
            };
            let Some(r) = convert(&v, &unit, self.ppi) else {
                return self.fail();
            };
            v = Q {
                n: r.n,
                u: r.u,
                pct: false,
                text: None,
            };
        }
        v
    }

    fn expr(&mut self) -> Q {
        let mut v = self.term();
        while !self.failed && (self.peek_op('+') || self.peek_op('-')) {
            let op = match self.tokens[self.pos] {
                Tok::Op(c) => c,
                _ => '+',
            };
            self.pos += 1;
            let rhs = self.term();
            v = self.combine(v, rhs, op);
        }
        v
    }

    fn term(&mut self) -> Q {
        let mut v = self.unary();
        while !self.failed && (self.peek_op('*') || self.peek_op('/') || self.peek_op('%')) {
            let op = match self.tokens[self.pos] {
                Tok::Op(c) => c,
                _ => '*',
            };
            self.pos += 1;
            let rhs = self.unary();
            v = self.combine(v, rhs, op);
        }
        v
    }

    fn unary(&mut self) -> Q {
        if self.peek_op('-') || self.peek_op('+') {
            let minus = self.peek_op('-');
            self.pos += 1;
            let v = self.unary();
            if minus {
                return Q {
                    n: -v.n,
                    u: v.u,
                    pct: v.pct,
                    text: None,
                };
            }
            return v;
        }
        self.power()
    }

    fn power(&mut self) -> Q {
        let base = self.atom();
        if !self.failed && self.peek_op('^') {
            self.pos += 1;
            let ex = self.unary();
            if base.u.is_some() || ex.u.is_some() {
                return self.fail();
            }
            return plain(js_pow(base.n, ex.n));
        }
        base
    }

    fn percent_follows(&self) -> i32 {
        if !self.peek_op('%') {
            return 0;
        }
        let after = self.tokens.get(self.pos + 1);
        if let Some(Tok::Id(w)) = after {
            if w == "of" || w == "off" || w == "on" {
                return 2;
            }
        }
        match after {
            None | Some(Tok::Close) => return 1,
            Some(Tok::Op(c)) if *c != '-' && *c != '+' => return 1,
            _ => {}
        }
        if let Some(Tok::Op(_)) = after {
            return match self.tokens.get(self.pos + 2) {
                Some(Tok::Num(_)) | Some(Tok::Open) => 0,
                _ => 1,
            };
        }
        0
    }

    fn atom(&mut self) -> Q {
        let Some(p) = self.tokens.get(self.pos).cloned() else {
            self.pos += 1;
            return self.fail();
        };
        self.pos += 1;
        match p {
            Tok::Num(n) => {
                let mut v = plain(n);
                if let Some(Tok::Id(word)) = self.peek().cloned() {
                    if !KEYWORDS.contains(&word.as_str())
                        && !OBJECT_NAMES.contains(&word.as_str())
                        && constant(&word).is_none()
                        && !is_function(&word)
                    {
                        if let Some(unit) = unit_of(&word) {
                            self.pos += 1;
                            v = Q {
                                n,
                                u: Some(unit),
                                pct: false,
                                text: None,
                            };
                        }
                    }
                }
                let pf = self.percent_follows();
                if pf == 2 {
                    self.pos += 1;
                    let word = match self.tokens.get(self.pos) {
                        Some(Tok::Id(w)) => w.clone(),
                        _ => String::new(),
                    };
                    self.pos += 1;
                    let base = self.unary();
                    self.meaningful = true;
                    return match word.as_str() {
                        "of" => Q {
                            n: v.n / 100.0 * base.n,
                            u: base.u,
                            pct: false,
                            text: None,
                        },
                        "off" => Q {
                            n: base.n * (1.0 - v.n / 100.0),
                            u: base.u,
                            pct: false,
                            text: None,
                        },
                        _ => Q {
                            n: base.n * (1.0 + v.n / 100.0),
                            u: base.u,
                            pct: false,
                            text: None,
                        },
                    };
                }
                if pf == 1 {
                    self.pos += 1;
                    return Q {
                        n: v.n,
                        u: None,
                        pct: true,
                        text: None,
                    };
                }
                v
            }
            Tok::Open => {
                let v = self.conv();
                if !matches!(self.peek(), Some(Tok::Close)) {
                    return self.fail();
                }
                self.pos += 1;
                v
            }
            Tok::Id(name) => {
                if let Some(c) = constant(&name) {
                    return plain(c);
                }
                if is_function(&name) {
                    let arg;
                    if self.peek_id("of") {
                        self.pos += 1;
                        arg = self.unary();
                    } else if matches!(self.peek(), Some(Tok::Open)) {
                        self.pos += 1;
                        arg = self.conv();
                        if !matches!(self.peek(), Some(Tok::Close)) {
                            return self.fail();
                        }
                        self.pos += 1;
                    } else {
                        return self.fail();
                    }
                    if arg.u.is_some() {
                        return self.fail();
                    }
                    self.meaningful = true;
                    return plain(function(&name, arg.n).unwrap_or(f64::NAN));
                }
                self.fail()
            }
            _ => self.fail(),
        }
    }
}

fn comma_decimal(text: &str) -> String {
    let chars: Vec<char> = text.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    while i < chars.len() {
        if i + 2 < chars.len()
            && chars[i].is_ascii_digit()
            && chars[i + 1] == '.'
            && chars[i + 2].is_ascii_digit()
        {
            out.push(chars[i]);
            out.push(',');
            out.push(chars[i + 2]);
            i += 3;
        } else {
            out.push(chars[i]);
            i += 1;
        }
    }
    out
}

fn finish(out: Outcome, input: &str, comma: bool) -> Value {
    let shown = if comma {
        comma_decimal(&out.value)
    } else {
        out.value.clone()
    };
    Value::Map(vec![
        ("value".into(), Value::Text(shown)),
        ("plain".into(), Value::Text(out.plain)),
        ("kind".into(), Value::Text(out.kind.to_string())),
        (
            "question".into(),
            Value::Text(input.trim_matches(|c: char| is_js_space(c)).to_string()),
        ),
    ])
}

pub fn evaluate(input: &str, now: f64, lang: &str, comma: bool) -> Option<Value> {
    let mut raw = input.trim_matches(is_js_space).to_string();
    if let Some(rest) = raw.strip_prefix('=') {
        raw = rest.trim_matches(is_js_space).to_string();
    }
    if raw.is_empty() {
        return None;
    }
    let lang = if lang == "ru" { "ru" } else { "en" };
    if let Some(done) = date_forms(&raw, now, lang) {
        return Some(finish(done, input, comma));
    }
    let lowered = raw
        .to_lowercase()
        .replace('×', "*")
        .replace('÷', "/")
        .replace(',', ".");
    let s = word_forms(&lowered);
    let (tokens, meaningful) = tokenize(&s)?;
    let mut parser = Parser {
        tokens,
        pos: 0,
        failed: false,
        ppi: 96.0,
        meaningful,
    };
    let r = parser.conv();
    if parser.failed || parser.pos != parser.tokens.len() || !r.n.is_finite() {
        return None;
    }
    if !parser.meaningful {
        return None;
    }
    let (text, kind) = match &r.text {
        Some(t) => (t.clone(), "duration"),
        None => (
            display(&r),
            if r.u.is_some() {
                "quantity"
            } else if r.pct {
                "percent"
            } else {
                "number"
            },
        ),
    };
    Some(finish(
        Outcome {
            value: text.clone(),
            plain: text,
            kind,
        },
        input,
        comma,
    ))
}

pub fn call(args: &[Value]) -> Value {
    let input = match args.first() {
        Some(Value::Text(t)) => t.clone(),
        Some(Value::Int(n)) => n.to_string(),
        Some(Value::Float(f)) => js_number_text(*f),
        _ => String::new(),
    };
    let options = args.get(1);
    let now = match options.and_then(|o| o.get("now")) {
        Some(Value::Int(n)) => *n as f64,
        Some(Value::Float(f)) => *f,
        _ => std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_millis() as f64)
            .unwrap_or(0.0),
    };
    let lang = options
        .and_then(|o| o.get("lang"))
        .and_then(Value::text)
        .unwrap_or("en")
        .to_string();
    let comma = options
        .and_then(|o| o.get("decimal"))
        .and_then(Value::text)
        .is_some_and(|d| d == ",");
    evaluate(&input, now, &lang, comma).unwrap_or(Value::Null)
}
