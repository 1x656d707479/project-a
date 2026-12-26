pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    property real speed: 1.0
    property bool loaded: false

    readonly property real notch: 110 * speed
    readonly property real touchGain: 1.4 * speed
    readonly property var presets: [
        { value: 0.7, ru: "Медленно", en: "Slow" },
        { value: 1.0, ru: "Обычно", en: "Normal" },
        { value: 1.6, ru: "Быстро", en: "Fast" },
        { value: 2.4, ru: "Очень быстро", en: "Very fast" }
    ]
    readonly property string statePath: Quickshell.statePath("scroll.json")

    function setSpeed(value) {
        const v = Number(value)
        speed = isFinite(v) ? Math.max(0.3, Math.min(4, v)) : 1.0
        saveTimer.restart()
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data.speed === "number")
                speed = Math.max(0.3, Math.min(4, data.speed))
        } catch (e) {
            speed = 1.0
        }
        loaded = true
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, speed: root.speed })])
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }
}
