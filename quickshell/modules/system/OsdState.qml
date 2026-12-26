pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property var directions: ["top", "bottom", "left", "right"]
    readonly property var kinds: ["volume", "brightness"]

    property bool enabled: true
    property string direction: "bottom"
    property real duration: 2.0
    property string kind: "volume"
    property int value: 0
    property bool muted: false
    property bool shown: false
    property bool hovered: false
    property int serial: 0
    property int suppressed: 0
    property var internalAt: ({})
    property bool loaded: false
    property bool touched: false

    readonly property bool vertical: direction === "left" || direction === "right"
    readonly property int internalWindow: 800
    readonly property string statePath: Quickshell.statePath("osd.json")

    function set(key, value) {
        let v = value
        if (key === "enabled")
            v = value === true || value === false ? value : null
        else if (key === "direction")
            v = directions.indexOf(value) >= 0 ? value : null
        else if (key === "duration")
            v = Math.max(1, Math.min(5, Math.round(Number(value) * 2) / 2))
        else
            return false
        if (v === null || (typeof v === "number" && isNaN(v)))
            return false
        touched = true
        root[key] = v
        if (key === "enabled" && !v)
            hide()
        saveTimer.restart()
        return true
    }

    function markInternal(which) {
        const next = Object.assign({}, internalAt)
        next[which] = Date.now()
        internalAt = next
    }

    function isInternal(which) {
        return Date.now() - (internalAt[which] || 0) < internalWindow
    }

    function report(which, percent, mutedNow) {
        if (!loaded || !enabled || kinds.indexOf(which) < 0)
            return false
        if (isInternal(which)) {
            suppressed += 1
            return false
        }
        show(which, percent, mutedNow === true)
        return true
    }

    function show(which, percent, mutedNow) {
        if (kinds.indexOf(which) < 0)
            return
        kind = which
        value = Math.max(0, Math.min(100, Math.round(Number(percent) || 0)))
        muted = mutedNow === true
        serial += 1
        shown = true
        if (!hovered)
            hideTimer.restart()
    }

    function hide() {
        hideTimer.stop()
        shown = false
    }

    function setHovered(on) {
        hovered = on
        if (!shown)
            return
        if (on)
            hideTimer.stop()
        else
            hideTimer.restart()
    }

    function apply(percent) {
        const p = Math.max(0, Math.min(100, Math.round(Number(percent))))
        if (isNaN(p))
            return false
        markInternal(kind)
        value = p
        if (kind === "volume")
            return SoundSettings.setVolume(SoundSettings.defaultOutput, p)
        return DisplaySettings.setBrightness(p)
    }

    function toggleMute() {
        if (kind !== "volume")
            return false
        markInternal("volume")
        muted = !muted
        return SoundSettings.setMuted(SoundSettings.defaultOutput, muted)
    }

    function snapshot() {
        return { version: 1, enabled: enabled, direction: direction, duration: duration }
    }

    function applyState(text) {
        try {
            const d = JSON.parse(String(text).trim())
            if (d && typeof d === "object" && !touched) {
                ["enabled", "direction", "duration"].forEach(k => {
                    if (k in d)
                        set(k, d[k])
                })
            }
        } catch (e) {
        }
        touched = false
        saveTimer.stop()
        loaded = true
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: hideTimer

        interval: Math.round(root.duration * 1000)
        onTriggered: root.shown = false
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify(root.snapshot())])
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }
}
