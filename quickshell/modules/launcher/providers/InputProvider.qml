pragma Singleton
import Quickshell
import QtQuick
import "../../"

Item {
    id: root

    readonly property string id: "input"
    readonly property var candidates: []

    property string asked: ""
    property string answeredFor: ""
    property var answer: null

    signal changed()

    function dynamicItems(query) {
        const text = String(query)
        if (text !== asked) {
            asked = text
            answer = null
            answeredFor = ""
            PaWorker.call("input-parse", [text, Quickshell.env("HOME") || ""], reply => {
                if (root.asked !== text)
                    return
                root.answer = reply
                root.answeredFor = text
                if (reply)
                    root.changed()
            })
        }
        const found = answeredFor === text ? answer : null
        if (!found)
            return []
        if (found.kind === "color") {
            return [{
                id: "input:color",
                provider: "input",
                type: "color",
                section: "input",
                title: found.hex,
                subtitle: "",
                place: found.rgbText + "  ·  " + found.hslText,
                color: found.hex,
                value: found.hex,
                found: found,
                transient: true,
                primaryLabel: UiState.tr("Копировать HEX", "Copy HEX"),
                score: 900000
            }]
        }
        if (found.kind === "url") {
            return [{
                id: "input:url",
                provider: "input",
                type: "url",
                section: "input",
                title: UiState.tr("Открыть ", "Open ") + found.url,
                subtitle: "",
                place: UiState.tr("Ссылка", "Link"),
                icon: "internet-web-browser",
                value: found.url,
                found: found,
                transient: true,
                primaryLabel: UiState.tr("Открыть ссылку", "Open Link"),
                score: 900000
            }]
        }
        return [{
            id: "input:path",
            provider: "input",
            type: "path",
            section: "input",
            title: UiState.tr("Открыть ", "Open ") + found.path,
            subtitle: "",
            place: UiState.tr("Путь", "Path"),
            icon: "folder",
            value: found.path,
            found: found,
            transient: true,
            primaryLabel: UiState.tr("Открыть", "Open"),
            score: 800000
        }]
    }

    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", text])
        return false
    }

    function actions(item) {
        const f = item.found
        if (!f)
            return []
        if (f.kind === "color") {
            return [
                { id: "copy-rgb", title: UiState.tr("Копировать RGB", "Copy RGB"), glyph: "󰆏", keepOpen: false, run: () => root.copy(f.rgbText) },
                { id: "copy-hsl", title: UiState.tr("Копировать HSL", "Copy HSL"), glyph: "󰆏", keepOpen: false, run: () => root.copy(f.hslText) },
                { id: "copy-hwb", title: UiState.tr("Копировать HWB", "Copy HWB"), glyph: "󰆏", run: () => root.copy(f.hwbText) },
                { id: "copy-oklch", title: UiState.tr("Копировать OKLCH", "Copy OKLCH"), glyph: "󰆏", run: () => root.copy(f.oklchText) }
            ]
        }
        if (f.kind === "url") {
            return [{ id: "copy-url", title: UiState.tr("Копировать ссылку", "Copy Link"), glyph: "󰆏", run: () => root.copy(f.url) }]
        }
        return [
            { id: "copy-path", title: UiState.tr("Копировать путь", "Copy Path"), glyph: "󰆏", run: () => root.copy(f.path) }
        ]
    }

    function run(item) {
        const f = item.found
        if (!f)
            return false
        if (f.kind === "color")
            return root.copy(f.hex)
        if (f.kind === "url")
            Quickshell.execDetached(["xdg-open", f.url])
        else
            UiState.openPath(f.path)
        return false
    }
}
