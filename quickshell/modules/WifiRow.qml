import QtQuick
import "Theme.qml"
import "UiState.qml"

Rectangle {
    id: row

    property var wifi
    property var network
    property int position: 0
    readonly property bool asking: !!network && network.ssid === UiState.selectedWifiSsid
    readonly property bool secured: !!network && network.security.length > 0

    function activate() {
        if (!secured) {
            wifi.connectOpen(network.ssid)
        } else if (network.known && !network.inUse) {
            wifi.connectKnown(network.ssid)
        } else if (asking) {
            UiState.selectedWifiSsid = ""
        } else {
            wifi.askPassword(network.ssid)
        }
    }

    objectName: "wifiNet" + position
    height: asking ? 72 : 34
    radius: Theme.radius(8)
    color: !!network && network.inUse ? Theme.surfaceSelected : (pointer.containsMouse ? Theme.surfaceHover : "transparent")
    border.width: activeFocus ? 2 : 0
    border.color: Theme.accent
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: network ? network.ssid : ""

    Keys.onReturnPressed: row.activate()
    Keys.onEnterPressed: row.activate()
    Keys.onSpacePressed: row.activate()

    MouseArea {
        id: pointer

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 34
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: row.activate()
    }

    Text {
        id: strength

        x: 9
        height: 34
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: row.network ? row.wifi.wifiIcon(row.network.signal) : ""
        color: !!row.network && row.network.inUse ? Theme.accent : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 15
    }

    Text {
        anchors.left: strength.right
        anchors.leftMargin: 9
        anchors.right: mark.left
        anchors.rightMargin: 6
        height: 34
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: row.network ? row.network.ssid : ""
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        elide: Text.ElideRight
    }

    Row {
        id: mark

        anchors.right: parent.right
        anchors.rightMargin: 6
        height: 34
        spacing: 4

        Text {
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            visible: row.secured && !row.network.inUse
            textFormat: Text.PlainText
            text: row.secured && row.network.known ? UiState.tr("сохранена", "saved") : "󰌾"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        AudioButton {
            objectName: "wifiKey" + row.position
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            visible: row.secured && row.network.known && !row.network.inUse
            glyph: "󰌆"
            name: UiState.tr("Ввести пароль заново", "Enter the password again")
            onClicked: row.wifi.askPassword(row.network.ssid)
        }
    }

    Loader {
        x: 6
        y: 36
        width: parent.width - 12
        active: row.asking

        sourceComponent: Row {
            spacing: 6

            Rectangle {
                width: parent.width - 36
                height: 30
                radius: Theme.radius(8)
                color: Theme.surfaceInput

                TextInput {
                    id: password

                    objectName: "wifiPassword"
                    anchors.fill: parent
                    leftPadding: 9
                    rightPadding: 9
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    clip: true
                    selectByMouse: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    text: row.wifi.passwordDraft
                    onTextEdited: row.wifi.passwordDraft = text
                    Component.onCompleted: Qt.callLater(() => password.forceActiveFocus())
                    Keys.onReturnPressed: row.wifi.connectSecure(row.network.ssid, text)
                    Keys.onEnterPressed: row.wifi.connectSecure(row.network.ssid, text)
                }
            }

            AudioButton {
                width: 30
                height: 30
                filled: true
                glyph: "󰄬"
                name: UiState.tr("Подключиться", "Connect")
                onClicked: row.wifi.connectSecure(row.network.ssid, password.text)
            }
        }
    }
}
