import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: vpn

    function typeName(t) {
        return t === "wireguard" ? "WireGuard" : "VPN"
    }

    Layout.fillWidth: true
    spacing: 12

    KitNote {
        objectName: "vpnError"
        visible: VpnSettings.lastError.length > 0
        text: VpnSettings.lastError
        color: Theme.danger
    }

    KitSection {
        title: UiState.tr("Профили", "Profiles")

        KitNote {
            visible: VpnSettings.checked && VpnSettings.profiles.length === 0
            text: UiState.tr("VPN-профилей нет.", "There are no VPN profiles.")
        }

        Repeater {
            model: VpnSettings.profiles

            KitRow {
                id: profile

                required property var modelData
                required property int index

                title: profile.modelData.name
                hint: vpn.typeName(profile.modelData.type)

                KitSwitch {
                    objectName: "vpnSwitch" + profile.index
                    checked: profile.modelData.active
                    onToggled: (value) => VpnSettings.toggle(profile.modelData.uuid, value)
                }

                KitButton {
                    objectName: "vpnDelete" + profile.index
                    label: UiState.tr("Удалить", "Delete")
                    danger: true
                    implicitHeight: 28
                    onClicked: VpnSettings.remove(profile.modelData.uuid)
                }
            }
        }

        KitRow {
            title: UiState.tr("Добавить профиль", "Add a profile")
            hint: UiState.tr("Файл .conf или .ovpn, настройки Xray или экспорт из панели 3x-ui: тип определится сам.", "A .conf or .ovpn file, an Xray config or a 3x-ui panel export. The type is detected automatically.")

            KitButton {
                objectName: "vpnAdd"
                label: UiState.tr("Выбрать файл", "Choose a file")
                primary: true
                onClicked: VpnSettings.pick()
            }
        }

        KitRow {
            objectName: "vpnNeedPlugin"
            visible: VpnSettings.needPlugin && !VpnSettings.hasOpenvpn
            title: UiState.tr("Для OpenVPN нужен модуль NetworkManager", "OpenVPN needs a NetworkManager plugin")
            hint: UiState.tr("Установка в терминале: sudo pacman -S --needed networkmanager-openvpn. После неё перезапустите NetworkManager и выберите файл снова.", "Installs in a terminal: sudo pacman -S --needed networkmanager-openvpn. Restart NetworkManager afterwards and choose the file again.")

            KitButton {
                objectName: "vpnInstallPlugin"
                label: UiState.tr("Установить", "Install")
                onClicked: NetClients.install("networkmanager-openvpn")
            }
        }

        KitNote {
            text: UiState.tr("Пароль и ключи профиля хранит NetworkManager.", "NetworkManager stores each profile's password and keys.")
        }
    }

    KitSection {
        title: UiState.tr("Xray и V2Ray", "Xray and V2Ray")

        KitRow {
            objectName: "xrayInstall"
            visible: NetClients.checked && !XrayProfiles.installed
            title: UiState.tr("Xray не установлен", "Xray is not installed")
            hint: UiState.tr("Пакета нет в официальных репозиториях: установка из AUR через yay или paru откроет терминал.", "The package is not in the official repositories: installing it from the AUR with yay or paru opens a terminal.")

            KitButton {
                objectName: "xrayInstallButton"
                label: UiState.tr("Установить", "Install")
                onClicked: NetClients.install("xray")
            }
        }

        KitNote {
            objectName: "xrayError"
            visible: XrayProfiles.lastError.length > 0
            text: XrayProfiles.lastError
            color: Theme.danger
        }

        KitNote {
            objectName: "xrayAdded"
            visible: XrayProfiles.lastAdded.length > 0 && XrayProfiles.lastError.length === 0
            text: UiState.tr("Профиль добавлен: ", "Profile added: ") + XrayProfiles.lastAdded
        }

        KitNote {
            visible: XrayProfiles.checked && XrayProfiles.profiles.length === 0
            text: UiState.tr("Профилей Xray нет.", "There are no Xray profiles.")
        }

        Repeater {
            model: XrayProfiles.profiles

            KitRow {
                id: xrayRow

                required property var modelData
                required property int index

                title: xrayRow.modelData.name
                hint: xrayRow.modelData.host + ":" + xrayRow.modelData.port

                KitSwitch {
                    objectName: "xraySwitch" + xrayRow.index
                    checked: xrayRow.modelData.active
                    onToggled: (value) => XrayProfiles.toggle(xrayRow.modelData.name, value)
                }

                KitButton {
                    objectName: "xrayDelete" + xrayRow.index
                    label: UiState.tr("Удалить", "Delete")
                    danger: true
                    implicitHeight: 28
                    onClicked: XrayProfiles.remove(xrayRow.modelData.name)
                }
            }
        }

        KitRow {
            visible: XrayProfiles.profiles.length > 0
            title: UiState.tr("Использовать как системный прокси", "Use as the system proxy")
            hint: UiState.tr("Включит SOCKS-прокси 127.0.0.1:10808 для браузеров и программ, которые читают системный прокси. Остальные настройте вручную.", "Turns on the SOCKS proxy 127.0.0.1:10808 for browsers and programs that read the system proxy. Set up the others by hand.")

            KitSwitch {
                objectName: "xrayProxy"
                checked: ProxySettings.mode === "manual" && ProxySettings.socksHost === "127.0.0.1" && ProxySettings.socksPort === 10808
                onToggled: (value) => value ? ProxySettings.useSocks("127.0.0.1", 10808) : ProxySettings.apply({ mode: "none" })
            }
        }

        KitRow {
            title: UiState.tr("Добавить по ссылке", "Add by a link")
            hint: UiState.tr("Ссылка vless:// или адрес подписки из панели.", "A vless:// link or a subscription address from the panel.")

            KitField {
                id: xrayLink

                objectName: "xrayLink"
                Layout.preferredWidth: 240
                placeholder: "vless://"
                maximumLength: 4000
                onAccepted: xrayAdd.clicked()
            }

            KitButton {
                id: xrayAdd

                objectName: "xrayAdd"
                label: UiState.tr("Добавить", "Add")
                primary: true
                onClicked: {
                    if (XrayProfiles.addLink(xrayLink.text))
                        xrayLink.text = ""
                }
            }
        }

        KitRow {
            title: UiState.tr("Из картинки", "From a picture")
            hint: UiState.tr("QR-код из панели, сохранённый как картинка.", "A QR code from the panel saved as a picture.")

            KitButton {
                objectName: "xrayQr"
                label: UiState.tr("Выбрать картинку", "Choose a picture")
                onClicked: XrayProfiles.pickPicture()
            }
        }

        KitNote {
            text: UiState.tr("Работает как прокси: SOCKS5 127.0.0.1:10808 и HTTP 127.0.0.1:10809. Укажите его в браузере или в настройках прокси программы. Ключи профиля лежат в закрытом файле.", "Works as a proxy: SOCKS5 127.0.0.1:10808 and HTTP 127.0.0.1:10809. Set it in the browser or in the proxy settings of a program. The profile keys are kept in a private file.")
        }
    }
}
