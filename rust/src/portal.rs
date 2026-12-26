use std::collections::HashMap;
use std::ffi::OsString;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::time::{Duration, Instant};

use crate::dbus::{
    dict_get, entry, session_address, Conn, Msg, Val, CALL, ERROR, NO_REPLY, RETURN,
};
use crate::files_op::{base_name, dir_name};
use crate::files_register::{percent_decode, replace_file};
use crate::json::{self, Value};
use crate::util::{has_program, run, Options};

const PORTAL_NAME: &str = "org.freedesktop.impl.portal.desktop.projecta";
const FILEMANAGER_NAME: &str = "org.freedesktop.FileManager1";
const PORTAL_PATH: &str = "/org/freedesktop/portal/desktop";
const FILEMANAGER_PATH: &str = "/org/freedesktop/FileManager1";
const CHOOSER_IFACE: &str = "org.freedesktop.impl.portal.FileChooser";
const REQUEST_IFACE: &str = "org.freedesktop.impl.portal.Request";
const FILEMANAGER_IFACE: &str = "org.freedesktop.FileManager1";

const CHOOSER_XML: &str = "<!DOCTYPE node PUBLIC \"-//freedesktop//DTD D-BUS Object Introspection 1.0//EN\" \"http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd\">\n<node>\n  <interface name='org.freedesktop.impl.portal.FileChooser'>\n    <method name='OpenFile'>\n      <arg type='o' name='handle' direction='in'/>\n      <arg type='s' name='app_id' direction='in'/>\n      <arg type='s' name='parent_window' direction='in'/>\n      <arg type='s' name='title' direction='in'/>\n      <arg type='a{sv}' name='options' direction='in'/>\n      <arg type='u' name='response' direction='out'/>\n      <arg type='a{sv}' name='results' direction='out'/>\n    </method>\n    <method name='SaveFile'>\n      <arg type='o' name='handle' direction='in'/>\n      <arg type='s' name='app_id' direction='in'/>\n      <arg type='s' name='parent_window' direction='in'/>\n      <arg type='s' name='title' direction='in'/>\n      <arg type='a{sv}' name='options' direction='in'/>\n      <arg type='u' name='response' direction='out'/>\n      <arg type='a{sv}' name='results' direction='out'/>\n    </method>\n    <method name='SaveFiles'>\n      <arg type='o' name='handle' direction='in'/>\n      <arg type='s' name='app_id' direction='in'/>\n      <arg type='s' name='parent_window' direction='in'/>\n      <arg type='s' name='title' direction='in'/>\n      <arg type='a{sv}' name='options' direction='in'/>\n      <arg type='u' name='response' direction='out'/>\n      <arg type='a{sv}' name='results' direction='out'/>\n    </method>\n    <property name='version' type='u' access='read'/>\n  </interface>\n</node>\n";
const REQUEST_XML: &str = "<node>\n  <interface name='org.freedesktop.impl.portal.Request'>\n    <method name='Close'/>\n  </interface>\n</node>\n";
const MAX_PENDING: usize = 32;
const MAX_URIS: usize = 16;
const PENDING_LIFE: Duration = Duration::from_secs(600);
const FORWARD_LIFE: Duration = Duration::from_secs(120);
const FILEMANAGER_XML: &str = "<node>\n  <interface name='org.freedesktop.FileManager1'>\n    <method name='ShowFolders'>\n      <arg type='as' name='URIs' direction='in'/>\n      <arg type='s' name='StartupId' direction='in'/>\n    </method>\n    <method name='ShowItems'>\n      <arg type='as' name='URIs' direction='in'/>\n      <arg type='s' name='StartupId' direction='in'/>\n    </method>\n    <method name='ShowItemProperties'>\n      <arg type='as' name='URIs' direction='in'/>\n      <arg type='s' name='StartupId' direction='in'/>\n    </method>\n  </interface>\n</node>\n";

const MIME_PATTERNS: [(&str, &[&str]); 6] = [
    (
        "image/*",
        &[
            "*.png", "*.jpg", "*.jpeg", "*.gif", "*.webp", "*.bmp", "*.svg", "*.avif", "*.tiff",
        ],
    ),
    (
        "video/*",
        &["*.mp4", "*.mkv", "*.webm", "*.mov", "*.avi", "*.m4v"],
    ),
    (
        "audio/*",
        &["*.mp3", "*.flac", "*.ogg", "*.wav", "*.opus", "*.m4a"],
    ),
    ("text/plain", &["*.txt"]),
    ("application/pdf", &["*.pdf"]),
    ("application/zip", &["*.zip"]),
];

pub fn uri_for(path: &str) -> String {
    let mut out = String::from("file://");
    for b in path.bytes() {
        if b.is_ascii_alphanumeric() || matches!(b, b'/' | b'_' | b'.' | b'-' | b'~') {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

pub fn path_for(uri: &str) -> String {
    let Some(rest) = uri.strip_prefix("file://") else {
        return String::new();
    };
    let rest = rest
        .strip_prefix("localhost")
        .filter(|r| r.starts_with('/'))
        .unwrap_or(rest);
    percent_decode(rest)
}

pub fn decode_path(value: Option<&Val>) -> String {
    let Some(value) = value else {
        return String::new();
    };
    match value.unwrap_variant() {
        Val::Array(_, items) => {
            let mut bytes: Vec<u8> = items
                .iter()
                .filter_map(|v| if let Val::Byte(b) = v { Some(*b) } else { None })
                .collect();
            while bytes.last() == Some(&0) {
                bytes.pop();
            }
            String::from_utf8_lossy(&bytes).into_owned()
        }
        Val::Str(s) | Val::Path(s) => s.clone(),
        _ => String::new(),
    }
}

fn filters_json(raw: Option<&Val>) -> Vec<Value> {
    let mut out = Vec::new();
    let Some(raw) = raw else {
        return out;
    };
    for filter in raw.items() {
        let parts = filter.items();
        let name = parts.first().and_then(Val::text).unwrap_or("").to_string();
        let mut patterns = Vec::new();
        if let Some(specs) = parts.get(1) {
            for spec in specs.items() {
                let pair = spec.items();
                let kind = match pair.first() {
                    Some(Val::U32(k)) => *k,
                    _ => 1,
                };
                let text = pair.get(1).and_then(Val::text).unwrap_or("");
                if kind == 0 {
                    patterns.push(Value::Text(text.to_string()));
                } else if let Some((_, list)) = MIME_PATTERNS.iter().find(|(m, _)| *m == text) {
                    for p in *list {
                        patterns.push(Value::Text((*p).to_string()));
                    }
                }
            }
        }
        out.push(Value::Map(vec![
            ("name".into(), Value::Text(name)),
            ("patterns".into(), Value::List(patterns)),
        ]));
    }
    out
}

pub fn build_request(
    method: &str,
    request_id: &str,
    title: &str,
    options: &[Val],
) -> Option<String> {
    let mode = match method {
        "OpenFile" => "open",
        "SaveFile" => "save",
        "SaveFiles" => "saveFiles",
        _ => return None,
    };
    let filters = filters_json(dict_get(options, "filters"));
    let mut index = 0i64;
    if let Some(current) = dict_get(options, "current_filter") {
        let wanted = current
            .items()
            .first()
            .and_then(Val::text)
            .map(str::to_string);
        if let Some(wanted) = wanted {
            for (i, f) in filters.iter().enumerate() {
                if f.get("name").and_then(Value::text) == Some(wanted.as_str()) {
                    index = i as i64;
                    break;
                }
            }
        }
    }
    let mut folder = decode_path(dict_get(options, "current_folder"));
    let mut name = dict_get(options, "current_name")
        .and_then(Val::text)
        .unwrap_or("")
        .to_string();
    let current_file = decode_path(dict_get(options, "current_file"));
    if !current_file.is_empty() {
        if folder.is_empty() {
            folder = String::from_utf8_lossy(&dir_name(current_file.as_bytes())).into_owned();
        }
        if name.is_empty() {
            name = String::from_utf8_lossy(base_name(current_file.as_bytes())).into_owned();
        }
    }
    let names: Vec<Value> = if mode == "saveFiles" {
        dict_get(options, "files")
            .map(|f| {
                f.items()
                    .iter()
                    .map(|n| Value::Text(decode_path(Some(n))))
                    .collect()
            })
            .unwrap_or_default()
    } else {
        Vec::new()
    };
    let flag = |key: &str| dict_get(options, key).and_then(Val::flag).unwrap_or(false);
    let label = dict_get(options, "accept_label")
        .and_then(Val::text)
        .unwrap_or("")
        .replace('_', "");
    let value = Value::Map(vec![
        ("id".into(), Value::Text(request_id.to_string())),
        ("mode".into(), Value::Text(mode.to_string())),
        ("title".into(), Value::Text(title.to_string())),
        ("acceptLabel".into(), Value::Text(label)),
        ("multiple".into(), Value::Bool(flag("multiple"))),
        ("directory".into(), Value::Bool(flag("directory"))),
        ("filters".into(), Value::List(filters)),
        ("filterIndex".into(), Value::Int(index)),
        ("folder".into(), Value::Text(folder)),
        ("name".into(), Value::Text(name)),
        ("names".into(), Value::List(names)),
    ]);
    Some(value.compact_sorted())
}

fn log(text: &str) {
    let _ = writeln!(std::io::stderr(), "project-a portal: {text}");
}

fn random_id() -> Option<String> {
    let mut raw = [0u8; 16];
    fs::File::open("/dev/urandom")
        .ok()?
        .read_exact(&mut raw)
        .ok()?;
    Some(raw.iter().map(|b| format!("{b:02x}")).collect())
}

struct Pending {
    id: String,
    handle: String,
    call: Msg,
    started: Instant,
    acked: bool,
}

struct Backend {
    conn: Conn,
    pending: Vec<Pending>,
    forwards: HashMap<u32, (Option<String>, u32, Instant)>,
    children: Vec<Child>,
    shell_dir: String,
    qs: String,
    spool: PathBuf,
    gtk_name: String,
    ack_timeout: Duration,
    filemanager: bool,
}

fn env_or(key: &str, fallback: &str) -> String {
    match std::env::var(key) {
        Ok(v) if !v.is_empty() => v,
        _ => fallback.to_string(),
    }
}

impl Backend {
    fn answer(&mut self, call: &Msg, mut msg: Msg) {
        if call.flags & NO_REPLY != 0 {
            return;
        }
        if self.conn.send(&mut msg).is_err() {
            log("cannot send a reply");
        }
    }

    fn error(&mut self, call: &Msg, name: &str, text: &str) {
        let msg = Msg::error_to(call, name, text);
        self.answer(call, msg);
    }

    fn spool_file(&self, id: &str, suffix: &str) -> PathBuf {
        self.spool.join(format!("{id}{suffix}"))
    }

    fn cleanup(&self, id: &str) {
        for suffix in [".ack", ".result"] {
            let _ = fs::remove_file(self.spool_file(id, suffix));
        }
    }

    fn spool_ready(&self) -> bool {
        use std::os::unix::fs::{MetadataExt, PermissionsExt};
        let _ = fs::DirBuilder::new()
            .recursive(true)
            .mode(0o700)
            .create(&self.spool);
        let Ok(meta) = fs::symlink_metadata(&self.spool) else {
            return false;
        };
        if !meta.is_dir() || meta.uid() != crate::dbus::current_uid() {
            return false;
        }
        if meta.permissions().mode() & 0o077 != 0 {
            let _ = fs::set_permissions(&self.spool, fs::Permissions::from_mode(0o700));
        }
        true
    }

    fn call_shell(&self, args: &[&str]) -> bool {
        let mut list = vec!["-p", self.shell_dir.as_str(), "ipc", "call", "files"];
        list.extend_from_slice(args);
        let options = Options {
            timeout: Some(8),
            merge: false,
            env: &[],
        };
        run(&self.qs, &list, &options).is_some_and(|d| d.code == Some(0))
    }

    fn forward_to_gtk(&mut self, call: &Msg) {
        let member = call.member.clone().unwrap_or_default();
        let mut msg = Msg {
            kind: CALL,
            dest: Some(self.gtk_name.clone()),
            path: Some(PORTAL_PATH.into()),
            iface: Some(CHOOSER_IFACE.into()),
            member: Some(member),
            sig: call.sig.clone(),
            body: call.body.clone(),
            ..Msg::default()
        };
        match self.conn.send(&mut msg) {
            Ok(serial) => {
                self.forwards
                    .insert(serial, (call.sender.clone(), call.serial, Instant::now()));
            }
            Err(_) => {
                let reply =
                    Msg::reply_to(call, &[Val::U32(2), Val::Array("{sv}".into(), Vec::new())]);
                self.answer(call, reply);
            }
        }
    }

    fn finish(&mut self, id: &str, response: u32, paths: &[String]) {
        let Some(at) = self.pending.iter().position(|p| p.id == id) else {
            return;
        };
        let entry_ = self.pending.remove(at);
        self.cleanup(id);
        let mut results = Vec::new();
        if response == 0 {
            let uris = paths.iter().map(|p| Val::Str(uri_for(p))).collect();
            results.push(entry("uris", Val::Array("s".into(), uris)));
        }
        let reply = Msg::reply_to(
            &entry_.call,
            &[Val::U32(response), Val::Array("{sv}".into(), results)],
        );
        self.answer(&entry_.call, reply);
    }

    fn chooser_call(&mut self, call: &Msg) {
        let Ok(values) = call.values() else {
            self.error(
                call,
                "org.freedesktop.DBus.Error.InvalidArgs",
                "bad arguments",
            );
            return;
        };
        if values.len() < 5 {
            self.error(
                call,
                "org.freedesktop.DBus.Error.InvalidArgs",
                "bad arguments",
            );
            return;
        }
        let handle = values[0].text().unwrap_or("").to_string();
        let title = values[3].text().unwrap_or("").to_string();
        let method = call.member.clone().unwrap_or_default();
        let id = random_id().filter(|_| self.spool_ready());
        let ok = self.pending.len() < MAX_PENDING
            && id.as_ref().is_some_and(|id| {
                build_request(&method, id, &title, values[4].items())
                    .is_some_and(|payload| self.call_shell(&["chooser", &payload]))
            });
        if !ok {
            log("the shell is not reachable, using the GTK file chooser");
            self.forward_to_gtk(call);
            return;
        }
        self.pending.push(Pending {
            id: id.unwrap_or_default(),
            handle,
            call: call.clone(),
            started: Instant::now(),
            acked: false,
        });
    }

    fn request_close(&mut self, call: &Msg) {
        let path = call.path.clone().unwrap_or_default();
        let ids: Vec<String> = self
            .pending
            .iter()
            .filter(|p| p.handle == path)
            .map(|p| p.id.clone())
            .collect();
        for id in ids {
            self.call_shell(&["chooserCancel", &id]);
            self.finish(&id, 2, &[]);
        }
        let reply = Msg::reply_to(call, &[]);
        self.answer(call, reply);
    }

    fn open_location(&mut self, path: &str) {
        if path.is_empty() {
            return;
        }
        let me = std::env::current_exe().unwrap_or_else(|_| PathBuf::from("pa"));
        if let Ok(child) = Command::new(me)
            .args(["files-open", &self.shell_dir, path])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()
        {
            self.children.push(child);
        } else {
            log("cannot start pa files-open");
        }
    }

    fn filemanager_call(&mut self, call: &Msg) {
        let Ok(values) = call.values() else {
            self.error(
                call,
                "org.freedesktop.DBus.Error.InvalidArgs",
                "bad arguments",
            );
            return;
        };
        let method = call.member.clone().unwrap_or_default();
        let uris: Vec<String> = values
            .first()
            .map(|v| {
                v.items()
                    .iter()
                    .filter_map(|u| u.text().map(str::to_string))
                    .collect()
            })
            .unwrap_or_default();
        for uri in uris.into_iter().take(MAX_URIS) {
            let mut path = path_for(&uri);
            if method != "ShowFolders" && !path.is_empty() {
                let trimmed = path.trim_end_matches('/').to_string();
                path = if trimmed.is_empty() {
                    "/".to_string()
                } else {
                    let up = String::from_utf8_lossy(&dir_name(trimmed.as_bytes())).into_owned();
                    if up.is_empty() {
                        "/".to_string()
                    } else {
                        up
                    }
                };
            }
            self.open_location(&path);
        }
        let reply = Msg::reply_to(call, &[]);
        self.answer(call, reply);
    }

    fn properties(&mut self, call: &Msg, member: &str) {
        let Ok(values) = call.values() else {
            self.error(
                call,
                "org.freedesktop.DBus.Error.InvalidArgs",
                "bad arguments",
            );
            return;
        };
        let iface = values.first().and_then(Val::text).unwrap_or("");
        let known = call.path.as_deref() == Some(PORTAL_PATH) && iface == CHOOSER_IFACE;
        if member == "Get" {
            let prop = values.get(1).and_then(Val::text).unwrap_or("");
            if known && prop == "version" {
                let reply = Msg::reply_to(call, &[Val::Variant(Box::new(Val::U32(3)))]);
                self.answer(call, reply);
            } else {
                self.error(
                    call,
                    "org.freedesktop.DBus.Error.UnknownProperty",
                    "no such property",
                );
            }
        } else {
            let items = if known {
                vec![entry("version", Val::U32(3))]
            } else {
                Vec::new()
            };
            let reply = Msg::reply_to(call, &[Val::Array("{sv}".into(), items)]);
            self.answer(call, reply);
        }
    }

    fn dispatch(&mut self, call: &Msg) {
        let iface = call.iface.clone().unwrap_or_default();
        let member = call.member.clone().unwrap_or_default();
        let path = call.path.clone().unwrap_or_default();
        match (iface.as_str(), member.as_str()) {
            ("org.freedesktop.DBus.Peer", "Ping") => {
                let reply = Msg::reply_to(call, &[]);
                self.answer(call, reply);
            }
            ("org.freedesktop.DBus.Introspectable", "Introspect") => {
                let xml = if path == PORTAL_PATH {
                    CHOOSER_XML
                } else if path == FILEMANAGER_PATH {
                    FILEMANAGER_XML
                } else if self.pending.iter().any(|p| p.handle == path) {
                    REQUEST_XML
                } else {
                    "<node/>\n"
                };
                let reply = Msg::reply_to(call, &[Val::Str(xml.into())]);
                self.answer(call, reply);
            }
            ("org.freedesktop.DBus.Properties", "Get" | "GetAll") => self.properties(call, &member),
            (CHOOSER_IFACE, "OpenFile" | "SaveFile" | "SaveFiles") if path == PORTAL_PATH => {
                self.chooser_call(call)
            }
            (REQUEST_IFACE, "Close") if self.pending.iter().any(|p| p.handle == path) => {
                self.request_close(call)
            }
            (FILEMANAGER_IFACE, "ShowFolders" | "ShowItems" | "ShowItemProperties")
                if self.filemanager && path == FILEMANAGER_PATH =>
            {
                self.filemanager_call(call)
            }
            _ => self.error(
                call,
                "org.freedesktop.DBus.Error.UnknownMethod",
                "unknown method",
            ),
        }
    }

    fn relay(&mut self, msg: &Msg) {
        let Some((sender, serial, _)) = msg.reply_serial.and_then(|s| self.forwards.remove(&s))
        else {
            return;
        };
        let mut out = Msg {
            kind: if msg.kind == ERROR { ERROR } else { RETURN },
            flags: NO_REPLY,
            reply_serial: Some(serial),
            dest: sender,
            error: msg.error.clone(),
            sig: msg.sig.clone(),
            body: msg.body.clone(),
            ..Msg::default()
        };
        let _ = self.conn.send(&mut out);
    }

    fn poll(&mut self) {
        let ids: Vec<String> = self.pending.iter().map(|p| p.id.clone()).collect();
        for id in ids {
            let result = self.spool_file(&id, ".result");
            if result.exists() {
                let (response, paths) = read_result(&result);
                self.finish(&id, response, &paths);
                continue;
            }
            let acked_now = self.spool_file(&id, ".ack").exists();
            let Some(at) = self.pending.iter().position(|p| p.id == id) else {
                continue;
            };
            if acked_now {
                self.pending[at].acked = true;
            }
            if !self.pending[at].acked && self.pending[at].started.elapsed() > self.ack_timeout {
                log("the shell did not show the chooser, using the GTK file chooser");
                let entry_ = self.pending.remove(at);
                self.cleanup(&id);
                self.forward_to_gtk(&entry_.call);
            }
        }
        self.forwards
            .retain(|_, (_, _, at)| at.elapsed() < FORWARD_LIFE);
        let stale: Vec<String> = self
            .pending
            .iter()
            .filter(|p| p.started.elapsed() > PENDING_LIFE)
            .map(|p| p.id.clone())
            .collect();
        for id in stale {
            self.call_shell(&["chooserCancel", &id]);
            self.finish(&id, 2, &[]);
        }
        self.children
            .retain_mut(|c| !matches!(c.try_wait(), Ok(Some(_))));
    }
}

pub fn read_result(path: &Path) -> (u32, Vec<String>) {
    let Ok(text) = fs::read_to_string(path) else {
        return (2, Vec::new());
    };
    let Some(data) = json::parse(&text) else {
        return (2, Vec::new());
    };
    let response = match data.get("response") {
        Some(Value::Int(n)) if (0..=2).contains(n) => *n as u32,
        Some(_) => 2,
        None => 1,
    };
    let paths = match data.get("paths") {
        Some(Value::List(items)) => items
            .iter()
            .filter_map(|v| v.text())
            .filter(|p| p.starts_with('/'))
            .map(str::to_string)
            .collect(),
        _ => Vec::new(),
    };
    (response, paths)
}

pub fn run_backend(args: &[OsString]) -> i32 {
    let mut filemanager = true;
    let mut dir_arg = String::new();
    for arg in args {
        let text = arg.to_string_lossy().into_owned();
        if text == "--no-filemanager" {
            filemanager = false;
        } else {
            dir_arg = text;
        }
    }
    let shell_dir = env_or("PROJECT_A_SHELL_DIR", &dir_arg);
    if shell_dir.is_empty() {
        log("no shell directory (PROJECT_A_SHELL_DIR or an argument)");
        return 2;
    }
    let runtime = match std::env::var("XDG_RUNTIME_DIR") {
        Ok(v) if !v.is_empty() => v,
        _ => format!("/run/user/{}", crate::dbus::current_uid()),
    };
    let ack: f64 = env_or("PROJECT_A_ACK_TIMEOUT", "6")
        .parse()
        .ok()
        .filter(|v: &f64| v.is_finite())
        .unwrap_or(6.0);
    let conn = match Conn::open(&session_address()) {
        Ok(c) => c,
        Err(e) => {
            log(&format!("cannot connect to the session bus: {e}"));
            return 1;
        }
    };
    let mut backend = Backend {
        conn,
        pending: Vec::new(),
        forwards: HashMap::new(),
        children: Vec::new(),
        shell_dir,
        qs: env_or("PROJECT_A_QS", "qs"),
        spool: PathBuf::from(runtime).join("project-a").join("chooser"),
        gtk_name: env_or(
            "PROJECT_A_GTK_BACKEND",
            "org.freedesktop.impl.portal.desktop.gtk",
        ),
        ack_timeout: Duration::from_secs_f64(ack.clamp(0.1, 600.0)),
        filemanager,
    };
    let mut names = vec![PORTAL_NAME];
    if filemanager {
        names.push(FILEMANAGER_NAME);
    }
    for name in names {
        match backend.conn.request_name(name) {
            Ok(1) | Ok(4) => {}
            _ => log(&format!("lost or could not own {name}")),
        }
    }
    loop {
        match backend.conn.recv(Duration::from_millis(150)) {
            Ok(Some(msg)) => match msg.kind {
                CALL => backend.dispatch(&msg),
                RETURN | ERROR => backend.relay(&msg),
                _ => {}
            },
            Ok(None) => {}
            Err(e) => {
                log(&format!("the bus connection ended: {e}"));
                return 1;
            }
        }
        backend.poll();
    }
}

struct Homes {
    data: PathBuf,
    conf: PathBuf,
}

fn homes() -> Homes {
    let home = PathBuf::from(std::env::var_os("HOME").unwrap_or_default());
    let data = match std::env::var_os("XDG_DATA_HOME") {
        Some(v) if !v.is_empty() => PathBuf::from(v),
        _ => home.join(".local/share"),
    };
    let conf = match std::env::var_os("XDG_CONFIG_HOME") {
        Some(v) if !v.is_empty() => PathBuf::from(v),
        _ => home.join(".config"),
    };
    Homes { data, conf }
}

const KEY: &str = "org.freedesktop.impl.portal.FileChooser";

pub fn set_key(text: &str) -> String {
    let value = "projecta;gtk";
    let mut out = String::new();
    let mut section = String::new();
    let mut done = false;
    for line in text.lines() {
        if line.starts_with('[') {
            if section == "[preferred]" && !done {
                out.push_str(&format!("{KEY}={value}\n"));
                done = true;
            }
            section = line.to_string();
        }
        if line.starts_with(&format!("{KEY}=")) {
            if !done && section == "[preferred]" {
                out.push_str(&format!("{KEY}={value}\n"));
                done = true;
            }
            continue;
        }
        out.push_str(line);
        out.push('\n');
    }
    if !done {
        if section != "[preferred]" {
            out.push_str("[preferred]\n");
        }
        out.push_str(&format!("{KEY}={value}\n"));
    }
    out
}

pub fn drop_key(text: &str) -> String {
    let mut out = String::new();
    for line in text.lines() {
        if !line.starts_with(&format!("{KEY}=")) {
            out.push_str(line);
            out.push('\n');
        }
    }
    out
}

fn has_key(text: &str) -> bool {
    text.lines()
        .any(|l| l.starts_with(&format!("{KEY}=projecta")))
}

fn bus_ok(args: &[&str]) -> bool {
    has_program("busctl")
        && Command::new("busctl")
            .args(args)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status()
            .map(|s| s.success())
            .unwrap_or(false)
}

fn reload_bus(out: &mut dyn Write) {
    let ok = bus_ok(&[
        "--user",
        "call",
        "org.freedesktop.DBus",
        "/org/freedesktop/DBus",
        "org.freedesktop.DBus",
        "ReloadConfig",
    ]);
    let _ = writeln!(
        out,
        "{}",
        if ok {
            "ok bus-reload"
        } else {
            "error bus-reload"
        }
    );
}

fn restart_portal(out: &mut dyn Write) {
    let ok = has_program("systemctl")
        && Command::new("systemctl")
            .args(["--user", "restart", "xdg-desktop-portal.service"])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status()
            .map(|s| s.success())
            .unwrap_or(false);
    let _ = writeln!(out, "{}", if ok { "ok restarted" } else { "error restart" });
}

fn conf_names() -> (String, String) {
    let desktop = std::env::var("XDG_CURRENT_DESKTOP")
        .unwrap_or_default()
        .split(':')
        .next()
        .unwrap_or("")
        .to_lowercase();
    let conf_name = if desktop.is_empty() {
        "portals.conf".to_string()
    } else {
        format!("{desktop}-portals.conf")
    };
    (desktop, conf_name)
}

pub fn service_text(program: &str, shell_dir: &str, name: &str) -> String {
    format!("[D-BUS Service]\nName={name}\nExec={program} portal-backend {shell_dir}\n")
}

fn install(args: &[OsString], out: &mut dyn Write) -> i32 {
    let program = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let shell_dir = args
        .get(1)
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    if !program.starts_with('/') || !shell_dir.starts_with('/') {
        let _ = writeln!(out, "error usage");
        return 2;
    }
    if [&program, &shell_dir].iter().any(|p| {
        p.chars()
            .any(|c| c.is_whitespace() || matches!(c, '%' | '\\' | '"' | '\''))
    }) {
        let _ = writeln!(out, "error path-with-space");
        return 1;
    }
    if !Path::new(&program).is_file() {
        let _ = writeln!(out, "error backend-missing");
        return 1;
    }
    let homes = homes();
    let (desktop, conf_name) = conf_names();
    let service_dir = homes.data.join("dbus-1/services");
    let portal_dir = homes.data.join("xdg-desktop-portal/portals");
    let conf_dir = homes.conf.join("xdg-desktop-portal");
    if fs::create_dir_all(&service_dir).is_err()
        || fs::create_dir_all(&portal_dir).is_err()
        || fs::create_dir_all(&conf_dir).is_err()
    {
        let _ = writeln!(out, "error mkdir");
        return 1;
    }
    let portal_use = if desktop.is_empty() {
        "hyprland"
    } else {
        desktop.as_str()
    };
    let writes = [
        (
            service_dir.join(format!("{PORTAL_NAME}.service")),
            service_text(&program, &shell_dir, PORTAL_NAME),
        ),
        (
            service_dir.join(format!("{FILEMANAGER_NAME}.service")),
            service_text(&program, &shell_dir, FILEMANAGER_NAME),
        ),
        (
            portal_dir.join("projecta.portal"),
            format!("[portal]\nDBusName={PORTAL_NAME}\nInterfaces={CHOOSER_IFACE}\nUseIn={portal_use}\n"),
        ),
    ];
    for (path, text) in writes {
        if fs::write(&path, text).is_err() {
            let _ = writeln!(out, "error mkdir");
            return 1;
        }
    }
    let _ = writeln!(out, "ok services");
    reload_bus(out);
    let conf_file = conf_dir.join(&conf_name);
    let backup = conf_dir.join(format!("{conf_name}.project-a.bak"));
    let existing = conf_file.exists();
    let current = fs::read(&conf_file)
        .ok()
        .map(|b| String::from_utf8_lossy(&b).into_owned());
    if existing && current.is_none() {
        let _ = writeln!(out, "error config");
        return 1;
    }
    let base = match &current {
        Some(text) => {
            if !backup.exists() && !has_key(text) && fs::copy(&conf_file, &backup).is_err() {
                let _ = writeln!(out, "error config");
                return 1;
            }
            text.clone()
        }
        None => fs::read_to_string(Path::new("/usr/share/xdg-desktop-portal").join(&conf_name))
            .unwrap_or_else(|_| "[preferred]\ndefault=gtk\n".to_string()),
    };
    let text = set_key(&base);
    let written = if conf_file.exists() {
        replace_file(&conf_file, text.as_bytes())
    } else {
        fs::write(&conf_file, text).is_ok()
    };
    if !written {
        let _ = writeln!(out, "error config");
        return 1;
    }
    let _ = writeln!(out, "ok config {conf_name}");
    restart_portal(out);
    0
}

fn remove(out: &mut dyn Write) -> i32 {
    let homes = homes();
    let (_, conf_name) = conf_names();
    let service_dir = homes.data.join("dbus-1/services");
    let portal_dir = homes.data.join("xdg-desktop-portal/portals");
    for path in [
        service_dir.join(format!("{PORTAL_NAME}.service")),
        service_dir.join(format!("{FILEMANAGER_NAME}.service")),
        portal_dir.join("projecta.portal"),
    ] {
        let _ = fs::remove_file(path);
    }
    let _ = writeln!(out, "ok services-removed");
    reload_bus(out);
    let conf_dir = homes.conf.join("xdg-desktop-portal");
    let conf_file = conf_dir.join(&conf_name);
    let backup = conf_dir.join(format!("{conf_name}.project-a.bak"));
    if let Ok(current) = fs::read_to_string(&conf_file) {
        let saved = fs::read_to_string(&backup).ok().filter(|b| !has_key(b));
        let text = match saved {
            Some(b) => b,
            None => drop_key(&current),
        };
        if replace_file(&conf_file, text.as_bytes()) {
            let _ = fs::remove_file(&backup);
            let _ = writeln!(out, "ok config-restored");
        } else {
            let _ = writeln!(out, "error config");
        }
    }
    restart_portal(out);
    0
}

fn status(out: &mut dyn Write) -> i32 {
    let homes = homes();
    let (_, conf_name) = conf_names();
    let service_dir = homes.data.join("dbus-1/services");
    let portal_dir = homes.data.join("xdg-desktop-portal/portals");
    let yes = |b: bool| if b { "yes" } else { "no" };
    let service = service_dir.join(format!("{PORTAL_NAME}.service")).is_file()
        && portal_dir.join("projecta.portal").is_file();
    let fm1 = service_dir
        .join(format!("{FILEMANAGER_NAME}.service"))
        .is_file();
    let configured = fs::read_to_string(homes.conf.join("xdg-desktop-portal").join(&conf_name))
        .map(|t| has_key(&t))
        .unwrap_or(false);
    let running = bus_ok(&["--user", "status", PORTAL_NAME]);
    let mut owner = String::new();
    if has_program("busctl") {
        if let Some(done) = crate::util::capture("busctl", &["--user", "status", FILEMANAGER_NAME])
        {
            owner = String::from_utf8_lossy(&done.stdout)
                .lines()
                .find_map(|l| l.strip_prefix("Comm=").map(str::to_string))
                .unwrap_or_default();
        }
    }
    let _ = writeln!(out, "service {}", yes(service));
    let _ = writeln!(out, "filemanager1 {}", yes(fm1));
    let _ = writeln!(out, "configured {}", yes(configured));
    let _ = writeln!(out, "running {}", yes(running));
    let _ = writeln!(out, "owner {owner}");
    let _ = writeln!(
        out,
        "use_portal {}",
        std::env::var("GTK_USE_PORTAL").unwrap_or_default()
    );
    0
}

pub fn run_install(args: &[OsString], out: &mut dyn Write) -> i32 {
    let Some(action) = args.first() else {
        let _ = writeln!(out, "error usage");
        return 2;
    };
    match action.to_string_lossy().as_ref() {
        "install" => install(&args[1..], out),
        "remove" => remove(out),
        "status" => status(out),
        _ => {
            let _ = writeln!(out, "error usage");
            2
        }
    }
}
