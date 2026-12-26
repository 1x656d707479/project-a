use std::io::{BufRead, Write};

use crate::calc;
use crate::input_recognizer;
use crate::json::{parse, Value};
use crate::launcher_rank;
use crate::path_complete;
use crate::placeholders;
use crate::qr;

fn dispatch(name: &str, args: &[Value]) -> Option<Value> {
    match name {
        "launcher-search" => Some(launcher_rank::call_search(args)),
        "launcher-bump" => Some(launcher_rank::call_bump(args)),
        "launcher-migrate" => Some(launcher_rank::call_migrate(args)),
        "placeholders-arguments" => Some(placeholders::call_arguments(args)),
        "placeholders-render" => Some(placeholders::call_render(args)),
        "placeholders-snippet" => Some(placeholders::call_snippet(args)),
        "calc" => Some(calc::call(args)),
        "input-parse" => Some(input_recognizer::call_parse(args)),
        "input-color" => Some(input_recognizer::call_color(args)),
        "input-classify" => Some(input_recognizer::call_classify(args)),
        "input-kind" => Some(input_recognizer::call_kind(args)),
        "qr" => Some(qr::call(args)),
        "path-complete" => Some(path_complete::call(args)),
        _ => None,
    }
}

pub fn handle(line: &str) -> String {
    let Some(request) = parse(line) else {
        return "{\"ok\":false,\"error\":\"bad json\"}".to_string();
    };
    let id = request.get("id").cloned().unwrap_or(Value::Null);
    let name = request.get("fn").and_then(Value::text).unwrap_or("");
    let args = match request.get("args") {
        Some(Value::List(items)) => items.clone(),
        _ => Vec::new(),
    };
    let reply = match dispatch(name, &args) {
        Some(result) => Value::Map(vec![
            ("id".into(), id),
            ("ok".into(), Value::Bool(true)),
            ("result".into(), result),
        ]),
        None => Value::Map(vec![
            ("id".into(), id),
            ("ok".into(), Value::Bool(false)),
            (
                "error".into(),
                Value::Text(format!("unknown function {name}")),
            ),
        ]),
    };
    reply.compact_sorted()
}

pub fn run(input: &mut dyn BufRead, out: &mut dyn Write) -> i32 {
    let mut line = String::new();
    loop {
        line.clear();
        match input.read_line(&mut line) {
            Ok(0) | Err(_) => return 0,
            Ok(_) => {}
        }
        let text = line.trim_end_matches(['\n', '\r']);
        if text.is_empty() {
            continue;
        }
        if writeln!(out, "{}", handle(text)).is_err() || out.flush().is_err() {
            return 0;
        }
    }
}
