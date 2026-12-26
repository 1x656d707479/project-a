import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

Item {
    Layout.preferredWidth: icon.implicitWidth
    Layout.preferredHeight: icon.implicitHeight
    property bool btPowered: false

    Process {
        id: checkBt
        command: [PaBin.path, "bluetooth", "powered"]
        stdout: SplitParser { onRead: (line) => { btPowered = line.trim() === "on" } }
    }
    Timer { interval: 3000; running: true; repeat: true; onTriggered: checkBt.running = true }
    Timer { id: quickRefresh; interval: 250; repeat: false; onTriggered: checkBt.running = true }

    Text {
        id: icon
        text: btPowered ? "󰂯" : "󰂲"
        font.family: Theme.fontFamily; font.pixelSize: Theme.iconSize
        color: btPowered ? Theme.accent : Theme.dim
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                UiState.bluetoothPopupOpen = !UiState.bluetoothPopupOpen
                UiState.wifiPopupOpen = false
                UiState.volumePanelOpen = false
                UiState.brightnessPanelOpen = false
            } else if (mouse.button === Qt.RightButton) {
                btPowered = !btPowered
                Quickshell.execDetached(["bluetoothctl", "power", btPowered ? "on" : "off"])
                quickRefresh.restart()
            }
        }
    }
}
