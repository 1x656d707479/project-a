import QtQuick
import QtQuick.Layouts
import "UiState.qml"
import "PowerState.qml"

GridLayout {
    id: view

    property int current: 0

    columns: 2
    columnSpacing: 6
    rowSpacing: 6
    uniformCellWidths: true

    Repeater {
        model: PowerState.actions

        PopupChoiceButton {
            required property var modelData
            required property int index

            objectName: "powerMenuEntry" + modelData.id
            Layout.fillWidth: true
            Layout.columnSpan: index === PowerState.actions.length - 1 ? 2 : 1
            stacked: true
            glyph: modelData.icon
            text: UiState.tr(modelData.ru, modelData.en)
            alert: modelData.id === "shutdown" || modelData.id === "reboot" || modelData.id === "logout"
            current: view.current === index
            onClicked: PowerState.request(modelData.id)
        }
    }
}
