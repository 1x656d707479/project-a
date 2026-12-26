pragma Singleton
import Quickshell
import QtQuick
import "."

Item {
    id: root

    readonly property var sources: ["theme", "custom"]
    readonly property var motions: ["none", "cw", "ccw", "pingpong", "shift"]
    readonly property var presets: [
        { id: "soft", ru: "Мягкий", en: "Soft", stops: 2, angle: 135, mix: 0.22 },
        { id: "vivid", ru: "Яркий", en: "Vivid", stops: 2, angle: 90, mix: 0.4 },
        { id: "triple", ru: "Тройной", en: "Triple", stops: 3, angle: 120, mix: 0.3 }
    ]

    property bool enabled: false
    property string source: "theme"
    property int stops: 2
    property real mix: 0.3
    property real angle: 135
    property string motion: "none"
    property real speed: 20
    property var custom: ["", "", ""]
    property real phase: 0
    property bool loaded: false
    property bool touched: false

    readonly property bool moving: enabled && motion !== "none" && !PowerGate.motionPaused
    readonly property real effectiveAngle: motion === "cw" ? angle + phase : (motion === "ccw" ? angle - phase : (motion === "pingpong" ? angle + phase : angle))
    readonly property real shiftOffset: motion === "shift" ? phase / 360 : 0
    readonly property string statePath: Quickshell.statePath("gradient.json")

    function validHex(text) {
        return typeof text === "string" && (text === "" || /^#[0-9a-fA-F]{6}$/.test(text))
    }

    function set(key, value) {
        let v = value
        if (key === "enabled")
            v = value === true || value === false ? value : null
        else if (key === "source")
            v = sources.indexOf(value) >= 0 ? value : null
        else if (key === "motion")
            v = motions.indexOf(value) >= 0 ? value : null
        else if (key === "stops")
            v = value === 2 || value === 3 ? value : null
        else if (key === "mix")
            v = typeof value === "number" && isFinite(value) ? Math.max(0, Math.min(0.6, Math.round(value * 100) / 100)) : null
        else if (key === "angle")
            v = typeof value === "number" && isFinite(value) ? ((Math.round(value) % 360) + 360) % 360 : null
        else if (key === "speed")
            v = typeof value === "number" && isFinite(value) ? Math.max(5, Math.min(30, Math.round(value))) : null
        else if (key === "custom")
            v = Array.isArray(value) && value.length === 3 && value.every(validHex) ? value.map(x => String(x).toLowerCase()) : null
        else
            return false
        if (v === null)
            return false
        touched = true
        root[key] = v
        saveTimer.restart()
        return true
    }

    function setCustom(index, hex) {
        if (index < 0 || index > 2 || !validHex(hex))
            return false
        const next = custom.slice()
        next[index] = String(hex).toLowerCase()
        return set("custom", next)
    }

    function pickColor(index, hex) {
        if (index < 0 || index > 2 || !validHex(hex))
            return false
        const next = custom.slice()
        next[index] = String(hex).toLowerCase()
        const stored = set("custom", next)
        set("source", "custom")
        return stored
    }

    function clearColor(index) {
        if (index < 0 || index > 2)
            return false
        const next = custom.slice()
        next[index] = ""
        return set("custom", next)
    }

    function applyPreset(id) {
        const p = presets.find(x => x.id === id)
        if (!p)
            return false
        set("source", "theme")
        set("stops", p.stops)
        set("angle", p.angle)
        set("mix", p.mix)
        return true
    }

    function reset() {
        set("enabled", false)
        set("source", "theme")
        set("stops", 2)
        set("mix", 0.3)
        set("angle", 135)
        set("motion", "none")
        set("speed", 20)
        set("custom", ["", "", ""])
    }

    function stopColor(index, base) {
        const own = custom[Math.max(0, Math.min(2, index))]
        if (own !== "" && source === "custom")
            return Qt.color(own)
        if (index <= 0)
            return base
        const tint = index === 1 ? Theme.accent : Theme.accentSecondary
        return Qt.tint(base, Qt.alpha(tint, mix))
    }

    function snapshot() {
        return { version: 1, enabled: enabled, source: source, stops: stops, mix: mix, angle: angle, motion: motion, speed: speed, custom: custom }
    }

    function applyState(text) {
        const wasTouched = touched
        try {
            const d = JSON.parse(String(text).trim())
            if (d && typeof d === "object" && !Array.isArray(d) && !touched) {
                ["enabled", "source", "stops", "mix", "angle", "motion", "speed", "custom"].forEach(k => {
                    if (k in d)
                        set(k, d[k])
                })
            }
        } catch (e) {
        }
        touched = false
        if (!wasTouched)
            saveTimer.stop()
        loaded = true
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    property real travel: 0
    property real lastTick: 0

    Timer {
        interval: 100
        running: root.moving
        repeat: true
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const now = Date.now()
            const dt = Math.min(now - root.lastTick, 500)
            root.lastTick = now
            if (root.motion === "pingpong") {
                root.travel += dt
                const period = 120 / root.speed * 1000
                root.phase = 60 * (0.5 - 0.5 * Math.cos(2 * Math.PI * root.travel / period))
            } else {
                root.phase = (root.phase + root.speed * dt / 1000) % 360
            }
        }
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: {
            if (!writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify(root.snapshot())]))
                saveTimer.restart()
        }
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }
}
