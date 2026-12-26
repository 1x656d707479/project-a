pragma Singleton
import QtQuick

QtObject {
    readonly property var libMods: ({
        super: "SUPER", mod: "SUPER", win: "SUPER", windows: "SUPER", meta: "SUPER",
        ctrl: "CTRL", control: "CTRL",
        alt: "ALT",
        shift: "SHIFT"
    })
    readonly property var libOrder: (["SUPER", "CTRL", "ALT", "SHIFT"])

    function parse(text) {
        var tokens = String(text).trim().split(/[\s+,]+/).filter(function (t) { return t.length > 0 })
        if (tokens.length === 0)
            return { problem: "empty" }
        var key = tokens.pop()
        if (!/^[A-Za-z0-9_]+$/.test(key))
            return { problem: "key" }
        if (libMods[key.toLowerCase()] !== undefined)
            return { problem: "nokey" }
        var mods = []
        for (var i = 0; i < tokens.length; ++i) {
            var m = libMods[tokens[i].toLowerCase()]
            if (m === undefined)
                return { problem: "mod" }
            if (mods.indexOf(m) < 0)
                mods.push(m)
        }
        mods.sort(function (a, b) { return libOrder.indexOf(a) - libOrder.indexOf(b) })
        return { problem: "", mods: mods, key: key.length === 1 ? key.toUpperCase() : key }
    }

    function normalize(text) {
        var p = parse(text)
        if (p.problem.length > 0)
            return ""
        return p.mods.concat([p.key]).join(" + ")
    }

    function shellQuote(text) {
        return "'" + String(text).replace(/'/g, "'\\''") + "'"
    }

    function ipcCommand(id) {
        return "qs ipc call launcher run " + shellQuote(id)
    }

    function luaString(text) {
        return "\"" + String(text).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\""
    }

    function hyprland(combo, id) {
        return "hl.bind(" + luaString(normalize(combo)) + ", hl.dsp.exec_cmd(" + luaString(ipcCommand(id)) + "))"
    }

    function niri(combo, id) {
        var p = parse(combo)
        var mods = p.mods.map(function (m) { return m === "SUPER" ? "Mod" : m.charAt(0) + m.slice(1).toLowerCase() })
        var kdl = function (s) { return "\"" + String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\"" }
        return mods.concat([p.key]).join("+") + " { spawn " + ["qs", "ipc", "call", "launcher", "run", id].map(kdl).join(" ") + "; }"
    }

    function block(hotkeys, flavor) {
        return Object.keys(hotkeys).sort().map(function (id) {
            return flavor === "niri" ? niri(hotkeys[id], id) : hyprland(hotkeys[id], id)
        }).join("\n")
    }
}
