pragma Singleton
import Quickshell
import QtQuick

Item {
    id: root

    readonly property var groups: ["bar", "popups", "notifications", "windows"]
    readonly property var textModes: ["auto", "light", "dark"]
    readonly property real minOpacity: 0.3

    property real bar: 1
    property real popups: 1
    property real notifications: 1
    property real windows: 1
    property string textMode: "auto"
    property bool backdrop: false
    property real mimicry: 0.3
    property bool frost: false
    property bool autoBattery: true
    property bool autoMotion: true
    property bool autoIdle: true
    property real frostAmount: 0.6
    property string autoTone: ""
    readonly property bool anyTransparent: bar < 1 || popups < 1 || notifications < 1 || windows < 1
    readonly property real lowestOpacity: Math.min(bar, popups, notifications, windows)
    readonly property string effectiveTextMode: textMode === "auto" ? (anyTransparent && backdrop && autoTone !== "" ? autoTone : "auto") : (anyTransparent ? textMode : "auto")
    property bool loaded: false
    property bool touched: false

    readonly property string statePath: Quickshell.statePath("surface.json")

    function set(key, value) {
        let v = value
        if (groups.indexOf(key) >= 0 && !(typeof value === "number" || (typeof value === "string" && value.trim() !== "")))
            return false
        if (groups.indexOf(key) >= 0)
            v = Math.max(minOpacity, Math.min(1, Math.round(Number(value) * 100) / 100))
        else if (key === "textMode")
            v = textModes.indexOf(value) >= 0 ? value : null
        else if (key === "backdrop")
            v = value === true || value === false ? value : null
        else if (key === "autoBattery" || key === "autoMotion" || key === "autoIdle")
            v = value === true || value === false ? value : null
        else if (key === "frost")
            v = value === true || value === false ? value : null
        else if (key === "frostAmount")
            v = typeof value === "number" && isFinite(value) ? Math.max(0.1, Math.min(1, Math.round(value * 100) / 100)) : null
        else if (key === "mimicry")
            v = typeof value === "number" && isFinite(value) ? Math.max(0, Math.min(1, Math.round(value * 100) / 100)) : null
        else
            return false
        if (v === null || (typeof v === "number" && isNaN(v)))
            return false
        touched = true
        root[key] = v
        saveTimer.restart()
        return true
    }

    function reset() {
        groups.forEach(g => set(g, 1))
        set("textMode", "auto")
        set("backdrop", false)
        set("mimicry", 0.3)
        set("frost", false)
        set("frostAmount", 0.6)
        set("autoBattery", true)
        set("autoMotion", true)
        set("autoIdle", true)
    }

    function snapshot() {
        return { version: 1, bar: bar, popups: popups, notifications: notifications, windows: windows, textMode: textMode, backdrop: backdrop, mimicry: mimicry, frost: frost, frostAmount: frostAmount, autoBattery: autoBattery, autoMotion: autoMotion, autoIdle: autoIdle }
    }

    function applyState(text) {
        const wasTouched = touched
        try {
            const d = JSON.parse(String(text).trim())
            if (d && typeof d === "object" && !touched) {
                groups.concat(["textMode", "backdrop", "mimicry", "frost", "frostAmount", "autoBattery", "autoMotion", "autoIdle"]).forEach(k => {
                    if (k in d)
                        set(k, d[k])
                })
            }
        } catch (e) {
        }
        touched = false
        if (!wasTouched)
            saveTimer.stop()
        loaded = true
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: {
            if (!writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify(root.snapshot())]))
                saveTimer.restart()
        }
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }
}
