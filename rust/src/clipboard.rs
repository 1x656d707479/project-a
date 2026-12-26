use std::ffi::OsString;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{DirBuilderExt, OpenOptionsExt, PermissionsExt};
use std::path::Path;
use std::process::{Command, Stdio};

use crate::util::{capture, has_program, run, Options};

const TEXT_LIMIT: u64 = 4_000_000;
const TEXT_CHARS: usize = 1_000_000;
const IMAGE_LIMIT: u64 = 33_554_432;
const HINT: &str = "x-kde-passwordManagerHint";

pub fn base64(data: &[u8]) -> String {
    const TABLE: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut text = String::with_capacity(data.len().div_ceil(3) * 4);
    for chunk in data.chunks(3) {
        let b = [
            chunk[0],
            chunk.get(1).copied().unwrap_or(0),
            chunk.get(2).copied().unwrap_or(0),
        ];
        text.push(TABLE[(b[0] >> 2) as usize] as char);
        text.push(TABLE[(((b[0] & 3) << 4) | (b[1] >> 4)) as usize] as char);
        text.push(if chunk.len() > 1 {
            TABLE[(((b[1] & 15) << 2) | (b[2] >> 6)) as usize] as char
        } else {
            '='
        });
        text.push(if chunk.len() > 2 {
            TABLE[(b[2] & 63) as usize] as char
        } else {
            '='
        });
    }
    text
}

const K: [u32; 64] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

pub struct Sha256 {
    state: [u32; 8],
    block: Vec<u8>,
    length: u64,
}

impl Default for Sha256 {
    fn default() -> Self {
        Self::new()
    }
}

impl Sha256 {
    pub fn new() -> Self {
        Sha256 {
            state: [
                0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab,
                0x5be0cd19,
            ],
            block: Vec::with_capacity(64),
            length: 0,
        }
    }

    fn compress(&mut self, chunk: &[u8]) {
        let mut w = [0u32; 64];
        for (i, word) in chunk.chunks(4).enumerate() {
            w[i] = u32::from_be_bytes([word[0], word[1], word[2], word[3]]);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16]
                .wrapping_add(s0)
                .wrapping_add(w[i - 7])
                .wrapping_add(s1);
        }
        let mut v = self.state;
        for i in 0..64 {
            let s1 = v[4].rotate_right(6) ^ v[4].rotate_right(11) ^ v[4].rotate_right(25);
            let ch = (v[4] & v[5]) ^ (!v[4] & v[6]);
            let t1 = v[7]
                .wrapping_add(s1)
                .wrapping_add(ch)
                .wrapping_add(K[i])
                .wrapping_add(w[i]);
            let s0 = v[0].rotate_right(2) ^ v[0].rotate_right(13) ^ v[0].rotate_right(22);
            let maj = (v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2]);
            let t2 = s0.wrapping_add(maj);
            v[7] = v[6];
            v[6] = v[5];
            v[5] = v[4];
            v[4] = v[3].wrapping_add(t1);
            v[3] = v[2];
            v[2] = v[1];
            v[1] = v[0];
            v[0] = t1.wrapping_add(t2);
        }
        for (slot, value) in self.state.iter_mut().zip(v) {
            *slot = slot.wrapping_add(value);
        }
    }

    pub fn update(&mut self, data: &[u8]) {
        self.length += data.len() as u64;
        let mut rest = data;
        if !self.block.is_empty() {
            let need = 64 - self.block.len();
            let take = need.min(rest.len());
            self.block.extend_from_slice(&rest[..take]);
            rest = &rest[take..];
            if self.block.len() == 64 {
                let full = std::mem::take(&mut self.block);
                self.compress(&full);
            }
        }
        while rest.len() >= 64 {
            self.compress(&rest[..64]);
            rest = &rest[64..];
        }
        self.block.extend_from_slice(rest);
    }

    pub fn finish(mut self) -> String {
        let bits = self.length * 8;
        let mut tail = std::mem::take(&mut self.block);
        tail.push(0x80);
        while tail.len() % 64 != 56 {
            tail.push(0);
        }
        tail.extend_from_slice(&bits.to_be_bytes());
        for chunk in tail.chunks(64) {
            self.compress(chunk);
        }
        self.state
            .iter()
            .map(|word| format!("{word:08x}"))
            .collect()
    }
}

pub fn sha256_hex(data: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(data);
    hasher.finish()
}

pub fn sha256_file(path: &std::path::Path) -> Option<String> {
    let mut file = fs::File::open(path).ok()?;
    let mut hasher = Sha256::new();
    let mut buffer = vec![0u8; 65536];
    loop {
        let count = file.read(&mut buffer).ok()?;
        if count == 0 {
            break;
        }
        hasher.update(&buffer[..count]);
    }
    Some(hasher.finish())
}

fn hidden() -> bool {
    capture("wl-paste", &["--list-types"])
        .map(|done| {
            String::from_utf8_lossy(&done.stdout)
                .lines()
                .any(|line| line == HINT)
        })
        .unwrap_or(false)
}

fn drain(input: &mut dyn Read) {
    let _ = std::io::copy(input, &mut std::io::sink());
}

pub fn mime_for(raw: &str) -> String {
    let text = raw.trim();
    if text.starts_with("image/")
        && text.len() < 64
        && text
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"/+-._".contains(&b))
    {
        text.to_string()
    } else {
        "image/png".to_string()
    }
}

pub fn ocr_language(langs: &str) -> &'static str {
    if langs.lines().any(|line| line == "rus") {
        "rus+eng"
    } else {
        "eng"
    }
}

fn tighten(path: &Path, mode: u32) {
    let _ = fs::set_permissions(path, fs::Permissions::from_mode(mode));
}

fn tighten_files(dir: &Path) {
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    for entry in entries.flatten() {
        let Ok(kind) = entry.file_type() else {
            continue;
        };
        if kind.is_file() {
            tighten(&entry.path(), 0o600);
        } else if kind.is_dir() {
            tighten_files(&entry.path());
        }
    }
}

pub fn init(data: &Path, images: &Path) {
    for dir in [data, images] {
        let _ = fs::DirBuilder::new()
            .recursive(true)
            .mode(0o700)
            .create(dir);
        tighten(dir, 0o700);
    }
    tighten(&data.join("history.json"), 0o600);
    tighten(&data.join("history.json.bak"), 0o600);
    tighten_files(images);
}

fn text_watch(input: &mut dyn Read, out: &mut dyn Write) -> i32 {
    if hidden() {
        drain(input);
        let _ = writeln!(out);
        return 0;
    }
    let mut data = Vec::new();
    let _ = input.take(TEXT_LIMIT).read_to_end(&mut data);
    if String::from_utf8_lossy(&data).encode_utf16().count() > TEXT_CHARS {
        drain(input);
        data.clear();
    }
    let _ = writeln!(out, "{}", base64(&data));
    0
}

fn image_watch(dir: &Path, input: &mut dyn Read, out: &mut dyn Write) -> i32 {
    if hidden() {
        drain(input);
        return 0;
    }
    let stamp = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos())
        .unwrap_or(0);
    let temp = dir.join(format!(".tmp.{}.{stamp}", std::process::id()));
    let Ok(mut file) = fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&temp)
    else {
        return 0;
    };
    let mut data = Vec::new();
    let _ = input.take(IMAGE_LIMIT + 1).read_to_end(&mut data);
    let stored = file.write_all(&data).is_ok();
    drop(file);
    if !stored || data.is_empty() || data.len() as u64 > IMAGE_LIMIT {
        let _ = fs::remove_file(&temp);
        return 0;
    }
    let target = dir.join(format!("{}.img", sha256_hex(&data)));
    if fs::rename(&temp, &target).is_err() {
        let _ = fs::remove_file(&temp);
        return 0;
    }
    let _ = writeln!(out, "{}\t{}", target.display(), data.len());
    0
}

pub fn copy_text(text: &[u8]) -> i32 {
    let Ok(mut child) = Command::new("wl-copy")
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
    else {
        return 127;
    };
    if let Some(mut pipe) = child.stdin.take() {
        let _ = pipe.write_all(text);
    }
    match child.wait() {
        Ok(status) if status.success() => 0,
        _ => 1,
    }
}

fn copy_image(path: &str) -> i32 {
    if path.starts_with('-') {
        return 2;
    }
    let mime = capture("file", &["-b", "--mime-type", path])
        .map(|done| mime_for(&String::from_utf8_lossy(&done.stdout)))
        .unwrap_or_else(|| "image/png".to_string());
    let Ok(file) = fs::File::open(path) else {
        return 1;
    };
    let Ok(mut child) = Command::new("wl-copy")
        .args(["--type", &mime])
        .stdin(Stdio::from(file))
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
    else {
        return 127;
    };
    match child.wait() {
        Ok(status) if status.success() => 0,
        _ => 1,
    }
}

fn ocr(path: &str, out: &mut dyn Write) -> i32 {
    if path.starts_with('-') {
        return 2;
    }
    if !has_program("tesseract") {
        return 127;
    }
    let langs = run(
        "tesseract",
        &["--list-langs"],
        &Options {
            timeout: Some(10),
            merge: false,
            env: &[],
        },
    )
    .map(|done| done.text)
    .unwrap_or_default();
    let lang = ocr_language(&langs);
    let options = Options {
        timeout: Some(120),
        merge: false,
        env: &[],
    };
    match run("tesseract", &[path, "stdout", "-l", lang], &options) {
        Some(done) => {
            let _ = out.write_all(done.text.as_bytes());
            done.code.unwrap_or(1)
        }
        None => 127,
    }
}

pub fn run_command(args: &[OsString], input: &mut dyn Read, out: &mut dyn Write) -> i32 {
    let arg = |i: usize| {
        args.get(i)
            .map(|a| a.to_string_lossy().into_owned())
            .unwrap_or_default()
    };
    match arg(0).as_str() {
        "init" => {
            init(Path::new(&arg(1)), Path::new(&arg(2)));
            0
        }
        "text-watch" => text_watch(input, out),
        "image-watch" => image_watch(Path::new(&arg(1)), input, out),
        "copy-text" => copy_text(arg(1).as_bytes()),
        "copy-image" => copy_image(&arg(1)),
        "ocr" => ocr(&arg(1), out),
        _ => 2,
    }
}
