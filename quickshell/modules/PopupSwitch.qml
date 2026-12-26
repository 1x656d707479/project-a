import QtQuick
import "Theme.qml"

Rectangle {
    id: control

    property bool on: false
    property string name: ""

    signal toggled()

    implicitWidth: 36
    implicitHeight: 20
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: on ? Theme.accent : Theme.surfaceStrong
    border.width: activeFocus ? 2 : 0
    border.color: Theme.fg
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: control.name
    Accessible.checked: control.on

    Keys.onReturnPressed: control.toggled()
    Keys.onEnterPressed: control.toggled()
    Keys.onSpacePressed: control.toggled()

    Rectangle {
        width: 14
        height: 14
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: control.on ? parent.width - width - 3 : 3
        color: control.on ? Theme.bg : Theme.fg

        Behavior on x {
            NumberAnimation { duration: 140 }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: control.toggled()
    }
}
