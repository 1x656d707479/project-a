import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

ColumnLayout {
    id: view

    property var power

    spacing: 3

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 4
        spacing: 8

        PopupBack {
            popup: view.power
        }

        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: UiState.tr("Режим питания", "Power profile")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
        }

        Text {
            textFormat: Text.PlainText
            text: view.power.batteryShort
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
    }

    Repeater {
        model: ["performance", "balanced", "power-saver"]

        PopupChoiceButton {
            required property string modelData

            objectName: "powerProfile_" + modelData
            Layout.fillWidth: true
            enabled: view.power.available
            glyph: view.power.profileIcon(modelData)
            text: view.power.profileName(modelData)
            picked: view.power.currentProfile === modelData
            onClicked: view.power.selectProfile(modelData)
        }
    }

    Text {
        Layout.fillWidth: true
        visible: !view.power.available
        textFormat: Text.PlainText
        text: UiState.tr("power-profiles-daemon недоступен", "power-profiles-daemon unavailable")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        elide: Text.ElideRight
    }
}
