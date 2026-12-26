pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"
import "Theme.qml"

Item {
    id: root

    property bool enabled: true
    property bool gtkEnabled: false
    property string gtkLight: ""
    property string gtkDark: ""
    property bool qtEnabled: false
    property string qtLight: ""
    property string qtDark: ""
    property var gtkThemes: []
    property var qtThemes: []
    property string current: ""
    property string status: ""
    property string error: ""
    property string applied: ""
    property bool loaded: false
    property bool fresh: false

    readonly property bool light: Theme.panelBg.hslLightness > 0.5
    readonly property string mode: light ? "light" : "dark"
    readonly property string statePath: Quickshell.statePath("system-theme.json")

    function chosen(lightName, darkName) {
        return light ? lightName : darkName
    }

    function toObject() {
        return {
            version: 1,
            enabled: enabled,
            gtkEnabled: gtkEnabled,
            gtkLight: gtkLight,
            gtkDark: gtkDark,
            qtEnabled: qtEnabled,
            qtLight: qtLight,
            qtDark: qtDark
        }
    }

    function applyState(text) {
        let data = null
        try {
            data = JSON.parse(String(text).trim())
        } catch (e) {
            data = null
        }
        if (data && typeof data === "object") {
            enabled = data.enabled !== false
            gtkEnabled = data.gtkEnabled === true
            qtEnabled = data.qtEnabled === true
            const pick = (value) => typeof value === "string" && /^[A-Za-z0-9._+ -]*$/.test(value) ? value : ""
            gtkLight = pick(data.gtkLight)
            gtkDark = pick(data.gtkDark)
            qtLight = pick(data.qtLight)
            qtDark = pick(data.qtDark)
        } else {
            fresh = true
        }
        loaded = true
        refresh()
        applyTimer.restart()
    }

    function save() {
        if (loaded)
            saveTimer.restart()
    }

    function refresh() {
        if (!gtkLister.running)
            gtkLister.run([PaBin.path, "system-theme", "list-gtk"])
        if (!qtLister.running)
            qtLister.run([PaBin.path, "system-theme", "list-qt"])
        if (!currentReader.running)
            currentReader.run([PaBin.path, "system-theme", "current"])
    }

    function counterpart(name, list, wantLight) {
        if (name.length === 0)
            return ""
        const lower = name.toLowerCase()
        const options = wantLight
            ? [lower.replace("dark", "light"), lower.replace(/[-_ ]?dark/, "")]
            : [lower.replace("light", "dark"), lower + "dark", lower + "-dark"]
        for (let i = 0; i < options.length; ++i) {
            if (options[i] === lower)
                continue
            const found = list.find(item => item.toLowerCase() === options[i])
            if (found)
                return found
        }
        return ""
    }

    function guessPairs() {
        const read = (key) => {
            const m = current.match(new RegExp("^" + key + " (.*)$", "m"))
            return m ? m[1].trim() : ""
        }
        const fill = (name, list) => {
            if (name.length === 0 || list.indexOf(name) < 0)
                return null
            const isDark = /dark/i.test(name)
            const other = counterpart(name, list, isDark)
            if (other.length === 0)
                return null
            return isDark ? { dark: name, light: other } : { dark: other, light: name }
        }
        const gtk = fill(read("gtk"), gtkThemes)
        if (gtk && gtkLight.length === 0 && gtkDark.length === 0) {
            gtkLight = gtk.light
            gtkDark = gtk.dark
            gtkEnabled = true
        }
        const qt = fill(read("qt"), qtThemes)
        if (qt && qtLight.length === 0 && qtDark.length === 0) {
            qtLight = qt.light
            qtDark = qt.dark
            qtEnabled = true
        }
        save()
    }

    function apply(force) {
        if (!loaded || !enabled)
            return
        if (!force && applied === mode)
            return
        if (applier.running) {
            applyTimer.restart()
            return
        }
        const gtk = gtkEnabled ? chosen(gtkLight, gtkDark) : ""
        const qt = qtEnabled ? chosen(qtLight, qtDark) : ""
        applied = mode
        applier.run([PaBin.path, "system-theme", "apply", mode, gtk, qt])
    }

    onModeChanged: applyTimer.restart()
    onEnabledChanged: {
        save()
        if (enabled)
            applyTimer.restart()
    }
    onGtkEnabledChanged: { save(); applyTimer.restart() }
    onGtkLightChanged: { save(); applyTimer.restart() }
    onGtkDarkChanged: { save(); applyTimer.restart() }
    onQtEnabledChanged: { save(); applyTimer.restart() }
    onQtLightChanged: { save(); applyTimer.restart() }
    onQtDarkChanged: { save(); applyTimer.restart() }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: applyTimer

        interval: 900
        onTriggered: root.apply(true)
    }

    Timer {
        id: saveTimer

        interval: 500
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify(root.toObject())])
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: gtkLister

        onFinished: (code, output, errors) => {
            root.gtkThemes = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
            if (root.fresh)
                root.guessPairs()
        }
    }

    ScriptRunner {
        id: qtLister

        onFinished: (code, output, errors) => {
            root.qtThemes = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
            if (root.fresh)
                root.guessPairs()
        }
    }

    ScriptRunner {
        id: currentReader

        onFinished: (code, output, errors) => {
            root.current = code === 0 ? output : ""
            if (root.fresh)
                root.guessPairs()
        }
    }

    ScriptRunner {
        id: applier

        onFinished: (code, output, errors) => {
            const lines = output.split("\n").map(s => s.trim()).filter(s => s.length > 0)
            const bad = lines.filter(s => s.indexOf("error") === 0)
            root.error = bad.join("; ")
            root.status = lines.filter(s => s.indexOf("ok") === 0).join("; ")
        }
    }
}
