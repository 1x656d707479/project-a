pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"
import "UiState.qml"

Item {
    id: root

    property string zone: ""
    property int offsetMinutes: -new Date().getTimezoneOffset()
    property bool ntp: false
    property var zones: []
    property bool use24h: true
    property bool showSeconds: true
    property bool busy: false
    property string error: ""
    property bool loaded: false

    readonly property string statePath: Quickshell.statePath("time.json")

    function shifted(ms) {
        return new Date(ms + offsetMinutes * 60000)
    }

    function parseOffset(text) {
        const m = String(text).trim().match(/^([+-])(\d{2})(\d{2})$/)
        if (!m)
            return null
        return (m[1] === "-" ? -1 : 1) * (parseInt(m[2]) * 60 + parseInt(m[3]))
    }

    function refresh() {
        if (!showRunner.running)
            showRunner.run([PaBin.path, "timezone", "show"])
    }

    function loadZones() {
        if (zones.length === 0 && !listRunner.running)
            listRunner.run([PaBin.path, "timezone", "list"])
    }

    function setZone(name) {
        if (busy)
            return
        busy = true
        error = ""
        setRunner.run([PaBin.path, "timezone", "set", name])
    }

    function setNtp(value) {
        if (busy)
            return
        busy = true
        error = ""
        ntpRunner.run([PaBin.path, "timezone", "set-ntp", value ? "yes" : "no"])
    }

    function setUse24h(value) {
        use24h = value
        save()
    }

    function setShowSeconds(value) {
        showSeconds = value
        save()
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object") {
                use24h = data.use24h !== false
                showSeconds = data.showSeconds !== false
            }
        } catch (e) {
            use24h = true
            showSeconds = true
        }
        loaded = true
    }

    function save() {
        saveTimer.restart()
    }

    function describe(output) {
        const bad = String(output).split("\n").map(s => s.trim()).find(s => s.indexOf("error") === 0)
        if (!bad)
            return ""
        if (bad.indexOf("unknown") >= 0 || bad.indexOf("name") >= 0)
            return UiState.tr("Такой часовой пояс не найден", "That time zone does not exist")
        return UiState.tr("Не удалось изменить: нужна авторизация или timedatectl недоступен", "Could not change it: authorization is required or timedatectl is unavailable")
    }

    Component.onCompleted: {
        reader.run([PaBin.path, "state-file", "read", statePath])
        refresh()
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, use24h: root.use24h, showSeconds: root.showSeconds })])
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: showRunner

        onFinished: (code, output, errors) => {
            const out = {}
            String(output).split("\n").forEach(line => {
                const i = line.indexOf(" ")
                if (i > 0)
                    out[line.substring(0, i)] = line.substring(i + 1).trim()
            })
            if (out.zone !== undefined)
                root.zone = out.zone
            const offset = root.parseOffset(out.offset)
            if (offset !== null)
                root.offsetMinutes = offset
            root.ntp = out.ntp === "yes"
        }
    }

    ScriptRunner {
        id: listRunner

        onFinished: (code, output, errors) => {
            root.zones = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }

    ScriptRunner {
        id: setRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            root.error = root.describe(output)
            root.refresh()
        }
    }

    ScriptRunner {
        id: ntpRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            root.error = root.describe(output)
            root.refresh()
        }
    }
}
