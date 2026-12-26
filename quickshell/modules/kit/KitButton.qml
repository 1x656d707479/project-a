import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: btn

    property string label: ""
    property bool primary: false
    property bool danger: false
    property bool active: true

    signal clicked()

    function press() {
        if (active)
            clicked()
    }

    implicitHeight: 32
    implicitWidth: btnLabel.implicitWidth + 26
    radius: Theme.radius(10)
    opacity: active ? 1 : 0.45
    activeFocusOnTab: active
    border.width: activeFocus ? 2 : 0
    border.color: btn.primary && !btn.danger ? Theme.fg : Theme.accent
    color: btn.danger
        ? (btnMouse.containsMouse ? Theme.surfaceDangerHover : Theme.surfaceDanger)
        : (btn.primary
            ? (btnMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent)
            : (btnMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised))

    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onSpacePressed: press()

    Text {
        id: btnLabel

        textFormat: Text.PlainText
        anchors.centerIn: parent
        text: btn.label
        color: btn.danger ? Theme.danger : (btn.primary ? Theme.bg : Theme.fg)
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.weight: Theme.boldWeight
    }

    MouseArea {
        id: btnMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: btn.active ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: btn.press()
    }
}
