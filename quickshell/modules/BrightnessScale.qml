import QtQuick
import "Theme.qml"
import "UiState.qml"

Column {
    id: scale

    property var light

    function step(delta) {
        light.set(light.brightness + delta)
    }

    spacing: 2

    Item {
        id: track

        width: parent.width
        height: 20
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: UiState.tr("Яркость", "Brightness")
        Keys.onLeftPressed: scale.step(-5)
        Keys.onRightPressed: scale.step(5)

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 6
            radius: height / 2
            color: Theme.surface

            Rectangle {
                width: parent.width * scale.light.brightness / 100
                height: parent.height
                radius: height / 2
                color: Theme.accent
            }
        }

        Rectangle {
            x: parent.width * scale.light.brightness / 100 - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 12
            height: 12
            radius: width / 2
            color: Theme.fg
            border.width: track.activeFocus ? 2 : 0
            border.color: Theme.accent
        }

        MouseArea {
            function apply(x) {
                scale.light.set(Math.round(x / width * 100))
            }

            anchors.fill: parent
            preventStealing: true
            onPressed: (mouse) => apply(mouse.x)
            onReleased: (mouse) => apply(mouse.x)
            onWheel: (wheel) => scale.step(wheel.angleDelta.y > 0 ? 5 : -5)
        }
    }

    Item {
        width: parent.width
        height: 14

        Repeater {
            model: [0, 25, 50, 75, 100]

            Text {
                id: tick

                required property int modelData

                x: Math.max(0, Math.min(parent.width - width, parent.width * modelData / 100 - width / 2))
                textFormat: Text.PlainText
                text: modelData
                color: pointer.containsMouse || activeFocus ? Theme.accent : Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                activeFocusOnTab: true
                Keys.onReturnPressed: scale.light.set(modelData)
                Keys.onSpacePressed: scale.light.set(modelData)

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: scale.light.set(tick.modelData)
                }
            }
        }
    }
}
