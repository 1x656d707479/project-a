import QtQuick
import QtQuick.Layouts
import "../"

RowLayout {
    id: bar

    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property int decimals: 0
    property string suffix: ""
    property real scale: 1
    property bool active: true
    property real dragValue: 0
    property bool dragging: false
    readonly property real current: dragging ? dragValue : value
    readonly property real ratio: to > from ? Math.max(0, Math.min(1, (current - from) / (to - from))) : 0

    readonly property string lowText: format(from)
    readonly property string highText: format(to)

    signal moved(real value)

    function format(v) {
        return (v * scale).toFixed(decimals) + suffix
    }

    function snap(v) {
        const stepped = from + Math.round((v - from) / step) * step
        return Math.max(from, Math.min(to, Math.round(stepped * 1000) / 1000))
    }

    function nudge(direction) {
        if (!active)
            return
        const next = snap(value + direction * step)
        if (next !== value)
            moved(next)
    }

    TextMetrics {
        id: widest

        font.family: Theme.monoFamily
        font.pixelSize: 12
        text: bar.highText.length >= bar.lowText.length ? bar.highText : bar.lowText
    }

    spacing: 12
    opacity: active ? 1 : 0.5

    Item {
        id: area

        Layout.preferredWidth: 220
        implicitHeight: 24
        activeFocusOnTab: bar.active

        Keys.onLeftPressed: bar.nudge(-1)
        Keys.onRightPressed: bar.nudge(1)
        Keys.onDownPressed: bar.nudge(-1)
        Keys.onUpPressed: bar.nudge(1)
        Keys.onPressed: (event) => {
            if (!bar.active)
                return
            if (event.key === Qt.Key_Home) {
                bar.moved(bar.from)
                event.accepted = true
            } else if (event.key === Qt.Key_End) {
                bar.moved(bar.to)
                event.accepted = true
            }
        }

        Rectangle {
            id: track

            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: height / 2
            color: Theme.popupBorder

            Rectangle {
                width: track.width * bar.ratio
                height: parent.height
                radius: height / 2
                color: Theme.accent
            }
        }

        Rectangle {
            width: 16
            height: 16
            radius: width / 2
            x: track.width * bar.ratio - width / 2
            y: (area.height - height) / 2
            color: Theme.fg
            border.width: area.activeFocus ? 2 : 0
            border.color: Theme.accent
        }

        MouseArea {
            anchors.fill: parent
            enabled: bar.active
            cursorShape: Qt.PointingHandCursor

            function pick(x) {
                bar.dragValue = bar.snap(bar.from + (track.width > 0 ? Math.max(0, Math.min(1, x / track.width)) : 0) * (bar.to - bar.from))
            }

            onPressed: (mouse) => {
                area.forceActiveFocus()
                bar.dragging = true
                pick(mouse.x)
            }
            onPositionChanged: (mouse) => {
                if (pressed)
                    pick(mouse.x)
            }
            onReleased: {
                const next = bar.dragValue
                bar.dragging = false
                if (next !== bar.value)
                    bar.moved(next)
            }
            onCanceled: bar.dragging = false
        }
    }

    Text {
        textFormat: Text.PlainText
        objectName: "kitSliderBarValue"
        Layout.preferredWidth: Math.max(56, Math.ceil(widest.advanceWidth) + 1)
        horizontalAlignment: Text.AlignRight
        text: bar.format(bar.current)
        color: Theme.dim
        font.family: Theme.monoFamily
        font.pixelSize: 12
    }
}
