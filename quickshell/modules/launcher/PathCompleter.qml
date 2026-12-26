pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""

    property string pendingText: ""
    property bool pendingApply: false
    property string runText: ""
    property bool runApply: false
    property bool queued: false
    property bool busy: false

    signal completed(string source, string text, string hint, bool changed, bool apply)

    function request(text, apply) {
        pendingText = String(text)
        pendingApply = (queued && pendingApply) || apply === true
        if (busy) {
            queued = true
            return true
        }
        start()
        return true
    }

    function start() {
        queued = false
        runText = pendingText
        runApply = pendingApply
        pendingApply = false
        busy = true
        PaWorker.call("path-complete", [runText], result => {
            busy = false
            const done = result || { text: root.runText, hint: "", changed: false }
            root.completed(root.runText, done.text, done.hint, done.changed, root.runApply)
            if (root.queued)
                root.start()
        })
    }
}
