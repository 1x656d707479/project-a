import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: detail

    readonly property var entry: NetworkSettings.accessPoints.find(e => e.ssid === NetworkSettings.detailSsid) || null
    readonly property var profile: NetworkSettings.saved.find(c => c.uuid === NetworkSettings.detailUuid) || null
    readonly property bool connected: entry !== null && entry.inUse
    readonly property bool inRange: entry !== null
    readonly property bool needsPassword: NetworkSettings.detailInfo.keyMgmt !== undefined && NetworkSettings.detailInfo.keyMgmt.length > 0
    property bool showQr: false

    signal closed()
    signal dnsRequested()

    function toggleConnection() {
        if (connected) {
            const dev = NetworkSettings.wifiDevices.find(d => d.state === "connected")
            if (dev)
                NetworkSettings.deviceAction(dev.name, false)
        } else if (inRange) {
            NetworkSettings.connectNetwork(entry)
        }
    }

    onVisibleChanged: {
        showQr = false
        if (!visible)
            NetworkSettings.hideSecret()
    }

    Layout.fillWidth: true
    spacing: 12

    KitSection {
        title: UiState.tr("Сеть", "Network")

        KitRow {
            title: UiState.tr("Состояние", "Status")
            value: detail.connected ? UiState.tr("Подключено", "Connected") : (detail.inRange ? UiState.tr("В зоне действия", "In range") : UiState.tr("Вне зоны", "Out of range"))
            hint: detail.inRange ? NetworkSettings.signalIcon(detail.entry.signal) + " " + detail.entry.signal + "%" + (detail.entry.security.length > 0 ? " · " + detail.entry.security : "") : ""
        }

        KitRow {
            title: detail.connected ? UiState.tr("Отключиться от сети", "Disconnect from the network") : UiState.tr("Подключиться к сети", "Connect to the network")
            active: detail.connected || detail.inRange

            KitButton {
                objectName: "netDetailConnect"
                label: detail.connected ? UiState.tr("Отключить", "Disconnect") : UiState.tr("Подключить", "Connect")
                primary: !detail.connected
                onClicked: detail.toggleConnection()
            }
        }

        KitRow {
            title: UiState.tr("Подключаться автоматически", "Connect automatically")
            hint: detail.profile && detail.profile.autoconnect
                ? UiState.tr("Включено: система сама подключится к этой сети, как только она появится в зоне действия. Вручную подключиться можно в любой момент.", "On: the system joins this network by itself as soon as it is in range. You can still connect by hand at any time.")
                : UiState.tr("Выключено: к этой сети можно подключиться только вручную, сама система этого не сделает.", "Off: this network can be joined only by hand; the system will not do it.")
            active: detail.profile !== null

            KitSwitch {
                objectName: "netDetailAuto"
                checked: detail.profile !== null && detail.profile.autoconnect
                onToggled: (value) => NetworkSettings.setAutoconnect(NetworkSettings.detailUuid, value)
            }
        }

        KitRow {
            objectName: "netDetailDns"
            visible: detail.profile !== null
            title: "DNS"
            interactive: true
            chevron: true
            onActivated: detail.dnsRequested()
        }
    }

    KitSection {
        title: UiState.tr("Пароль", "Password")
        visible: detail.profile !== null && detail.needsPassword

        KitRow {
            title: UiState.tr("Пароль сети", "Network password")
            hint: UiState.tr("Читается из NetworkManager только по нажатию кнопки и нигде не сохраняется.", "Read from NetworkManager only when you press the button and not stored anywhere.")
            value: NetworkSettings.secretKnown ? (NetworkSettings.secret.length > 0 ? NetworkSettings.secret : UiState.tr("(пусто)", "(empty)")) : ""

            KitButton {
                objectName: "netDetailReveal"
                label: NetworkSettings.secretKnown ? UiState.tr("Скрыть", "Hide") : UiState.tr("Показать", "Show")
                onClicked: {
                    if (NetworkSettings.secretKnown) {
                        NetworkSettings.hideSecret()
                        detail.showQr = false
                    } else {
                        NetworkSettings.revealSecret()
                    }
                }
            }
        }

        KitRow {
            title: UiState.tr("QR-код для подключения", "QR code to connect")
            hint: UiState.tr("Откройте камеру телефона и наведите её на код: телефон предложит подключиться к сети.", "Open the camera of a phone and point it at the code: the phone offers to join the network.")

            KitButton {
                objectName: "netDetailQr"
                label: detail.showQr ? UiState.tr("Скрыть код", "Hide the code") : UiState.tr("Показать код", "Show the code")
                onClicked: {
                    if (detail.showQr) {
                        detail.showQr = false
                        NetworkSettings.hideSecret()
                    } else {
                        detail.showQr = true
                        NetworkSettings.revealSecret()
                    }
                }
            }
        }

        KitQr {
            objectName: "netDetailQrView"
            visible: detail.showQr && NetworkSettings.secretKnown
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 240
            Layout.preferredHeight: 240
            text: detail.showQr ? NetworkSettings.wifiQrText() : ""
        }
    }

    KitSection {
        title: UiState.tr("Сохранённая сеть", "Saved network")
        visible: detail.profile !== null

        KitRow {
            title: UiState.tr("Забыть эту сеть", "Forget this network")
            hint: UiState.tr("Пароль будет удалён из системы.", "The password will be removed from the system.")

            KitButton {
                objectName: "netDetailForget"
                label: UiState.tr("Забыть", "Forget")
                danger: true
                onClicked: {
                    NetworkSettings.forget(NetworkSettings.detailUuid)
                    detail.closed()
                }
            }
        }
    }
}
