import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: box

    property var bt

    spacing: 2

    Text {
        Layout.topMargin: 4
        visible: box.bt.btOn
        textFormat: Text.PlainText
        text: box.bt.availableDevices.length > 0 ? UiState.tr("Доступные", "Available") : UiState.tr("Нет именованных устройств рядом", "No named devices nearby")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    ListView {
        id: list

        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(3, count) * 34
        visible: box.bt.btOn && count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: box.bt.availableDevices

        delegate: PopupChoiceButton {
            required property var modelData
            required property int index

            width: ListView.view.width
            glyph: box.bt.iconOf(modelData.mac)
            text: modelData.name
            keyText: UiState.tr("подключить", "connect")
            onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(index, ListView.Contain)
            onClicked: box.bt.pair(modelData.mac)
        }
    }
}
