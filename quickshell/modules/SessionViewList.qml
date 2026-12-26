import QtQuick
import QtQuick.Layouts
import "UiState.qml"
import "PowerState.qml"

ColumnLayout {
    id: view

    property int current: 0

    spacing: 2

    Repeater {
        model: PowerState.actions

        PopupChoiceButton {
            required property var modelData
            required property int index

            objectName: "powerMenuEntry" + modelData.id
            Layout.fillWidth: true
            glyph: modelData.icon
            text: UiState.tr(modelData.ru, modelData.en)
            keyText: modelData.key
            alert: modelData.id === "shutdown" || modelData.id === "reboot" || modelData.id === "logout"
            current: view.current === index
            onClicked: PowerState.request(modelData.id)
        }
    }
}
