pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../../system"
import "../"

Item {
    id: root

    readonly property string id: "system"
    readonly property int processLimit: 150
    readonly property var protectedNames: ["quickshell", "qs", "hyprland", "systemd", "init", "dbus-daemon", "dbus-broker"]

    property var candidates: []
    property var processes: []
    property double listedAt: 0
    property var radios: ({})
    property double probedAt: 0

    signal changed()

    Component.onCompleted: build()

    Connections {
        target: NotificationSettings

        function onDndChanged() {
            root.build()
        }
    }

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    function opened() {
        if (probe.running || Date.now() - probedAt < 1500)
            return
        probedAt = Date.now()
        probe.run([PaBin.path, "radio", "probe"])
    }

    function toggle(id, ru, en, words, glyph, onNow, offRu, offEn, onRu, onEn) {
        const t = onNow === true ? [offRu, offEn] : (onNow === false ? [onRu, onEn] : [ru, en])
        return command(id, t[0], t[1], words, glyph)
    }

    function command(id, ru, en, words, glyph, extra) {
        return Object.assign({
            id: "system:" + id,
            provider: "system",
            type: "system-command",
            section: "system",
            command: id,
            title: UiState.tr(ru, en),
            subtitle: "",
            place: UiState.tr("Система", "System"),
            keywords: "system система " + words,
            icon: "preferences-system",
            glyph: glyph,
            primaryLabel: UiState.tr(ru, en)
        }, extra || {})
    }

    function percentArgument(ru, en) {
        return [{ name: UiState.tr(ru, en), type: "text", placeholder: UiState.tr("Число от 0 до 100", "A number from 0 to 100"), optional: false }]
    }

    function build() {
        candidates = [
            command("lock", "Заблокировать экран", "Lock Screen", "lock screen lockscreen заблокировать блокировка экран", "󰌾"),
            command("sleep", "Спящий режим", "Sleep", "sleep suspend сон спящий режим ждущий", "󰒲"),
            command("restart", "Перезагрузить", "Restart", "restart reboot перезагрузить перезагрузка", "󰜉", { confirm: true }),
            command("shutdown", "Выключить компьютер", "Shut Down", "shut down power off poweroff выключить выключение", "󰐥", { confirm: true }),
            command("empty-trash", "Очистить корзину", "Empty Trash", "empty trash bin очистить корзину удалить", "󰩺", { confirm: true }),
            toggle("mute", "Выключить или включить звук", "Toggle Mute", "mute unmute sound volume звук выключить включить без звука", "󰝟", radios.mute, "Выключить звук", "Mute", "Включить звук", "Unmute"),
            command("volume-up", "Громче", "Volume Up", "volume up louder громкость громче", "󰝝"),
            command("volume-down", "Тише", "Volume Down", "volume down quieter громкость тише", "󰝞"),
            command("volume", "Задать громкость", "Set Volume", "volume set громкость задать установить", "󰕾", { arguments: percentArgument("Громкость, %", "Volume, %") }),
            command("brightness-up", "Ярче", "Brightness Up", "brightness up brighter яркость ярче", "󰃠"),
            command("brightness-down", "Темнее", "Brightness Down", "brightness down dimmer яркость темнее", "󰃞"),
            command("brightness", "Задать яркость", "Set Brightness", "brightness set яркость задать установить", "󰃟", { arguments: percentArgument("Яркость, %", "Brightness, %") }),
            toggle("wifi", "Включить или выключить Wi-Fi", "Toggle Wi-Fi", "wifi wi-fi wireless network вайфай беспроводная сеть", "󰖩", radios.wifi, "Выключить Wi-Fi", "Turn Wi-Fi Off", "Включить Wi-Fi", "Turn Wi-Fi On"),
            toggle("bluetooth", "Включить или выключить Bluetooth", "Toggle Bluetooth", "bluetooth блютуз", "󰂯", radios.bluetooth, "Выключить Bluetooth", "Turn Bluetooth Off", "Включить Bluetooth", "Turn Bluetooth On"),
            toggle("dnd", "Не беспокоить: включить или выключить", "Toggle Do Not Disturb", "do not disturb dnd focus notifications не беспокоить уведомления", "󰂛", NotificationSettings.dnd, "Выключить «Не беспокоить»", "Turn Do Not Disturb Off", "Включить «Не беспокоить»", "Turn Do Not Disturb On"),
            {
                id: "system-processes",
                provider: "system",
                type: "page",
                section: "system",
                title: UiState.tr("Завершить процесс", "Force Quit Process"),
                subtitle: "",
                place: UiState.tr("Система", "System"),
                keywords: "kill process force quit task manager завершить процесс убить закрыть зависшее",
                icon: "utilities-system-monitor",
                glyph: "󰆴",
                primaryLabel: UiState.tr("Открыть список процессов", "Open the Process List")
            }
        ]
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        return []
    }

    function percent(value) {
        const n = Math.round(Number(String(value).trim()))
        return Math.max(0, Math.min(100, n))
    }

    function validate(item, args) {
        if (item.type !== "system-command")
            return ""
        const text = String(args[0]).trim()
        if (!/^\d{1,3}$/.test(text) || Number(text) > 100)
            return UiState.tr("Нужно число от 0 до 100", "Enter a number from 0 to 100")
        return ""
    }

    function flip(id) {
        if (radios[id] === undefined)
            return
        const next = Object.assign({}, radios)
        next[id] = !next[id]
        radios = next
        build()
        reprobe.restart()
    }

    function run(item) {
        if (item.type === "process") {
            const signal = String((item.args || [])[0]).indexOf("SIGKILL") >= 0 ? "-KILL" : "-TERM"
            Quickshell.execDetached(["kill", signal, String(item.pid)])
            return false
        }
        const sink = "@DEFAULT_AUDIO_SINK@"
        switch (item.command) {
        case "lock": Quickshell.execDetached(["hyprlock"]); break
        case "sleep": Quickshell.execDetached(["systemctl", "suspend"]); break
        case "restart": Quickshell.execDetached(["systemctl", "reboot"]); break
        case "shutdown": Quickshell.execDetached(["systemctl", "poweroff"]); break
        case "empty-trash": Quickshell.execDetached(["gio", "trash", "--empty"]); break
        case "mute": OsdState.markInternal("volume"); Quickshell.execDetached(["wpctl", "set-mute", sink, radios.mute === true ? "1" : (radios.mute === false ? "0" : "toggle")]); flip("mute"); break
        case "volume-up": OsdState.markInternal("volume"); Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", sink, "5%+"]); break
        case "volume-down": OsdState.markInternal("volume"); Quickshell.execDetached(["wpctl", "set-volume", sink, "5%-"]); break
        case "volume": OsdState.markInternal("volume"); Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", sink, percent(item.args[0]) + "%"]); break
        case "brightness-up": OsdState.markInternal("brightness"); Quickshell.execDetached(["brightnessctl", "set", "5%+"]); break
        case "brightness-down": OsdState.markInternal("brightness"); Quickshell.execDetached(["brightnessctl", "set", "5%-"]); break
        case "brightness": OsdState.markInternal("brightness"); Quickshell.execDetached(["brightnessctl", "set", percent(item.args[0]) + "%"]); break
        case "wifi":
            if (radios.wifi === undefined)
                Quickshell.execDetached([PaBin.path, "radio", "toggle", "wifi"])
            else
                Quickshell.execDetached(["nmcli", "radio", "wifi", radios.wifi ? "off" : "on"])
            flip("wifi")
            break
        case "bluetooth":
            if (radios.bluetooth === undefined)
                Quickshell.execDetached([PaBin.path, "radio", "toggle", "bluetooth"])
            else
                Quickshell.execDetached(["bluetoothctl", "power", radios.bluetooth ? "off" : "on"])
            flip("bluetooth")
            break
        case "dnd": NotificationSettings.set("dnd", !NotificationSettings.dnd); break
        default: return false
        }
        return true
    }

    function signalLabels() {
        return [UiState.tr("Завершить (SIGTERM)", "Terminate (SIGTERM)"), UiState.tr("Убить (SIGKILL)", "Kill (SIGKILL)")]
    }

    function processItem(p) {
        return {
            id: "process:" + p.pid,
            provider: "system",
            type: "process",
            section: "system",
            pid: p.pid,
            title: p.name,
            subtitle: p.window ? UiState.tr("Окно: ", "Window: ") + p.window : "",
            place: "PID " + p.pid + " · " + p.memory + " MB",
            icon: p.name.toLowerCase(),
            glyph: "󰆴",
            transient: true,
            primaryLabel: UiState.tr("Завершить процесс", "Quit the Process"),
            arguments: [{ name: UiState.tr("Сигнал", "Signal"), type: "dropdown", options: signalLabels(), placeholder: UiState.tr("Сигнал", "Signal"), optional: false }]
        }
    }

    function pageItems(page, query) {
        if (Date.now() - listedAt > 2000 && !lister.running) {
            listedAt = Date.now()
            lister.run([PaBin.path, "processes"])
        }
        const needle = String(query).trim().toLowerCase()
        return processes
            .filter(p => needle.length === 0 || p.name.toLowerCase().indexOf(needle) >= 0 || String(p.pid) === needle)
            .slice(0, processLimit)
            .map(processItem)
    }

    Timer {
        id: reprobe

        interval: 1200
        onTriggered: {
            root.probedAt = 0
            root.opened()
        }
    }

    ScriptRunner {
        id: probe

        onFinished: (code, output, errors) => {
            const next = {}
            String(output).split("\n").forEach(line => {
                const m = /^(wifi|bluetooth|mute)=(.*)$/.exec(line.trim())
                if (!m)
                    return
                if (m[1] === "wifi" && (m[2] === "enabled" || m[2] === "disabled"))
                    next.wifi = m[2] === "enabled"
                else if (m[1] === "bluetooth" && (m[2] === "yes" || m[2] === "no"))
                    next.bluetooth = m[2] === "yes"
                else if (m[1] === "mute")
                    next.mute = m[2] === "no"
            })
            root.radios = next
            root.build()
        }
    }

    ScriptRunner {
        id: lister

        onFinished: (code, output, errors) => {
            const list = []
            const parts = String(output).split("\n@@\n")
            const titles = {}
            try {
                JSON.parse(parts.length > 1 ? parts[1] : "[]").forEach(c => {
                    if (c && c.mapped && c.title)
                        titles[c.pid] = titles[c.pid] ? titles[c.pid] + " | " + c.title : c.title
                })
            } catch (e) {
            }
            parts[0].split("\n").forEach(line => {
                const m = /^\s*(\d+)\s+(\d+)\s+(.+?)\s*$/.exec(line)
                if (!m)
                    return
                const name = m[3]
                if (root.protectedNames.indexOf(name.toLowerCase()) >= 0 || Number(m[1]) <= 1)
                    return
                list.push({ pid: Number(m[1]), memory: Math.round(Number(m[2]) / 1024), name: name, window: titles[Number(m[1])] || "" })
            })
            root.processes = list
            root.changed()
        }
    }
}
