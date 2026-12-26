import QtQuick
import QtQuick.Layouts
import "Theme.qml"

RowLayout {
    id: view

    property var light

    spacing: 8

    PopupBack {
        Layout.alignment: Qt.AlignTop
        popup: view.light
    }

    Text {
        Layout.alignment: Qt.AlignTop
        Layout.topMargin: 2
        textFormat: Text.PlainText
        text: "󰃟"
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 15
    }

    BrightnessScale {
        Layout.fillWidth: true
        light: view.light
    }

    Text {
        Layout.alignment: Qt.AlignTop
        Layout.topMargin: 2
        Layout.preferredWidth: 26
        horizontalAlignment: Text.AlignRight
        textFormat: Text.PlainText
        text: view.light.brightness
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
    }
}
