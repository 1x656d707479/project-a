import QtQuick
import QtQuick.Layouts
import "../"

ColumnLayout {
    id: section

    property string title: ""
    property bool foldable: false
    property bool open: true
    property bool card: false
    default property alias content: body.data

    signal toggled(bool open)

    function flip() {
        if (!foldable)
            return
        open = !open
        toggled(open)
    }

    Layout.fillWidth: true
    spacing: 8

    Rectangle {
        id: head

        visible: section.title.length > 0
        Layout.fillWidth: true
        implicitHeight: 36
        radius: 0
        color: section.foldable && (headMouse.containsMouse || activeFocus) ? Theme.surfaceHover : "transparent"
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: section.foldable

        Keys.onReturnPressed: section.flip()
        Keys.onEnterPressed: section.flip()
        Keys.onSpacePressed: section.flip()

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 2
            color: Theme.accent
        }

        MouseArea {
            id: headMouse

            anchors.fill: parent
            enabled: section.foldable
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                head.forceActiveFocus()
                section.flip()
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.topMargin: 2
            anchors.leftMargin: section.foldable ? 8 : 0
            anchors.rightMargin: 8
            spacing: 8

            Text {
                textFormat: Text.PlainText
                text: section.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
                Layout.maximumWidth: parent.width - 30
            }

            Text {
                textFormat: Text.PlainText
                visible: section.foldable
                text: "󰅂"
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconSize
                rotation: section.open ? 90 : 0
            }

            Item {
                Layout.fillWidth: true
            }
        }
    }

    Rectangle {
        id: bodyBox

        visible: !section.foldable || section.open
        Layout.fillWidth: true
        implicitHeight: body.implicitHeight
        radius: 0
        color: "transparent"

        ColumnLayout {
            id: body

            property bool cardBody: section.card

            anchors.fill: parent
            spacing: 4
        }
    }
}
