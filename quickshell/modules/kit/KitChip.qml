import QtQuick
import "../"

Rectangle {
    id: chip

    property string label: ""
    property bool picked: false
    property color swatch: "transparent"
    property bool showSwatch: false
    property string family: Theme.fontFamily

    readonly property bool hovered: chipMouse.containsMouse

    signal clicked()

    height: 30
    width: chipRow.implicitWidth + 24
    radius: Theme.radius(9)
    activeFocusOnTab: true
    border.width: activeFocus ? 2 : 0
    border.color: picked ? Theme.fg : Theme.accent
    color: picked ? Theme.accent : (chipMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Row {
        id: chipRow

        anchors.centerIn: parent
        spacing: 7

        Rectangle {
            visible: chip.showSwatch
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 12
            radius: width / 2
            color: chip.swatch
            border.width: 1
            border.color: chip.picked ? Theme.bg : Theme.popupBorder
        }

        Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: chip.label
            color: chip.picked ? Theme.bg : Theme.fg
            font.family: chip.family
            font.pixelSize: 12
            font.weight: (chip.picked) ? Theme.boldWeight : Font.Normal
        }
    }

    MouseArea {
        id: chipMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.clicked()
    }
}
