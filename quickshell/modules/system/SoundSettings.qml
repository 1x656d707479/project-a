pragma Singleton
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "../"

Item {
    id: root

    readonly property bool ready: Pipewire.ready
    readonly property var nodes: Pipewire.ready ? Pipewire.nodes.values.filter(n => n && n.audio) : []
    readonly property var outputs: nodes.filter(isOutputDevice)
    readonly property var inputs: nodes.filter(isInputDevice)
    readonly property var outputApps: nodes.filter(isOutputApp)
    readonly property var inputApps: nodes.filter(isInputApp)
    readonly property var defaultOutput: Pipewire.defaultAudioSink
    readonly property var defaultInput: Pipewire.defaultAudioSource
    property string lastError: ""
    property int commands: 0

    function mediaClass(node) {
        const props = node ? node.properties : null
        if (props && props["media.class"] !== undefined)
            return String(props["media.class"])
        return ""
    }

    function isMonitor(node) {
        const name = String(node.name || "").toLowerCase()
        const props = node.properties
        return name.endsWith(".monitor") || (props && props["monitor.channel-volumes"] !== undefined)
    }

    function isOutputDevice(node) {
        if (node.isStream)
            return false
        const c = mediaClass(node)
        return c === "Audio/Sink" || c === "Audio/Duplex" || (c === "" && node.isSink)
    }

    function isInputDevice(node) {
        if (node.isStream || isMonitor(node))
            return false
        const c = mediaClass(node)
        return c === "Audio/Source" || c === "Audio/Duplex" || (c === "" && !node.isSink)
    }

    function isOutputApp(node) {
        return node.isStream && mediaClass(node) === "Stream/Output/Audio"
    }

    function isInputApp(node) {
        return node.isStream && mediaClass(node) === "Stream/Input/Audio"
    }

    function nodeName(node) {
        if (!node)
            return UiState.tr("Нет устройства", "No device")
        if (node.isStream) {
            const app = node.properties["application.name"] || node.properties["node.description"] || ""
            if (String(app).length > 0)
                return String(app)
        }
        return String(node.description || node.nickname || node.name || ("Node " + node.id))
    }

    function labelOf(node, list) {
        const name = nodeName(node)
        const same = list.filter(n => nodeName(n) === name)
        return same.length > 1 ? name + " (" + node.id + ")" : name
    }

    function labels(list) {
        return list.map(n => labelOf(n, list))
    }

    function nodeByLabel(list, label) {
        return list.find(n => labelOf(n, list) === label) || null
    }

    function percent(node) {
        return node && node.audio ? Math.round(node.audio.volume * 100) : 0
    }

    function muted(node) {
        return node && node.audio ? node.audio.muted === true : false
    }

    function isDefault(node, input) {
        const d = input ? defaultInput : defaultOutput
        return d && node && d.id === node.id
    }

    function run(argv) {
        commands += 1
        if (!worker.run(argv)) {
            if (argv[1] === "set-volume" || argv[1] === "set-mute")
                queue = queue.filter(q => !(q[1] === argv[1] && q[2] === argv[2]))
            queue.push(argv)
            queueTimer.start()
        }
    }

    function setVolume(node, percentValue) {
        if (!node)
            return false
        const p = Math.max(0, Math.min(100, Math.round(Number(percentValue))))
        if (isNaN(p))
            return false
        OsdState.markInternal("volume")
        run(["wpctl", "set-volume", String(node.id), (p / 100).toFixed(2)])
        return true
    }

    function setMuted(node, value) {
        if (!node)
            return false
        OsdState.markInternal("volume")
        run(["wpctl", "set-mute", String(node.id), value ? "1" : "0"])
        return true
    }

    function setDefault(node) {
        if (!node)
            return false
        run(["wpctl", "set-default", String(node.id)])
        return true
    }

    function playTest() {
        run(["canberra-gtk-play", "-i", "audio-test-signal", "-d", "Project A"])
    }

    property var queue: []

    PwObjectTracker {
        objects: root.nodes
    }

    Timer {
        id: queueTimer

        interval: 120
        repeat: true
        onTriggered: {
            if (root.queue.length === 0) {
                stop()
                return
            }
            if (worker.run(root.queue[0]))
                root.queue.shift()
        }
    }

    ScriptRunner {
        id: worker

        onFinished: (code, output, errors) => root.lastError = code === 0 ? "" : errors.trim()
    }
}
