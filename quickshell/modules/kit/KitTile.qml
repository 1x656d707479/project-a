import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: tile

    property string title: ""
    property string status: ""
    property string icon: ""
    property bool picked: false
    property bool active: true

    signal toggled()

    function press() {
        if (active)
            toggled()
    }

    Layout.fillWidth: true
    Layout.preferredHeight: 72
    radius: Theme.radius(12)
    opacity: active ? 1 : 0.5
    activeFocusOnTab: active
    border.width: activeFocus ? 2 : 0
    border.color: Theme.fg
    color: picked ? Theme.accent : (tileMouse.containsMouse && active ? Theme.surfaceRaised : Theme.surface)

    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onSpacePressed: press()

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 12

        Text {
            textFormat: Text.PlainText
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: Theme.iconSize + 10
            horizontalAlignment: Text.AlignHCenter
            text: tile.icon
            color: tile.picked ? Theme.bg : Theme.accent
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize + 8
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: tile.title
                color: tile.picked ? Theme.bg : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: tile.status
                color: tile.picked ? Theme.bg : Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        id: tileMouse

        anchors.fill: parent
        enabled: tile.active
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            tile.forceActiveFocus()
            tile.press()
        }
    }
}
