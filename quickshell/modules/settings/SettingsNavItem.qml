import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: item

    property string label: ""
    property string subtitle: ""
    property string icon: ""
    property bool current: false

    signal activated()

    Layout.fillWidth: true
    Layout.preferredHeight: subtitle.length > 0 ? 50 : 42
    radius: Theme.radius(11)
    activeFocusOnTab: true
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent
    color: current ? Theme.surfaceSelected : (itemMouse.containsMouse || activeFocus ? Theme.surfaceHover : "transparent")

    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()
    Keys.onSpacePressed: activated()
    Keys.onDownPressed: (event) => {
        const next = item.nextItemInFocusChain(true)
        if (next)
            next.forceActiveFocus()
        event.accepted = true
    }
    Keys.onUpPressed: (event) => {
        const previous = item.nextItemInFocusChain(false)
        if (previous)
            previous.forceActiveFocus()
        event.accepted = true
    }

    Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: parent.height - 20
        radius: width / 2
        visible: item.current
        color: Theme.accent
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 8
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: Theme.radius(8)
            color: item.current ? Theme.accent : Theme.surfaceRaised

            Text {
                anchors.centerIn: parent
                text: item.icon
                color: item.current ? Theme.bg : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 14
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: item.label
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: (item.current) ? Theme.boldWeight : Font.Normal
                elide: Text.ElideRight
            }

            Text {
                visible: item.subtitle.length > 0
                Layout.fillWidth: true
                text: item.subtitle
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        id: itemMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            item.forceActiveFocus()
            item.activated()
        }
    }
}
