pragma Singleton
import Quickshell
import QtQuick
import "."

Scope {
    id: root

    readonly property int interval: 3000
    readonly property int giveUpAfter: 4

    property color color: Theme.bg
    property real luma: 0
    property bool available: true
    property bool received: false
    property int misses: 0
    readonly property bool wanted: SurfaceStyle.backdrop && (SurfaceStyle.mimicry > 0 || SurfaceStyle.anyTransparent)
    readonly property bool active: wanted && available && received

    Behavior on color {
        ColorAnimation { duration: Theme.paletteTransitionMs }
    }

    function lumaOf(c) {
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }

    function mimic(base) {
        return active ? Qt.tint(base, Qt.alpha(color, SurfaceStyle.mimicry)) : base
    }

    function pickTone() {
        const surfaceLuma = lumaOf(mimic(Theme.popupBg))
        const a = SurfaceStyle.lowestOpacity
        const seen = a * surfaceLuma + (1 - a) * luma
        if (seen > 0.55)
            return "dark"
        if (seen < 0.42)
            return "light"
        return SurfaceStyle.autoTone
    }

    function accept(text) {
        if (!wanted)
            return false
        const parts = String(text).trim().split(/\s+/).map(Number)
        if (parts.length !== 3 || parts.some(v => !isFinite(v) || v < 0 || v > 255))
            return false
        received = true
        misses = 0
        color = Qt.rgba(parts[0] / 255, parts[1] / 255, parts[2] / 255, 1)
        luma = lumaOf(Qt.rgba(parts[0] / 255, parts[1] / 255, parts[2] / 255, 1))
        SurfaceStyle.autoTone = pickTone()
        return true
    }

    function fail() {
        if (!wanted)
            return
        misses += 1
        if (misses >= giveUpAfter) {
            available = false
            received = false
            SurfaceStyle.autoTone = ""
        }
    }

    function clear() {
        received = false
        misses = 0
        SurfaceStyle.autoTone = ""
    }

    onWantedChanged: {
        if (wanted) {
            available = true
            misses = 0
        } else {
            clear()
        }
    }

    Timer {
        interval: root.interval
        running: root.wanted && root.available && !PowerGate.samplingPaused
        repeat: true
        triggeredOnStart: true
        onTriggered: runner.run([PaBin.path, "backdrop-sample"])
    }

    Timer {
        interval: 45000
        running: root.wanted && !root.available
        repeat: true
        onTriggered: {
            root.misses = 0
            root.available = true
        }
    }

    ScriptRunner {
        id: runner

        onFinished: (code, output, errors) => {
            if (code !== 0 || !root.accept(output))
                root.fail()
        }
    }
}
