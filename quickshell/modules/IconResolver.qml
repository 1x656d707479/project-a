pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    property var cache: ({})
    property var queue: []
    property var requested: ({})
    property var job: null
    property int revision: 0
    property string theme: ""
    property var themes: []
    property var monoThemes: []
    property string gtkTheme: ""
    property bool loaded: false

    readonly property string statePath: Quickshell.statePath("icons.json")

    function sourceFor(name) {
        const rev = revision
        const key = String(name || "")
        if (key.length === 0)
            return ""
        if (key.charAt(0) === "/")
            return "file://" + key
        if (key.indexOf("file://") === 0)
            return key
        if (cache.hasOwnProperty(key))
            return cache[key]
        if (!requested.hasOwnProperty(key)) {
            requested[key] = true
            queue.push(key)
            batchTimer.restart()
        }
        return ""
    }

    function isMono(source) {
        const text = String(source || "")
        if (text.length === 0)
            return false
        if (!monoThemes.some(name => text.indexOf("/icons/" + name + "/") >= 0))
            return false
        return !/\/icons\/(breeze|papirus)/i.test(text) || /-symbolic\.|\/actions\//.test(text)
    }

    function setTheme(name) {
        theme = String(name || "")
        cache = ({})
        requested = ({})
        queue = []
        revision += 1
        persist()
    }

    function loadThemes() {
        if (!themeLister.running)
            themeLister.run([PaBin.path, "icons", "themes"])
        if (!monoLister.running)
            monoLister.run([PaBin.path, "icons", "mono"])
        if (!currentReader.running)
            currentReader.run([PaBin.path, "icons", "current"])
    }

    function persist() {
        stateWriter.run([PaBin.path, "state-file", "write", statePath, JSON.stringify({ version: 1, theme: theme })])
    }

    function startJob() {
        if (job !== null || queue.length === 0)
            return
        const names = queue.slice(0, 120)
        queue = queue.slice(names.length)
        job = { names: names, stage: theme.length > 0 ? "custom" : "qt", unresolved: names }
        advance()
    }

    function advance() {
        const j = job
        if (j === null)
            return

        if (j.stage === "qt") {
            const left = []
            const found = Object.assign({}, cache)
            for (let i = 0; i < j.unresolved.length; ++i) {
                const name = j.unresolved[i]
                const path = Quickshell.iconPath(name, true)
                if (path && String(path).length > 0)
                    found[name] = String(path)
                else
                    left.push(name)
            }
            cache = found
            j.unresolved = left
            revision += 1
            if (left.length === 0)
                return finishJob()
            j.stage = "gtk"
            return advance()
        }

        if (j.stage === "custom") {
            batch.run(["env", "GTK_ICON_THEME=" + theme, PaBin.path, "icons", "names"].concat(j.unresolved))
            return
        }

        if (j.stage === "gtk") {
            batch.run([PaBin.path, "icons", "names"].concat(j.unresolved))
            return
        }

        finishJob()
    }

    function finishJob() {
        const j = job
        const found = Object.assign({}, cache)
        for (let i = 0; i < j.names.length; ++i) {
            if (!found.hasOwnProperty(j.names[i]))
                found[j.names[i]] = ""
        }
        cache = found
        revision += 1
        job = null
        if (queue.length > 0)
            batchTimer.restart()
    }

    function handleBatch(output) {
        const j = job
        if (j === null)
            return
        const found = Object.assign({}, cache)
        const resolved = {}
        const rows = String(output).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const parts = rows[i].split("|||")
            if (parts.length === 2 && parts[1].trim().length > 0) {
                found[parts[0]] = "file://" + parts[1].trim()
                resolved[parts[0]] = true
            }
        }
        cache = found
        j.unresolved = j.unresolved.filter(n => !resolved[n])
        revision += 1
        if (j.unresolved.length === 0)
            return finishJob()
        if (j.stage === "custom") {
            j.stage = "qt"
            const left = []
            const withQt = Object.assign({}, cache)
            for (let i = 0; i < j.unresolved.length; ++i) {
                const path = Quickshell.iconPath(j.unresolved[i], true)
                if (path && String(path).length > 0)
                    withQt[j.unresolved[i]] = String(path)
                else
                    left.push(j.unresolved[i])
            }
            cache = withQt
            j.unresolved = left
            revision += 1
            if (left.length === 0)
                return finishJob()
            j.stage = "gtk"
            return advance()
        }
        finishJob()
    }

    Component.onCompleted: stateReader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: batchTimer

        interval: 30
        repeat: false
        onTriggered: root.startJob()
    }

    ScriptRunner {
        id: batch

        onFinished: (code, output, errors) => root.handleBatch(code === 0 ? output : "")
    }

    ScriptRunner {
        id: stateReader

        onFinished: (code, output, errors) => {
            try {
                const data = JSON.parse(String(output).trim())
                if (data && typeof data.theme === "string")
                    root.theme = data.theme
            } catch (e) {
                root.theme = ""
            }
            root.loaded = true
            root.revision += 1
        }
    }

    ScriptRunner {
        id: stateWriter
    }

    ScriptRunner {
        id: themeLister

        onFinished: (code, output, errors) => {
            root.themes = code === 0 ? String(output).split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }

    ScriptRunner {
        id: monoLister

        onFinished: (code, output, errors) => {
            root.monoThemes = code === 0 ? String(output).split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }

    ScriptRunner {
        id: currentReader

        onFinished: (code, output, errors) => root.gtkTheme = code === 0 ? String(output).trim() : ""
    }
}
