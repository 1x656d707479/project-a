import Quickshell
import Quickshell.Io
import QtQuick
import "ScriptRunner.qml"
import "QtImageSampler.qml"

Scope {
    id: analyzer

    property string currentSource: ""
    property string currentKind: ""
    property string scriptReason: ""
    property string scriptDetail: ""
    property string previewTarget: ""
    property string previewSourceFile: ""
    readonly property bool sampling: sampler.running || qtSampler.active

    signal sampled(var lines, string source)
    signal failed(string reason, string detail, string source)
    signal previewReady(string path, string source)
    signal previewFailed(string source)

    function sample(source, offsetSeconds, kind) {
        if (sampler.running || qtSampler.active)
            return false
        currentSource = source
        currentKind = kind || ""
        return sampler.run([
            PaBin.path, "wallpaper-sample",
            "pixels", source, String(Math.max(0, Math.round(offsetSeconds || 0))), currentKind
        ])
    }

    function preview(source, target, offsetSeconds) {
        if (previewer.running)
            return false
        previewSourceFile = source
        previewTarget = target
        return previewer.run([
            PaBin.path, "wallpaper-sample",
            "preview", source, target, String(Math.max(0, Math.round(offsetSeconds || 0)))
        ])
    }

    ScriptRunner {
        id: sampler

        onFinished: (code, output, errors) => {
            const pixels = []
            let reason = ""
            let detail = ""
            const rows = String(output).split("\n")
            for (let i = 0; i < rows.length; ++i) {
                const row = rows[i].trim()
                if (row.length === 0)
                    continue
                if (row.indexOf("error ") === 0)
                    reason = row.substring(6)
                else if (row.indexOf("detail ") === 0)
                    detail = row.substring(7)
                else
                    pixels.push(row)
            }

            if (code === 0 && pixels.length >= 16) {
                analyzer.sampled(pixels, analyzer.currentSource)
                return
            }

            if (reason.length === 0)
                reason = code === 0 ? "short-output" : "exit-" + code
            if (detail.length === 0)
                detail = "exit=" + code + " rows=" + pixels.length + " " + String(errors).trim().split("\n").pop().substring(0, 160)

            analyzer.scriptReason = reason
            analyzer.scriptDetail = detail
            const imageKind = analyzer.currentKind === "static" || analyzer.currentKind === "animated"
            const decodable = reason === "decode" || reason === "no-decoder"
            if (imageKind && decodable && qtSampler.start(analyzer.currentSource))
                return
            analyzer.failed(reason, detail, analyzer.currentSource)
        }
    }

    QtImageSampler {
        id: qtSampler

        onSampled: (lines, path) => analyzer.sampled(lines, path)
        onFailed: (detail, path) => analyzer.failed(analyzer.scriptReason, analyzer.scriptDetail + " | " + detail, path)
    }

    ScriptRunner {
        id: previewer

        onFinished: (code, output, errors) => {
            if (code === 0)
                analyzer.previewReady(analyzer.previewTarget, analyzer.previewSourceFile)
            else
                analyzer.previewFailed(analyzer.previewSourceFile)
        }
    }
}
