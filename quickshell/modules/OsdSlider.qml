import QtQuick
import "."

Item {
    id: slider

    property real value: 0
    property bool vertical: false
    property bool dragging: false
    property bool dimmed: false
    property real dragValue: 0
    readonly property real current: dragging ? dragValue : value
    readonly property real ratio: Math.max(0, Math.min(1, current / 100))

    signal moved(real value)

    function fromPoint(x, y) {
        const span = vertical ? track.height : track.width
        const pos = vertical ? track.height - (y - track.y) : x - track.x
        return Math.max(0, Math.min(100, Math.round(pos / Math.max(1, span) * 100)))
    }

    implicitWidth: vertical ? 20 : 120
    implicitHeight: vertical ? 90 : 20

    Rectangle {
        id: track

        anchors.centerIn: parent
        width: slider.vertical ? 5 : parent.width
        height: slider.vertical ? parent.height : 5
        radius: width < height ? width / 2 : height / 2
        color: Theme.surfaceRaised

        Rectangle {
            width: slider.vertical ? parent.width : parent.width * slider.ratio
            height: slider.vertical ? parent.height * slider.ratio : parent.height
            x: 0
            y: slider.vertical ? parent.height - height : 0
            radius: parent.radius
            color: slider.dimmed ? Theme.dim : Theme.accent
        }
    }

    Rectangle {
        width: area.containsMouse || slider.dragging ? 16 : 13
        height: width
        radius: width / 2
        color: Theme.fg
        border.width: 2
        border.color: slider.dimmed ? Theme.dim : Theme.accent

        Behavior on width {
            NumberAnimation { duration: 100 }
        }
        x: slider.vertical ? (slider.width - width) / 2 : track.x + track.width * slider.ratio - width / 2
        y: slider.vertical ? track.y + track.height * (1 - slider.ratio) - height / 2 : (slider.height - height) / 2
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        onPressed: mouse => {
            slider.dragging = true
            slider.dragValue = slider.fromPoint(mouse.x, mouse.y)
            slider.moved(slider.dragValue)
        }
        onPositionChanged: mouse => {
            if (!pressed)
                return
            const next = slider.fromPoint(mouse.x, mouse.y)
            if (next !== slider.dragValue) {
                slider.dragValue = next
                slider.moved(next)
            }
        }
        onReleased: slider.dragging = false
        onCanceled: slider.dragging = false
        onWheel: wheel => {
            const next = Math.max(0, Math.min(100, Math.round(slider.value + (wheel.angleDelta.y > 0 ? 5 : -5))))
            slider.moved(next)
        }
    }
}
