use std::io::Write;

pub const EMOJI: &str = include_str!("../data/emoji.json");
pub const SETTINGS_INDEX: &str = include_str!("../data/settings-index.json");

pub fn run(args: &[std::ffi::OsString], out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let name = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let text = match name.as_str() {
        "emoji" => EMOJI,
        "settings-index" => SETTINGS_INDEX,
        _ => {
            let _ = writeln!(err, "usage: data emoji|settings-index");
            return 2;
        }
    };
    let _ = out.write_all(text.as_bytes());
    0
}
