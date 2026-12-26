import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "UiState.qml"
import "system"

Item {
    id: root

    property bool active: false
    property int refreshSerial: 0

    readonly property bool ready: Pipewire.ready
    readonly property var out: Pipewire.defaultAudioSink
    readonly property var mic: Pipewire.defaultAudioSource
    readonly property var fresh: {
        root.refreshSerial
        return Pipewire.ready ? Pipewire.nodes.values.filter(node => node && node.audio) : []
    }
    property var nodes: []
    property var sinks: []
    property var sources: []
    property var apps: []

    function sameList(a, b) {
        if (a.length !== b.length)
            return false
        for (let i = 0; i < a.length; ++i) {
            if (a[i] !== b[i])
                return false
        }
        return true
    }

    function settle() {
        const all = root.fresh
        if (!root.sameList(root.nodes, all))
            root.nodes = all
        const outputs = all.filter(root.isOutputDevice)
        if (!root.sameList(root.sinks, outputs))
            root.sinks = outputs
        const inputs = all.filter(root.isInputDevice)
        if (!root.sameList(root.sources, inputs))
            root.sources = inputs
        const streams = all.filter(root.isOutputApp).concat(all.filter(root.isInputApp))
        if (!root.sameList(root.apps, streams))
            root.apps = streams
    }

    onFreshChanged: root.settle()
    Component.onCompleted: root.settle()

    function mediaClass(node) {
        if (!node)
            return ""
        const props = node.properties
        if (props && props["media.class"] !== undefined)
            return String(props["media.class"])
        return String(node.type || "")
    }

    function isMonitor(node) {
        if (!node)
            return false
        const nodeName = String(node.name || "").toLowerCase()
        const props = node.properties
        return nodeName.endsWith(".monitor") || (props && props["monitor.channel-volumes"] !== undefined)
    }

    function isHidden(node) {
        return String(node.name || "").indexOf("project_a_") === 0
    }

    function isOutputDevice(node) {
        if (!node || node.isStream || !node.audio || root.isHidden(node))
            return false
        const klass = root.mediaClass(node)
        return klass === "Audio/Sink" || klass === "Audio/Duplex" || (!klass && node.isSink)
    }

    function isInputDevice(node) {
        if (!node || node.isStream || !node.audio || root.isMonitor(node) || root.isHidden(node))
            return false
        const klass = root.mediaClass(node)
        return klass === "Audio/Source" || klass === "Audio/Duplex" || (!klass && !node.isSink)
    }

    function isShellSound(node) {
        const props = node ? node.properties : null
        return !!props && String(props["application.name"] || "") === "pw-play"
    }

    function isOutputApp(node) {
        if (!node || !node.isStream || !node.audio || root.isShellSound(node))
            return false
        const klass = root.mediaClass(node)
        return klass === "Audio/Sink" || klass === "Stream/Output/Audio" || node.isSink
    }

    function isInputApp(node) {
        return !!node && !!node.isStream && !!node.audio && !root.isShellSound(node) && !root.isOutputApp(node)
    }

    function isCapture(node) {
        return root.isInputDevice(node) || root.isInputApp(node)
    }

    function label(node) {
        if (!node)
            return UiState.tr("Нет устройства", "No device")
        if (node.isStream) {
            const appName = node.properties["application.name"] || node.properties["node.description"] || ""
            if (appName.length > 0)
                return appName
        }
        return node.description || node.nickname || node.name || ("Node " + node.id)
    }

    function iconName(node) {
        const props = node && node.properties ? node.properties : {}
        return props["application.icon-name"] || String(props["application.name"] || "").toLowerCase()
    }

    function percent(node) {
        return node && node.audio ? Math.round(node.audio.volume * 100) : 0
    }

    function muted(node) {
        return !!(node && node.audio && node.audio.muted)
    }

    function toggleMute(node) {
        if (!node || !node.ready || !node.audio)
            return
        OsdState.markInternal("volume")
        node.audio.muted = !node.audio.muted
    }

    function setVolume(node, value) {
        if (!node || !node.ready || !node.audio)
            return
        OsdState.markInternal("volume")
        node.audio.volume = Math.max(0, Math.min(1.5, value / 100))
    }

    function setDefault(node) {
        if (!node || !node.ready)
            return
        if (root.isInputDevice(node))
            Pipewire.preferredDefaultAudioSource = node
        else
            Pipewire.preferredDefaultAudioSink = node
    }

    PwObjectTracker {
        objects: Pipewire.ready ? Pipewire.nodes.values : []
    }

    Timer {
        interval: 750
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshSerial++
    }
}
