import QtQuick
import QtQuick.Layouts
import "UiState.qml"

AudioButton {
    id: button

    property var popup

    Layout.preferredWidth: 28
    Layout.preferredHeight: 28
    Layout.alignment: Qt.AlignVCenter
    width: 28
    height: 28
    filled: true
    glyph: "󰅁"
    name: UiState.tr("Назад", "Back")
    onClicked: if (popup) popup.back()
}
