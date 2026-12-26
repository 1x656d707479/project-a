import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

Item {
    Layout.preferredWidth: icon.implicitWidth
    Layout.preferredHeight: icon.implicitHeight
    property bool wifiOn: false

    Process {
        id: checkWifi
        command: ["nmcli", "radio", "wifi"]
        stdout: SplitParser { onRead: (line) => { wifiOn = line.trim() === "enabled" } }
    }
    Timer { interval: 3000; running: true; repeat: true; onTriggered: checkWifi.running = true }

    Text {
        id: icon
        text: wifiOn ? "󰤨" : "󰤭"
        font.family: Theme.fontFamily; font.pixelSize: Theme.iconSize
        color: wifiOn ? Theme.accent : Theme.dim
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                UiState.wifiPopupOpen = !UiState.wifiPopupOpen
                UiState.bluetoothPopupOpen = false
                UiState.volumePanelOpen = false
                UiState.brightnessPanelOpen = false
            } else if (mouse.button === Qt.RightButton) {
                wifiOn = !wifiOn
                Quickshell.execDetached(["nmcli", "radio", "wifi", wifiOn ? "on" : "off"])
            }
        }
    }
}
