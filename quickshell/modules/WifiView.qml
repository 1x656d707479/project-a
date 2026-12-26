import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: view

    property var wifi
    property bool dense: false
    property bool opened: false
    property bool forgetting: false
    readonly property bool connected: wifi.currentSsid.length > 0

    spacing: 5

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        PopupBack {
            popup: view.wifi
        }

        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: "Wi-Fi"
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Theme.boldWeight
        }

        PopupSwitch {
            on: view.wifi.wifiOn
            name: "Wi-Fi"
            onToggled: view.wifi.toggleWifi()
        }
    }

    Rectangle {
        id: current

        Layout.fillWidth: true
        Layout.preferredHeight: view.dense ? 34 : 44
        visible: view.connected
        radius: Theme.radius(8)
        color: Theme.surfaceSelected
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: view.wifi.currentSsid
        Keys.onReturnPressed: view.opened = !view.opened
        Keys.onSpacePressed: view.opened = !view.opened

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: view.opened = !view.opened
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            spacing: 9

            Text {
                textFormat: Text.PlainText
                text: view.wifi.wifiIcon(100)
                color: Theme.accent
                font.family: Theme.fontFamily
                font.pixelSize: 15
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: view.wifi.currentSsid
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: !view.dense
                    textFormat: Text.PlainText
                    text: view.wifi.linkSpeed.length > 0 ? view.wifi.linkSpeed : UiState.tr("Подключено", "Connected")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }
            }

            Text {
                textFormat: Text.PlainText
                text: view.dense ? "󰄬" : (view.opened ? "󰅃" : "󰅀")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: view.connected && view.opened
        spacing: 2

        PopupChoiceButton {
            Layout.fillWidth: true
            glyph: "󰅖"
            text: UiState.tr("Отключиться", "Disconnect")
            onClicked: {
                view.opened = false
                view.wifi.disconnectFrom(view.wifi.currentSsid)
            }
        }

        PopupChoiceButton {
            Layout.fillWidth: true
            glyph: "󰆴"
            alert: true
            text: view.forgetting ? UiState.tr("Точно забыть сеть?", "Really forget the network?") : UiState.tr("Забыть сеть", "Forget the network")
            onClicked: {
                if (!view.forgetting) {
                    view.forgetting = true
                    return
                }
                view.forgetting = false
                view.opened = false
                view.wifi.forget(view.wifi.currentSsid)
            }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        visible: !view.wifi.wifiOn || view.wifi.networks.length === 0
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: view.wifi.wifiOn ? UiState.tr("Поиск сетей…", "Scanning networks…") : UiState.tr("Wi-Fi выключен", "Wi-Fi is off")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    ListView {
        id: list

        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(view.dense ? 204 : 170, contentHeight)
        visible: view.wifi.wifiOn && count > 0
        clip: true
        spacing: 0
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel {
            values: view.wifi.networks.filter(n => !n.inUse)
            objectProp: "ssid"
        }

        delegate: WifiRow {
            required property var modelData
            required property int index

            width: ListView.view.width
            wifi: view.wifi
            network: modelData
            position: index + (view.connected ? 1 : 0)
            onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(index, ListView.Contain)
        }
    }
}
