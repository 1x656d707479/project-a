pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"
import ".."

Item {
    id: root

    readonly property string id: "hotkeys"
    property var candidates: []

    signal changed()

    function problemText(code) {
        switch (code) {
        case "empty": return UiState.tr("Введите сочетание, например SUPER + SHIFT + X", "Enter a combination such as SUPER + SHIFT + X")
        case "mod": return UiState.tr("Модификатор: SUPER, CTRL, ALT или SHIFT", "A modifier is SUPER, CTRL, ALT or SHIFT")
        case "nokey": return UiState.tr("После модификаторов нужна клавиша", "A key is needed after the modifiers")
        default: return UiState.tr("Клавиша: буква, цифра или имя вроде F5, Space", "A key is a letter, a digit or a name such as F5, Space")
        }
    }

    function formItem(target) {
        return {
            id: "hotkey-set:" + target.id,
            provider: "hotkeys",
            type: "form",
            kind: "set",
            targetId: target.id,
            section: "hotkeys",
            title: UiState.tr("Горячая клавиша: ", "Hotkey: ") + target.title,
            subtitle: "",
            place: "",
            icon: "input-keyboard",
            glyph: "󰌌",
            primaryLabel: UiState.tr("Сохранить", "Save"),
            arguments: [{
                name: UiState.tr("Сочетание", "Combination"),
                type: "text",
                placeholder: UiState.tr("SUPER + SHIFT + X (пусто — убрать)", "SUPER + SHIFT + X (empty removes)"),
                optional: true
            }]
        }
    }

    function validate(item, args) {
        const text = String(args[0] || "").trim()
        if (text.length === 0)
            return ""
        const parsed = LauncherHotkeys.parse(text)
        return parsed.problem.length > 0 ? problemText(parsed.problem) : ""
    }

    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", text])
    }

    function actions(target) {
        const combo = LauncherRegistry.hotkeys[target.id] || ""
        const list = [{
            id: "hotkey",
            title: combo.length > 0 ? UiState.tr("Изменить горячую клавишу", "Edit Hotkey") : UiState.tr("Задать горячую клавишу", "Set Hotkey"),
            glyph: "󰌌",
            form: formItem(target),
            presets: combo.length > 0 ? [combo] : null
        }]
        if (combo.length > 0) {
            list.push({
                id: "hotkey-hyprland",
                title: UiState.tr("Скопировать привязку Hyprland", "Copy Hyprland Binding"),
                glyph: "󰆏",
                run: () => { copy(LauncherHotkeys.hyprland(combo, target.id)); return false }
            })
            list.push({
                id: "hotkey-niri",
                title: UiState.tr("Скопировать привязку niri", "Copy niri Binding"),
                glyph: "󰆏",
                run: () => { copy(LauncherHotkeys.niri(combo, target.id)); return false }
            })
        }
        list.push({
            id: "deeplink",
            title: UiState.tr("Скопировать команду deeplink", "Copy Deeplink Command"),
            glyph: "󰌹",
            run: () => { copy(LauncherHotkeys.ipcCommand(target.id)); return false }
        })
        return list
    }

    function dynamicItems(query) {
        return []
    }

    function run(item) {
        if (item.type === "form" && item.kind === "set")
            LauncherRegistry.setHotkey(item.targetId, String((item.args || [""])[0]))
        return false
    }
}
