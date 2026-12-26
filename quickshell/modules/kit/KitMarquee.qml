import QtQuick
import "../"

Item {
    id: root

    property string text: ""
    property color textColor: Theme.fg
    property color fadeColor: Theme.barBg
    property int pixelSize: Theme.fontSize
    property bool bold: false
    property int maxWidth: 520
    readonly property real overflow: Math.max(0, label.implicitWidth - root.width)
    readonly property bool running: marquee.running

    implicitWidth: Math.min(label.implicitWidth, maxWidth)
    implicitHeight: label.implicitHeight
    clip: true

    function reset() {
        label.x = 0
        marquee.restart()
    }

    onTextChanged: reset()
    onWidthChanged: reset()
    onVisibleChanged: reset()

    Text {
        id: label

        textFormat: Text.PlainText
        x: 0
        width: implicitWidth
        text: root.text
        color: root.textColor
        font.family: Theme.fontFamily
        font.pixelSize: root.pixelSize
        font.weight: (root.bold) ? Theme.boldWeight : Font.Normal
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignLeft
        wrapMode: Text.NoWrap
    }

    Rectangle {
        visible: root.overflow > 1
        opacity: Math.max(0, Math.min(1, -label.x / 8))
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 8
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: root.fadeColor }
            GradientStop { position: 1.0; color: Qt.rgba(root.fadeColor.r, root.fadeColor.g, root.fadeColor.b, 0) }
        }
    }

    Rectangle {
        visible: root.overflow > 1
        opacity: Math.max(0, Math.min(1, (root.overflow + label.x) / 8))
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 8
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.fadeColor.r, root.fadeColor.g, root.fadeColor.b, 0) }
            GradientStop { position: 1.0; color: root.fadeColor }
        }
    }

    SequentialAnimation {
        id: marquee

        loops: Animation.Infinite
        running: root.visible && root.width > 1 && root.overflow > 1

        PauseAnimation { duration: 1300 }

        NumberAnimation {
            target: label
            property: "x"
            from: 0
            to: -root.overflow
            duration: Math.max(1600, root.overflow * 24)
            easing.type: Easing.Linear
        }

        PauseAnimation { duration: 800 }

        NumberAnimation {
            target: label
            property: "x"
            from: -root.overflow
            to: 0
            duration: 450
            easing.type: Easing.OutCubic
        }

        PauseAnimation { duration: 700 }
    }
}
