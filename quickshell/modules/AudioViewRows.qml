import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: view

    property var audio
    property bool input: false
    property string opened: ""

    spacing: 5

    AudioStrip {
        objectName: "audioStripOut"
        Layout.fillWidth: true
        audio: view.audio
        node: view.audio.out
        text: view.audio.label(view.audio.out)
        expandable: true
        expanded: view.opened === "out"
        onExpandRequested: view.opened = view.opened === "out" ? "" : "out"
    }

    AudioDeviceList {
        Layout.fillWidth: true
        visible: view.opened === "out"
        audio: view.audio
        nodes: view.audio.sinks
        current: view.audio.out
        onPicked: view.opened = ""
    }

    AudioStrip {
        objectName: "audioStripMic"
        Layout.fillWidth: true
        audio: view.audio
        node: view.audio.mic
        text: view.audio.label(view.audio.mic)
        expandable: true
        expanded: view.opened === "mic"
        onExpandRequested: view.opened = view.opened === "mic" ? "" : "mic"
    }

    AudioDeviceList {
        Layout.fillWidth: true
        visible: view.opened === "mic"
        audio: view.audio
        nodes: view.audio.sources
        current: view.audio.mic
        onPicked: view.opened = ""
    }

    Text {
        Layout.topMargin: 5
        visible: view.audio.apps.length > 0
        textFormat: Text.PlainText
        text: UiState.tr("Приложения", "Applications")
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.weight: Theme.boldWeight
    }

    ListView {
        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(4, count) * 45 - (count > 0 ? 5 : 0)
        visible: count > 0
        clip: true
        spacing: 5
        model: view.audio.apps

        delegate: AudioStrip {
            required property var modelData

            width: ListView.view.width
            audio: view.audio
            node: modelData
            text: view.audio.label(modelData)
        }
    }
}
