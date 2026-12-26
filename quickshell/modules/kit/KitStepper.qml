import QtQuick
import QtQuick.Layouts
import "../"

RowLayout {
    id: stepper

    property string label: ""
    property int value: 0
    property int from: 0
    property int to: 100
    property int step: 1
    property string suffix: ""

    signal changed(int value)

    Layout.fillWidth: true
    spacing: 8

    Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        text: stepper.label
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
    }

    KitButton {
        label: "−"
        active: stepper.value > stepper.from
        onClicked: stepper.changed(Math.max(stepper.from, stepper.value - stepper.step))
    }

    Text {
        textFormat: Text.PlainText
        Layout.preferredWidth: 64
        horizontalAlignment: Text.AlignHCenter
        text: stepper.value + stepper.suffix
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.weight: Theme.boldWeight
    }

    KitButton {
        label: "+"
        active: stepper.value < stepper.to
        onClicked: stepper.changed(Math.min(stepper.to, stepper.value + stepper.step))
    }
}
