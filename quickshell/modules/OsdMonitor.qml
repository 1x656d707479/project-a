import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "system"
import "."

Item {
    id: monitor

    property bool volumePrimed: false
    property bool brightnessPrimed: false
    property int lastBrightness: -1
    property int failures: 0

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int sinkId: sink ? sink.id : -1
    readonly property int volumeNow: sink && sink.audio ? Math.round(sink.audio.volume * 100) : -1
    readonly property bool mutedNow: sink && sink.audio ? sink.audio.muted === true : false

    visible: false

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    Connections {
        target: OsdState

        function onEnabledChanged() {
            monitor.failures = 0
        }
    }

    onSinkIdChanged: {
        volumePrimed = false
        primeTimer.restart()
    }

    onVolumeNowChanged: {
        if (volumePrimed && volumeNow >= 0)
            OsdState.report("volume", volumeNow, mutedNow)
    }

    onMutedNowChanged: {
        if (volumePrimed && volumeNow >= 0)
            OsdState.report("volume", volumeNow, mutedNow)
    }

    function readBrightness() {
        if (!reader.running && failures < 4)
            reader.run(["brightnessctl", "-m"])
    }

    function parseBrightness(output) {
        const parts = String(output).trim().split("\n")[0].split(",")
        const value = parts.length > 3 ? parseInt(parts[3]) : NaN
        return isNaN(value) ? -1 : value
    }

    Timer {
        id: primeTimer

        interval: 1500
        running: true
        onTriggered: monitor.volumePrimed = true
    }

    Timer {
        interval: 500
        running: OsdState.enabled && monitor.failures < 4
        repeat: true
        triggeredOnStart: true
        onTriggered: monitor.readBrightness()
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            const value = code === 0 ? monitor.parseBrightness(output) : -1
            if (value < 0) {
                monitor.failures += 1
                return
            }
            monitor.failures = 0
            if (monitor.brightnessPrimed && value !== monitor.lastBrightness)
                OsdState.report("brightness", value, false)
            monitor.lastBrightness = value
            monitor.brightnessPrimed = true
        }
    }
}
