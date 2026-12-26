import QtQuick
import "."

Rectangle {
    id: button

    property int size: 30
    property string name: ""

    signal clicked()

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    radius: Theme.radius(9)
    color: area.containsMouse ? Theme.surfaceDangerHover : Theme.surfaceRaised
    border.width: activeFocus ? 2 : 1
    border.color: activeFocus ? Theme.accent : Theme.popupBorder
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: button.name

    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Keys.onSpacePressed: button.clicked()

    Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "×"
        color: area.containsMouse ? Theme.danger : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Math.round(button.size * 0.62)
        font.weight: Theme.boldWeight
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
