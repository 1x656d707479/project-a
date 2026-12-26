pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    readonly property string defaultFamily: "Adwaita Sans"
    readonly property string defaultMono: "JetBrainsMono Nerd Font"

    property string family: defaultFamily
    property string mono: defaultMono
    property var families: []
    property var monoFamilies: []
    property bool loaded: false

    readonly property string statePath: Quickshell.statePath("fonts.json")

    function clean(name) {
        const text = String(name === undefined || name === null ? "" : name).trim()
        return text.length > 0 && text.length < 80 && /^[^\\/\u0000-\u001f]+$/.test(text) ? text : ""
    }

    function setFamily(name) {
        const value = clean(name)
        if (value.length === 0)
            return
        family = value
        save()
    }

    function setMono(name) {
        const value = clean(name)
        if (value.length === 0)
            return
        mono = value
        save()
    }

    function reset() {
        family = defaultFamily
        mono = defaultMono
        save()
    }

    function loadLists() {
        if (families.length === 0 && !allRunner.running)
            allRunner.run([PaBin.path, "fonts", "list"])
        if (monoFamilies.length === 0 && !monoRunner.running)
            monoRunner.run([PaBin.path, "fonts", "list-mono"])
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object") {
                const f = clean(data.family)
                const m = clean(data.mono)
                if (f.length > 0)
                    family = f
                if (m.length > 0)
                    mono = m
            }
        } catch (e) {
            family = defaultFamily
        }
        loaded = true
    }

    function save() {
        saveTimer.restart()
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, family: root.family, mono: root.mono })])
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: allRunner

        onFinished: (code, output, errors) => {
            root.families = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }

    ScriptRunner {
        id: monoRunner

        onFinished: (code, output, errors) => {
            root.monoFamilies = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }
}
