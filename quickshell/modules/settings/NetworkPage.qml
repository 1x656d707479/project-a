import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var device: NetworkSettings.activeDevice
    readonly property var details: NetworkSettings.details
    readonly property var subNames: ({
        "wifi": UiState.tr("Wi-Fi", "Wi-Fi"),
        "wifidetail": NetworkSettings.detailSsid,
        "dns": "DNS",
        "wifidns": "DNS",
        "vpn": "VPN",
        "proxy": UiState.tr("Прокси", "Proxy"),
        "tor": "Tor",
        "clients": UiState.tr("Сетевые клиенты", "Network clients")
    })
    property string sub: ""
    property var scrollBack: []

    function settle() {
        Qt.callLater(() => page.forceActiveFocus())
    }

    function open(name) {
        scrollBack = scrollBack.concat([page.contentY])
        sub = name
        page.contentY = 0
        page.settle()
    }

    function restoreScroll() {
        const y = scrollBack.length > 0 ? scrollBack[scrollBack.length - 1] : 0
        scrollBack = scrollBack.slice(0, -1)
        Qt.callLater(() => { page.contentY = y })
    }

    function goBack() {
        if (sub === "wifidetail")
            NetworkSettings.closeDetail()
        sub = sub === "wifidns" ? "wifidetail" : (sub === "wifidetail" ? "wifi" : "")
        page.restoreScroll()
        page.settle()
    }

    function stateText(state) {
        const text = String(state)
        if (text === "connected")
            return UiState.tr("Подключено", "Connected")
        if (text === "disconnected")
            return UiState.tr("Отключено", "Disconnected")
        if (text === "unavailable")
            return UiState.tr("Кабель не подключён", "No cable")
        if (text.indexOf("connecting") === 0)
            return UiState.tr("Подключение…", "Connecting…")
        return text
    }

    function dnsLabel() {
        const mode = NetworkSettings.dnsMode
        const preset = NetworkSettings.dnsPresets.find(p => p.id === mode)
        if (!NetworkSettings.activeSaved)
            return UiState.tr("Нет подключения", "Not connected")
        if (preset)
            return UiState.tr(preset.ru, preset.en)
        return mode === "custom" ? UiState.tr("Свои адреса", "Custom addresses") : UiState.tr("Автоматически", "Automatic")
    }

    function vpnLabel() {
        if (VpnSettings.active.length > 0)
            return VpnSettings.active[0].name
        return VpnSettings.profiles.length > 0 ? UiState.tr("Выключен", "Off") : UiState.tr("Нет профилей", "No profiles")
    }

    function torLabel() {
        if (!TorSettings.installed)
            return UiState.tr("Не установлен", "Not installed")
        if (!TorSettings.running)
            return UiState.tr("Выключен", "Off")
        return TorSettings.ready ? UiState.tr("Работает", "Running") : TorSettings.bootstrap + "%"
    }

    title: sub === "" ? UiState.tr("Сеть", "Network") : subNames[sub]
    subtitle: sub === "" ? UiState.tr("Wi-Fi, проводное подключение, DNS, VPN, прокси и Tor через NetworkManager.", "Wi-Fi, the wired connection, DNS, VPN, proxy and Tor through NetworkManager.") : ""
    crumbs: sub === "" ? [] : (sub === "wifidns" ? [UiState.tr("Сеть", "Network"), UiState.tr("Wi-Fi", "Wi-Fi"), NetworkSettings.detailSsid] : (sub === "wifidetail" ? [UiState.tr("Сеть", "Network"), UiState.tr("Wi-Fi", "Wi-Fi")] : [UiState.tr("Сеть", "Network")]))
    canGoBack: sub !== ""

    onBackRequested: page.goBack()
    onCrumbActivated: (index) => {
        if (index === 0) {
            if (sub === "wifidetail" || sub === "wifidns")
                NetworkSettings.closeDetail()
            sub = ""
        } else if (index === 1) {
            NetworkSettings.closeDetail()
            sub = "wifi"
        } else {
            sub = "wifidetail"
        }
        scrollBack = []
        page.contentY = 0
        page.settle()
    }

    function look() {
        NetworkSettings.watching = visible
        NetworkSettings.dnsWatching = visible && sub === "dns"
        VpnSettings.watching = visible && sub === "vpn"
        ProxySettings.watching = visible && sub === "proxy"
        TorSettings.watching = visible && sub === "tor"
        NetClients.watching = visible && (sub === "clients" || sub === "vpn")
        XrayProfiles.watching = visible && sub === "vpn"
        if (visible) {
            VpnSettings.refresh()
            XrayProfiles.refresh()
            ProxySettings.refresh()
            TorSettings.refresh()
        } else {
            NetworkSettings.hideSecret()
            VpnSettings.cancelType()
            XrayProfiles.cancelSecond()
        }
    }

    Component.onCompleted: look()
    onVisibleChanged: look()
    onSubChanged: look()
    Component.onDestruction: {
        NetworkSettings.watching = false
        NetworkSettings.dnsWatching = false
        VpnSettings.watching = false
        ProxySettings.watching = false
        TorSettings.watching = false
        NetClients.watching = false
        NetworkSettings.hideSecret()
    }

    KitNote {
        visible: NetworkSettings.checked && !NetworkSettings.nmAvailable
        text: UiState.tr("NetworkManager (nmcli) недоступен.", "NetworkManager (nmcli) is not available.")
        color: Theme.danger
    }

    KitNote {
        objectName: "netError"
        visible: NetworkSettings.lastError.length > 0
        text: NetworkSettings.lastError
        color: Theme.danger
    }

    ColumnLayout {
        visible: page.sub === ""
        Layout.fillWidth: true
        spacing: 12

        KitSection {
            title: UiState.tr("Подключение", "Connection")

            KitRow {
                objectName: "netOpenWifi"
                title: "Wi-Fi"
                hint: page.device && page.device.type === "wifi" ? page.device.connection : (NetworkSettings.wifiEnabled ? UiState.tr("Не подключено", "Not connected") : UiState.tr("Выключен", "Off"))
                visible: NetworkSettings.hasWifi
                interactive: NetworkSettings.wifiEnabled
                chevron: NetworkSettings.wifiEnabled
                onActivated: page.open("wifi")

                KitSwitch {
                    objectName: "netWifi"
                    checked: NetworkSettings.wifiEnabled
                    onToggled: (value) => NetworkSettings.setWifi(value)
                }
            }

            Repeater {
                model: NetworkSettings.wiredDevices

                KitRow {
                    id: wd

                    required property var modelData
                    required property int index

                    title: UiState.tr("Проводное подключение", "Wired connection") + " · " + wd.modelData.name
                    hint: page.stateText(wd.modelData.state) + (wd.modelData.connection.length > 0 ? " · " + wd.modelData.connection : "")

                    KitButton {
                        objectName: "netWired" + wd.index
                        label: wd.modelData.state === "connected" ? UiState.tr("Отключить", "Disconnect") : UiState.tr("Подключить", "Connect")
                        onClicked: NetworkSettings.deviceAction(wd.modelData.name, wd.modelData.state !== "connected")
                    }
                }
            }

            KitRow {
                title: UiState.tr("Режим полёта", "Airplane mode")
                hint: UiState.tr("Выключает все беспроводные соединения: Wi-Fi и Bluetooth (через rfkill).", "Turns off all wireless connections: Wi-Fi and Bluetooth (via rfkill).")

                KitSwitch {
                    objectName: "netAirplane"
                    checked: NetworkSettings.airplane
                    onToggled: (value) => NetworkSettings.setAirplane(value)
                }
            }
        }

        KitSection {
            objectName: "netDetails"
            visible: page.device !== null
            title: UiState.tr("Текущее подключение", "Current connection")

            Repeater {
                model: [
                    { label: UiState.tr("IP-адрес", "IP address"), value: page.details["IP4.ADDRESS[1]"] || "" },
                    { label: UiState.tr("Шлюз", "Gateway"), value: page.details["IP4.GATEWAY"] || "" },
                    { label: "DNS", value: page.details.dns ? page.details.dns.join(", ") : "" },
                    { label: UiState.tr("MAC-адрес", "MAC address"), value: page.details["GENERAL.HWADDR"] || "" }
                ]

                KitRow {
                    id: detailRow

                    required property var modelData
                    required property int index
                    property bool copied: false

                    objectName: "netCopy" + detailRow.index

                    visible: modelData.value.length > 0
                    title: modelData.label
                    value: copied ? UiState.tr("Скопировано", "Copied") : modelData.value
                    interactive: true
                    onActivated: {
                        Quickshell.execDetached(["wl-copy", "--", modelData.value])
                        detailRow.copied = true
                        copiedTimer.restart()
                    }

                    Timer {
                        id: copiedTimer

                        interval: 1200
                        onTriggered: detailRow.copied = false
                    }
                }
            }

            KitNote {
                text: UiState.tr("Нажмите на значение, чтобы скопировать его.", "Click a value to copy it.")
            }
        }

        KitSection {
            title: UiState.tr("Дополнительно", "Advanced")

            KitRow {
                objectName: "netOpenDns"
                visible: NetworkSettings.activeSaved !== null && NetworkSettings.activeSaved.type === "802-3-ethernet"
                title: "DNS"
                hint: UiState.tr("Серверы имён: Cloudflare, Google, Quad9, AdGuard или свои адреса; шифрование DNS.", "Name servers: Cloudflare, Google, Quad9, AdGuard or your own; DNS encryption.")
                value: page.dnsLabel()
                interactive: true
                chevron: true
                onActivated: page.open("dns")
            }

            KitRow {
                objectName: "netOpenVpn"
                title: "VPN"
                hint: UiState.tr("Профили WireGuard и OpenVPN: включить, выключить, добавить из файла.", "WireGuard and OpenVPN profiles: turn on, turn off, add from a file.")
                value: page.vpnLabel()
                interactive: true
                chevron: true
                onActivated: page.open("vpn")
            }

            KitRow {
                objectName: "netOpenProxy"
                title: UiState.tr("Прокси", "Proxy")
                hint: UiState.tr("Адрес HTTP, HTTPS или SOCKS для приложений, которые берут системные настройки.", "An HTTP, HTTPS or SOCKS address for the applications that use the system settings.")
                value: ProxySettings.summary
                interactive: true
                chevron: true
                onActivated: page.open("proxy")
            }

            KitRow {
                objectName: "netOpenTor"
                title: "Tor"
                hint: UiState.tr("Свой клиент Tor без прав администратора, SOCKS-порт 127.0.0.1:", "Your own Tor client without administrator rights, SOCKS port 127.0.0.1:") + TorSettings.socksPort
                value: page.torLabel()
                interactive: true
                chevron: true
                onActivated: page.open("tor")
            }

            KitRow {
                objectName: "netOpenClients"
                title: UiState.tr("Сетевые клиенты", "Network clients")
                hint: UiState.tr("Что из WireGuard, OpenVPN, Xray, V2Ray, sing-box, Mihomo, Tailscale и Tor установлено, и установка недостающего.", "Which of WireGuard, OpenVPN, Xray, V2Ray, sing-box, Mihomo, Tailscale and Tor are installed, and installing the missing ones.")
                interactive: true
                chevron: true
                onActivated: page.open("clients")
            }
        }
    }

    NetWifiList {
        visible: page.sub === "wifi"
        onDetailRequested: page.open("wifidetail")
    }

    NetWifiDetail {
        id: wifiDetail

        visible: page.sub === "wifidetail"
        onClosed: page.goBack()
        onDnsRequested: page.open("wifidns")
    }

    NetDnsPage {
        visible: page.sub === "dns" || page.sub === "wifidns"
        saved: page.sub === "wifidns" ? wifiDetail.profile : NetworkSettings.activeSaved
    }

    NetVpnPage {
        visible: page.sub === "vpn"
    }

    NetProxyPage {
        visible: page.sub === "proxy"
    }

    NetTorPage {
        visible: page.sub === "tor"
    }

    NetClientsPage {
        visible: page.sub === "clients"
    }

    KitDialog {
        id: vpnTypeDialog

        objectName: "vpnTypeDialog"
        parent: page.parent ? page.parent : page
        anchors.fill: parent
        z: 100
        backdrop: page
        dismissOnOutside: true
        title: UiState.tr("Профиль не определился автоматически", "Could not detect the profile type")
        message: UiState.tr("Выберите, для какого сервиса этот профиль.", "Choose the VPN type of this profile.")
        acceptLabel: UiState.tr("Добавить", "Add")
        onAccepted: VpnSettings.useType(VpnSettings.chosenType)
        onRejected: VpnSettings.cancelType()

        Connections {
            target: VpnSettings

            function onAskTypeChanged() {
                vpnTypeDialog.open = VpnSettings.askType
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: VpnSettings.services

                KitChip {
                    required property string modelData

                    objectName: "vpnType_" + modelData
                    label: modelData === "wireguard" ? "WireGuard" : "OpenVPN"
                    picked: VpnSettings.chosenType === modelData
                    onClicked: VpnSettings.chosenType = modelData
                }
            }
        }
    }

    KitDialog {
        id: xrayPanelDialog

        objectName: "xrayPanelDialog"
        parent: page.parent ? page.parent : page
        anchors.fill: parent
        z: 100
        backdrop: page
        dismissOnOutside: true
        title: UiState.tr("Нужен ещё один файл", "One more file is needed")
        message: XrayProfiles.partKind === "panel-server"
            ? UiState.tr("Это экспорт сервера из панели 3x-ui. Выберите ещё и экспорт клиента: файл с вашим клиентом.", "This is the server export from the 3x-ui panel. Now choose the client export: the file with your client.")
            : UiState.tr("Это экспорт клиентов из панели 3x-ui. Выберите ещё и экспорт сервера: файл входящего подключения.", "This is the client export from the 3x-ui panel. Now choose the server export: the file of the inbound.")
        acceptLabel: UiState.tr("Выбрать файл", "Choose a file")
        onAccepted: XrayProfiles.pickSecond()
        onRejected: XrayProfiles.cancelSecond()

        Connections {
            target: XrayProfiles

            function onAskSecondChanged() {
                xrayPanelDialog.open = XrayProfiles.askSecond
            }
        }
    }
    KitDialog {
        id: passwordDialog

        objectName: "netPasswordDialog"
        parent: page.parent ? page.parent : page
        anchors.fill: parent
        z: 100
        backdrop: page
        dismissOnOutside: true
        title: UiState.tr("Пароль сети ", "Password for ") + NetworkSettings.askSsid
        message: UiState.tr("От 8 до 63 знаков. Введённое не пропадёт, пока вы не отмените ввод.", "8 to 63 characters. What you typed stays until you cancel.")
        acceptLabel: UiState.tr("Подключиться", "Connect")
        onOpenChanged: {
            if (open)
                Qt.callLater(() => passField.focusInput())
        }
        onAccepted: {
            if (!NetworkSettings.connectWithPassword(NetworkSettings.askSsid, NetworkSettings.draftPassword))
                Qt.callLater(() => passwordDialog.open = NetworkSettings.askSsid.length > 0)
        }
        onRejected: NetworkSettings.cancelPassword()

        Connections {
            target: NetworkSettings

            function onAskSsidChanged() {
                passwordDialog.open = NetworkSettings.askSsid.length > 0
            }
        }

        KitField {
            id: passField

            objectName: "netPassword"
            secret: !showPass.checked
            text: NetworkSettings.draftPassword
            placeholder: UiState.tr("Пароль", "Password")
            onEdited: (value) => NetworkSettings.draftPassword = value
            onAccepted: passwordDialog.accept()
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: UiState.tr("Показать пароль", "Show the password")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            KitSwitch {
                id: showPass

                objectName: "netPasswordShow"
            }
        }
    }
}
