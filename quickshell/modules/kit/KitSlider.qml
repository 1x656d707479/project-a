import QtQuick
import QtQuick.Layouts
import "../"

ColumnLayout {
    id: slider

    property string label: ""
    property string hint: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property int decimals: 0
    property string suffix: ""
    property bool active: true
    property real scale: 1
    property real dragValue: 0
    property bool dragging: false
    readonly property real current: dragging ? dragValue : value
    readonly property real shown: current * scale
    readonly property real ratio: to > from ? Math.max(0, Math.min(1, (current - from) / (to - from))) : 0

    signal moved(real value)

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

    Layout.fillWidth: true
    spacing: 4
    opacity: active ? 1 : 0.5

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: slider.label
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Text {
                textFormat: Text.PlainText
                visible: slider.hint.length > 0
                Layout.fillWidth: true
                text: slider.hint
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }

        Text {
            textFormat: Text.PlainText
            objectName: "kitSliderValue"
            text: slider.shown.toFixed(slider.decimals) + slider.suffix
            color: Theme.fg
            font.family: Theme.monoFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }
    }

    Item {
        id: area

        Layout.fillWidth: true
        implicitHeight: 24
        activeFocusOnTab: slider.active

        Keys.onLeftPressed: slider.nudge(-1)
        Keys.onRightPressed: slider.nudge(1)
        Keys.onDownPressed: slider.nudge(-1)
        Keys.onUpPressed: slider.nudge(1)
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Home) {
                slider.moved(slider.from)
                event.accepted = true
            } else if (event.key === Qt.Key_End) {
                slider.moved(slider.to)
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
                width: track.width * slider.ratio
                height: parent.height
                radius: height / 2
                color: Theme.accent
            }
        }

        Rectangle {
            width: 16
            height: 16
            radius: width / 2
            x: track.width * slider.ratio - width / 2
            y: (area.height - height) / 2
            color: Theme.fg
            border.width: area.activeFocus ? 2 : 0
            border.color: Theme.accent
        }

        MouseArea {
            anchors.fill: parent
            enabled: slider.active
            cursorShape: Qt.PointingHandCursor

            function pick(x) {
                slider.dragValue = slider.snap(slider.from + Math.max(0, Math.min(1, x / track.width)) * (slider.to - slider.from))
            }

            onPressed: (mouse) => {
                area.forceActiveFocus()
                slider.dragging = true
                pick(mouse.x)
            }
            onPositionChanged: (mouse) => {
                if (pressed)
                    pick(mouse.x)
            }
            onReleased: {
                const next = slider.dragValue
                slider.dragging = false
                if (next !== slider.value)
                    slider.moved(next)
            }
            onCanceled: slider.dragging = false
        }
    }
}
