import QtQuick
import "../"

Rectangle {
    id: sw

    property bool checked: false
    property bool active: true

    signal toggled(bool value)

    function flip() {
        if (active)
            toggled(!checked)
    }

    implicitWidth: 40
    implicitHeight: 22
    radius: height / 2
    opacity: active ? 1 : 0.5
    activeFocusOnTab: active
    border.width: activeFocus ? 2 : 0
    border.color: checked ? Theme.fg : Theme.accent
    color: checked ? Theme.accent : Theme.surfaceStrong

    Keys.onReturnPressed: flip()
    Keys.onEnterPressed: flip()
    Keys.onSpacePressed: flip()

    Rectangle {
        width: 16
        height: 16
        radius: width / 2
        y: 3
        x: sw.checked ? parent.width - width - 3 : 3
        color: sw.checked ? Theme.bg : Theme.fg
    }

    MouseArea {
        anchors.fill: parent
        enabled: sw.active
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            sw.forceActiveFocus()
            sw.flip()
        }
    }
}
