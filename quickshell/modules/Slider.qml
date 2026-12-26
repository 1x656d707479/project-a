import QtQuick
import "Theme.qml"

Item {
    id: root
    height: 20
    property real from: 0
    property real to: 100
    property real value: 0
    property real dragValue: 0
    readonly property real shown: area.pressed ? root.dragValue : root.value
    signal moved(real value)

    function updateFromX(x) {
        let ratio = Math.max(0, Math.min(1, x / track.width))
        root.dragValue = root.from + ratio * (root.to - root.from)
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: 4
        radius: height / 2
        color: Theme.popupBorder

        Rectangle {
            width: track.width * ((root.shown - root.from) / (root.to - root.from))
            height: parent.height
            radius: height / 2
            color: Theme.accent
        }
    }

    Rectangle {
        id: handle
        width: 14; height: 14; radius: width / 2
        color: Theme.fg
        y: (root.height - height) / 2
        x: track.width * ((root.shown - root.from) / (root.to - root.from)) - width / 2
    }

    MouseArea {
        id: area

        anchors.fill: parent
        onPressed: (mouse) => { root.updateFromX(mouse.x); root.moved(root.dragValue) }
        onPositionChanged: (mouse) => { if (pressed) root.updateFromX(mouse.x) }
        onReleased: root.moved(root.dragValue)
    }
}
