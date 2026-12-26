# Project A

A QML desktop shell for [Quickshell](https://quickshell.org) and Hyprland: bar, popups, launcher, settings, notifications, screenshots and screen recording. The interface is native in English and Russian.

**This is an alpha.** Expect bugs. It has been used mainly on one Arch laptop.

## Screenshots

![Workspace swipe, launcher, popups and wallpaper colors](screenshots/demo.gif)

![Desktop with the bar and the frame](screenshots/desktop.png)

| Quick settings | Settings |
|---|---|
| ![Quick settings popup](screenshots/quick-settings.png) | ![Settings window](screenshots/settings.png) |

The launcher searches applications, settings and files:

![Launcher with search results](screenshots/launcher.png)

The magnetic frame fills the gaps between tiled windows:

![Two tiled windows joined by the frame](screenshots/magnetic-frame.png)

## Requirements

- Arch Linux or a derivative
- Hyprland 0.57 or newer with a **Lua** config (`hyprland.lua`); the old `hyprland.conf` format is not supported
- Quickshell 0.3.x

## Stable and unstable

| | `stable` | `unstable` |
|---|---|---|
| Package | `project-a` | `project-a-git` |
| Built from | a version tag | the latest commit of the branch |
| Bar, popups, launcher, settings, notifications, screenshots, recording | yes | yes |
| Built-in file manager (tabs, two panes, archives, preview, trash) and its settings page | no | yes |
| Project A as the default folder handler | no | optional |
| Project A windows for the Open and Save dialogs of other applications | no | optional |
| Folders opened from the shell | the default file manager of your system | the same, or Project A if you make it the default |
| New features and fixes that still need manual testing | no | yes |

Choose `stable` for everyday use. Choose `unstable` if you want the file manager or want to help with testing.

**The file manager in `unstable` can lose files. Keep backups.**

The two packages replace each other and cannot be installed together.

## Install

```
git clone https://github.com/1x656d707479/project-a.git
cd project-a/packaging/project-a
yay -Bi .
project-a-setup
```

For `unstable`, use the folder `packaging/project-a-git` instead. `project-a-setup` asks about optional packages, autostart and key bindings. It can start the shell right away; no logout is needed. After an update, run `project-a restart`. To change the keys later, run `project-a-setup --keys`; it also prints the lines for your own Hyprland config.

To see the log, run `project-a log`.

## License

GPL-3.0-only, see [LICENSE](LICENSE). The emoji data is derived from Unicode CLDR.
