import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "BarSettings.qml"
import "system"
import "UiState.qml"

Rectangle {
    id: root

    readonly property int side: Math.max(BarSettings.buttonSize, BarSettings.groupHeight - 8)

    objectName: "layoutIndicator"
    visible: KeyboardLayout.ready
    Layout.preferredWidth: visible ? label.implicitWidth + 8 : 0
    Layout.preferredHeight: side
    radius: Theme.radius(BarSettings.buttonRadius)
    color: mouse.containsMouse ? Theme.groupHover : "transparent"

    Text {
        id: label

        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: KeyboardLayout.code
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.weight: Theme.boldWeight
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                KeyboardLayout.anchorX = root.mapToItem(null, root.width / 2, 0).x
                const wasOpen = UiState.layoutPopupOpen
                UiState.closePopups()
                UiState.layoutPopupOpen = !wasOpen
            } else {
                KeyboardLayout.next()
            }
        }
    }
}
