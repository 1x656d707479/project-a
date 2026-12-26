pragma Singleton
import QtQuick
import "../"

Item {
    id: root

    property var queue: []
    property string lastError: ""
    property int sent: 0

    function run(lua) {
        queue = queue.concat([String(lua)])
        pump()
    }

    function pump() {
        if (worker.running || queue.length === 0)
            return
        const next = queue[0]
        queue = queue.slice(1)
        worker.run(["hyprctl", "eval", next])
    }

    ScriptRunner {
        id: worker

        onFinished: (code, output, errors) => {
            const text = (output + errors).trim()
            root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
            root.sent += 1
            root.pump()
        }
    }
}
