pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../"

Item {
    id: root

    readonly property var specs: [
        { key: "cursorTheme", type: "theme", def: "default" },
        { key: "cursorSize", type: "int", min: 16, max: 64, def: 24 },
        { key: "reduceMotion", type: "bool", def: false },
        { key: "reduceBlur", type: "bool", def: false },
        { key: "zoom", type: "float", min: 1, max: 4, def: 1 },
        { key: "textScale", type: "float", min: 1, max: 2, def: 1 },
        { key: "caretBlink", type: "bool", def: true }
    ]
    readonly property var hyprOptions: ["animations:enabled", "decoration:blur:enabled", "cursor:zoom_factor"]

    property var values: ({})
    property var overrides: ({})
    property var cursors: []
    property bool loaded: false
    property bool touched: false
    property bool systemRead: false
    property string lastError: ""

    readonly property string statePath: Quickshell.statePath("a11y.json")

    function spec(key) {
        return specs.find(s => s.key === key) || null
    }

    function clean(s, value) {
        if (s.type === "bool")
            return value === true
        if (s.type === "int") {
            const n = Math.round(Number(value))
            return isNaN(n) ? null : Math.max(s.min, Math.min(s.max, n))
        }
        if (s.type === "float") {
            const n = Number(value)
            return isNaN(n) ? null : Math.round(Math.max(s.min, Math.min(s.max, n)) * 100) / 100
        }
        if (s.type === "theme") {
            const t = String(value)
            return /^[A-Za-z0-9_. -]{1,60}$/.test(t) ? t : null
        }
        return null
    }

    function set(key, value) {
        const s = spec(key)
        if (!s)
            return false
        const v = clean(s, value)
        if (v === null)
            return false
        touched = true
        const a = Object.assign({}, values)
        a[key] = v
        values = a
        const o = Object.assign({}, overrides)
        o[key] = v
        overrides = o
        apply(key)
        saveTimer.restart()
        return true
    }

    function apply(key) {
        if (key === "cursorTheme" || key === "cursorSize")
            cursorTimer.restart()
        else if (key === "reduceMotion")
            HyprEval.run("hl.config({ animations = { enabled = " + (values.reduceMotion ? "false" : "true") + " } })")
        else if (key === "reduceBlur")
            HyprEval.run("hl.config({ decoration = { blur = { enabled = " + (values.reduceBlur ? "false" : "true") + " } } })")
        else if (key === "zoom")
            HyprEval.run("hl.config({ cursor = { zoom_factor = " + Number(values.zoom) + " } })")
        else if (key === "textScale")
            tasks.enqueue([PaBin.path, "a11y", "text-scale", String(values.textScale)], "text")
        else if (key === "caretBlink")
            tasks.enqueue([PaBin.path, "a11y", "caret-blink", values.caretBlink ? "true" : "false"], "blink")
    }

    function applyCursor() {
        const theme = String(values.cursorTheme || "default")
        const size = Number(values.cursorSize || 24)
        tasks.enqueue([PaBin.path, "a11y", "set-cursor", theme, String(size)], "cursor")
    }

    function applyAll() {
        Object.keys(overrides).forEach(k => {
            if (k !== "cursorSize")
                apply(k)
        })
        if ("cursorSize" in overrides && !("cursorTheme" in overrides))
            apply("cursorSize")
    }

    function readSystem() {
        if (!sysReader.running)
            sysReader.run([PaBin.path, "a11y", "read"])
        if (!hyprReader.running)
            hyprReader.run([PaBin.path, "input-read"].concat(hyprOptions))
        if (cursors.length === 0 && !cursorList.running)
            cursorList.run([PaBin.path, "a11y", "cursors"])
    }

    function resetToSystem() {
        overrides = {}
        touched = true
        saveTimer.restart()
        HyprEval.run("hl.config({ animations = { enabled = true }, decoration = { blur = { enabled = true } }, cursor = { zoom_factor = 1 } })")
        tasks.enqueue([PaBin.path, "a11y", "text-scale", "1.0"], "text")
        Qt.callLater(readSystem)
    }

    function parseGsettings(text) {
        const next = Object.assign({}, values)
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i < 0)
                return
            const key = line.substring(0, i)
            const val = line.substring(i + 1).trim()
            if (key === "cursor-theme" && !("cursorTheme" in overrides))
                next.cursorTheme = val
            else if (key === "cursor-size" && !("cursorSize" in overrides))
                next.cursorSize = Math.max(16, Math.min(64, parseInt(val) || 24))
            else if (key === "text-scaling-factor" && !("textScale" in overrides))
                next.textScale = Math.max(1, Math.min(2, Math.round((parseFloat(val) || 1) * 100) / 100))
            else if (key === "cursor-blink" && !("caretBlink" in overrides))
                next.caretBlink = val === "true"
        })
        values = next
        systemRead = true
    }

    function parseHypr(text) {
        const next = Object.assign({}, values)
        String(text).split("\n").forEach(line => {
            if (line.trim().length === 0)
                return
            let row = null
            try {
                row = JSON.parse(line)
            } catch (e) {
                return
            }
            if (row.option === "animations:enabled" && !("reduceMotion" in overrides))
                next.reduceMotion = row.bool === false
            else if (row.option === "decoration:blur:enabled" && !("reduceBlur" in overrides))
                next.reduceBlur = row.bool === false
            else if (row.option === "cursor:zoom_factor" && !("zoom" in overrides))
                next.zoom = Math.max(1, Math.min(4, Math.round(Number(row.float) * 100) / 100))
        })
        values = next
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object" && data.values && !touched) {
                const o = {}
                Object.keys(data.values).forEach(key => {
                    const s = spec(key)
                    const v = s ? clean(s, data.values[key]) : null
                    if (v !== null)
                        o[key] = v
                })
                overrides = o
            }
        } catch (e) {
        }
        loaded = true
        const merged = Object.assign({}, values)
        Object.keys(overrides).forEach(k => merged[k] = overrides[k])
        values = merged
        readSystem()
        applyAll()
    }

    Component.onCompleted: stateReader.run([PaBin.path, "state-file", "read", statePath])

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                root.applyAll()
                root.readSystem()
            }
        }
    }

    Timer {
        id: cursorTimer

        interval: 300
        onTriggered: root.applyCursor()
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, values: root.overrides })])
    }

    ScriptRunner {
        id: stateReader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: sysReader

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.parseGsettings(output)
        }
    }

    ScriptRunner {
        id: hyprReader

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.parseHypr(output)
        }
    }

    ScriptRunner {
        id: cursorList

        onFinished: (code, output, errors) => root.cursors = String(output).split("\n").map(l => l.trim()).filter(l => l.length > 0)
    }

    TaskQueue {
        id: tasks

        onLastErrorChanged: root.lastError = lastError
    }
}
