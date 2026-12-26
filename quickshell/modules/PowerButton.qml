import QtQuick
import "Theme.qml"
import "UiState.qml"
import "PowerState.qml"
import "BarSettings.qml"

Rectangle {
    id: root

    objectName: "powerButton"
    implicitWidth: BarSettings.groupHeight
    implicitHeight: BarSettings.groupHeight
    radius: Theme.radius(BarSettings.groupRadius)
    color: UiState.powerMenuOpen ? Theme.surfaceSelected : (mouse.containsMouse ? Theme.surfaceHover : Theme.surface)

    function toggle() {
        const wasOpen = UiState.powerMenuOpen
        PowerState.anchorX = root.mapToItem(null, root.width / 2, 0).x
        UiState.closePopups()
        UiState.powerMenuOpen = !wasOpen
    }

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Text {
        anchors.centerIn: parent
        text: "󰐥"
        color: UiState.powerMenuOpen ? Theme.accent : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.iconSize
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}
