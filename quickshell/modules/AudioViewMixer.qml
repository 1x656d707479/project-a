import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

ColumnLayout {
    id: view

    property var audio
    readonly property var channels: [audio.out, audio.mic].concat(audio.apps).filter(node => !!node)

    spacing: 9

    AudioDeviceRow {
        objectName: "audioDeviceRowOut"
        Layout.fillWidth: true
        audio: view.audio
    }

    AudioDeviceRow {
        objectName: "audioDeviceRowMic"
        Layout.fillWidth: true
        audio: view.audio
        input: true
    }

    ListView {
        id: board

        Layout.fillWidth: true
        Layout.preferredHeight: 224
        orientation: ListView.Horizontal
        clip: true
        spacing: 7
        model: view.channels

        delegate: AudioFader {
            required property var modelData
            required property int index

            width: Math.max(104, Math.floor((board.width - 7 * (Math.min(3, board.count) - 1)) / Math.max(1, Math.min(3, board.count))))
            audio: view.audio
            node: modelData
            text: modelData === view.audio.out ? UiState.tr("Вывод", "Output")
                : (modelData === view.audio.mic ? UiState.tr("Микрофон", "Microphone") : view.audio.label(modelData))
            onActiveFocusChanged: if (activeFocus) board.positionViewAtIndex(index, ListView.Contain)
        }
    }
}
