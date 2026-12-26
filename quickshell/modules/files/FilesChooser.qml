pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool active: false
    property var request: ({})
    property int filterIndex: 0
    property string saveName: ""
    property string notice: ""

    readonly property string mode: request.mode || "open"
    readonly property bool saving: mode === "save" || mode === "saveFiles"
    readonly property var filters: request.filters || []
    readonly property var patterns: expand(filters.length > 0 && filterIndex < filters.length ? filters[filterIndex].patterns : [])
    readonly property string spool: Quickshell.env("XDG_RUNTIME_DIR") + "/project-a/chooser"

    signal started()

    function expand(list) {
        const out = []
        list.forEach(p => {
            if (out.indexOf(p) < 0)
                out.push(p)
            const upper = p.toUpperCase()
            if (upper !== p && out.indexOf(upper) < 0)
                out.push(upper)
        })
        return out
    }

    function clean(text) {
        let data = null
        try {
            data = JSON.parse(String(text))
        } catch (e) {
            return null
        }
        if (!data || typeof data !== "object" || !/^[0-9a-f]{32}$/.test(String(data.id)))
            return null
        const mode = ["open", "save", "saveFiles"].indexOf(data.mode) >= 0 ? data.mode : "open"
        const filters = []
        if (Array.isArray(data.filters)) {
            data.filters.forEach(f => {
                if (!f || typeof f.name !== "string" || !Array.isArray(f.patterns))
                    return
                const patterns = f.patterns.filter(p => typeof p === "string" && p.length > 0 && p.indexOf("/") < 0)
                filters.push({ name: f.name, patterns: patterns })
            })
        }
        return {
            id: String(data.id),
            mode: mode,
            title: typeof data.title === "string" ? data.title : "",
            acceptLabel: typeof data.acceptLabel === "string" ? data.acceptLabel : "",
            multiple: data.multiple === true,
            directory: data.directory === true,
            filters: filters,
            filterIndex: typeof data.filterIndex === "number" ? data.filterIndex : 0,
            folder: typeof data.folder === "string" && data.folder.charAt(0) === "/" ? data.folder : "",
            name: typeof data.name === "string" ? data.name.replace(/\//g, "_") : "",
            names: Array.isArray(data.names) ? data.names.filter(n => typeof n === "string" && n.length > 0 && n.indexOf("/") < 0) : []
        }
    }

    function begin(text) {
        const next = clean(text)
        if (next === null)
            return false
        if (active)
            cancel()
        request = next
        filterIndex = next.filterIndex >= 0 && next.filterIndex < next.filters.length ? next.filterIndex : 0
        saveName = next.name
        notice = ""
        active = true
        ack.run([PaBin.path, "state-file", "write", spool + "/" + next.id + ".ack", "1"])
        started()
        return true
    }

    function finish(paths) {
        if (!active)
            return
        const id = request.id
        active = false
        resultWriter.run([PaBin.path, "state-file", "write", spool + "/" + id + ".result", JSON.stringify({ response: 0, paths: paths })])
    }

    function cancel() {
        if (!active)
            return
        const id = request.id
        active = false
        resultWriter.run([PaBin.path, "state-file", "write", spool + "/" + id + ".result", JSON.stringify({ response: 1, paths: [] })])
    }

    function abort(id) {
        if (active && request.id === id)
            active = false
    }

    ScriptRunner {
        id: ack
    }

    ScriptRunner {
        id: resultWriter
    }
}
