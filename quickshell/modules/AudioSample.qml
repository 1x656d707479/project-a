import QtQuick

QtObject {
    id: sample

    readonly property bool ready: true
    readonly property QtObject out: QtObject { readonly property string name: "Built-in Audio"; readonly property int volume: 82 }
    readonly property QtObject headset: QtObject { readonly property string name: "USB Headset"; readonly property int volume: 50 }
    readonly property QtObject mic: QtObject { readonly property string name: "USB Microphone"; readonly property int volume: 64 }
    readonly property QtObject player: QtObject { readonly property string name: "Player"; readonly property int volume: 46 }
    readonly property var sinks: [out, headset]
    readonly property var sources: [mic]
    readonly property var apps: [player]

    function label(node) { return node ? node.name : "" }
    function iconName(node) { return "multimedia-player" }
    function percent(node) { return node ? node.volume : 0 }
    function muted(node) { return false }
    function isCapture(node) { return node === sample.mic }
    function toggleMute(node) {}
    function setVolume(node, value) {}
    function setDefault(node) {}
}
