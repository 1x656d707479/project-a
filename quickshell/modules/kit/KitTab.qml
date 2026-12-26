import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: tab

    property string label: ""
    property bool picked: false

    signal clicked()

    Layout.fillHeight: true
    implicitWidth: Math.min(tabLabel.implicitWidth + 28, 240)
    Accessible.role: Accessible.PageTab
    Accessible.name: tab.label
    radius: Theme.radius(8)
    color: tab.picked ? Theme.surfaceSelected : (tabMouse.containsMouse || activeFocus ? Theme.surfaceHover : Theme.surfaceRow)
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent
    activeFocusOnTab: true

    Keys.onReturnPressed: tab.clicked()
    Keys.onEnterPressed: tab.clicked()
    Keys.onSpacePressed: tab.clicked()

    Text {
        id: tabLabel

        anchors.centerIn: parent
        width: Math.min(implicitWidth, tab.width - 28)
        elide: Text.ElideRight
        text: tab.label
        textFormat: Text.PlainText
        color: tab.picked ? Theme.fg : Theme.subtle
        font.family: Theme.fontFamily
        font.pixelSize: 13
        font.weight: (tab.picked) ? Theme.boldWeight : Font.Normal
    }

    Rectangle {
        visible: tab.picked
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        height: 2
        radius: height / 2
        color: Theme.accent
    }

    MouseArea {
        id: tabMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            tab.forceActiveFocus()
            tab.clicked()
        }
    }
}
