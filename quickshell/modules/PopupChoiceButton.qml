import QtQuick
import "Theme.qml"

Rectangle {
    id: button

    property string glyph: ""
    property string text: ""
    property string keyText: ""
    property bool picked: false
    property bool current: false
    property bool alert: false
    property bool stacked: false

    signal clicked()

    implicitHeight: stacked ? 54 : 34
    implicitWidth: 80
    radius: Theme.radius(9)
    color: picked ? Theme.accent : (current || pointer.containsMouse ? Theme.surfaceHover : (stacked ? Theme.surface : "transparent"))
    border.width: activeFocus ? 2 : 0
    border.color: picked ? Theme.fg : Theme.accent
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: button.text

    Keys.onReturnPressed: button.clicked()
    Keys.onEnterPressed: button.clicked()
    Keys.onSpacePressed: button.clicked()

    Grid {
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: button.stacked ? parent.horizontalCenter : undefined
        anchors.left: button.stacked ? undefined : parent.left
        anchors.leftMargin: 10
        columns: button.stacked ? 1 : 2
        spacing: button.stacked ? 3 : 10
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Text {
            textFormat: Text.PlainText
            visible: button.glyph.length > 0
            width: 18
            horizontalAlignment: Text.AlignHCenter
            text: button.glyph
            color: button.picked ? Theme.bg : (button.alert ? Theme.danger : Theme.fg)
            font.family: Theme.fontFamily
            font.pixelSize: 15
        }

        Text {
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, button.width - (button.stacked ? 8 : 52))
            text: button.text
            color: button.picked ? Theme.bg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: button.stacked ? 11 : 12
            elide: Text.ElideRight
        }
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: button.keyText.length > 0
        textFormat: Text.PlainText
        text: button.keyText
        color: button.picked ? Theme.bg : Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 10
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
