use std::ffi::{OsStr, OsString};
use std::fs::{self, DirBuilder, File, OpenOptions};
use std::io::{Read, Write};
use std::os::unix::ffi::OsStringExt;
use std::os::unix::fs::{DirBuilderExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

fn suffixed(file: &OsStr, suffix: &str) -> PathBuf {
    let mut name = file.to_os_string();
    name.push(suffix);
    PathBuf::from(name)
}

fn temp_path(file: &OsStr) -> PathBuf {
    suffixed(file, &format!(".tmp.{}", std::process::id()))
}

fn private_write(path: &Path, data: &[u8]) -> std::io::Result<()> {
    let _ = fs::remove_file(path);
    let mut handle = OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .custom_flags(0x20000)
        .open(path)?;
    handle.write_all(data)?;
    handle.sync_all()?;
    fs::set_permissions(path, fs::Permissions::from_mode(0o600))
}

fn private_copy(from: &Path, to: &Path) -> std::io::Result<()> {
    let mut source = File::open(from)?;
    let mut target = OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .mode(0o600)
        .open(to)?;
    fs::set_permissions(to, fs::Permissions::from_mode(0o600))?;
    std::io::copy(&mut source, &mut target)?;
    Ok(())
}

pub fn run(args: &[OsString], input: &mut dyn Read, out: &mut dyn Write) -> i32 {
    let action = args
        .first()
        .map(|a| a.to_string_lossy().into_owned())
        .unwrap_or_default();
    let file = args
        .get(1)
        .map(OsString::as_os_str)
        .unwrap_or(OsStr::new(""));
    if file.is_empty() {
        return 2;
    }
    match action.as_str() {
        "read" => {
            if let Ok(mut handle) = File::open(file) {
                let regular = handle.metadata().map(|m| m.is_file()).unwrap_or(false);
                if regular {
                    let _ = fs::set_permissions(file, fs::Permissions::from_mode(0o600));
                    let mut data = Vec::new();
                    if handle.read_to_end(&mut data).is_ok() {
                        let _ = out.write_all(&data);
                    }
                }
            }
            0
        }
        "write" | "write-new" => {
            if action == "write-new" && Path::new(file).exists() {
                return 3;
            }
            if let Some(parent) = Path::new(file).parent() {
                if !parent.as_os_str().is_empty()
                    && DirBuilder::new()
                        .recursive(true)
                        .mode(0o700)
                        .create(parent)
                        .is_err()
                {
                    return 1;
                }
            }
            let data: Vec<u8> = match args.get(2) {
                Some(text) => text.clone().into_vec(),
                None => {
                    let mut buffer = Vec::new();
                    if input.read_to_end(&mut buffer).is_err() {
                        return 1;
                    }
                    buffer
                }
            };
            let tmp = temp_path(file);
            if private_write(&tmp, &data).is_err() {
                let _ = fs::remove_file(&tmp);
                return 1;
            }
            if action == "write-new" {
                let linked = fs::hard_link(&tmp, file);
                let _ = fs::remove_file(&tmp);
                match linked {
                    Ok(()) => 0,
                    Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => 3,
                    Err(_) => 1,
                }
            } else if fs::rename(&tmp, file).is_ok() {
                0
            } else {
                let _ = fs::remove_file(&tmp);
                1
            }
        }
        "quarantine" => {
            if !Path::new(file).is_file() {
                return 0;
            }
            let stamp = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .map(|d| d.as_secs())
                .unwrap_or(0);
            let target = suffixed(file, &format!(".corrupt.{stamp}"));
            if private_copy(Path::new(file), &target).is_err() {
                let _ = fs::remove_file(&target);
                return 1;
            }
            let _ = fs::remove_file(file);
            0
        }
        _ => 2,
    }
}
