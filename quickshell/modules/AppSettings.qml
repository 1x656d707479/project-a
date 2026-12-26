pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    property var data: ({})
    property bool loaded: false
    property bool recovered: false

    readonly property string statePath: Quickshell.statePath("settings.json")

    function get(key, fallback) {
        const value = data[key]
        return value === undefined || value === null ? fallback : value
    }

    function set(key, value) {
        if (!loaded)
            return
        const copy = Object.assign({}, data)
        copy[key] = value
        data = copy
        saveTimer.restart()
    }

    function applyState(text) {
        const raw = String(text).trim()
        let parsed = ({})
        if (raw.length > 0) {
            try {
                const value = JSON.parse(raw)
                if (value && typeof value === "object" && !Array.isArray(value))
                    parsed = value
                else
                    throw new Error("shape")
            } catch (e) {
                recovered = true
                quarantine.run([PaBin.path, "state-file", "quarantine", statePath])
            }
        }
        data = parsed
        loaded = true
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: {
            const out = Object.assign({}, root.data)
            out.version = 1
            writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify(out)])
        }
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: quarantine
    }
}
