import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

ColumnLayout {
    id: view

    property var power

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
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
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: ["power-saver", "balanced", "performance"]

            PopupChoiceButton {
                required property string modelData

                objectName: "powerProfile_" + modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                stacked: true
                enabled: view.power.available
                glyph: view.power.profileIcon(modelData)
                text: view.power.shortName(modelData)
                picked: view.power.currentProfile === modelData
                onClicked: view.power.selectProfile(modelData)
            }
        }
    }

    Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        text: view.power.available ? view.power.batteryText : UiState.tr("power-profiles-daemon недоступен", "power-profiles-daemon unavailable")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        elide: Text.ElideRight
    }
}
