import Quickshell
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "Theme.qml"
import "UiState.qml"
import "system"

Item {
    Layout.preferredWidth: row.implicitWidth
    Layout.preferredHeight: row.implicitHeight

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property int volume: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false

    RowLayout {
        id: row
        spacing: 4
        Text { text: muted ? "󰝟" : (volume > 50 ? "󰕾" : "󰖀"); font.family: Theme.fontFamily; font.pixelSize: Theme.iconSize; color: muted ? Theme.dim : Theme.fg }
        Text { text: volume + "%"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; color: Theme.fg }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                if (sink && sink.audio) { OsdState.markInternal("volume"); sink.audio.muted = !sink.audio.muted }
            } else {
                UiState.volumePanelOpen = !UiState.volumePanelOpen
                UiState.microphonePopupOpen = false
                UiState.brightnessPanelOpen = false
                UiState.wifiPopupOpen = false
                UiState.bluetoothPopupOpen = false
            }
        }
    }
}
