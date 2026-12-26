import QtQuick
import "../"

Item {
    id: root

    property var queue: []
    property string lastError: ""
    property int finishedCount: 0
    readonly property bool busy: worker.running || queue.length > 0

    signal done(string tag, int code, string output, string errors)

    function enqueue(argv, tag, input) {
        queue = queue.concat([{ argv: argv, tag: String(tag || ""), input: input }])
        pump()
    }

    function pump() {
        if (worker.running || queue.length === 0)
            return
        const next = queue[0]
        queue = queue.slice(1)
        worker.tag = next.tag
        worker.run(next.argv, next.input)
    }

    ScriptRunner {
        id: worker

        property string tag: ""

        onFinished: (code, output, errors) => {
            const text = (output + errors).trim()
            root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
            root.finishedCount += 1
            root.done(worker.tag, code, output, errors)
            root.pump()
        }
    }
}
