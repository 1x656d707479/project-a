pragma Singleton
import QtQuick

QtObject {
    readonly property var libModes: (["fullOutput", "compact", "silent", "inline"])
    readonly property var libTypes: (["text", "password", "dropdown"])
    readonly property var libMaxArguments: (3)

    function splitRecords(text) {
        var out = []
        String(text).split("\u001e").forEach(function (chunk) {
            var at = chunk.indexOf("\n")
            if (at <= 0)
                return
            out.push({ path: chunk.slice(0, at), head: chunk.slice(at + 1) })
        })
        return out
    }

    function parseArgument(raw) {
        var data
        try {
            data = JSON.parse(raw)
        } catch (e) {
            return null
        }
        if (!data || typeof data !== "object")
            return null
        var type = libTypes.indexOf(data.type) >= 0 ? data.type : (data.secure === true ? "password" : "text")
        var arg = {
            name: typeof data.placeholder === "string" && data.placeholder.length > 0 ? data.placeholder : "",
            placeholder: typeof data.placeholder === "string" ? data.placeholder : "",
            type: type,
            optional: data.optional === true,
            percentEncoded: data.percentEncoded === true
        }
        if (data.secure === true)
            arg.type = "password"
        if (type === "dropdown") {
            var list = Array.isArray(data.data) ? data.data : []
            arg.options = []
            arg.values = []
            list.forEach(function (d) {
                if (d && typeof d.title === "string" && d.value !== undefined) {
                    arg.options.push(d.title)
                    arg.values.push(String(d.value))
                }
            })
            if (arg.options.length === 0)
                return null
        }
        return arg
    }

    function parse(text, path) {
        var meta = {}
        var args = {}
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length; ++i) {
            var m = /^\s*(?:#|\/\/)\s*@raycast\.(\w+)\s*(.*?)\s*$/.exec(lines[i])
            if (!m)
                continue
            var key = m[1]
            var am = /^argument([1-9])$/.exec(key)
            if (am)
                args[am[1]] = m[2]
            else
                meta[key] = m[2]
        }
        if (meta.schemaVersion !== "1" || !meta.title || libModes.indexOf(meta.mode) < 0)
            return null
        var list = []
        for (var n = 1; n <= libMaxArguments; ++n) {
            if (args[n] === undefined)
                continue
            var arg = parseArgument(args[n])
            if (arg === null)
                return null
            list.push(arg)
        }
        var base = String(path).split("/").pop()
        return {
            path: path,
            file: base,
            title: meta.title,
            mode: meta.mode,
            icon: meta.icon || "",
            packageName: meta.packageName || "",
            description: meta.description || "",
            needsConfirmation: meta.needsConfirmation === "true",
            currentDirectoryPath: meta.currentDirectoryPath || "",
            arguments: list
        }
    }

    function isEmoji(icon) {
        var s = String(icon)
        if (s.length === 0 || s.length > 8)
            return false
        return !/^[\x00-\x7f]+$/.test(s)
    }

    function expandHome(path, home) {
        var s = String(path)
        if (s === "~")
            return home
        if (s.indexOf("~/") === 0)
            return home + s.slice(1)
        return s
    }

    function argumentValues(script, given) {
        var out = []
        script.arguments.forEach(function (a, i) {
            var raw = given && given[i] !== undefined ? String(given[i]) : ""
            if (a.type === "dropdown") {
                var at = a.options.indexOf(raw)
                raw = at >= 0 ? a.values[at] : (a.values.indexOf(raw) >= 0 ? raw : "")
            }
            out.push(a.percentEncoded ? encodeURIComponent(raw) : raw)
        })
        return out
    }

    function summarize(output, mode) {
        var lines = String(output).split("\n").map(function (l) { return l.replace(/\s+$/, "") }).filter(function (l) { return l.length > 0 })
        if (lines.length === 0)
            return ""
        if (mode === "fullOutput") {
            var all = lines.join("\n")
            return all.length > 1200 ? all.slice(0, 1200) + "…" : all
        }
        var last = lines[lines.length - 1]
        return last.length > 300 ? last.slice(0, 300) + "…" : last
    }
}
