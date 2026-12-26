import QtQuick
import "../"

Rectangle {
    id: pulse

    property int cycles: 3

    radius: Theme.radius(14)
    color: Qt.alpha(Theme.accent, 0.22)
    border.width: 2
    border.color: Theme.accent
    opacity: 0
    z: 50

    SequentialAnimation {
        running: true
        loops: pulse.cycles

        NumberAnimation {
            target: pulse
            property: "opacity"
            to: 1
            duration: 130
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: pulse
            property: "opacity"
            to: 0.08
            duration: 210
            easing.type: Easing.InOutCubic
        }

        onFinished: pulse.destroy()
    }
}
