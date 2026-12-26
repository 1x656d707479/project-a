import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

ColumnLayout {
    id: view

    property var light

    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        PopupBack {
            popup: view.light
        }

        Text {
            textFormat: Text.PlainText
            text: "󰃟"
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 15
        }

        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: UiState.tr("Яркость", "Brightness")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            textFormat: Text.PlainText
            text: view.light.brightness
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 22
            font.weight: Theme.boldWeight
        }
    }

    BrightnessScale {
        Layout.fillWidth: true
        light: view.light
    }
}
