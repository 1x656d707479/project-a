#!/usr/bin/env bash
set -euo pipefail

self=$(readlink -f "${BASH_SOURCE[0]}")
here=$(dirname "$self")
stamp=$(date +%Y%m%d-%H%M%S)
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
cache_home=${XDG_CACHE_HOME:-$HOME/.cache}
shell_dest=$config_home/quickshell
pa_dest=$data_home/project-a/bin/pa
build_dir=$cache_home/project-a/target
build_src=$cache_home/project-a/src
hypr_dir=$config_home/hypr
hypr_main=$hypr_dir/hyprland.lua
hypr_mine=$hypr_dir/project-a.lua
dry=0
lang=en
mode=source
code=
rust=
variant=folder
has_files=0
wanted=()
autostart=0
keys_only=0
key=
used_keys=()
lines=()

case ${1:-} in
    "") ;;
    --dry-run) dry=1 ;;
    --keys) keys_only=1 ;;
    -h | --help)
        echo "Usage: $(basename "$0") [--dry-run | --keys]"
        echo "  --dry-run  ask everything, change nothing"
        echo "  --keys     set up only autostart and key bindings in Hyprland"
        exit 0
        ;;
    *)
        echo "unknown option: $1" >&2
        exit 2
        ;;
esac

t() {
    if [[ $lang == ru ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi
}

say() {
    printf '%s\n' "$(t "$1" "$2")"
}

title() {
    printf '\n== %s\n' "$(t "$1" "$2")"
}

die() {
    printf '%s\n' "$(t "$1" "$2")" >&2
    exit 1
}

ask() {
    local hint reply
    if [[ $3 == y ]]; then hint='[Y/n]'; else hint='[y/N]'; fi
    while true; do
        read -r -p "$(t "$1" "$2") $hint " reply || die "Ввод закрыт, выхожу." "Input closed, exiting."
        case ${reply:-$3} in
            y | Y | yes | д | Д | да) return 0 ;;
            n | N | no | н | Н | нет) return 1 ;;
        esac
    done
}

run() {
    if ((dry)); then
        printf '  [dry-run] %s\n' "${*@Q}"
    else
        "$@"
    fi
}

choose_language() {
    local fallback=2 reply
    if [[ ${LC_ALL:-${LC_MESSAGES:-${LANG:-}}} == ru* ]]; then fallback=1; fi
    read -r -p "Язык / Language: 1) Русский  2) English [$fallback] " reply || exit 1
    if [[ ${reply:-$fallback} == 1 ]]; then lang=ru; else lang=en; fi
}

find_sources() {
    local dir candidates
    if [[ $here == /usr/* && -f /usr/share/project-a/shell.qml ]]; then
        mode=package
        return 0
    fi
    if [[ -n ${PROJECT_A_CODE:-} ]]; then
        candidates=("$PROJECT_A_CODE")
    else
        candidates=("$here/../quickshell" "$here/../../quickshell-code")
    fi
    for dir in "${candidates[@]}"; do
        if [[ -f $dir/shell.qml ]]; then
            code=$(cd "$dir" && pwd -P)
            break
        fi
    done
    [[ -n $code ]] || die "Не найден код оболочки (shell.qml). Укажите путь: PROJECT_A_CODE=/путь bash setup.sh" "The shell code (shell.qml) was not found. Set the path: PROJECT_A_CODE=/path bash setup.sh"
    dir=${PROJECT_A_RUST:-$here/../rust}
    [[ -f $dir/Cargo.toml ]] || die "Не найден rust/Cargo.toml. Укажите путь: PROJECT_A_RUST=/путь bash setup.sh" "rust/Cargo.toml was not found. Set the path: PROJECT_A_RUST=/path bash setup.sh"
    rust=$(cd "$dir" && pwd -P)
}

choose_variant() {
    local branch options=() i reply
    if [[ $mode == package ]]; then
        if [[ -d /usr/share/project-a/modules/files ]]; then has_files=1; fi
        return 0
    fi
    if [[ ! -e $shell_dest || $(readlink -f "$shell_dest") != "$code" ]]; then
        for branch in stable unstable personal; do
            if git -C "$code" rev-parse -q --verify "refs/heads/$branch" >/dev/null 2>&1 && git -C "$rust" rev-parse -q --verify "refs/heads/$branch" >/dev/null 2>&1; then
                options+=("$branch")
            fi
        done
    fi
    if ((${#options[@]} > 1)); then
        title "Версия" "Version"
        for i in "${!options[@]}"; do
            case ${options[i]} in
                stable) printf '%s) stable: %s\n' "$((i + 1))" "$(t "без файлового менеджера" "without the file manager")" ;;
                unstable) printf '%s) unstable: %s\n' "$((i + 1))" "$(t "всё, включая непроверенное и файловый менеджер" "everything, including untested parts and the file manager")" ;;
                personal) printf '%s) personal: %s\n' "$((i + 1))" "$(t "unstable и личные модули" "unstable and the personal modules")" ;;
            esac
        done
        while true; do
            read -r -p "$(t "Какую поставить?" "Which one?") [1] " reply || die "Ввод закрыт, выхожу." "Input closed, exiting."
            reply=${reply:-1}
            if [[ $reply =~ ^[1-9]$ ]] && ((reply <= ${#options[@]})); then break; fi
        done
        variant=${options[reply - 1]}
    fi
    if [[ $variant == folder ]]; then
        if [[ -d $code/modules/files ]]; then has_files=1; fi
    elif git -C "$code" cat-file -e "$variant:./modules/files/FileManager.qml" 2>/dev/null; then
        has_files=1
    fi
}

group() {
    local fallback=$1 ru=$2 en=$3 missing="" item option found
    local -a choices
    shift 3
    for item in "$@"; do
        IFS='|' read -r -a choices <<<"$item"
        found=0
        for option in "${choices[@]}"; do
            if pacman -T "$option" >/dev/null; then
                found=1
                break
            fi
        done
        if ((!found)); then missing+="${missing:+$'\n'}${choices[0]}"; fi
    done
    if [[ -z $missing ]]; then
        printf '\n%s: %s\n' "$(t "$ru" "$en")" "$(t "всё уже установлено" "already installed")"
        return 0
    fi
    printf '\n%s\n  %s %s\n' "$(t "$ru" "$en")" "$(t "не хватает:" "missing:")" "${missing//$'\n'/ }"
    if ask "  Установить?" "  Install?" "$fallback"; then
        mapfile -t -O "${#wanted[@]}" wanted <<<"$missing"
    fi
    return 0
}

choose_packages() {
    title "Зависимости" "Dependencies"
    say "То, что уже стоит, пропускается." "Packages that are already installed are skipped."
    say "Если есть подходящая замена (например, из KDE), берётся она: диалоги xdg-desktop-portal-kde, kdialog, konsole." "An installed replacement is used when there is one, for example from KDE: xdg-desktop-portal-kde dialogs, kdialog, konsole."
    group y "Основа (без неё оболочка не запустится)" "Core (the shell does not start without it)" \
        quickshell hyprland adwaita-fonts adwaita-icon-theme ttf-jetbrains-mono-nerd pipewire polkit fontconfig coreutils tar file desktop-file-utils xdg-user-dirs 'kitty|konsole|foot|alacritty'
    if [[ $mode == source ]] && ! command -v cargo >/dev/null; then
        group y "Rust для сборки помощника pa" "Rust to build the pa helper" rust
    fi
    group y "Буфер обмена, палитра обоев, открытие папок и дисков" "Clipboard, wallpaper palette, opening folders and drives" \
        wl-clipboard ffmpeg imagemagick xdg-utils glib2 gtk3 udisks2 util-linux
    if ((has_files)); then
        group y "Файловый менеджер: архивы" "File manager: archives" libarchive
    fi
    group y "Окна «Открыть» и «Сохранить» (порталы)" "Open and Save dialogs (portals)" \
        xdg-desktop-portal 'xdg-desktop-portal-gtk|xdg-desktop-portal-kde'
    group y "Показ экрана в программах (вариант от KDE в Hyprland не работает)" "Screen sharing in applications (the KDE one does not work in Hyprland)" \
        xdg-desktop-portal-hyprland
    group y "Снимки и запись экрана (Spectacle от KDE в Hyprland не работает)" "Screenshots and screen recording (KDE Spectacle does not work in Hyprland)" \
        grim slurp hyprpicker tesseract tesseract-data-eng tesseract-data-rus sound-theme-freedesktop ffmpeg wl-clipboard
    group y "Сеть, Bluetooth, звук, яркость, питание" "Network, Bluetooth, sound, brightness, power" \
        networkmanager iw bluez-utils brightnessctl power-profiles-daemon wireplumber libpulse alsa-utils libnotify libcanberra xkeyboard-config pciutils procps-ng
    group y "Обои (картинки)" "Wallpapers (pictures)" 'awww|swww|hyprpaper|swaybg' 'zenity|kdialog|yad|qarma'
    group n "Видеообои (пакет из AUR, собирается на месте)" "Video wallpapers (an AUR package, built locally)" mpvpaper
    group n "Обои Wallpaper Engine (из AUR, долгая и тяжёлая сборка)" "Wallpaper Engine wallpapers (AUR, a long and heavy build)" linux-wallpaperengine-git
    group n "VPN, Tor и Xray (Xray из AUR)" "VPN, Tor and Xray (Xray is from the AUR)" tor wireguard-tools curl zbar xray-bin
    group n "Принтеры, камеры, тема Qt и прочее" "Printers, cameras, the Qt theme and other extras" cups v4l-utils kvantum hyprshutdown wlr-randr
}

install_packages() {
    local p repo=() aur=()
    ((${#wanted[@]})) || return 0
    mapfile -t wanted < <(printf '%s\n' "${wanted[@]}" | sort -u)
    title "Установка пакетов" "Installing packages"
    printf '%s\n' "${wanted[*]}"
    if command -v yay >/dev/null; then
        run yay -S --needed "${wanted[@]}" || ask "Установка не прошла. Продолжить без этих пакетов?" "The installation failed. Continue without these packages?" n || exit 1
        return 0
    fi
    for p in "${wanted[@]}"; do
        if pacman -Si "$p" &>/dev/null; then repo+=("$p"); else aur+=("$p"); fi
    done
    if ((${#repo[@]})); then
        run sudo pacman -S --needed "${repo[@]}" || ask "Установка не прошла. Продолжить без этих пакетов?" "The installation failed. Continue without these packages?" n || exit 1
    fi
    if ((${#aur[@]})); then
        say "yay не найден. Эти пакеты из AUR установите вручную: ${aur[*]}" "yay was not found. Install these AUR packages by hand: ${aur[*]}"
    fi
}

build_pa() {
    local jobs=() source=$rust
    title "Помощник pa (без него настройки не сохраняются)" "The pa helper (settings are not saved without it)"
    ask "Собрать и установить pa в $pa_dest?" "Build pa and install it to $pa_dest?" y || return 0
    if ask "Беречь ресурсы: собирать в 2 потока (дольше, но легче для компьютера)?" "Save resources: build with 2 jobs (slower but lighter)?" y; then
        jobs=(-j 2)
    fi
    if ! command -v cargo >/dev/null && ((!dry)); then
        die "Нет cargo. Установите пакет rust и запустите настройку снова." "cargo is missing. Install the rust package and run the setup again."
    fi
    if [[ $variant != folder ]]; then
        source=$build_src
        if ((dry)); then
            say "  [dry-run] исходники pa из ветки $variant в $build_src" "  [dry-run] pa sources from branch $variant to $build_src"
        else
            rm -rf -- "$build_src"
            mkdir -p "$build_src"
            git -C "$rust" archive "$variant" | tar -x -C "$build_src"
        fi
    fi
    run cargo build --release --locked "${jobs[@]}" --manifest-path "$source/Cargo.toml" --target-dir "$build_dir"
    run install -Dm755 "$build_dir/release/pa" "$pa_dest.new"
    run mv "$pa_dest.new" "$pa_dest"
}

install_shell() {
    local fallback=y backup="" stage
    title "Конфиг Quickshell" "Quickshell config"
    if [[ -e $shell_dest && $(readlink -f "$shell_dest") == "$code" ]]; then
        say "Код уже лежит в $shell_dest, копировать нечего." "The code is already in $shell_dest, nothing to copy."
        return 0
    fi
    if [[ -e $shell_dest || -L $shell_dest ]]; then
        if [[ -e $shell_dest/.git ]]; then
            fallback=n
            say "Внимание: $shell_dest это git-репозиторий, возможно ваша рабочая копия." "Warning: $shell_dest is a git repository, possibly your working copy."
        fi
        backup=$shell_dest.backup-$stamp
        say "Папка $shell_dest уже есть. Она будет переименована в $backup, ничего не удаляется." "$shell_dest exists. It will be renamed to $backup, nothing is deleted."
        ask "Заменить?" "Replace it?" "$fallback" || return 0
    else
        ask "Установить конфиг в $shell_dest?" "Install the config into $shell_dest?" y || return 0
    fi
    if ((dry)); then
        say "  [dry-run] копирование ($variant) из $code в $shell_dest" "  [dry-run] copy ($variant) from $code to $shell_dest"
        return 0
    fi
    mkdir -p "$config_home"
    stage=$(mktemp -d "$shell_dest.new.XXXXXX")
    if [[ $variant != folder ]]; then
        git -C "$code" archive "$variant" shell.qml modules locales sounds | tar -x -C "$stage"
    else
        cp -r "$code/shell.qml" "$code/modules" "$code/locales" "$code/sounds" "$stage/"
    fi
    find "$stage" -type d -exec chmod 755 {} +
    find "$stage" -type f -exec chmod 644 {} +
    if [[ -n $backup ]]; then mv "$shell_dest" "$backup"; fi
    mv "$stage" "$shell_dest"
    say "Установлено в $shell_dest" "Installed into $shell_dest"
}

normalize_key() {
    local part mods="" last="" item
    local -a parts
    IFS=+ read -r -a parts <<<"${1//[[:space:]]/}"
    key=
    for item in "${!parts[@]}"; do
        part=${parts[item]}
        if ((item < ${#parts[@]} - 1)); then
            case ${part,,} in
                mod | super | win | meta) part=SUPER ;;
                ctrl | control) part=CTRL ;;
                shift) part=SHIFT ;;
                alt) part=ALT ;;
                *) return 1 ;;
            esac
            [[ " $mods " == *" $part "* ]] || mods+=" $part"
        else
            last=$part
        fi
    done
    [[ $last =~ ^[A-Za-z0-9_]+$ ]] || return 1
    case ${last,,} in
        mod | super | win | meta | ctrl | control | shift | alt) return 1 ;;
        print) last=Print ;;
        space) last=SPACE ;;
        ?) last=${last^^} ;;
    esac
    if [[ -z $mods || $mods == " SHIFT" ]] && [[ ! $last =~ ^(Print|[Ff][0-9]+|XF86.+)$ ]]; then return 1; fi
    for part in SUPER CTRL ALT SHIFT; do
        if [[ " $mods " == *" $part "* ]]; then key+="$part + "; fi
    done
    key+=$last
}

busy_line() {
    local line text wanted=$1 var='mainMod[[:space:]]*\.\.[[:space:]]*"'
    while IFS= read -r line; do
        [[ $line =~ ^[[:space:]]*(local[^=]*=[[:space:]]*)?hl\.bind\( ]] || continue
        text=$line
        if [[ $text =~ $var ]]; then text=${text/"${BASH_REMATCH[0]}"/\"SUPER}; fi
        [[ $text =~ hl\.bind\([[:space:]]*\"([^\"]+)\"[[:space:]]*, ]] || continue
        if normalize_key "${BASH_REMATCH[1]}" && [[ $key == "$wanted" ]]; then
            printf '%s' "$line"
            return 0
        fi
    done <"$hypr_main"
}

ask_key() {
    local ru=$1 en=$2 fallback=$3 action=$4 reply wanted busy item taken
    while true; do
        read -r -p "$(t "$ru" "$en") [$fallback] " reply || die "Ввод закрыт, выхожу." "Input closed, exiting."
        reply=${reply:-$fallback}
        if [[ $reply == - ]]; then return 0; fi
        if ! normalize_key "$reply"; then
            say "  Не понимаю. Примеры: mod+r, super+shift+v, ctrl+alt+c, print. Буква без mod, ctrl или alt не подойдёт." "  Not understood. Examples: mod+r, super+shift+v, ctrl+alt+c, print. A letter needs mod, ctrl or alt."
            continue
        fi
        wanted=$key
        taken=0
        for item in "${used_keys[@]}"; do
            if [[ $item == "$wanted" ]]; then taken=1; fi
        done
        if ((taken)); then
            say "  $wanted вы уже выбрали выше, нужна другая." "  You already chose $wanted above, pick another one."
            continue
        fi
        busy=$(busy_line "$wanted")
        if [[ -n $busy ]]; then
            say "  $wanted сейчас занята в hyprland.lua:" "  $wanted is taken in hyprland.lua:"
            printf '    %s\n' "$busy"
            ask "  Отдать её Project A? Прежнее действие перестанет работать." "  Give it to Project A? The old action will stop working." y || continue
            lines+=("hl.unbind(\"$wanted\")")
        fi
        used_keys+=("$wanted")
        lines+=("hl.bind(\"$wanted\", hl.dsp.exec_cmd(\"$action\"))")
        return 0
    done
}

show_commands() {
    local cmd=$1
    title "Команды для своих клавиш" "Commands for your own keys"
    say "Строки для $hypr_main (клавиши замените на свои):" "Lines for $hypr_main (change the keys as you like):"
    printf '  hl.bind("SUPER + R", hl.dsp.exec_cmd("%s ipc call launcher toggle"))\n' "$cmd"
    printf '  hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd("%s ipc call ui toggle clipboard"))\n' "$cmd"
    if ((has_files)); then printf '  hl.bind("SUPER + SHIFT + E", hl.dsp.exec_cmd("%s ipc call files toggle"))\n' "$cmd"; fi
    printf '  hl.bind("Print", hl.dsp.exec_cmd("%s ipc call screenshot screen"))\n' "$cmd"
    printf '  hl.bind("CTRL + Print", hl.dsp.exec_cmd("%s ipc call screenshot window"))\n' "$cmd"
    printf '  hl.bind("SHIFT + Print", hl.dsp.exec_cmd("%s ipc call screenshot menu"))\n' "$cmd"
    say "Если клавиша уже занята, перед её строкой добавьте: hl.unbind(\"SUPER + R\")" "If a key is already taken, add this before its line: hl.unbind(\"SUPER + R\")"
}

drop_warning() {
    grep -qE '^[[:space:]]*hl\.config\(\{ autogenerated = true \}\)' "$hypr_main" || return 0
    ask "Убрать жёлтое предупреждение Hyprland вверху экрана (строка autogenerated)?" "Remove the yellow Hyprland warning at the top of the screen (the autogenerated line)?" y || return 0
    if ((dry)); then
        say "  [dry-run] строка autogenerated будет удалена, копия рядом" "  [dry-run] the autogenerated line would be removed, with a backup"
        return 0
    fi
    [[ -e $hypr_main.backup-$stamp ]] || cp -p "$hypr_main" "$hypr_main.backup-$stamp"
    sed -i -E '/^[[:space:]]*hl\.config\(\{ autogenerated = true \}\)/d' "$hypr_main"
}

setup_dialogs() {
    local file=$config_home/xdg-desktop-portal/hyprland-portals.conf
    pacman -T xdg-desktop-portal-kde >/dev/null || return 0
    if [[ -e $file ]]; then return 0; fi
    ask "Использовать окна «Открыть» и «Сохранить» от KDE (уже установлены)?" "Use the KDE Open and Save dialogs (already installed)?" y || return 0
    if ((dry)); then
        say "  [dry-run] будет создан $file" "  [dry-run] would create $file"
        return 0
    fi
    mkdir -p "$(dirname "$file")"
    printf '%s\n' '[preferred]' 'default=hyprland;gtk;kde' 'org.freedesktop.impl.portal.FileChooser=kde;gtk' >"$file"
    systemctl --user try-restart xdg-desktop-portal.service || true
}

apply_now() {
    if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        if ((autostart)); then
            say "Войдите в Hyprland: оболочка запустится сама." "Log in to Hyprland: the shell starts by itself."
        else
            say "Автозапуск не настроен. Запуск из Hyprland: $1" "Autostart is not set up. To start from Hyprland: $1"
        fi
        return 0
    fi
    run hyprctl reload || true
    if ((keys_only)); then
        say "Клавиши уже работают, выходить из сеанса не нужно." "The keys work now, no logout needed."
        return 0
    fi
    ask "Запустить (или перезапустить) оболочку сейчас, без выхода из сеанса?" "Start (or restart) the shell now, without logging out?" y || return 0
    if [[ $mode == package ]]; then
        run project-a restart || true
        return 0
    fi
    run qs kill || true
    run sleep 1
    run qs -n -d || true
}

setup_hyprland() {
    local cmd=$1
    title "Hyprland" "Hyprland"
    if [[ ! -f $hypr_main ]]; then
        if [[ -f $hypr_dir/hyprland.conf ]]; then
            say "У вас конфиг старого формата (hyprland.conf). Project A работает только с конфигом на Lua (hyprland.lua), поэтому автозапуск и клавиши не настроены." "You have the old config format (hyprland.conf). Project A needs a Lua config (hyprland.lua), so autostart and key bindings were not set up."
        else
            say "Нет файла $hypr_main. Запустите Hyprland один раз (он создаст файл) и повторите настройку." "$hypr_main does not exist. Start Hyprland once (it creates the file) and run the setup again."
        fi
        return 0
    fi
    if ask "Запускать оболочку при входе в Hyprland?" "Start the shell when Hyprland starts?" y; then
        autostart=1
        lines+=('hl.on("hyprland.start", function()' "    hl.exec_cmd(\"$cmd\")" 'end)')
    fi
    say "Клавиши. Enter: оставить предложенную, «-»: не назначать, или введите свою, например mod+r." "Keys. Enter keeps the suggestion, \"-\" skips, or type your own, for example mod+r."
    ask_key "Лаунчер" "Launcher" "SUPER + R" "$cmd ipc call launcher toggle"
    ask_key "Буфер обмена" "Clipboard" "SUPER + SHIFT + V" "$cmd ipc call ui toggle clipboard"
    if ((has_files)); then ask_key "Файловый менеджер" "File manager" "SUPER + SHIFT + E" "$cmd ipc call files toggle"; fi
    ask_key "Снимок всего экрана" "Screenshot of the screen" "Print" "$cmd ipc call screenshot screen"
    ask_key "Снимок области или окна" "Screenshot of a region or window" "CTRL + Print" "$cmd ipc call screenshot window"
    ask_key "Меню снимков" "Screenshot menu" "SHIFT + Print" "$cmd ipc call screenshot menu"
    drop_warning
    ((${#lines[@]})) || return 0
    if ((dry)); then
        say "  [dry-run] будет записан $hypr_mine:" "  [dry-run] would write $hypr_mine:"
        printf '    %s\n' "${lines[@]}"
    else
        if [[ -f $hypr_mine ]]; then cp -p "$hypr_mine" "$hypr_mine.backup-$stamp"; fi
        printf '%s\n' "${lines[@]}" >"$hypr_mine"
    fi
    if ! grep -qE '^[[:space:]]*require\(.project-a.\)' "$hypr_main"; then
        [[ -e $hypr_main.backup-$stamp ]] || run cp -p "$hypr_main" "$hypr_main.backup-$stamp"
        if ((dry)); then
            say "  [dry-run] в конец $hypr_main добавится require(\"project-a\")" "  [dry-run] require(\"project-a\") would be appended to $hypr_main"
        else
            printf '\nrequire("project-a")\n' >>"$hypr_main"
        fi
    fi
}

main() {
    local cmd=qs
    choose_language
    ((EUID != 0)) || die "Запускайте от обычного пользователя, без sudo." "Run this as a normal user, without sudo."
    command -v pacman >/dev/null || die "Нужен Arch или Manjaro (pacman не найден)." "Arch or Manjaro is required (pacman was not found)."
    find_sources
    title "Настройка Project A" "Project A setup"
    if [[ $mode == package ]]; then
        cmd=project-a
        say "Файлы уже установлены пакетом. Здесь только зависимости и Hyprland." "The files are installed by the package. Only dependencies and Hyprland are set up here."
    else
        say "Код: $code" "Code: $code"
        say "Rust: $rust" "Rust: $rust"
    fi
    if ((dry)); then say "Пробный режим: ничего не меняется." "Dry run: nothing is changed."; fi
    if ((keys_only)); then
        if [[ $mode == package ]]; then
            choose_variant
        elif [[ -d $shell_dest/modules/files ]]; then
            has_files=1
        fi
        setup_hyprland "$cmd"
        show_commands "$cmd"
        apply_now "$cmd"
        return 0
    fi
    choose_variant
    choose_packages
    install_packages
    if [[ $mode == source ]]; then
        build_pa
        install_shell
    fi
    setup_dialogs
    setup_hyprland "$cmd"
    show_commands "$cmd"
    title "Готово" "Done"
    apply_now "$cmd"
    say "Если панель не появилась, откройте терминал (в стандартном конфиге Super+Q) и посмотрите: $cmd log" "If the bar does not appear, open a terminal (Super+Q in the default config) and check: $cmd log"
}

main
