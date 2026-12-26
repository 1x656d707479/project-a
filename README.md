# Project A

A QML desktop shell for [Quickshell](https://quickshell.org) and Hyprland: bar, popups, launcher, settings, notifications, screenshots and screen recording. The interface is in English and Russian.

**This is an alpha.** Expect bugs. It has been used mainly on one Arch laptop.

## Requirements

- Arch Linux or a derivative
- Hyprland 0.57 or newer with a **Lua** config (`hyprland.lua`); the old `hyprland.conf` format is not supported
- Quickshell 0.3.x

## Branches

| Branch | Package | Contents |
|---|---|---|
| `stable` | `project-a` | the shell without the file manager |
| `unstable` | `project-a-git` | everything, including the file manager and untested parts |

**The file manager in `unstable` can lose files. Keep backups.**

## Install

```
git clone https://github.com/1x656d707479/project-a.git
cd project-a/packaging/project-a
yay -Bi .
project-a-setup
```

Use `packaging/project-a-git` for the unstable package. `project-a-setup` asks about optional packages, autostart and key bindings. Log out and back in afterwards. The log is shown by `project-a log`.

## Установка

Это альфа, возможны ошибки. Нужны Arch или производный дистрибутив, Hyprland 0.57+ с конфигом на **Lua** и Quickshell 0.3.x. Команды те же, что выше. `project-a-setup` спросит про пакеты, автозапуск и клавиши.

**Файловый менеджер в ветке `unstable` может потерять файлы. Делайте резервные копии.**

## License

GPL-3.0-only, see [LICENSE](LICENSE). The emoji data is derived from Unicode CLDR.
