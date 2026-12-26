import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: proxy

    property string draftMode: ProxySettings.mode

    property var form: ({ http: ["", ""], https: ["", ""], socks: ["", ""], ignore: "", url: "" })

    function numberOf(text) {
        const t = String(text).trim()
        return t.length === 0 ? 0 : Number(t)
    }

    function setPair(id, index, value) {
        const next = Object.assign({}, form)
        next[id] = form[id].slice()
        next[id][index] = value
        form = next
    }

    function setValue(key, value) {
        const next = Object.assign({}, form)
        next[key] = value
        form = next
    }

    function fill() {
        form = {
            http: [ProxySettings.httpHost, ProxySettings.httpPort > 0 ? String(ProxySettings.httpPort) : ""],
            https: [ProxySettings.httpsHost, ProxySettings.httpsPort > 0 ? String(ProxySettings.httpsPort) : ""],
            socks: [ProxySettings.socksHost, ProxySettings.socksPort > 0 ? String(ProxySettings.socksPort) : ""],
            ignore: ProxySettings.ignore,
            url: ProxySettings.autoUrl
        }
    }

    function save() {
        return ProxySettings.apply({
            mode: draftMode,
            httpHost: form.http[0].trim(),
            httpPort: numberOf(form.http[1]),
            httpsHost: form.https[0].trim(),
            httpsPort: numberOf(form.https[1]),
            socksHost: form.socks[0].trim(),
            socksPort: numberOf(form.socks[1]),
            ignore: form.ignore.trim(),
            autoUrl: form.url.trim()
        })
    }

    Component.onCompleted: fill()
    onVisibleChanged: {
        if (visible) {
            draftMode = ProxySettings.mode
            fill()
        }
    }

    Connections {
        target: ProxySettings

        function onCheckedChanged() {
            proxy.fill()
        }
    }

    Layout.fillWidth: true
    spacing: 12

    KitNote {
        visible: ProxySettings.checked && !ProxySettings.available
        text: UiState.tr("Системные настройки прокси недоступны: нужны gsettings и схема org.gnome.system.proxy (пакет gsettings-desktop-schemas).", "The system proxy settings are unavailable: gsettings and the org.gnome.system.proxy schema (package gsettings-desktop-schemas) are required.")
        color: Theme.danger
    }

    KitNote {
        visible: ProxySettings.lastError.length > 0
        text: ProxySettings.lastError
        color: Theme.danger
    }

    KitSection {
        title: UiState.tr("Режим", "Mode")

        KitRow {
            title: UiState.tr("Использовать прокси", "Use a proxy")
            hint: UiState.tr("Настройки читают приложения GTK, Firefox (режим «системные настройки») и браузеры на их основе. В Hyprland общего системного прокси нет: терминалам и службам нужны переменные окружения (ниже).", "GTK applications, Firefox (the system settings mode) and browsers based on them read these settings. Hyprland has no global proxy: terminals and services need the environment variables (below).")

            Flow {
                Layout.preferredWidth: 380
                spacing: 6

                Repeater {
                    model: [
                        { id: "none", ru: "Выключен", en: "Off" },
                        { id: "manual", ru: "Вручную", en: "Manual" },
                        { id: "auto", ru: "Автонастройка", en: "Auto-configuration" }
                    ]

                    KitChip {
                        required property var modelData

                        objectName: "proxyMode_" + modelData.id
                        label: UiState.tr(modelData.ru, modelData.en)
                        picked: proxy.draftMode === modelData.id
                        onClicked: {
                            proxy.draftMode = modelData.id
                            proxy.save()
                        }
                    }
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Адреса", "Addresses")
        visible: proxy.draftMode === "manual"

        Repeater {
            model: [
                { id: "http", label: "HTTP" },
                { id: "https", label: "HTTPS" },
                { id: "socks", label: "SOCKS" }
            ]

            KitRow {
                id: addr

                required property var modelData

                title: addr.modelData.label

                KitField {
                    objectName: "proxyHost_" + addr.modelData.id
                    Layout.preferredWidth: 220
                    placeholder: UiState.tr("Адрес", "Address")
                    text: proxy.form[addr.modelData.id][0]
                    onEdited: (value) => proxy.setPair(addr.modelData.id, 0, value)
                    onAccepted: proxy.save()
                }

                KitField {
                    objectName: "proxyPort_" + addr.modelData.id
                    Layout.preferredWidth: 90
                    placeholder: UiState.tr("Порт", "Port")
                    text: proxy.form[addr.modelData.id][1]
                    onEdited: (value) => proxy.setPair(addr.modelData.id, 1, value)
                    onAccepted: proxy.save()
                }
            }
        }

        KitRow {
            title: UiState.tr("Не использовать для", "Do not use for")
            hint: UiState.tr("Адреса и подсети через запятую.", "Addresses and subnets separated by commas.")

            KitField {
                objectName: "proxyIgnore"
                Layout.preferredWidth: 300
                text: proxy.form.ignore
                onEdited: (value) => proxy.setValue("ignore", value)
            }
        }

        KitRow {
            title: UiState.tr("Применить адреса", "Apply the addresses")
            hint: UiState.tr("Порт можно не указывать, если адрес не нужен.", "A port may be empty when the address is not needed.")

            KitButton {
                objectName: "proxyApply"
                label: UiState.tr("Применить", "Apply")
                primary: true
                onClicked: proxy.save()
            }
        }
    }

    KitSection {
        title: UiState.tr("Автонастройка", "Auto-configuration")
        visible: proxy.draftMode === "auto"

        KitRow {
            title: UiState.tr("Адрес скрипта PAC", "PAC script address")

            KitField {
                objectName: "proxyAutoUrl"
                Layout.preferredWidth: 340
                placeholder: "http://…/proxy.pac"
                text: proxy.form.url
                onEdited: (value) => proxy.setValue("url", value)
                onAccepted: proxy.save()
            }
        }

        KitRow {
            title: UiState.tr("Применить адрес", "Apply the address")

            KitButton {
                objectName: "proxyApplyAuto"
                label: UiState.tr("Применить", "Apply")
                primary: true
                onClicked: proxy.save()
            }
        }
    }

    KitSection {
        title: UiState.tr("Быстро", "Quick")

        KitRow {
            title: UiState.tr("Пустить через Tor", "Route through Tor")
            hint: TorSettings.ready ? UiState.tr("Включит SOCKS-прокси 127.0.0.1:", "Turns on the SOCKS proxy 127.0.0.1:") + TorSettings.socksPort : UiState.tr("Сначала запустите Tor на его странице.", "Start Tor on its page first.")
            active: TorSettings.ready

            KitButton {
                objectName: "proxyUseTor"
                label: UiState.tr("Включить", "Turn on")
                onClicked: {
                    ProxySettings.useSocks("127.0.0.1", TorSettings.socksPort)
                    proxy.draftMode = "manual"
                    proxy.fill()
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Переменные окружения", "Environment variables")
        visible: ProxySettings.envText.length > 0

        KitRow {
            title: UiState.tr("Для терминала и программ без поддержки системных настроек", "For the terminal and programs without system settings support")
            hint: ProxySettings.envText

            KitButton {
                objectName: "proxyCopyEnv"
                label: UiState.tr("Копировать", "Copy")
                onClicked: Quickshell.clipboardText = ProxySettings.envText
            }
        }
    }
}
