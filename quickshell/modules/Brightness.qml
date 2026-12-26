import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

Item {
    Layout.preferredWidth: row.implicitWidth
    Layout.preferredHeight: row.implicitHeight
    property int brightness: 50

    Process {
        id: getBrightness
        command: ["brightnessctl", "-m"]
        stdout: SplitParser {
            onRead: (line) => {
                const parts = line.split(",")
                if (parts.length > 3) brightness = parseInt(parts[3]) || 0
            }
        }
    }

    Timer { interval: 2000; running: true; repeat: true; onTriggered: getBrightness.running = true }

    RowLayout {
        id: row
        spacing: 4
        Text { text: "󰃟"; font.family: Theme.fontFamily; font.pixelSize: Theme.iconSize; color: Theme.fg }
        Text { text: brightness + "%"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; color: Theme.fg }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            UiState.brightnessPanelOpen = !UiState.brightnessPanelOpen
            UiState.volumePanelOpen = false
            UiState.microphonePopupOpen = false
            UiState.wifiPopupOpen = false
            UiState.bluetoothPopupOpen = false
        }
    }
}
