pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../"

Item {
    id: root

    readonly property var specs: [
        { key: "followMouse", opt: "input:follow_mouse", path: ["input", "follow_mouse"], type: "choice", choices: [0, 1, 2], def: 1 },
        { key: "focusOnActivate", opt: "misc:focus_on_activate", path: ["misc", "focus_on_activate"], type: "bool", def: false },
        { key: "cursorFollowsFocus", opt: "cursor:no_warps", path: ["cursor", "no_warps"], type: "bool", invert: true, def: true },
        { key: "cursorWarpWorkspace", opt: "cursor:warp_on_change_workspace", path: ["cursor", "warp_on_change_workspace"], type: "boolint", def: false },
        { key: "hideCursorTyping", opt: "cursor:hide_on_key_press", path: ["cursor", "hide_on_key_press"], type: "bool", def: false },
        { key: "gapsIn", opt: "general:gaps_in", path: ["general", "gaps_in"], type: "css", min: 0, max: 40, def: 5 },
        { key: "gapsOut", opt: "general:gaps_out", path: ["general", "gaps_out"], type: "css", min: 0, max: 80, def: 20 },
        { key: "borderSize", opt: "general:border_size", path: ["general", "border_size"], type: "int", min: 0, max: 10, def: 1 },
        { key: "rounding", opt: "decoration:rounding", path: ["decoration", "rounding"], type: "int", min: 0, max: 40, def: 0 },
        { key: "activeOpacity", opt: "decoration:active_opacity", path: ["decoration", "active_opacity"], type: "float", min: 0.3, max: 1, def: 1 },
        { key: "inactiveOpacity", opt: "decoration:inactive_opacity", path: ["decoration", "inactive_opacity"], type: "float", min: 0.3, max: 1, def: 1 },
        { key: "layout", opt: "general:layout", path: ["general", "layout"], type: "enum", choices: ["dwindle", "master"], def: "dwindle" },
        { key: "preserveSplit", opt: "dwindle:preserve_split", path: ["dwindle", "preserve_split"], type: "bool", def: false },
        { key: "forceSplit", opt: "dwindle:force_split", path: ["dwindle", "force_split"], type: "choice", choices: [0, 1, 2], def: 0 },
        { key: "mfact", opt: "master:mfact", path: ["master", "mfact"], type: "float", min: 0.1, max: 0.9, def: 0.55 },
        { key: "masterNewOnTop", opt: "master:new_on_top", path: ["master", "new_on_top"], type: "bool", def: false },
        { key: "masterNewStatus", opt: "master:new_status", path: ["master", "new_status"], type: "enum", choices: ["master", "slave", "inherit"], def: "slave" },
        { key: "shadow", opt: "decoration:shadow:enabled", path: ["decoration", "shadow", "enabled"], type: "bool", def: true },
        { key: "resizeOnBorder", opt: "general:resize_on_border", path: ["general", "resize_on_border"], type: "bool", def: false },
        { key: "grabArea", opt: "general:extend_border_grab_area", path: ["general", "extend_border_grab_area"], type: "int", min: 0, max: 40, def: 15 },
        { key: "hoverIcon", opt: "general:hover_icon_on_border", path: ["general", "hover_icon_on_border"], type: "bool", def: true },
        { key: "snapEnabled", opt: "general:snap:enabled", path: ["general", "snap", "enabled"], type: "bool", def: false },
        { key: "snapWindowGap", opt: "general:snap:window_gap", path: ["general", "snap", "window_gap"], type: "int", min: 0, max: 40, def: 10 },
        { key: "snapMonitorGap", opt: "general:snap:monitor_gap", path: ["general", "snap", "monitor_gap"], type: "int", min: 0, max: 40, def: 10 }
    ]

    property var values: ({})
    property var overrides: ({})
    property var pending: ({})
    property bool loaded: false
    property bool touched: false
    property bool systemRead: false
    property string lastError: ""

    readonly property string statePath: Quickshell.statePath("windows.json")

    function spec(key) {
        return specs.find(s => s.key === key) || null
    }

    function clean(s, value) {
        if (s.type === "bool" || s.type === "boolint")
            return value === true
        if (s.type === "int" || s.type === "css") {
            const n = Math.round(Number(value))
            return isNaN(n) ? null : Math.max(s.min, Math.min(s.max, n))
        }
        if (s.type === "float") {
            const n = Number(value)
            return isNaN(n) ? null : Math.round(Math.max(s.min, Math.min(s.max, n)) * 100) / 100
        }
        if (s.type === "choice") {
            const n = Number(value)
            return s.choices.indexOf(n) >= 0 ? n : null
        }
        if (s.type === "enum")
            return s.choices.indexOf(value) >= 0 ? value : null
        return null
    }

    function fromHyprland(s, row) {
        if (s.type === "bool")
            return s.invert ? row.bool !== true : row.bool === true
        if (s.type === "boolint")
            return Number(row.int) > 0
        if (s.type === "int" || s.type === "choice")
            return Number(row.int)
        if (s.type === "float")
            return Math.round(Number(row.float) * 100) / 100
        if (s.type === "enum")
            return s.choices.indexOf(row.str) >= 0 ? row.str : s.def
        if (s.type === "css") {
            const text = String(row.css || "")
            if (/^\d+$/.test(text) && text.length % 4 === 0) {
                const n = text.length / 4
                const parts = [text.substring(0, n), text.substring(n, 2 * n), text.substring(2 * n, 3 * n), text.substring(3 * n)]
                return Number(parts[0])
            }
            return s.def
        }
        return null
    }

    function luaValue(s, v) {
        if (s.type === "bool")
            return (s.invert ? !v : v) ? "true" : "false"
        if (s.type === "boolint")
            return v ? "1" : "0"
        if (s.type === "enum")
            return JSON.stringify(String(v))
        return String(v)
    }

    function luaFor(map) {
        const tree = {}
        Object.keys(map).forEach(key => {
            const s = spec(key)
            if (!s)
                return
            let node = tree
            for (let i = 0; i < s.path.length - 1; ++i) {
                node[s.path[i]] = node[s.path[i]] || {}
                node = node[s.path[i]]
            }
            node[s.path[s.path.length - 1]] = luaValue(s, map[key])
        })
        const render = (node) => "{ " + Object.keys(node).map(k => k + " = " + (typeof node[k] === "string" ? node[k] : render(node[k]))).join(", ") + " }"
        return Object.keys(tree).length > 0 ? "hl.config(" + render(tree) + ")" : ""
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
        const p = Object.assign({}, pending)
        p[key] = v
        pending = p
        applyTimer.restart()
        saveTimer.restart()
        return true
    }

    function flush() {
        const map = pending
        pending = {}
        const lua = luaFor(map)
        if (lua.length > 0)
            HyprEval.run(lua)
    }

    function applyAll() {
        const lua = luaFor(overrides)
        if (lua.length > 0)
            HyprEval.run(lua)
    }

    function readSystem() {
        if (!reader.running)
            reader.run([PaBin.path, "input-read"].concat(specs.map(s => s.opt)))
    }

    function parseSystem(text) {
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
            const s = specs.find(x => x.opt === row.option)
            if (s && !(s.key in overrides))
                next[s.key] = fromHyprland(s, row)
        })
        values = next
        systemRead = true
    }

    function resetToSystem() {
        overrides = {}
        pending = {}
        touched = true
        saveTimer.restart()
        reloader.run(["hyprctl", "reload"])
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object" && data.values && typeof data.values === "object" && !touched) {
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
        id: applyTimer

        interval: 250
        onTriggered: root.flush()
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
        id: reader

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.parseSystem(output)
        }
    }

    ScriptRunner {
        id: reloader

        onFinished: (code, output, errors) => Qt.callLater(root.readSystem)
    }
}
