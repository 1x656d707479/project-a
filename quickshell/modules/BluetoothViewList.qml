import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: view

    property var bt

    spacing: 5

    BluetoothHeader {
        Layout.fillWidth: true
        bt: view.bt
    }

    Text {
        Layout.fillWidth: true
        visible: !view.bt.btOn && view.bt.pairedDevices.length === 0
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: UiState.tr("Bluetooth выключен", "Bluetooth is off")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    ListView {
        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(216, contentHeight)
        visible: count > 0
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: view.bt.pairedDevices

        delegate: BluetoothRow {
            required property var modelData

            width: ListView.view.width
            bt: view.bt
            device: modelData
        }
    }

    BluetoothOthers {
        Layout.fillWidth: true
        bt: view.bt
    }
}
