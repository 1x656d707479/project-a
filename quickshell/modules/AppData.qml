pragma Singleton
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    property var emoji: []
    property var settingsIndex: []
    property bool started: false

    function load() {
        if (started)
            return
        started = true
        emojiRunner.run([PaBin.path, "data", "emoji"])
        indexRunner.run([PaBin.path, "data", "settings-index"])
    }

    function parse(output) {
        try {
            const list = JSON.parse(String(output))
            return Array.isArray(list) ? list : []
        } catch (e) {
            return []
        }
    }

    function retryIfFailed(code) {
        if (code !== 0)
            started = false
    }

    Component.onCompleted: load()

    ScriptRunner {
        id: emojiRunner

        onFinished: (code, output, errors) => {
            root.emoji = code === 0 ? root.parse(output) : []
            emojiRunner.stdoutText = ""
            root.retryIfFailed(code)
        }
    }

    ScriptRunner {
        id: indexRunner

        onFinished: (code, output, errors) => {
            root.settingsIndex = code === 0 ? root.parse(output) : []
            indexRunner.stdoutText = ""
            root.retryIfFailed(code)
        }
    }
}
