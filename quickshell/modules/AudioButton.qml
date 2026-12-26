import QtQuick
import "Theme.qml"

Rectangle {
    id: button

    property string glyph: ""
    property string name: ""
    property bool alert: false
    property bool filled: false

    signal clicked()

    width: 32
    height: 32
    radius: Theme.radius(8)
    color: pointer.containsMouse ? Theme.surfaceHover : (button.filled ? Theme.surface : "transparent")
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: button.name

    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Keys.onSpacePressed: button.clicked()

    Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: button.glyph
        color: button.alert ? Theme.danger : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 15
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
