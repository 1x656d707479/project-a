use std::io::{self, Read, Write};
use std::os::linux::net::SocketAddrExt;
use std::os::unix::ffi::OsStrExt;
use std::os::unix::net::{SocketAddr, UnixStream};
use std::time::Duration;

const MAX_MESSAGE: usize = 1 << 20;
const MAX_DEPTH: u32 = 24;

#[derive(Clone, Debug, PartialEq)]
pub enum Val {
    Byte(u8),
    Bool(bool),
    I16(i16),
    U16(u16),
    I32(i32),
    U32(u32),
    I64(i64),
    U64(u64),
    F64(f64),
    Str(String),
    Path(String),
    Sig(String),
    Array(String, Vec<Val>),
    Struct(Vec<Val>),
    Dict(Box<Val>, Box<Val>),
    Variant(Box<Val>),
}

impl Val {
    pub fn sig(&self) -> String {
        match self {
            Val::Byte(_) => "y".into(),
            Val::Bool(_) => "b".into(),
            Val::I16(_) => "n".into(),
            Val::U16(_) => "q".into(),
            Val::I32(_) => "i".into(),
            Val::U32(_) => "u".into(),
            Val::I64(_) => "x".into(),
            Val::U64(_) => "t".into(),
            Val::F64(_) => "d".into(),
            Val::Str(_) => "s".into(),
            Val::Path(_) => "o".into(),
            Val::Sig(_) => "g".into(),
            Val::Array(elem, _) => format!("a{elem}"),
            Val::Struct(items) => {
                let inner: String = items.iter().map(Val::sig).collect();
                format!("({inner})")
            }
            Val::Dict(k, v) => format!("{{{}{}}}", k.sig(), v.sig()),
            Val::Variant(_) => "v".into(),
        }
    }

    pub fn text(&self) -> Option<&str> {
        match self {
            Val::Str(s) | Val::Path(s) | Val::Sig(s) => Some(s),
            Val::Variant(inner) => inner.text(),
            _ => None,
        }
    }

    pub fn flag(&self) -> Option<bool> {
        match self {
            Val::Bool(b) => Some(*b),
            Val::Variant(inner) => inner.flag(),
            _ => None,
        }
    }

    pub fn items(&self) -> &[Val] {
        match self {
            Val::Array(_, items) | Val::Struct(items) => items,
            Val::Variant(inner) => inner.items(),
            _ => &[],
        }
    }

    pub fn unwrap_variant(&self) -> &Val {
        match self {
            Val::Variant(inner) => inner.unwrap_variant(),
            other => other,
        }
    }
}

pub fn entry(key: &str, value: Val) -> Val {
    Val::Dict(
        Box::new(Val::Str(key.to_string())),
        Box::new(Val::Variant(Box::new(value))),
    )
}

pub fn dict_get<'a>(items: &'a [Val], key: &str) -> Option<&'a Val> {
    items.iter().rev().find_map(|item| match item {
        Val::Dict(k, v) if k.text() == Some(key) => Some(v.unwrap_variant()),
        _ => None,
    })
}

fn align_of_sig(first: u8) -> usize {
    match first {
        b'y' | b'g' | b'v' => 1,
        b'n' | b'q' => 2,
        b'b' | b'i' | b'u' | b's' | b'o' | b'a' => 4,
        _ => 8,
    }
}

struct Writer {
    buf: Vec<u8>,
}

impl Writer {
    fn pad(&mut self, n: usize) {
        while !self.buf.len().is_multiple_of(n) {
            self.buf.push(0);
        }
    }

    fn put(&mut self, value: &Val) {
        match value {
            Val::Byte(v) => self.buf.push(*v),
            Val::Bool(v) => {
                self.pad(4);
                self.buf.extend_from_slice(&u32::from(*v).to_le_bytes());
            }
            Val::I16(v) => {
                self.pad(2);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::U16(v) => {
                self.pad(2);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::I32(v) => {
                self.pad(4);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::U32(v) => {
                self.pad(4);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::I64(v) => {
                self.pad(8);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::U64(v) => {
                self.pad(8);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::F64(v) => {
                self.pad(8);
                self.buf.extend_from_slice(&v.to_le_bytes());
            }
            Val::Str(s) | Val::Path(s) => {
                self.pad(4);
                self.buf.extend_from_slice(&(s.len() as u32).to_le_bytes());
                self.buf.extend_from_slice(s.as_bytes());
                self.buf.push(0);
            }
            Val::Sig(s) => {
                self.buf.push(s.len() as u8);
                self.buf.extend_from_slice(s.as_bytes());
                self.buf.push(0);
            }
            Val::Array(elem, items) => {
                self.pad(4);
                let at = self.buf.len();
                self.buf.extend_from_slice(&[0; 4]);
                self.pad(align_of_sig(
                    elem.as_bytes().first().copied().unwrap_or(b'y'),
                ));
                let start = self.buf.len();
                for item in items {
                    self.put(item);
                }
                let length = (self.buf.len() - start) as u32;
                self.buf[at..at + 4].copy_from_slice(&length.to_le_bytes());
            }
            Val::Struct(items) => {
                self.pad(8);
                for item in items {
                    self.put(item);
                }
            }
            Val::Dict(k, v) => {
                self.pad(8);
                self.put(k);
                self.put(v);
            }
            Val::Variant(inner) => {
                self.put(&Val::Sig(inner.sig()));
                self.put(inner);
            }
        }
    }
}

pub fn marshal(values: &[Val]) -> (String, Vec<u8>) {
    let mut writer = Writer { buf: Vec::new() };
    let mut sig = String::new();
    for value in values {
        sig.push_str(&value.sig());
        writer.put(value);
    }
    (sig, writer.buf)
}

struct Reader<'a> {
    buf: &'a [u8],
    pos: usize,
}

type Parsed<T> = Result<T, &'static str>;

fn type_end(sig: &[u8], start: usize) -> Parsed<usize> {
    let first = *sig.get(start).ok_or("signature ends early")?;
    match first {
        b'a' => type_end(sig, start + 1),
        b'(' | b'{' => {
            let close = if first == b'(' { b')' } else { b'}' };
            let mut at = start + 1;
            let mut count = 0;
            while *sig.get(at).ok_or("unclosed container")? != close {
                at = type_end(sig, at)?;
                count += 1;
            }
            if count == 0 || (first == b'{' && count != 2) {
                return Err("empty or malformed container");
            }
            Ok(at + 1)
        }
        b'y' | b'b' | b'n' | b'q' | b'i' | b'u' | b'x' | b't' | b'd' | b's' | b'o' | b'g'
        | b'v' => Ok(start + 1),
        _ => Err("unsupported type"),
    }
}

impl Reader<'_> {
    fn pad(&mut self, n: usize) -> Parsed<()> {
        while !self.pos.is_multiple_of(n) {
            if self.pos >= self.buf.len() {
                return Err("padding past the end");
            }
            self.pos += 1;
        }
        Ok(())
    }

    fn take(&mut self, n: usize) -> Parsed<&[u8]> {
        let end = self.pos.checked_add(n).ok_or("overflow")?;
        let slice = self.buf.get(self.pos..end).ok_or("short message")?;
        self.pos = end;
        Ok(slice)
    }

    fn fixed<const N: usize>(&mut self) -> Parsed<[u8; N]> {
        self.pad(N.min(8))?;
        let mut out = [0u8; N];
        out.copy_from_slice(self.take(N)?);
        Ok(out)
    }

    fn string(&mut self, wide: bool) -> Parsed<String> {
        let length = if wide {
            self.pad(4)?;
            u32::from_le_bytes(self.fixed::<4>()?) as usize
        } else {
            self.take(1)?[0] as usize
        };
        let raw = self.take(length)?.to_vec();
        if self.take(1)?[0] != 0 {
            return Err("string not terminated");
        }
        Ok(String::from_utf8_lossy(&raw).into_owned())
    }

    fn read(&mut self, sig: &[u8], at: usize, depth: u32) -> Parsed<Val> {
        if depth > MAX_DEPTH {
            return Err("too deep");
        }
        let first = *sig.get(at).ok_or("signature ends early")?;
        Ok(match first {
            b'y' => Val::Byte(self.take(1)?[0]),
            b'b' => Val::Bool(u32::from_le_bytes(self.fixed::<4>()?) != 0),
            b'n' => Val::I16(i16::from_le_bytes(self.fixed::<2>()?)),
            b'q' => Val::U16(u16::from_le_bytes(self.fixed::<2>()?)),
            b'i' => Val::I32(i32::from_le_bytes(self.fixed::<4>()?)),
            b'u' => Val::U32(u32::from_le_bytes(self.fixed::<4>()?)),
            b'x' => Val::I64(i64::from_le_bytes(self.fixed::<8>()?)),
            b't' => Val::U64(u64::from_le_bytes(self.fixed::<8>()?)),
            b'd' => Val::F64(f64::from_le_bytes(self.fixed::<8>()?)),
            b's' => Val::Str(self.string(true)?),
            b'o' => Val::Path(self.string(true)?),
            b'g' => Val::Sig(self.string(false)?),
            b'v' => {
                let inner = self.string(false)?;
                let bytes = inner.as_bytes();
                if type_end(bytes, 0)? != bytes.len() {
                    return Err("bad variant signature");
                }
                Val::Variant(Box::new(self.read(bytes, 0, depth + 1)?))
            }
            b'a' => {
                self.pad(4)?;
                let length = u32::from_le_bytes(self.fixed::<4>()?) as usize;
                let elem_end = type_end(sig, at + 1)?;
                let elem = String::from_utf8_lossy(&sig[at + 1..elem_end]).into_owned();
                self.pad(align_of_sig(sig[at + 1]))?;
                let end = self.pos.checked_add(length).ok_or("overflow")?;
                if end > self.buf.len() {
                    return Err("array past the end");
                }
                let mut items = Vec::new();
                while self.pos < end {
                    let before = self.pos;
                    items.push(self.read(sig, at + 1, depth + 1)?);
                    if self.pos == before {
                        return Err("array element without size");
                    }
                }
                if self.pos != end {
                    return Err("array length mismatch");
                }
                Val::Array(elem, items)
            }
            b'(' => {
                self.pad(8)?;
                let mut items = Vec::new();
                let mut next = at + 1;
                while *sig.get(next).ok_or("unclosed struct")? != b')' {
                    items.push(self.read(sig, next, depth + 1)?);
                    next = type_end(sig, next)?;
                }
                Val::Struct(items)
            }
            b'{' => {
                self.pad(8)?;
                let key_end = type_end(sig, at + 1)?;
                let key = self.read(sig, at + 1, depth + 1)?;
                let value = self.read(sig, key_end, depth + 1)?;
                Val::Dict(Box::new(key), Box::new(value))
            }
            _ => return Err("unsupported type"),
        })
    }
}

pub fn unmarshal(sig: &str, body: &[u8]) -> Parsed<Vec<Val>> {
    let bytes = sig.as_bytes();
    let mut reader = Reader { buf: body, pos: 0 };
    let mut values = Vec::new();
    let mut at = 0;
    while at < bytes.len() {
        values.push(reader.read(bytes, at, 0)?);
        at = type_end(bytes, at)?;
    }
    Ok(values)
}

pub const CALL: u8 = 1;
pub const RETURN: u8 = 2;
pub const ERROR: u8 = 3;
pub const NO_REPLY: u8 = 1;

#[derive(Clone, Debug, Default)]
pub struct Msg {
    pub kind: u8,
    pub flags: u8,
    pub serial: u32,
    pub path: Option<String>,
    pub iface: Option<String>,
    pub member: Option<String>,
    pub error: Option<String>,
    pub reply_serial: Option<u32>,
    pub dest: Option<String>,
    pub sender: Option<String>,
    pub sig: String,
    pub body: Vec<u8>,
}

impl Msg {
    pub fn call(dest: &str, path: &str, iface: &str, member: &str, values: &[Val]) -> Msg {
        let (sig, body) = marshal(values);
        Msg {
            kind: CALL,
            dest: Some(dest.into()),
            path: Some(path.into()),
            iface: Some(iface.into()),
            member: Some(member.into()),
            sig,
            body,
            ..Msg::default()
        }
    }

    pub fn reply_to(call: &Msg, values: &[Val]) -> Msg {
        let (sig, body) = marshal(values);
        Msg {
            kind: RETURN,
            flags: NO_REPLY,
            reply_serial: Some(call.serial),
            dest: call.sender.clone(),
            sig,
            body,
            ..Msg::default()
        }
    }

    pub fn error_to(call: &Msg, name: &str, text: &str) -> Msg {
        let (sig, body) = marshal(&[Val::Str(text.into())]);
        Msg {
            kind: ERROR,
            flags: NO_REPLY,
            reply_serial: Some(call.serial),
            dest: call.sender.clone(),
            error: Some(name.into()),
            sig,
            body,
            ..Msg::default()
        }
    }

    pub fn values(&self) -> Parsed<Vec<Val>> {
        unmarshal(&self.sig, &self.body)
    }

    pub fn encode(&self) -> Vec<u8> {
        let mut fields: Vec<Val> = Vec::new();
        let mut add = |code: u8, value: Val| {
            fields.push(Val::Struct(vec![
                Val::Byte(code),
                Val::Variant(Box::new(value)),
            ]));
        };
        if let Some(v) = &self.path {
            add(1, Val::Path(v.clone()));
        }
        if let Some(v) = &self.iface {
            add(2, Val::Str(v.clone()));
        }
        if let Some(v) = &self.member {
            add(3, Val::Str(v.clone()));
        }
        if let Some(v) = &self.error {
            add(4, Val::Str(v.clone()));
        }
        if let Some(v) = self.reply_serial {
            add(5, Val::U32(v));
        }
        if let Some(v) = &self.dest {
            add(6, Val::Str(v.clone()));
        }
        if !self.sig.is_empty() {
            add(8, Val::Sig(self.sig.clone()));
        }
        let mut writer = Writer { buf: Vec::new() };
        writer.buf.push(b'l');
        writer.buf.push(self.kind);
        writer.buf.push(self.flags);
        writer.buf.push(1);
        writer
            .buf
            .extend_from_slice(&(self.body.len() as u32).to_le_bytes());
        writer.buf.extend_from_slice(&self.serial.to_le_bytes());
        writer.put(&Val::Array("(yv)".into(), fields));
        writer.pad(8);
        writer.buf.extend_from_slice(&self.body);
        writer.buf
    }
}

enum Step {
    Need,
    Skip(usize),
    Got(Box<Msg>, usize),
}

fn parse_message(buf: &[u8]) -> Parsed<Step> {
    if buf.len() < 16 {
        return Ok(Step::Need);
    }
    if buf[0] != b'l' {
        return Err("big-endian peers are not supported");
    }
    let body_len = u32::from_le_bytes([buf[4], buf[5], buf[6], buf[7]]) as usize;
    let serial = u32::from_le_bytes([buf[8], buf[9], buf[10], buf[11]]);
    let fields_len = u32::from_le_bytes([buf[12], buf[13], buf[14], buf[15]]) as usize;
    let header_end = (16usize.checked_add(fields_len).ok_or("overflow")? + 7) & !7;
    let total = header_end.checked_add(body_len).ok_or("overflow")?;
    if total > MAX_MESSAGE {
        return Ok(Step::Skip(total));
    }
    if buf.len() < total {
        return Ok(Step::Need);
    }
    let mut reader = Reader {
        buf: &buf[..16 + fields_len],
        pos: 12,
    };
    let Ok(fields) = reader.read(b"a(yv)", 0, 0) else {
        return Ok(Step::Skip(total));
    };
    let mut msg = Msg {
        kind: buf[1],
        flags: buf[2],
        serial,
        body: buf[header_end..total].to_vec(),
        ..Msg::default()
    };
    for field in fields.items() {
        let parts = field.items();
        let (Some(Val::Byte(code)), Some(value)) = (parts.first(), parts.get(1)) else {
            continue;
        };
        let value = value.unwrap_variant();
        match (code, value) {
            (1, Val::Path(v)) => msg.path = Some(v.clone()),
            (2, Val::Str(v)) => msg.iface = Some(v.clone()),
            (3, Val::Str(v)) => msg.member = Some(v.clone()),
            (4, Val::Str(v)) => msg.error = Some(v.clone()),
            (5, Val::U32(v)) => msg.reply_serial = Some(*v),
            (6, Val::Str(v)) => msg.dest = Some(v.clone()),
            (7, Val::Str(v)) => msg.sender = Some(v.clone()),
            (8, Val::Sig(v)) => msg.sig = v.clone(),
            _ => {}
        }
    }
    Ok(Step::Got(Box::new(msg), total))
}

fn unescape(text: &str) -> Vec<u8> {
    let bytes = text.as_bytes();
    let mut out = Vec::new();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            let hex = |b: u8| (b as char).to_digit(16);
            if let (Some(h), Some(l)) = (hex(bytes[i + 1]), hex(bytes[i + 2])) {
                out.push((h * 16 + l) as u8);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    out
}

fn connect_address(address: &str) -> io::Result<UnixStream> {
    let mut last = io::Error::new(io::ErrorKind::NotFound, "no usable bus address");
    for part in address.split(';') {
        let Some(rest) = part.strip_prefix("unix:") else {
            continue;
        };
        for pair in rest.split(',') {
            let result = if let Some(path) = pair.strip_prefix("path=") {
                let raw = unescape(path);
                UnixStream::connect(std::ffi::OsStr::from_bytes(&raw))
            } else if let Some(name) = pair.strip_prefix("abstract=") {
                SocketAddr::from_abstract_name(unescape(name))
                    .and_then(|addr| UnixStream::connect_addr(&addr))
            } else {
                continue;
            };
            match result {
                Ok(stream) => return Ok(stream),
                Err(error) => last = error,
            }
        }
    }
    Err(last)
}

pub fn session_address() -> String {
    match std::env::var("DBUS_SESSION_BUS_ADDRESS") {
        Ok(value) if !value.is_empty() => value,
        _ => format!("unix:path=/run/user/{}/bus", current_uid()),
    }
}

pub fn current_uid() -> u32 {
    use std::os::unix::fs::MetadataExt;
    std::fs::metadata("/proc/self")
        .map(|m| m.uid())
        .unwrap_or(0)
}

pub struct Conn {
    stream: UnixStream,
    buf: Vec<u8>,
    queue: std::collections::VecDeque<Msg>,
    skip: usize,
    serial: u32,
    pub unique: String,
}

impl Conn {
    pub fn open(address: &str) -> io::Result<Conn> {
        let mut stream = connect_address(address)?;
        stream.set_read_timeout(Some(Duration::from_secs(10)))?;
        let uid = current_uid().to_string();
        let hex: String = uid.bytes().map(|b| format!("{b:02x}")).collect();
        stream.write_all(format!("\0AUTH EXTERNAL {hex}\r\n").as_bytes())?;
        let mut line = Vec::new();
        let mut one = [0u8; 1];
        while !line.ends_with(b"\r\n") {
            if stream.read(&mut one)? == 0 || line.len() > 4096 {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidData,
                    "authentication failed",
                ));
            }
            line.push(one[0]);
        }
        if !line.starts_with(b"OK") {
            return Err(io::Error::new(
                io::ErrorKind::PermissionDenied,
                "the bus refused the login",
            ));
        }
        stream.write_all(b"BEGIN\r\n")?;
        let mut conn = Conn {
            stream,
            buf: Vec::new(),
            queue: std::collections::VecDeque::new(),
            skip: 0,
            serial: 0,
            unique: String::new(),
        };
        let hello = Msg::call(
            "org.freedesktop.DBus",
            "/org/freedesktop/DBus",
            "org.freedesktop.DBus",
            "Hello",
            &[],
        );
        let reply = conn.call(hello, Duration::from_secs(10))?;
        let values = reply
            .values()
            .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?;
        conn.unique = values.first().and_then(Val::text).unwrap_or("").to_string();
        Ok(conn)
    }

    pub fn send(&mut self, msg: &mut Msg) -> io::Result<u32> {
        self.serial = self.serial.wrapping_add(1).max(1);
        msg.serial = self.serial;
        self.stream.write_all(&msg.encode())?;
        Ok(self.serial)
    }

    pub fn recv(&mut self, wait: Duration) -> io::Result<Option<Msg>> {
        if let Some(msg) = self.queue.pop_front() {
            return Ok(Some(msg));
        }
        self.receive(wait)
    }

    fn receive(&mut self, wait: Duration) -> io::Result<Option<Msg>> {
        loop {
            if self.skip > 0 {
                let drop = self.skip.min(self.buf.len());
                self.buf.drain(..drop);
                self.skip -= drop;
            }
            if self.skip == 0 {
                match parse_message(&self.buf) {
                    Ok(Step::Got(msg, used)) => {
                        self.buf.drain(..used);
                        return Ok(Some(*msg));
                    }
                    Ok(Step::Skip(total)) => {
                        self.skip = total;
                        continue;
                    }
                    Ok(Step::Need) => {}
                    Err(text) => return Err(io::Error::new(io::ErrorKind::InvalidData, text)),
                }
            }
            self.stream
                .set_read_timeout(Some(wait.max(Duration::from_millis(1))))?;
            let mut chunk = [0u8; 8192];
            match self.stream.read(&mut chunk) {
                Ok(0) => {
                    return Err(io::Error::new(
                        io::ErrorKind::UnexpectedEof,
                        "the bus closed",
                    ))
                }
                Ok(n) => self.buf.extend_from_slice(&chunk[..n]),
                Err(e)
                    if matches!(
                        e.kind(),
                        io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
                    ) =>
                {
                    return Ok(None)
                }
                Err(e) if e.kind() == io::ErrorKind::Interrupted => {}
                Err(e) => return Err(e),
            }
        }
    }

    pub fn call(&mut self, mut msg: Msg, limit: Duration) -> io::Result<Msg> {
        let serial = self.send(&mut msg)?;
        let started = std::time::Instant::now();
        loop {
            let left = limit.saturating_sub(started.elapsed());
            if left.is_zero() {
                return Err(io::Error::new(io::ErrorKind::TimedOut, "no reply"));
            }
            if let Some(reply) = self.receive(left)? {
                if reply.reply_serial == Some(serial) {
                    if reply.kind == ERROR {
                        return Err(io::Error::other(reply.error.unwrap_or_default()));
                    }
                    return Ok(reply);
                }
                if self.queue.len() < 64 {
                    self.queue.push_back(reply);
                }
            }
        }
    }

    pub fn request_name(&mut self, name: &str) -> io::Result<u32> {
        let msg = Msg::call(
            "org.freedesktop.DBus",
            "/org/freedesktop/DBus",
            "org.freedesktop.DBus",
            "RequestName",
            &[Val::Str(name.into()), Val::U32(0)],
        );
        let reply = self.call(msg, Duration::from_secs(10))?;
        match reply.values().ok().and_then(|v| v.into_iter().next()) {
            Some(Val::U32(code)) => Ok(code),
            _ => Err(io::Error::new(
                io::ErrorKind::InvalidData,
                "bad RequestName reply",
            )),
        }
    }
}
