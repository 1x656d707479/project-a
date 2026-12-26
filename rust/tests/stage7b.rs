mod common;

use common::{pa, scratch};
use pa::dbus::{entry, marshal, unmarshal, Conn, Msg, Val, CALL, ERROR, RETURN};
use pa::json::{self, Value};
use pa::portal::{
    build_request, decode_path, drop_key, path_for, read_result, service_text, set_key, uri_for,
};
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::PermissionsExt;
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::Path;
use std::time::Duration;

const KEY: &str = "org.freedesktop.impl.portal.FileChooser";

fn round(values: Vec<Val>) -> (String, Vec<u8>) {
    let (sig, body) = marshal(&values);
    assert_eq!(unmarshal(&sig, &body), Ok(values), "sig {sig}");
    (sig, body)
}

fn bytes(text: &[u8]) -> Val {
    Val::Array("y".into(), text.iter().map(|b| Val::Byte(*b)).collect())
}

#[test]
fn scalars_and_strings_round_trip() {
    let (sig, body) = round(vec![
        Val::Str("héllo".into()),
        Val::Path("/org/x".into()),
        Val::Sig("a{sv}".into()),
        Val::U32(7),
        Val::Bool(true),
        Val::Bool(false),
        Val::Byte(9),
        Val::U16(65535),
        Val::I32(-5),
        Val::I64(-1 << 40),
        Val::U64(u64::MAX),
        Val::F64(1.5),
    ]);
    assert_eq!(sig, "sogubbyqixtd");
    assert!(!body.is_empty());
    let (sig, body) = marshal(&[Val::Bool(true)]);
    assert_eq!((sig.as_str(), body), ("b", vec![1, 0, 0, 0]));
    let (_, body) = marshal(&[Val::Str("ab".into())]);
    assert_eq!(body, vec![2, 0, 0, 0, b'a', b'b', 0]);
    let (_, body) = marshal(&[Val::Sig("u".into())]);
    assert_eq!(body, vec![1, b'u', 0]);
}

#[test]
fn variants_dicts_and_nested_arrays_round_trip() {
    let options = Val::Array(
        "{sv}".into(),
        vec![
            entry("multiple", Val::Bool(true)),
            entry("title", Val::Str("t".into())),
            entry("n", Val::U32(3)),
            entry("inner", Val::Variant(Box::new(Val::Byte(1)))),
        ],
    );
    let (sig, _) = round(vec![Val::Path("/h".into()), options]);
    assert_eq!(sig, "oa{sv}");

    let (sig, _) = round(vec![Val::Array(
        "ay".into(),
        vec![bytes(b"ab\0"), bytes(b""), bytes(b"/x")],
    )]);
    assert_eq!(sig, "aay");

    let filters = Val::Array(
        "(sa(us))".into(),
        vec![
            Val::Struct(vec![
                Val::Str("Images".into()),
                Val::Array(
                    "(us)".into(),
                    vec![
                        Val::Struct(vec![Val::U32(0), Val::Str("*.png".into())]),
                        Val::Struct(vec![Val::U32(1), Val::Str("image/*".into())]),
                    ],
                ),
            ]),
            Val::Struct(vec![
                Val::Str("None".into()),
                Val::Array("(us)".into(), vec![]),
            ]),
        ],
    );
    let (sig, _) = round(vec![filters]);
    assert_eq!(sig, "a(sa(us))");

    let (sig, body) = round(vec![Val::Variant(Box::new(Val::Str("x".into())))]);
    assert_eq!(sig, "v");
    assert_eq!(&body[..3], &[1, b's', 0]);
}

#[test]
fn empty_arrays_and_alignment() {
    let (sig, body) = round(vec![Val::Array("s".into(), vec![])]);
    assert_eq!((sig.as_str(), body), ("as", vec![0, 0, 0, 0]));
    round(vec![Val::Array("{sv}".into(), vec![])]);

    let (_, body) = round(vec![
        Val::Byte(1),
        Val::Array("t".into(), vec![Val::U64(7)]),
    ]);
    assert_eq!(body.len(), 16);
    assert_eq!(&body[4..8], &8u32.to_le_bytes());
    assert_eq!(&body[8..16], &7u64.to_le_bytes());

    let (_, body) = round(vec![Val::Byte(1), Val::Array("t".into(), vec![])]);
    assert_eq!(body.len(), 8);

    let (_, body) = round(vec![
        Val::Str("a".into()),
        Val::Array("t".into(), vec![Val::U64(9)]),
    ]);
    assert_eq!(body.len(), 24);
    assert_eq!(&body[8..12], &8u32.to_le_bytes());

    let (_, body) = round(vec![
        Val::Byte(1),
        Val::Struct(vec![Val::Byte(2), Val::U32(3)]),
    ]);
    assert_eq!(body.len(), 16);
    assert_eq!(body[8], 2);

    let (_, body) = round(vec![Val::Byte(1), Val::U32(5), Val::Byte(2), Val::U64(6)]);
    assert_eq!(body.len(), 24);
}

#[test]
fn int16_takes_two_bytes() {
    let (sig, body) = marshal(&[Val::I16(-2)]);
    assert_eq!(sig, "n");
    assert_eq!(body, vec![0xfe, 0xff]);
    round(vec![Val::I16(1), Val::I16(2)]);
}

#[test]
fn malformed_input_is_rejected() {
    assert!(unmarshal("s", &[5, 0, 0, 0, b'a']).is_err());
    assert!(unmarshal("u", &[1, 2]).is_err());
    assert!(unmarshal("s", &[1, 0, 0, 0, b'a', 1]).is_err());
    assert!(unmarshal("s", &[1, 0, 0, 0, b'a']).is_err());
    assert!(unmarshal("g", &[3, b'a']).is_err());
    assert!(unmarshal("", &[]).unwrap().is_empty());

    assert!(unmarshal("z", &[0; 8]).is_err());
    assert!(unmarshal("a", &[0; 8]).is_err());
    assert!(unmarshal("(u", &[0; 8]).is_err());
    assert!(unmarshal("a{s", &[0; 8]).is_err());
    assert!(unmarshal("{su}", &[0; 16]).is_ok());

    assert!(unmarshal("au", &[100, 0, 0, 0, 1, 0, 0, 0]).is_err());
    assert!(unmarshal("au", &[3, 0, 0, 0, 1, 0, 0, 0]).is_err());
    assert!(unmarshal("au", &[0xff, 0xff, 0xff, 0xff]).is_err());
    assert_eq!(
        unmarshal("au", &[4, 0, 0, 0, 1, 0, 0, 0]),
        Ok(vec![Val::Array("u".into(), vec![Val::U32(1)])])
    );

    assert!(unmarshal("v", &[2, b'y', b'y', 0, 1]).is_err());
    assert!(unmarshal("v", &[0, 0]).is_err());
    assert!(unmarshal("v", &[1, b'z', 0, 0]).is_err());
}

#[test]
fn nesting_depth_is_limited() {
    let nested = |depth: usize| {
        let mut body = Vec::new();
        for _ in 0..depth {
            body.extend_from_slice(&[1, b'v', 0]);
        }
        body.extend_from_slice(&[1, b'y', 0, 5]);
        body
    };
    assert!(unmarshal("v", &nested(10)).is_ok());
    assert!(unmarshal("v", &nested(60)).is_err());

    let mut val = Val::Byte(1);
    for _ in 0..40 {
        val = Val::Variant(Box::new(val));
    }
    let (sig, body) = marshal(&[val]);
    assert!(unmarshal(&sig, &body).is_err());
}

fn read_message(stream: &mut UnixStream) -> (Vec<Val>, Vec<u8>) {
    let mut head = [0u8; 16];
    stream.read_exact(&mut head).unwrap();
    let body_len = u32::from_le_bytes(head[4..8].try_into().unwrap()) as usize;
    let fields_len = u32::from_le_bytes(head[12..16].try_into().unwrap()) as usize;
    let padded = (fields_len + 7) & !7;
    let mut rest = vec![0u8; padded + body_len];
    stream.read_exact(&mut rest).unwrap();
    let mut all = head.to_vec();
    all.extend_from_slice(&rest[..fields_len]);
    let header = unmarshal("yyyyuua(yv)", &all).unwrap();
    assert!(rest[fields_len..padded].iter().all(|b| *b == 0));
    (header, rest[padded..].to_vec())
}

fn field(header: &[Val], code: u8) -> Option<&Val> {
    header[6].items().iter().find_map(|f| {
        let parts = f.items();
        match parts.first() {
            Some(Val::Byte(c)) if *c == code => parts.get(1).map(Val::unwrap_variant),
            _ => None,
        }
    })
}

fn serial(header: &[Val]) -> u32 {
    match header[5] {
        Val::U32(n) => n,
        _ => panic!("no serial"),
    }
}

fn answer(stream: &mut UnixStream, header: &[Val], values: &[Val]) {
    let (sig, body) = marshal(values);
    let msg = Msg {
        kind: RETURN,
        reply_serial: Some(serial(header)),
        sig,
        body,
        serial: 900,
        ..Msg::default()
    };
    stream.write_all(&msg.encode()).unwrap();
}

#[test]
fn messages_cross_a_fake_bus() {
    let dir = scratch("fakebus");
    let sock = dir.join("bus");
    let listener = UnixListener::bind(&sock).unwrap();
    let server = std::thread::spawn(move || {
        let (mut stream, _) = listener.accept().unwrap();
        let mut line = Vec::new();
        let mut one = [0u8; 1];
        while !line.ends_with(b"BEGIN\r\n") {
            stream.read_exact(&mut one).unwrap();
            line.push(one[0]);
            if line.ends_with(b"\r\n") && line.starts_with(b"\0AUTH") {
                assert!(line.starts_with(b"\0AUTH EXTERNAL "));
                stream.write_all(b"OK 1234\r\n").unwrap();
                line.clear();
            }
        }
        let (header, body) = read_message(&mut stream);
        assert_eq!(header[0], Val::Byte(b'l'));
        assert_eq!(header[1], Val::Byte(CALL));
        assert_eq!(serial(&header), 1);
        assert!(body.is_empty());
        assert_eq!(
            field(&header, 1),
            Some(&Val::Path("/org/freedesktop/DBus".into()))
        );
        assert_eq!(
            field(&header, 2),
            Some(&Val::Str("org.freedesktop.DBus".into()))
        );
        assert_eq!(field(&header, 3), Some(&Val::Str("Hello".into())));
        assert_eq!(
            field(&header, 6),
            Some(&Val::Str("org.freedesktop.DBus".into()))
        );
        assert_eq!(field(&header, 8), None);
        answer(&mut stream, &header, &[Val::Str(":1.42".into())]);

        let (header, body) = read_message(&mut stream);
        assert_eq!(field(&header, 3), Some(&Val::Str("RequestName".into())));
        assert_eq!(field(&header, 8), Some(&Val::Sig("su".into())));
        assert_eq!(serial(&header), 2);
        assert_eq!(
            unmarshal("su", &body),
            Ok(vec![Val::Str("org.test.Name".into()), Val::U32(0)])
        );
        let unrelated = Msg {
            kind: RETURN,
            reply_serial: Some(777),
            serial: 901,
            ..Msg::default()
        };
        stream.write_all(&unrelated.encode()).unwrap();
        answer(&mut stream, &header, &[Val::U32(1)]);

        let (header, body) = read_message(&mut stream);
        assert_eq!(field(&header, 3), Some(&Val::Str("Wide".into())));
        assert_eq!(body.len() % 8, 0);
        assert_eq!(
            unmarshal("yt", &body),
            Ok(vec![Val::Byte(3), Val::U64(1 << 50)])
        );
        let failure = Msg {
            kind: ERROR,
            reply_serial: Some(serial(&header)),
            error: Some("org.test.Error.Nope".into()),
            serial: 902,
            ..Msg::default()
        };
        stream.write_all(&failure.encode()).unwrap();

        let (header, _) = read_message(&mut stream);
        let _ = serial(&header);
        stream
            .write_all(b"B\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0")
            .unwrap();
        std::thread::sleep(Duration::from_millis(300));
    });

    std::env::set_var(
        "DBUS_SESSION_BUS_ADDRESS",
        format!("unix:path={}", sock.display()),
    );
    let address = pa::dbus::session_address();
    assert!(address.ends_with("/bus"));
    let mut conn = Conn::open(&address).unwrap();
    assert_eq!(conn.unique, ":1.42");
    assert_eq!(conn.request_name("org.test.Name").unwrap(), 1);
    let stray = conn.recv(Duration::from_millis(30)).unwrap().unwrap();
    assert_eq!(stray.reply_serial, Some(777));
    assert!(conn.recv(Duration::from_millis(30)).unwrap().is_none());

    let wide = Msg::call(
        "org.test.Name",
        "/p",
        "org.test.I",
        "Wide",
        &[Val::Byte(3), Val::U64(1 << 50)],
    );
    let error = conn.call(wide, Duration::from_secs(5)).unwrap_err();
    assert_eq!(error.to_string(), "org.test.Error.Nope");

    let last = Msg::call("org.test.Name", "/p", "org.test.I", "Last", &[]);
    let error = conn.call(last, Duration::from_secs(5)).unwrap_err();
    assert_eq!(error.kind(), std::io::ErrorKind::InvalidData);
    server.join().unwrap();
    std::env::remove_var("DBUS_SESSION_BUS_ADDRESS");
}

#[test]
fn encode_round_trips_through_the_header_format() {
    let call = Msg::call(
        "org.d",
        "/o",
        "org.i",
        "M",
        &[Val::Str("x".into()), Val::U32(2)],
    );
    let raw = call.encode();
    assert_eq!(raw[0], b'l');
    assert_eq!(raw[1], CALL);
    assert_eq!(raw[3], 1);
    assert_eq!(raw.len() % 4, 0);
    let fields_len = u32::from_le_bytes(raw[12..16].try_into().unwrap()) as usize;
    let header_end = (16 + fields_len + 7) & !7;
    assert_eq!(&raw[header_end..], call.body.as_slice());
    let header = unmarshal("yyyyuua(yv)", &raw[..16 + fields_len]).unwrap();
    assert_eq!(field(&header, 6), Some(&Val::Str("org.d".into())));
    assert_eq!(field(&header, 8), Some(&Val::Sig("su".into())));
    assert_eq!(call.values().unwrap().len(), 2);

    let reply = Msg::reply_to(
        &Msg {
            serial: 12,
            ..Msg::default()
        },
        &[Val::U32(1)],
    );
    assert_eq!(reply.kind, RETURN);
    assert_eq!(reply.reply_serial, Some(12));
    let failed = Msg::error_to(
        &Msg {
            serial: 13,
            ..Msg::default()
        },
        "org.E",
        "why",
    );
    assert_eq!(failed.kind, ERROR);
    assert_eq!(failed.error.as_deref(), Some("org.E"));
    assert_eq!(failed.values(), Ok(vec![Val::Str("why".into())]));
}

#[test]
fn uris_and_paths() {
    assert_eq!(uri_for("/a b/é"), "file:///a%20b/%C3%A9");
    assert_eq!(uri_for("/x~y_z-.1"), "file:///x~y_z-.1");
    assert_eq!(uri_for("/50%#?"), "file:///50%25%23%3F");
    assert_eq!(uri_for(""), "file://");
    assert_eq!(path_for("file:///a%20b"), "/a b");
    assert_eq!(path_for("file://localhost/tmp/x"), "/tmp/x");
    assert_eq!(path_for("file://localhostx/p"), "localhostx/p");
    assert_eq!(path_for("file://localhost"), "localhost");
    assert_eq!(path_for("http://host/x"), "");
    assert_eq!(path_for("/plain"), "");
    assert_eq!(path_for("file:///100%"), "/100%");
    assert_eq!(path_for("file:///a%4"), "/a%4");
    for p in ["/é ü/ж", "/a%b", "/tab\t/x", "/"] {
        assert_eq!(path_for(&uri_for(p)), p);
    }
}

#[test]
fn byte_strings_decode_to_paths() {
    assert_eq!(decode_path(None), "");
    assert_eq!(decode_path(Some(&bytes(b"/a/b\0"))), "/a/b");
    assert_eq!(decode_path(Some(&bytes(b"/a\0\0"))), "/a");
    assert_eq!(
        decode_path(Some(&Val::Variant(Box::new(bytes(b"/v\0"))))),
        "/v"
    );
    assert_eq!(decode_path(Some(&Val::Str("/s".into()))), "/s");
    assert_eq!(decode_path(Some(&Val::Path("/p".into()))), "/p");
    assert_eq!(decode_path(Some(&Val::U32(1))), "");
}

fn request(method: &str, options: &[Val]) -> Value {
    let text = build_request(method, "req1", "Pick", options).unwrap();
    json::parse(&text).unwrap()
}

fn texts(value: &Value) -> Vec<String> {
    match value {
        Value::List(items) => items
            .iter()
            .map(|v| v.text().unwrap_or("?").to_string())
            .collect(),
        _ => panic!("not a list"),
    }
}

fn spec(kind: u32, text: &str) -> Val {
    Val::Struct(vec![Val::U32(kind), Val::Str(text.into())])
}

fn filter(name: &str, specs: Vec<Val>) -> Val {
    Val::Struct(vec![
        Val::Str(name.into()),
        Val::Array("(us)".into(), specs),
    ])
}

#[test]
fn portal_requests_become_json() {
    assert!(build_request("Bogus", "i", "t", &[]).is_none());

    let plain = build_request("OpenFile", "r9", "Open it", &[]).unwrap();
    assert_eq!(
        plain,
        "{\"acceptLabel\":\"\",\"directory\":false,\"filterIndex\":0,\"filters\":[],\"folder\":\"\",\"id\":\"r9\",\"mode\":\"open\",\"multiple\":false,\"name\":\"\",\"names\":[],\"title\":\"Open it\"}"
    );

    let open = request(
        "OpenFile",
        &[
            entry("multiple", Val::Bool(true)),
            entry("directory", Val::Bool(true)),
            entry("accept_label", Val::Str("_Choose _it".into())),
            entry("current_folder", bytes(b"/home/u\0")),
        ],
    );
    assert_eq!(open.get("mode").and_then(Value::text), Some("open"));
    assert_eq!(open.get("id").and_then(Value::text), Some("req1"));
    assert_eq!(open.get("title").and_then(Value::text), Some("Pick"));
    assert_eq!(open.get("multiple").map(Value::truthy), Some(true));
    assert_eq!(open.get("directory").map(Value::truthy), Some(true));
    assert_eq!(
        open.get("acceptLabel").and_then(Value::text),
        Some("Choose it")
    );
    assert_eq!(open.get("folder").and_then(Value::text), Some("/home/u"));

    let save = request(
        "SaveFile",
        &[entry("current_name", Val::Str("n.txt".into()))],
    );
    assert_eq!(save.get("mode").and_then(Value::text), Some("save"));
    assert_eq!(save.get("name").and_then(Value::text), Some("n.txt"));
    assert_eq!(save.get("multiple").map(Value::truthy), Some(false));

    let many = request(
        "SaveFiles",
        &[entry(
            "files",
            Val::Array("ay".into(), vec![bytes(b"a.txt\0"), bytes(b"b.png\0")]),
        )],
    );
    assert_eq!(many.get("mode").and_then(Value::text), Some("saveFiles"));
    assert_eq!(texts(many.get("names").unwrap()), ["a.txt", "b.png"]);

    let ignored = request(
        "SaveFile",
        &[entry("files", Val::Array("ay".into(), vec![bytes(b"a\0")]))],
    );
    assert!(texts(ignored.get("names").unwrap()).is_empty());
}

#[test]
fn filters_and_current_file_in_requests() {
    let filters = Val::Array(
        "(sa(us))".into(),
        vec![
            filter("Docs", vec![spec(0, "*.txt"), spec(0, "*.md")]),
            filter("Pics", vec![spec(1, "image/*"), spec(1, "application/pdf")]),
            filter("Odd", vec![spec(1, "x/unknown")]),
            filter("Mixed", vec![spec(0, "*.a"), spec(1, "text/plain")]),
        ],
    );
    let current = Val::Struct(vec![
        Val::Str("Pics".into()),
        Val::Array("(us)".into(), vec![]),
    ]);
    let value = request(
        "OpenFile",
        &[
            entry("filters", filters.clone()),
            entry("current_filter", current),
        ],
    );
    let Some(Value::List(list)) = value.get("filters") else {
        panic!("no filters");
    };
    assert_eq!(list.len(), 4);
    assert_eq!(list[0].get("name").and_then(Value::text), Some("Docs"));
    assert_eq!(texts(list[0].get("patterns").unwrap()), ["*.txt", "*.md"]);
    let pics = texts(list[1].get("patterns").unwrap());
    assert!(pics.contains(&"*.png".to_string()));
    assert!(pics.contains(&"*.jpeg".to_string()));
    assert!(pics.contains(&"*.pdf".to_string()));
    assert!(texts(list[2].get("patterns").unwrap()).is_empty());
    assert_eq!(texts(list[3].get("patterns").unwrap()), ["*.a", "*.txt"]);
    assert_eq!(value.get("filterIndex").and_then(Value::int), Some(1));

    let missing = Val::Struct(vec![
        Val::Str("Nope".into()),
        Val::Array("(us)".into(), vec![]),
    ]);
    let value = request(
        "OpenFile",
        &[
            entry("filters", filters.clone()),
            entry("current_filter", missing),
        ],
    );
    assert_eq!(value.get("filterIndex").and_then(Value::int), Some(0));

    let value = request(
        "SaveFile",
        &[entry("current_file", bytes(b"/home/u/docs/a.txt\0"))],
    );
    assert_eq!(
        value.get("folder").and_then(Value::text),
        Some("/home/u/docs")
    );
    assert_eq!(value.get("name").and_then(Value::text), Some("a.txt"));

    let value = request(
        "SaveFile",
        &[
            entry("current_file", bytes(b"/home/u/docs/a.txt\0")),
            entry("current_folder", bytes(b"/tmp\0")),
            entry("current_name", Val::Str("keep.txt".into())),
        ],
    );
    assert_eq!(value.get("folder").and_then(Value::text), Some("/tmp"));
    assert_eq!(value.get("name").and_then(Value::text), Some("keep.txt"));
}

#[test]
fn result_files_are_read_defensively() {
    let dir = scratch("results");
    let put = |name: &str, text: &str| {
        let path = dir.join(name);
        fs::write(&path, text).unwrap();
        path
    };
    assert_eq!(read_result(&dir.join("absent")), (2, vec![]));
    assert_eq!(read_result(&put("bad", "not json")), (2, vec![]));
    assert_eq!(read_result(&put("empty", "")), (2, vec![]));
    assert_eq!(read_result(&put("none", "{}")), (1, vec![]));
    assert_eq!(read_result(&put("neg", "{\"response\":-1}")), (2, vec![]));
    assert_eq!(
        read_result(&put("str", "{\"response\":\"0\"}")),
        (2, vec![])
    );
    assert_eq!(
        read_result(&put(
            "ok",
            "{\"response\":0,\"paths\":[\"/a b\",\"rel\",\"/c\",3]}"
        )),
        (0, vec!["/a b".to_string(), "/c".to_string()])
    );
    assert_eq!(
        read_result(&put("cancel", "{\"response\":1,\"paths\":\"/a\"}")),
        (1, vec![])
    );
    assert_eq!(
        read_result(&put("nopaths", "{\"response\":0}")),
        (0, vec![])
    );
}

#[test]
fn portals_conf_edits() {
    let value = format!("{KEY}=projecta;gtk\n");

    let plain = "[preferred]\ndefault=gtk\n";
    assert_eq!(set_key(plain), format!("{plain}{value}"));

    assert_eq!(set_key(""), format!("[preferred]\n{value}"));
    assert_eq!(
        set_key("default=gtk\n"),
        format!("default=gtk\n[preferred]\n{value}")
    );
    assert_eq!(set_key("[preferred]"), format!("[preferred]\n{value}"));

    let inside = format!("[preferred]\n{KEY}=gtk\ndefault=gtk\n");
    assert_eq!(
        set_key(&inside),
        format!("[preferred]\n{value}default=gtk\n")
    );

    let before_other = "[preferred]\ndefault=gtk\n[other]\na=b\n";
    assert_eq!(
        set_key(before_other),
        format!("[preferred]\ndefault=gtk\n{value}[other]\na=b\n")
    );

    let stray = format!("[preferred]\n[other]\n{KEY}=x\na=b\n");
    assert_eq!(
        set_key(&stray),
        format!("[preferred]\n{value}[other]\na=b\n")
    );

    for text in [
        plain,
        "",
        "default=gtk\n",
        inside.as_str(),
        before_other,
        stray.as_str(),
        "[other]\na=b\n",
        "[preferred]\ndefault=gtk",
    ] {
        let once = set_key(text);
        assert_eq!(set_key(&once), once, "{text:?}");
        assert_eq!(once.matches(KEY).count(), 1, "{text:?}");
    }

    assert_eq!(drop_key(&set_key(plain)), plain);
    assert_eq!(drop_key(&set_key(before_other)), before_other);
    assert_eq!(drop_key(plain), plain);
    assert_eq!(drop_key(&format!("{KEY}=a\n{KEY}=b\nx=y\n")), "x=y\n");
    assert_eq!(drop_key(&format!("  {KEY}=a\n")), format!("  {KEY}=a\n"));
}

#[test]
fn service_files_text() {
    assert_eq!(
        service_text("/opt/pa", "/home/u/qs", "org.x.Y"),
        "[D-BUS Service]\nName=org.x.Y\nExec=/opt/pa portal-backend /home/u/qs\n"
    );
}

fn stub(dir: &Path, name: &str, body: &str) {
    let path = dir.join(name);
    fs::write(&path, format!("#!/bin/sh\n{body}\n")).unwrap();
    fs::set_permissions(&path, fs::Permissions::from_mode(0o755)).unwrap();
}

fn run(args: &[&str]) -> (i32, Vec<String>) {
    let done = pa(args, "");
    (done.code, done.out.lines().map(str::to_string).collect())
}

const PORTAL: &str = "org.freedesktop.impl.portal.desktop.projecta";
const FM1: &str = "org.freedesktop.FileManager1";

#[test]
fn installer_runs_in_a_sandbox() {
    let root = scratch("installer");
    let home = root.join("home");
    let data = root.join("data");
    let conf = root.join("conf");
    let bin = root.join("bin");
    let shell = root.join("shell");
    for d in [&home, &data, &conf, &bin, &shell] {
        fs::create_dir_all(d).unwrap();
    }
    stub(&bin, "busctl", "echo Comm=stubcomm\nexit 0");
    stub(&bin, "systemctl", "exit 0");
    let program = root.join("pa-fake");
    fs::write(&program, "x").unwrap();
    let program = program.to_str().unwrap().to_string();
    let shell_dir = shell.to_str().unwrap().to_string();

    std::env::set_var("HOME", &home);
    std::env::set_var("XDG_DATA_HOME", &data);
    std::env::set_var("XDG_CONFIG_HOME", &conf);
    std::env::set_var("XDG_CURRENT_DESKTOP", "Hyprland:extra");
    std::env::set_var("GTK_USE_PORTAL", "1");
    std::env::set_var("PATH", &bin);

    let conf_dir = conf.join("xdg-desktop-portal");
    let conf_file = conf_dir.join("hyprland-portals.conf");
    let backup = conf_dir.join("hyprland-portals.conf.project-a.bak");
    let service = data.join(format!("dbus-1/services/{PORTAL}.service"));
    let fm1 = data.join(format!("dbus-1/services/{FM1}.service"));
    let portal = data.join("xdg-desktop-portal/portals/projecta.portal");
    let original = "[preferred]\ndefault=hyprland;gtk\n";
    fs::create_dir_all(&conf_dir).unwrap();
    fs::write(&conf_file, original).unwrap();

    let (code, lines) = run(&["portal-install", "status"]);
    assert_eq!(code, 0);
    assert_eq!(
        lines,
        [
            "service no",
            "filemanager1 no",
            "configured no",
            "running yes",
            "owner stubcomm",
            "use_portal 1"
        ]
    );

    let (code, lines) = run(&["portal-install", "install", &program, &shell_dir]);
    assert_eq!(code, 0);
    assert_eq!(
        lines,
        [
            "ok services",
            "ok bus-reload",
            "ok config hyprland-portals.conf",
            "ok restarted"
        ]
    );
    assert_eq!(
        fs::read_to_string(&service).unwrap(),
        service_text(&program, &shell_dir, PORTAL)
    );
    assert_eq!(
        fs::read_to_string(&service).unwrap(),
        format!("[D-BUS Service]\nName={PORTAL}\nExec={program} portal-backend {shell_dir}\n")
    );
    assert_eq!(
        fs::read_to_string(&fm1).unwrap(),
        format!("[D-BUS Service]\nName={FM1}\nExec={program} portal-backend {shell_dir}\n")
    );
    assert_eq!(
        fs::read_to_string(&portal).unwrap(),
        format!("[portal]\nDBusName={PORTAL}\nInterfaces={KEY}\nUseIn=hyprland\n")
    );
    let installed = fs::read_to_string(&conf_file).unwrap();
    assert_eq!(installed, format!("{original}{KEY}=projecta;gtk\n"));
    assert_eq!(fs::read_to_string(&backup).unwrap(), original);

    let (code, lines) = run(&["portal-install", "install", &program, &shell_dir]);
    assert_eq!(code, 0);
    assert_eq!(lines.len(), 4);
    assert_eq!(fs::read_to_string(&conf_file).unwrap(), installed);
    assert_eq!(fs::read_to_string(&backup).unwrap(), original);

    let (_, lines) = run(&["portal-install", "status"]);
    assert_eq!(
        lines,
        [
            "service yes",
            "filemanager1 yes",
            "configured yes",
            "running yes",
            "owner stubcomm",
            "use_portal 1"
        ]
    );

    let (code, lines) = run(&["portal-install", "remove"]);
    assert_eq!(code, 0);
    assert_eq!(
        lines,
        [
            "ok services-removed",
            "ok bus-reload",
            "ok config-restored",
            "ok restarted"
        ]
    );
    assert_eq!(fs::read_to_string(&conf_file).unwrap(), original);
    assert!(!backup.exists());
    assert!(!service.exists() && !fm1.exists() && !portal.exists());

    let (_, lines) = run(&["portal-install", "status"]);
    assert_eq!(
        &lines[..3],
        ["service no", "filemanager1 no", "configured no"]
    );

    fs::write(
        &conf_file,
        format!("[preferred]\n{KEY}=projecta;gtk\nx=y\n"),
    )
    .unwrap();
    let (code, _) = run(&["portal-install", "install", &program, &shell_dir]);
    assert_eq!(code, 0);
    assert!(!backup.exists());
    let (_, lines) = run(&["portal-install", "remove"]);
    assert!(lines.contains(&"ok config-restored".to_string()));
    assert_eq!(
        fs::read_to_string(&conf_file).unwrap(),
        "[preferred]\nx=y\n"
    );

    fs::remove_file(&conf_file).unwrap();
    std::env::remove_var("XDG_CURRENT_DESKTOP");
    let (code, lines) = run(&["portal-install", "install", &program, &shell_dir]);
    assert_eq!(code, 0);
    assert_eq!(lines[2], "ok config portals.conf");
    let plain_conf = conf_dir.join("portals.conf");
    assert!(fs::read_to_string(&plain_conf)
        .unwrap()
        .contains(&format!("{KEY}=projecta;gtk\n")));
    assert!(fs::read_to_string(&portal)
        .unwrap()
        .ends_with("UseIn=hyprland\n"));
    let (_, lines) = run(&["portal-install", "remove"]);
    assert!(lines.contains(&"ok config-restored".to_string()));
    assert!(!fs::read_to_string(&plain_conf).unwrap().contains(KEY));

    stub(&bin, "busctl", "exit 1");
    stub(&bin, "systemctl", "exit 1");
    let (code, lines) = run(&["portal-install", "install", &program, &shell_dir]);
    assert_eq!(code, 0);
    assert_eq!(lines[1], "error bus-reload");
    assert_eq!(lines[3], "error restart");
    let (_, lines) = run(&["portal-install", "status"]);
    assert_eq!(lines[3], "running no");
    assert_eq!(lines[4], "owner ");
    fs::remove_file(bin.join("busctl")).unwrap();
    fs::remove_file(bin.join("systemctl")).unwrap();
    let (code, lines) = run(&["portal-install", "remove"]);
    assert_eq!(code, 0);
    assert_eq!(lines[1], "error bus-reload");
    assert_eq!(lines.last().unwrap(), "error restart");

    installer_validates_its_arguments();
}

fn installer_validates_its_arguments() {
    let root = scratch("installer-args");
    let home = root.join("home");
    let data = root.join("data");
    let conf = root.join("conf");
    for d in [&home, &data, &conf] {
        fs::create_dir_all(d).unwrap();
    }
    std::env::set_var("HOME", &home);
    std::env::set_var("XDG_DATA_HOME", &data);
    std::env::set_var("XDG_CONFIG_HOME", &conf);
    let real = root.join("pa-real");
    fs::write(&real, "x").unwrap();
    let real = real.to_str().unwrap().to_string();

    let usage = (2, vec!["error usage".to_string()]);
    assert_eq!(run(&["portal-install"]), usage);
    assert_eq!(run(&["portal-install", "bogus"]), usage);
    assert_eq!(run(&["portal-install", "install"]), usage);
    assert_eq!(run(&["portal-install", "install", &real]), usage);
    assert_eq!(run(&["portal-install", "install", "pa", "/x"]), usage);
    assert_eq!(run(&["portal-install", "install", &real, "rel"]), usage);

    let spaced = (1, vec!["error path-with-space".to_string()]);
    assert_eq!(
        run(&["portal-install", "install", "/tmp/a b", "/x"]),
        spaced
    );
    assert_eq!(run(&["portal-install", "install", &real, "/x/y z"]), spaced);
    assert_eq!(run(&["portal-install", "install", &real, "/x/50%"]), spaced);
    assert_eq!(
        run(&["portal-install", "install", &real, "/x/q\"q"]),
        spaced
    );
    assert_eq!(
        run(&["portal-install", "install", &real, "/x/t\tt"]),
        spaced
    );

    let missing = (1, vec!["error backend-missing".to_string()]);
    assert_eq!(
        run(&["portal-install", "install", "/nonexistent/pa", "/x"]),
        missing
    );
    assert_eq!(
        run(&["portal-install", "install", root.to_str().unwrap(), "/x"]),
        missing
    );
    assert!(!data.join("dbus-1").exists());
    assert!(!conf.join("xdg-desktop-portal").exists());
}

#[test]
fn empty_containers_are_refused() {
    assert!(pa::dbus::unmarshal("a()", &[0u8; 8]).is_err());
    assert!(pa::dbus::unmarshal("a{s}", &[0u8; 8]).is_err());
    assert!(pa::dbus::unmarshal("()", &[0u8; 8]).is_err());
}

#[test]
fn stray_key_outside_preferred_moves_into_it() {
    let key = "org.freedesktop.impl.portal.FileChooser";
    let out = pa::portal::set_key(&format!("[other]\n{key}=x\na=b\n"));
    let preferred = out.find("[preferred]").unwrap();
    let placed = out.find(&format!("{key}=projecta;gtk")).unwrap();
    assert!(preferred < placed);
    assert_eq!(out.matches(key).count(), 1);
}
