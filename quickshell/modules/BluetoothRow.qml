import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

ColumnLayout {
    id: row

    property var bt
    property var device
    property bool opened: false
    property bool forgetting: false
    readonly property bool linked: !!device && device.connected === true
    readonly property int battery: device ? bt.batteryOf(device.mac) : -1

    spacing: 2

    RowLayout {
        Layout.fillWidth: true
        spacing: 2

        Rectangle {
            id: face

            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Theme.radius(8)
            color: row.linked ? Theme.surfaceSelected : (pointer.containsMouse ? Theme.surfaceHover : "transparent")
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: row.device ? row.device.name : ""
            Keys.onReturnPressed: row.bt.toggleDevice(row.device)
            Keys.onSpacePressed: row.bt.toggleDevice(row.device)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 9

                Text {
                    textFormat: Text.PlainText
                    text: row.device ? row.bt.iconOf(row.device.mac) : ""
                    color: row.linked ? Theme.accent : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                }

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: row.device ? row.device.name : ""
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                Text {
                    visible: row.linked && row.battery >= 0
                    textFormat: Text.PlainText
                    text: "󰁹 " + row.battery + "%"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.bt.toggleDevice(row.device)
            }
        }

        AudioButton {
            width: 28
            height: 28
            glyph: "󰇙"
            name: UiState.tr("Действия", "Actions")
            onClicked: {
                row.forgetting = false
                row.opened = !row.opened
            }
        }
    }

    PopupChoiceButton {
        Layout.fillWidth: true
        visible: row.opened
        glyph: row.linked ? "󰅖" : "󰂱"
        text: row.linked ? UiState.tr("Отключить", "Disconnect") : UiState.tr("Подключить", "Connect")
        onClicked: {
            row.opened = false
            row.bt.toggleDevice(row.device)
        }
    }

    PopupChoiceButton {
        Layout.fillWidth: true
        visible: row.opened
        glyph: "󰆴"
        alert: true
        text: row.forgetting ? UiState.tr("Точно забыть?", "Really forget?") : UiState.tr("Забыть устройство", "Forget the device")
        onClicked: {
            if (!row.forgetting) {
                row.forgetting = true
                return
            }
            row.bt.forget(row.device.mac)
        }
    }
}
