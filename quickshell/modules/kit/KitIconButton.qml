import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: button

    property string glyph: ""
    property bool available: true
    property string name: ""

    signal clicked()

    Layout.preferredWidth: 32
    Layout.preferredHeight: 32
    radius: Theme.radius(10)
    color: iconMouse.pressed && button.available ? Theme.surfaceRaised : (iconMouse.containsMouse && button.available ? Theme.surfaceHover : "transparent")
    border.width: button.activeFocus ? 2 : 0
    border.color: Theme.accent
    opacity: button.available ? 1 : 0.45
    activeFocusOnTab: button.available
    Accessible.role: Accessible.Button
    Accessible.name: button.name

    Keys.onReturnPressed: if (button.available) button.clicked()
    Keys.onEnterPressed: if (button.available) button.clicked()
    Keys.onSpacePressed: if (button.available) button.clicked()

    Text {
        anchors.centerIn: parent
        text: button.glyph
        textFormat: Text.PlainText
        color: button.available ? Theme.fg : Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 17
    }

    MouseArea {
        id: iconMouse

        anchors.fill: parent
        enabled: button.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
