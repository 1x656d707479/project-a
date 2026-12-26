import QtQuick
import "../"

Item {
    id: swatch

    property color value: "transparent"
    property bool off: false
    property string mark: ""
    readonly property bool hovered: touch.containsMouse

    signal clicked()

    width: 30
    height: 30

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: Theme.radius(8)
        color: swatch.value
        opacity: swatch.off ? 0.35 : 1
        border.width: swatch.hovered ? 2 : 1
        border.color: swatch.hovered ? Theme.accent : Theme.popupBorder
    }

    Text {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        text: swatch.mark
        textFormat: Text.PlainText
        color: Theme.fg
        style: Text.Outline
        styleColor: Theme.popupBg
        font.family: Theme.monoFamily
        font.pixelSize: 12
    }

    MouseArea {
        id: touch

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: swatch.clicked()
    }
}
