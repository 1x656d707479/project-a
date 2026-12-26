import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

RowLayout {
    id: header

    property var bt

    spacing: 8

    AudioButton {
        filled: true
        width: 28
        height: 28
        glyph: "󰅁"
        name: UiState.tr("Назад", "Back")
        onClicked: header.bt.back()
    }

    Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        text: "Bluetooth"
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 14
        font.weight: Theme.boldWeight
    }

    PopupSwitch {
        on: header.bt.btOn
        name: "Bluetooth"
        onToggled: header.bt.toggleBluetooth()
    }
}
