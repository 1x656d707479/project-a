use std::ffi::OsString;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{DirBuilderExt, OpenOptionsExt, PermissionsExt};
use std::path::PathBuf;

use crate::json::{parse, Value};
use crate::util::{find_program, has_program, last_line, run, run_stdin, Options, PLAIN};

const SOCKS_PORT: i64 = 10808;
const HTTP_PORT: i64 = 10809;
const SUBSCRIPTION_LIMIT: u64 = 1_048_576;
const MAX_LINKS: usize = 20;
const O_NONBLOCK: i32 = 0o4000;
const FINGERPRINTS: [&str; 10] = [
    "chrome",
    "firefox",
    "safari",
    "ios",
    "android",
    "edge",
    "360",
    "qq",
    "random",
    "randomized",
];

#[derive(Debug, Clone, PartialEq, Default)]
pub struct Profile {
    pub name: String,
    pub host: String,
    pub port: u16,
    pub id: String,
    pub encryption: String,
    pub flow: String,
    pub network: String,
    pub security: String,
    pub sni: String,
    pub fingerprint: String,
    pub public_key: String,
    pub short_id: String,
    pub spider_x: String,
    pub path: String,
    pub host_header: String,
    pub service_name: String,
    pub alpn: Vec<String>,
}

pub fn slug_ok(text: &str) -> bool {
    !text.is_empty()
        && text.len() <= 32
        && !text.starts_with('-')
        && text
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

pub fn slugify(text: &str) -> String {
    let mut out = String::new();
    for c in text.chars() {
        let c = c.to_ascii_lowercase();
        if c.is_ascii_alphanumeric() {
            out.push(c);
        } else if !out.ends_with('-') && !out.is_empty() {
            out.push('-');
        }
    }
    let trimmed = out.trim_end_matches('-');
    let cut: String = trimmed.chars().take(24).collect();
    let cut = cut.trim_end_matches('-').to_string();
    if cut.is_empty() {
        "profile".to_string()
    } else {
        cut
    }
}

fn uuid_ok(text: &str) -> bool {
    text.len() == 36
        && text.bytes().enumerate().all(|(i, b)| {
            if matches!(i, 8 | 13 | 18 | 23) {
                b == b'-'
            } else {
                b.is_ascii_hexdigit()
            }
        })
}

pub fn host_ok(host: &str) -> bool {
    if let Some(inner) = host.strip_prefix('[').and_then(|h| h.strip_suffix(']')) {
        return !inner.is_empty()
            && inner.len() <= 45
            && inner
                .bytes()
                .all(|b| b.is_ascii_hexdigit() || matches!(b, b':' | b'.'));
    }
    !host.is_empty()
        && host.len() <= 253
        && !host.starts_with('-')
        && host
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'.' | b'-'))
}

fn word_ok(text: &str, extra: &[u8], max: usize) -> bool {
    text.len() <= max
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || extra.contains(&b))
}

fn path_ok(text: &str) -> bool {
    text.len() <= 256
        && text.starts_with('/')
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"/-._~%!$&()*+,;=:@".contains(&b))
}

fn percent_decode(text: &str) -> Option<String> {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' {
            let pair = text.get(i + 1..i + 3)?;
            out.push(u8::from_str_radix(pair, 16).ok()?);
            i += 3;
        } else if bytes[i] == b'+' {
            out.push(b'+');
            i += 1;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8(out).ok()
}

fn split_host_port(text: &str) -> Option<(&str, u16)> {
    let (host, port) = if text.starts_with('[') {
        let end = text.find("]:")?;
        (&text[..=end], &text[end + 2..])
    } else {
        text.rsplit_once(':')?
    };
    let port: u16 = port.parse().ok()?;
    if port == 0 {
        return None;
    }
    Some((host, port))
}

pub fn parse_link(link: &str) -> Result<Profile, &'static str> {
    let rest = link.trim().strip_prefix("vless://").ok_or("unsupported")?;
    let (main, fragment) = rest.split_once('#').unwrap_or((rest, ""));
    let (account, query) = main.split_once('?').unwrap_or((main, ""));
    let (id, target) = account.split_once('@').ok_or("link")?;
    if !uuid_ok(id) {
        return Err("link");
    }
    let (host, port) = split_host_port(target.trim_end_matches('/')).ok_or("link")?;
    if !host_ok(host) {
        return Err("link");
    }
    let mut params: Vec<(String, String)> = Vec::new();
    for pair in query.split('&').filter(|p| !p.is_empty()) {
        let (key, value) = pair.split_once('=').unwrap_or((pair, ""));
        params.push((key.to_string(), percent_decode(value).ok_or("link")?));
    }
    let get = |key: &str| {
        params
            .iter()
            .find(|(k, _)| k == key)
            .map(|(_, v)| v.as_str())
            .unwrap_or("")
    };
    let mut profile = Profile {
        name: slugify(&percent_decode(fragment).unwrap_or_default()),
        host: host.to_string(),
        port,
        id: id.to_ascii_lowercase(),
        encryption: "none".into(),
        network: "tcp".into(),
        security: "none".into(),
        fingerprint: "chrome".into(),
        ..Profile::default()
    };
    let network = get("type");
    if !network.is_empty() {
        if !matches!(network, "tcp" | "ws" | "grpc") {
            return Err("unsupported");
        }
        profile.network = network.to_string();
    }
    if !matches!(get("headerType"), "" | "none") {
        return Err("unsupported");
    }
    let security = get("security");
    if !security.is_empty() {
        if !matches!(security, "none" | "tls" | "reality") {
            return Err("unsupported");
        }
        profile.security = security.to_string();
    }
    let encryption = get("encryption");
    if !encryption.is_empty() {
        if !word_ok(encryption, b"._-+/=", 3000) {
            return Err("link");
        }
        profile.encryption = encryption.to_string();
    }
    let flow = get("flow");
    if !matches!(flow, "" | "xtls-rprx-vision") {
        return Err("unsupported");
    }
    profile.flow = flow.to_string();
    let sni = get("sni");
    if !sni.is_empty() {
        if !host_ok(sni) {
            return Err("link");
        }
        profile.sni = sni.to_string();
    }
    let fp = get("fp");
    if FINGERPRINTS.contains(&fp) {
        profile.fingerprint = fp.to_string();
    }
    let alpn = get("alpn");
    if !alpn.is_empty() {
        for item in alpn.split(',') {
            if item.is_empty() || !word_ok(item, b"/.-", 32) {
                return Err("link");
            }
            profile.alpn.push(item.to_string());
        }
    }
    if profile.security == "reality" {
        let key = get("pbk");
        let short = get("sid");
        let spider = get("spx");
        if key.is_empty() || !word_ok(key, b"_-", 100) || profile.sni.is_empty() {
            return Err("incomplete");
        }
        if !short.bytes().all(|b| b.is_ascii_hexdigit()) || short.len() > 16 {
            return Err("link");
        }
        if !spider.is_empty() && !path_ok(spider) {
            return Err("link");
        }
        profile.public_key = key.to_string();
        profile.short_id = short.to_string();
        profile.spider_x = spider.to_string();
    }
    match profile.network.as_str() {
        "ws" => {
            let path = get("path");
            profile.path = if path.is_empty() {
                "/".into()
            } else {
                path.to_string()
            };
            if !path_ok(&profile.path) {
                return Err("link");
            }
            let header = get("host");
            if !header.is_empty() {
                if !host_ok(header) {
                    return Err("link");
                }
                profile.host_header = header.to_string();
            }
        }
        "grpc" => {
            let service = get("serviceName");
            if !word_ok(service, b"._-/", 128) {
                return Err("link");
            }
            profile.service_name = service.to_string();
        }
        _ => {}
    }
    Ok(profile)
}

fn text(value: &str) -> Value {
    Value::Text(value.to_string())
}

fn map(items: Vec<(&str, Value)>) -> Value {
    Value::Map(items.into_iter().map(|(k, v)| (k.to_string(), v)).collect())
}

fn quiet_log() -> Value {
    map(vec![
        ("loglevel", text("warning")),
        ("access", text("none")),
        ("dnsLog", Value::Bool(false)),
    ])
}

fn local_inbounds() -> Value {
    Value::List(vec![
        map(vec![
            ("tag", text("socks")),
            ("listen", text("127.0.0.1")),
            ("port", Value::Int(SOCKS_PORT)),
            ("protocol", text("socks")),
            ("settings", map(vec![("udp", Value::Bool(true))])),
        ]),
        map(vec![
            ("tag", text("http")),
            ("listen", text("127.0.0.1")),
            ("port", Value::Int(HTTP_PORT)),
            ("protocol", text("http")),
        ]),
    ])
}

pub fn confined(config: &Value) -> Value {
    let Value::Map(items) = config else {
        return config.clone();
    };
    let mut kept: Vec<(String, Value)> = items
        .iter()
        .filter(|(k, _)| !matches!(k.as_str(), "log" | "inbounds" | "api"))
        .cloned()
        .collect();
    kept.push(("log".to_string(), quiet_log()));
    kept.push(("inbounds".to_string(), local_inbounds()));
    Value::Map(kept)
}

pub fn build_config(profile: &Profile) -> Value {
    let mut user = vec![
        ("id", text(&profile.id)),
        ("encryption", text(&profile.encryption)),
        ("level", Value::Int(0)),
    ];
    if !profile.flow.is_empty() {
        user.push(("flow", text(&profile.flow)));
    }
    let mut stream = vec![
        ("network", text(&profile.network)),
        ("security", text(&profile.security)),
    ];
    if profile.security == "reality" {
        stream.push((
            "realitySettings",
            map(vec![
                ("serverName", text(&profile.sni)),
                ("fingerprint", text(&profile.fingerprint)),
                ("publicKey", text(&profile.public_key)),
                ("shortId", text(&profile.short_id)),
                ("spiderX", text(&profile.spider_x)),
            ]),
        ));
    }
    if profile.security == "tls" {
        let mut tls = vec![("fingerprint", text(&profile.fingerprint))];
        if !profile.sni.is_empty() {
            tls.push(("serverName", text(&profile.sni)));
        }
        if !profile.alpn.is_empty() {
            tls.push((
                "alpn",
                Value::List(profile.alpn.iter().map(|a| text(a)).collect()),
            ));
        }
        stream.push(("tlsSettings", map(tls)));
    }
    if profile.network == "ws" {
        let mut ws = vec![("path", text(&profile.path))];
        if !profile.host_header.is_empty() {
            ws.push(("headers", map(vec![("Host", text(&profile.host_header))])));
        }
        stream.push(("wsSettings", map(ws)));
    }
    if profile.network == "grpc" {
        stream.push((
            "grpcSettings",
            map(vec![("serviceName", text(&profile.service_name))]),
        ));
    }
    map(vec![
        ("log", quiet_log()),
        ("inbounds", local_inbounds()),
        (
            "outbounds",
            Value::List(vec![
                map(vec![
                    ("tag", text("proxy")),
                    ("protocol", text("vless")),
                    (
                        "settings",
                        map(vec![(
                            "vnext",
                            Value::List(vec![map(vec![
                                ("address", text(&profile.host)),
                                ("port", Value::Int(profile.port as i64)),
                                ("users", Value::List(vec![map(user)])),
                            ])]),
                        )]),
                    ),
                    ("streamSettings", map(stream)),
                ]),
                map(vec![("tag", text("direct")), ("protocol", text("freedom"))]),
            ]),
        ),
    ])
}

fn dig<'a>(value: &'a Value, path: &[&str]) -> Option<&'a Value> {
    let mut at = value;
    for key in path {
        at = at.get(key)?;
    }
    Some(at)
}

fn string_at(value: &Value, path: &[&str]) -> String {
    dig(value, path)
        .and_then(Value::text)
        .unwrap_or("")
        .to_string()
}

fn first_text(value: Option<&Value>) -> String {
    match value {
        Some(Value::List(items)) => items
            .iter()
            .filter_map(Value::text)
            .find(|t| !t.is_empty())
            .unwrap_or("")
            .to_string(),
        _ => String::new(),
    }
}

pub fn kind_of(text: &str) -> &'static str {
    let trimmed = text.trim_start();
    if trimmed
        .lines()
        .any(|l| l.trim_start().starts_with("vless://"))
    {
        return "xray";
    }
    if !(trimmed.starts_with('{') || trimmed.starts_with('[')) {
        return "unknown";
    }
    let Some(value) = parse(trimmed) else {
        return "unknown";
    };
    let first = match &value {
        Value::List(items) => items.first(),
        other => Some(other),
    };
    let Some(first) = first else {
        return "unknown";
    };
    if first.get("outbounds").is_some() {
        return "xray";
    }
    if first.get("protocol").is_some()
        && first.get("streamSettings").is_some()
        && first.get("port").is_some()
    {
        return "panel-server";
    }
    let client = first.get("client").unwrap_or(first);
    if client.get("id").and_then(Value::text).is_some() && client.get("subId").is_some() {
        return "panel-clients";
    }
    "unknown"
}

pub fn from_panel(server: &Value, clients: &Value) -> Result<Profile, &'static str> {
    if string_at(server, &["protocol"]) != "vless" {
        return Err("unsupported");
    }
    let stream = server.get("streamSettings").ok_or("incomplete")?;
    if string_at(stream, &["security"]) != "reality" {
        return Err("unsupported");
    }
    let network = {
        let n = string_at(stream, &["network"]);
        if n.is_empty() {
            "tcp".to_string()
        } else {
            n
        }
    };
    if network != "tcp" {
        return Err("unsupported");
    }
    let host = {
        let share = string_at(server, &["shareAddr"]);
        if share.is_empty() {
            string_at(server, &["listen"])
        } else {
            share
        }
    };
    let port = server.get("port").and_then(Value::int).unwrap_or(0);
    let settings = dig(stream, &["realitySettings", "settings"]);
    let reality = stream.get("realitySettings");
    let key = settings
        .map(|s| string_at(s, &["publicKey"]))
        .unwrap_or_default();
    let sni = {
        let own = settings
            .map(|s| string_at(s, &["serverName"]))
            .unwrap_or_default();
        if own.is_empty() {
            first_text(reality.and_then(|r| r.get("serverNames")))
        } else {
            own
        }
    };
    let list: Vec<&Value> = match clients {
        Value::List(items) => items.iter().collect(),
        other => vec![other],
    };
    let server_id = server.get("id").and_then(Value::int);
    let chosen = list.into_iter().find_map(|item| {
        let client = item.get("client").unwrap_or(item);
        let enabled = !matches!(client.get("enable"), Some(Value::Bool(false)));
        let linked = match (item.get("inboundIds"), server_id) {
            (Some(Value::List(ids)), Some(id)) => ids.iter().any(|v| v.int() == Some(id)),
            _ => true,
        };
        if enabled && linked && client.get("id").and_then(Value::text).is_some() {
            Some(client)
        } else {
            None
        }
    });
    let client = chosen.ok_or("noclient")?;
    let id = string_at(client, &["id"]);
    let encryption = {
        let e = string_at(server, &["settings", "encryption"]);
        if e.is_empty() {
            "none".to_string()
        } else {
            e
        }
    };
    let fingerprint = {
        let f = settings
            .map(|s| string_at(s, &["fingerprint"]))
            .unwrap_or_default();
        if FINGERPRINTS.contains(&f.as_str()) {
            f
        } else {
            "chrome".to_string()
        }
    };
    let profile = Profile {
        name: slugify(&string_at(server, &["remark"])),
        host,
        port: u16::try_from(port).map_err(|_| "incomplete")?,
        id: id.to_ascii_lowercase(),
        encryption,
        flow: string_at(client, &["flow"]),
        network,
        security: "reality".into(),
        sni,
        fingerprint,
        public_key: key,
        short_id: first_text(reality.and_then(|r| r.get("shortIds"))),
        spider_x: settings
            .map(|s| string_at(s, &["spiderX"]))
            .unwrap_or_default(),
        ..Profile::default()
    };
    if profile.port == 0
        || !uuid_ok(&profile.id)
        || !host_ok(&profile.host)
        || !host_ok(&profile.sni)
        || profile.public_key.is_empty()
        || !word_ok(&profile.public_key, b"_-", 100)
        || !word_ok(&profile.encryption, b"._-+/=", 3000)
        || !matches!(profile.flow.as_str(), "" | "xtls-rprx-vision")
        || profile.short_id.len() > 16
        || !profile.short_id.bytes().all(|b| b.is_ascii_hexdigit())
        || (!profile.spider_x.is_empty() && !path_ok(&profile.spider_x))
    {
        return Err("incomplete");
    }
    Ok(profile)
}

pub fn unbase64(text: &str) -> Option<Vec<u8>> {
    let mut bits: u32 = 0;
    let mut count = 0;
    let mut out = Vec::new();
    for b in text.bytes() {
        let v = match b {
            b'A'..=b'Z' => b - b'A',
            b'a'..=b'z' => b - b'a' + 26,
            b'0'..=b'9' => b - b'0' + 52,
            b'+' | b'-' => 62,
            b'/' | b'_' => 63,
            b'=' | b' ' | b'\n' | b'\r' | b'\t' => continue,
            _ => return None,
        };
        bits = (bits << 6) | v as u32;
        count += 6;
        if count >= 8 {
            count -= 8;
            out.push((bits >> count) as u8);
            bits &= (1 << count) - 1;
        }
    }
    Some(out)
}

pub fn links_of(body: &str) -> Vec<String> {
    let direct: Vec<String> = body
        .lines()
        .map(|l| l.trim().to_string())
        .filter(|l| l.contains("://"))
        .collect();
    if !direct.is_empty() {
        return direct;
    }
    unbase64(body)
        .and_then(|bytes| String::from_utf8(bytes).ok())
        .map(|decoded| {
            decoded
                .lines()
                .map(|l| l.trim().to_string())
                .filter(|l| l.contains("://"))
                .collect()
        })
        .unwrap_or_default()
}

pub fn url_ok(url: &str) -> bool {
    (url.starts_with("http://") || url.starts_with("https://"))
        && url.len() <= 2000
        && url
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"-._~:/?#[]@!$&()*+,;=%".contains(&b))
}

fn fetch(url: &str) -> Result<String, &'static str> {
    if !url_ok(url) {
        return Err("url");
    }
    let config = format!(
        "url = \"{url}\"\ngloboff\nsilent\nshow-error\nfail\nmax-time = 20\nmax-filesize = {SUBSCRIPTION_LIMIT}\nproto = \"=http,https\"\n"
    );
    let options = Options {
        timeout: Some(25),
        merge: false,
        env: &[],
    };
    let done = run_stdin(
        "curl",
        &["-q", "-K", "-"],
        &options,
        Some(config.as_bytes()),
    )
    .ok_or("fetch")?;
    if done.code != Some(0) {
        return Err("fetch");
    }
    Ok(done.text)
}

fn store_dir() -> PathBuf {
    let base = std::env::var("XDG_STATE_HOME")
        .ok()
        .filter(|p| p.starts_with('/'))
        .unwrap_or_else(|| format!("{}/.local/state", std::env::var("HOME").unwrap_or_default()));
    PathBuf::from(base).join("project-a").join("xray")
}

fn profile_path(slug: &str) -> PathBuf {
    store_dir().join(format!("{slug}.json"))
}

fn write_private(path: &PathBuf, body: &str) -> bool {
    let Some(dir) = path.parent() else {
        return false;
    };
    if fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(dir)
        .is_err()
        || fs::set_permissions(dir, fs::Permissions::from_mode(0o700)).is_err()
    {
        return false;
    }
    let temp = dir.join(format!(".{}.tmp", std::process::id()));
    let _ = fs::remove_file(&temp);
    let written = fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&temp)
        .and_then(|mut f| f.write_all(body.as_bytes()));
    if written.is_err() || fs::rename(&temp, path).is_err() {
        let _ = fs::remove_file(&temp);
        return false;
    }
    true
}

fn free_slug(base: &str) -> String {
    let mut slug = base.to_string();
    let mut n = 2;
    while profile_path(&slug).exists() {
        let tail = format!("-{n}");
        let head: String = base.chars().take(32 - tail.len()).collect();
        slug = format!("{head}{tail}");
        n += 1;
    }
    slug
}

fn save_profile(profile: &Profile) -> Option<String> {
    let slug = free_slug(&profile.name);
    let body = build_config(profile).compact_sorted();
    if write_private(&profile_path(&slug), &body) {
        Some(slug)
    } else {
        None
    }
}

fn save_config(base: &str, config: &Value) -> Option<String> {
    let slug = free_slug(&slugify(base));
    if write_private(&profile_path(&slug), &config.compact_sorted()) {
        Some(slug)
    } else {
        None
    }
}

fn read_limited(path: &str) -> Option<String> {
    let file = fs::OpenOptions::new()
        .read(true)
        .custom_flags(O_NONBLOCK)
        .open(path)
        .ok()?;
    let meta = file.metadata().ok()?;
    if !meta.is_file() || meta.len() > SUBSCRIPTION_LIMIT {
        return None;
    }
    let mut text = String::new();
    file.take(SUBSCRIPTION_LIMIT)
        .read_to_string(&mut text)
        .ok()?;
    Some(text)
}

fn import_links(links: &[String], out: &mut dyn Write) -> i32 {
    if links.len() > MAX_LINKS {
        let _ = writeln!(out, "error toomany");
        return 2;
    }
    let mut names = Vec::new();
    let mut reason = "unsupported";
    for link in links {
        match parse_link(link) {
            Ok(profile) => match save_profile(&profile) {
                Some(slug) => names.push(slug),
                None => reason = "write",
            },
            Err(why) => {
                if why != "unsupported" || names.is_empty() {
                    reason = why;
                }
            }
        }
    }
    if names.is_empty() {
        let _ = writeln!(out, "error {reason}");
        return 2;
    }
    let _ = writeln!(out, "ok {}", names.join(" "));
    0
}

fn import_text(body: &str, out: &mut dyn Write) -> i32 {
    let links = links_of(body);
    if links.is_empty() {
        let _ = writeln!(out, "error unsupported");
        return 2;
    }
    import_links(&links, out)
}

fn unit_name(slug: &str) -> String {
    format!("project-a-xray-{slug}")
}

fn is_active(slug: &str) -> bool {
    run(
        "systemctl",
        &["--user", "is-active", "--quiet", &unit_name(slug)],
        &PLAIN,
    )
    .and_then(|f| f.code)
        == Some(0)
}

fn slugs() -> Vec<String> {
    let mut found: Vec<String> = fs::read_dir(store_dir())
        .map(|dir| {
            dir.filter_map(|e| e.ok())
                .filter_map(|e| {
                    let name = e.file_name().to_string_lossy().into_owned();
                    let stem = name.strip_suffix(".json")?.to_string();
                    if slug_ok(&stem) {
                        Some(stem)
                    } else {
                        None
                    }
                })
                .collect()
        })
        .unwrap_or_default();
    found.sort();
    found
}

fn stop(slug: &str) {
    let _ = run("systemctl", &["--user", "stop", &unit_name(slug)], &PLAIN);
}

fn server_of(slug: &str) -> (String, i64) {
    let Some(config) = read_limited(&profile_path(slug).to_string_lossy()).and_then(|t| parse(&t))
    else {
        return (String::new(), 0);
    };
    let node = dig(&config, &["outbounds"]).and_then(|o| match o {
        Value::List(items) => items.first(),
        _ => None,
    });
    let vnext = node
        .and_then(|n| dig(n, &["settings", "vnext"]))
        .and_then(|v| match v {
            Value::List(items) => items.first(),
            _ => None,
        });
    match vnext {
        Some(v) => {
            let address = string_at(v, &["address"]);
            let shown = if address.chars().any(|c| c.is_control() || c == '|') {
                String::new()
            } else {
                address
            };
            (shown, v.get("port").and_then(Value::int).unwrap_or(0))
        }
        None => (String::new(), 0),
    }
}

pub fn run_command(args: &[OsString], input: &mut dyn Read, out: &mut dyn Write) -> i32 {
    let text: Vec<String> = args
        .iter()
        .map(|a| a.to_string_lossy().into_owned())
        .collect();
    let arg = |i: usize| text.get(i).cloned().unwrap_or_default();
    match arg(0).as_str() {
        "import-link" => {
            let mut raw = Vec::new();
            let _ = input.take(SUBSCRIPTION_LIMIT).read_to_end(&mut raw);
            let given = String::from_utf8_lossy(&raw).trim().to_string();
            if given.starts_with("http://") || given.starts_with("https://") {
                return match fetch(&given) {
                    Ok(body) => import_text(&body, out),
                    Err(why) => {
                        let _ = writeln!(out, "error {why}");
                        2
                    }
                };
            }
            import_text(&given, out)
        }
        "import-file" => {
            let path = arg(1);
            if !path.starts_with('/') {
                let _ = writeln!(out, "error file");
                return 2;
            }
            let Some(body) = read_limited(&path) else {
                let _ = writeln!(out, "error file");
                return 2;
            };
            if body.trim_start().starts_with('{') {
                let Some(config) = parse(body.trim()) else {
                    let _ = writeln!(out, "error file");
                    return 2;
                };
                if config.get("outbounds").is_none() {
                    let _ = writeln!(out, "error unsupported");
                    return 2;
                }
                let stem = std::path::Path::new(&path)
                    .file_stem()
                    .map(|s| s.to_string_lossy().into_owned())
                    .unwrap_or_default();
                return match save_config(&stem, &confined(&config)) {
                    Some(slug) => {
                        let _ = writeln!(out, "ok {slug}");
                        0
                    }
                    None => {
                        let _ = writeln!(out, "error write");
                        2
                    }
                };
            }
            import_text(&body, out)
        }
        "import-panel" => {
            let (first, second) = (arg(1), arg(2));
            let (Some(a), Some(b)) = (read_limited(&first), read_limited(&second)) else {
                let _ = writeln!(out, "error file");
                return 2;
            };
            let (Some(a), Some(b)) = (parse(a.trim()), parse(b.trim())) else {
                let _ = writeln!(out, "error file");
                return 2;
            };
            let (server, clients) = if a.get("streamSettings").is_some() {
                (a, b)
            } else {
                (b, a)
            };
            match from_panel(&server, &clients).and_then(|p| save_profile(&p).ok_or("write")) {
                Ok(slug) => {
                    let _ = writeln!(out, "ok {slug}");
                    0
                }
                Err(why) => {
                    let _ = writeln!(out, "error {why}");
                    2
                }
            }
        }
        "import-qr" => {
            let image = arg(1);
            if !image.starts_with('/') || !has_program("zbarimg") {
                let _ = writeln!(
                    out,
                    "error {}",
                    if has_program("zbarimg") {
                        "file"
                    } else {
                        "noqr"
                    }
                );
                return 2;
            }
            let options = Options {
                timeout: Some(20),
                merge: false,
                env: &[],
            };
            let decoded = run("zbarimg", &["--quiet", "--raw", "--", &image], &options)
                .filter(|f| f.code == Some(0))
                .map(|f| f.text.trim().to_string())
                .unwrap_or_default();
            if decoded.is_empty() {
                let _ = writeln!(out, "error qr");
                return 2;
            }
            let first = decoded.lines().next().unwrap_or("").trim().to_string();
            if first.starts_with("http://") || first.starts_with("https://") {
                return match fetch(&first) {
                    Ok(body) => import_text(&body, out),
                    Err(why) => {
                        let _ = writeln!(out, "error {why}");
                        2
                    }
                };
            }
            import_text(&decoded, out)
        }
        "list" => {
            for slug in slugs() {
                let (host, port) = server_of(&slug);
                let state = if is_active(&slug) {
                    "active"
                } else {
                    "inactive"
                };
                let _ = writeln!(out, "{slug}|{state}|{host}|{port}");
            }
            0
        }
        "up" => {
            let slug = arg(1);
            if !slug_ok(&slug) || !profile_path(&slug).is_file() {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let Some(program) = find_program("xray") else {
                let _ = writeln!(out, "error noxray");
                return 3;
            };
            if !has_program("systemd-run") {
                let _ = writeln!(out, "error nosystemd");
                return 3;
            }
            for other in slugs() {
                if other != slug && is_active(&other) {
                    stop(&other);
                }
            }
            stop(&slug);
            let unit = format!("--unit={}", unit_name(&slug));
            let program = program.to_string_lossy().into_owned();
            let config = profile_path(&slug).to_string_lossy().into_owned();
            let started = run(
                "systemd-run",
                &[
                    "--user",
                    &unit,
                    "--collect",
                    "--quiet",
                    "--property=NoNewPrivileges=yes",
                    "--",
                    &program,
                    "run",
                    "-c",
                    &config,
                ],
                &PLAIN,
            )
            .and_then(|f| f.code)
                == Some(0);
            if !started {
                let _ = writeln!(out, "error start");
                return 2;
            }
            std::thread::sleep(std::time::Duration::from_millis(700));
            if is_active(&slug) {
                let _ = writeln!(out, "ok");
                0
            } else {
                let _ = writeln!(out, "error start");
                2
            }
        }
        "down" => {
            let slug = arg(1);
            if !slug_ok(&slug) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            stop(&slug);
            let _ = writeln!(out, "ok");
            0
        }
        "remove" => {
            let slug = arg(1);
            if !slug_ok(&slug) {
                let _ = writeln!(out, "error name");
                return 2;
            }
            stop(&slug);
            let _ = fs::remove_file(profile_path(&slug));
            let _ = writeln!(out, "ok");
            0
        }
        "test" => {
            let slug = arg(1);
            if !slug_ok(&slug) || !profile_path(&slug).is_file() {
                let _ = writeln!(out, "error name");
                return 2;
            }
            let Some(program) = find_program("xray") else {
                let _ = writeln!(out, "error noxray");
                return 3;
            };
            let program = program.to_string_lossy().into_owned();
            let config = profile_path(&slug).to_string_lossy().into_owned();
            let options = Options {
                timeout: Some(15),
                merge: true,
                env: &[],
            };
            match run(&program, &["run", "-test", "-c", &config], &options) {
                Some(done) if done.code == Some(0) => {
                    let _ = writeln!(out, "ok");
                    0
                }
                Some(done) => {
                    let line: String = last_line(&done.text).chars().take(160).collect();
                    let _ = writeln!(out, "error config {line}");
                    2
                }
                None => {
                    let _ = writeln!(out, "error config");
                    2
                }
            }
        }
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
