import QtQuick
import "Theme.qml"
import "UiState.qml"

Item {
    id: root

    implicitWidth: icon.implicitWidth
    implicitHeight: icon.implicitHeight

    Text {
        id: icon
        anchors.centerIn: parent
        text: "󰅌"
        color: UiState.clipboardPopupOpen ? Theme.accent : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.iconSize
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        onClicked: {
            const wasOpen = UiState.clipboardPopupOpen
            UiState.closePopups()
            UiState.clipboardPopupOpen = !wasOpen
        }
    }
}
