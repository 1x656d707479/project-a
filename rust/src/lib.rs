use std::ffi::OsString;
use std::io::{Read, Write};

pub mod a11y;
pub mod app_audio;
pub mod backdrop_sample;
pub mod bluetooth;
pub mod calc;
pub mod camera_users;
pub mod cameras;
pub mod clipboard;
pub mod data;
pub mod dbus;
pub mod detect_terminal;
pub mod disks;
pub mod files_apps;
pub mod files_op;
pub mod files_register;
pub mod files_tools;
pub mod fonts;
pub mod frame_watch;
pub mod icons;
pub mod input_read;
pub mod input_recognizer;
pub mod json;
pub mod launcher_rank;
pub mod launcher_tools;
pub mod locale_template;
pub mod locales;
pub mod netclients;
pub mod network;
pub mod notification_open;
pub mod notification_sound;
pub mod paste_active;
pub mod path_complete;
pub mod pick_file;
pub mod placeholders;
pub mod portal;
pub mod printers;
pub mod proxy;
pub mod qr;
pub mod record;
pub mod screenshot;
pub mod share_picker;
pub mod shell_keeper;
pub mod shot_elements;
pub mod state_file;
pub mod steam_games;
pub mod system_info;
pub mod system_theme;
pub mod timezone;
pub mod tor;
pub mod touchpad_auto;
pub mod util;
pub mod vpn;
pub mod wallpaper_backend;
pub mod wallpaper_library;
pub mod wallpaper_pause;
pub mod wallpaper_sample;
pub mod wallpaper_state;
pub mod wallpaper_tools;
pub mod wifi;
pub mod worker;
pub mod xkb_list;
pub mod xray;

pub fn run(
    args: &[OsString],
    input: &mut dyn Read,
    out: &mut dyn Write,
    err: &mut dyn Write,
) -> i32 {
    let Some(name) = args.first() else {
        let _ = writeln!(err, "usage: pa <command> [arguments]");
        return 2;
    };
    let rest = &args[1..];
    match name.to_string_lossy().as_ref() {
        "worker" => worker::run(&mut std::io::BufReader::new(input), out),
        "state-file" => state_file::run(rest, input, out),
        "files-places" | "files-info" | "files-devices" | "files-preview" | "files-archive" => {
            files_tools::run_command(name.to_string_lossy().as_ref(), rest, out)
        }
        "files-register" => files_register::run_register(rest, out),
        "files-open" => files_register::run_open(rest),
        "data" => data::run(rest, out, err),
        "portal-backend" => portal::run_backend(rest),
        "portal-install" => portal::run_install(rest, out),
        "icons" => icons::run_command(rest, out),
        "files-op" => files_op::run_command(rest, out),
        "files-apps" => files_apps::run_command(rest, out),
        "wallpaper-library" => wallpaper_library::run_command(rest, out),
        "wallpaper-sample" => wallpaper_sample::run_command(rest, out),
        "wallpaper-backend" => wallpaper_backend::run_command(rest, out),
        "wallpaper-state" => wallpaper_state::run(rest, out),
        "wallpaper-pause" => wallpaper_pause::run(rest, out),
        "input-read" => input_read::run(rest, out),
        "wifi-iface" => wifi::run_iface(out),
        "wifi-speed" => wifi::run_speed(out),
        "wallpaper-tools" => wallpaper_tools::run(out),
        "camera-users" => camera_users::run(out),
        "shell-keeper" => shell_keeper::run(rest),
        "fonts" => fonts::run(rest, out),
        "disks" => disks::run(rest, out),
        "detect-terminal" => detect_terminal::run(out),
        "paste-active" => paste_active::run(rest),
        "touchpad-auto" => touchpad_auto::run(rest, out),
        "xkb-list" => xkb_list::run(rest, out),
        "a11y" => a11y::run_command(rest, out),
        "bluetooth" => bluetooth::run_command(rest, out),
        "cameras" => cameras::run_command(rest, out),
        "tor" => tor::run_command(rest, out),
        "timezone" => timezone::run_command(rest, out),
        "vpn" => vpn::run_command(rest, out),
        "xray" => xray::run_command(rest, input, out),
        "netclients" => netclients::run_command(rest, out),
        "printers" => printers::run_command(rest, out),
        "proxy" => proxy::run_command(rest, out),
        "system-info" => system_info::run_command(out),
        "network" => network::run_command(rest, input, out),
        "system-theme" => system_theme::run_command(rest, out),
        "locales" => locales::run_command(rest, out),
        "locale-template" => locales::run_template(rest, out),
        "notification-sound" => notification_sound::run_command(rest, out),
        "notification-open" => notification_open::run_command(rest),
        "steam-games" => steam_games::run_command(out),
        "backdrop-sample" => backdrop_sample::run_command(out, true),
        "screenshot" => screenshot::run_command(rest, input, out, err),
        "record" => record::run_command(rest, out, err),
        "share-picker" => share_picker::run_command(rest, out, err),
        "frame-watch" => frame_watch::run_command(rest, out),
        "theme-pick" => pick_file::run_theme(rest, out),
        "wallpaper-pick" => pick_file::run_wallpaper(rest, out),
        "clipboard" => clipboard::run_command(rest, input, out),
        "copy-text" => clipboard::copy_text(
            rest.first()
                .map(|a| a.to_string_lossy().into_owned())
                .unwrap_or_default()
                .as_bytes(),
        ),
        "paste-text" => {
            let code = clipboard::copy_text(
                rest.first()
                    .map(|a| a.to_string_lossy().into_owned())
                    .unwrap_or_default()
                    .as_bytes(),
            );
            if code != 0 {
                return code;
            }
            paste_active::run(&rest[1..])
        }
        "radio" | "processes" | "window-probe" | "complete-path" | "file-index" | "script-scan"
        | "script-run" | "play-sound" | "logout" | "which" | "open-dir" | "nvidia-offload" => {
            launcher_tools::run_command(name.to_string_lossy().as_ref(), rest, out)
        }
        _ => {
            let _ = writeln!(err, "pa: unknown command {}", name.to_string_lossy());
            2
        }
    }
}
