import Quickshell
import Quickshell.Io
import QtQuick
import "ScriptRunner.qml"

Scope {
    id: backend

    property string backendId: ""
    property string label: ""
    property string mode: ""
    property string fillMode: "fill"
    property string fillColor: "000000"
    property bool sound: false
    property bool loop: true
    property bool autoPause: true
    property int fps: 60
    property var types: []
    property string pendingSource: ""
    property string currentSource: ""
    property string lastTool: ""
    property string lastReason: ""
    property string lastDetail: ""
    readonly property bool busy: runner.running

    signal applied(string source, string tool)
    signal failed(string source, string reason, string detail)

    function supports(type) {
        return types.indexOf(type) >= 0
    }

    function apply(source) {
        if (runner.running) {
            pendingSource = source
            return
        }
        currentSource = source
        runner.run([PaBin.path, "wallpaper-backend", backend.mode, source, backend.fillMode, backend.fillColor, backend.sound ? "1" : "0", backend.loop ? "1" : "0", backend.autoPause ? "1" : "0", String(backend.fps)])
    }

    function handleResult(code, output, errors) {
        const finishedSource = currentSource
        let tool = ""
        let reason = ""
        let detail = ""
        const lines = String(output).split("\n")
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim()
            if (line.indexOf("ok ") === 0)
                tool = line.substring(3)
            else if (line.indexOf("error ") === 0)
                reason = line.substring(6)
            else if (line.indexOf("detail ") === 0)
                detail = line.substring(7)
        }

        if (pendingSource.length > 0) {
            const next = pendingSource
            pendingSource = ""
            apply(next)
            return
        }

        if (code === 0 && tool.length > 0) {
            lastTool = tool
            lastReason = ""
            lastDetail = ""
            applied(finishedSource, tool)
        } else {
            lastReason = reason.length > 0 ? reason : "failed"
            lastDetail = detail.length > 0 ? detail : String(errors).trim().split("\n").pop().substring(0, 200)
            failed(finishedSource, lastReason, lastDetail)
        }
    }

    ScriptRunner {
        id: runner

        onFinished: (code, output, errors) => backend.handleResult(code, output, errors)
    }
}
