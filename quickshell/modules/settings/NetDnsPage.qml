import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: dns

    property var saved: NetworkSettings.activeSaved
    readonly property string uuid: saved ? saved.uuid : ""

    function modeOn(id) {
        return NetworkSettings.dnsMode === id
    }

    onVisibleChanged: {
        if (visible)
            NetworkSettings.readDns(uuid)
    }

    onUuidChanged: {
        if (visible)
            NetworkSettings.readDns(uuid)
    }

    Layout.fillWidth: true
    spacing: 12

    KitNote {
        visible: dns.saved === null
        text: UiState.tr("DNS настраивается для подключения, которое сейчас активно. Подключитесь к сети, и здесь появятся настройки.", "DNS is set for the connection that is active now. Connect to a network and the settings appear here.")
        color: Theme.warn
    }

    KitSection {
        title: "DNS"
        visible: dns.saved !== null

        KitNote {
            text: UiState.tr("Подключение: ", "Connection: ") + (dns.saved ? dns.saved.name : "") + (NetworkSettings.activeSaved !== null && dns.saved && NetworkSettings.activeSaved.uuid === dns.saved.uuid ? UiState.tr(". Смена DNS переподключает сеть на секунду.", ". Changing DNS reconnects the network for a moment.") : UiState.tr(". Новые адреса заработают при следующем подключении.", ". The new addresses apply the next time you connect."))
        }

        KitRow {
            objectName: "dnsAuto"
            title: UiState.tr("Автоматически", "Automatic")
            hint: UiState.tr("Адреса выдаёт роутер или провайдер.", "The router or the provider gives the addresses.")
            value: dns.modeOn("auto") ? UiState.tr("Выбрано", "Selected") : ""
            interactive: true
            onActivated: NetworkSettings.autoDns(dns.uuid)
        }

        Repeater {
            model: NetworkSettings.dnsPresets

            KitRow {
                id: preset

                required property var modelData
                required property int index

                objectName: "dnsPreset_" + preset.modelData.id
                title: UiState.tr(preset.modelData.ru, preset.modelData.en)
                hint: preset.modelData.servers.slice(0, 2).join(", ")
                value: dns.modeOn(preset.modelData.id) ? UiState.tr("Выбрано", "Selected") : ""
                interactive: true
                onActivated: NetworkSettings.applyPreset(dns.uuid, preset.modelData.id)
            }
        }

        KitRow {
            title: UiState.tr("Свои адреса", "Custom addresses")
            hint: dns.modeOn("custom") ? NetworkSettings.dnsCurrent.join(", ") : UiState.tr("До шести адресов IPv4 и IPv6 через пробел.", "Up to six IPv4 and IPv6 addresses separated by spaces.")
            value: dns.modeOn("custom") ? UiState.tr("Выбрано", "Selected") : ""
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitField {
                id: customField

                objectName: "netDnsField"
                placeholder: UiState.tr("Например: 1.1.1.1 8.8.8.8 2606:4700:4700::1111", "For example: 1.1.1.1 8.8.8.8 2606:4700:4700::1111")
                onAccepted: NetworkSettings.setDns(dns.uuid, customField.text)
            }

            KitButton {
                objectName: "netDnsApply"
                label: UiState.tr("Применить", "Apply")
                primary: true
                active: customField.text.trim().length > 0
                onClicked: NetworkSettings.setDns(dns.uuid, customField.text)
            }
        }
    }

    KitSection {
        title: UiState.tr("Шифрование DNS", "DNS encryption")
        visible: dns.saved !== null

        KitRow {
            title: UiState.tr("DNS поверх TLS", "DNS over TLS")
            hint: NetworkSettings.dnsInfo.resolved
                ? UiState.tr("Запросы к серверам, которые это умеют, уходят в зашифрованном виде. «Всегда» не даёт запросам идти открыто, но с серверами без TLS сеть может не работать.", "Queries to servers that support it are sent encrypted. “Always” never sends queries unencrypted, but with servers without TLS the network may not work.")
                : UiState.tr("Нужна служба systemd-resolved: сейчас она выключена.", "The systemd-resolved service is required: it is off now.")
            active: NetworkSettings.dnsInfo.resolved === true

            Flow {
                Layout.preferredWidth: 360
                spacing: 6

                Repeater {
                    model: [
                        { id: "default", ru: "Как в системе", en: "System default" },
                        { id: "no", ru: "Выкл", en: "Off" },
                        { id: "opportunistic", ru: "Если возможно", en: "If possible" },
                        { id: "yes", ru: "Всегда", en: "Always" }
                    ]

                    KitChip {
                        required property var modelData

                        objectName: "dnsTls_" + modelData.id
                        label: UiState.tr(modelData.ru, modelData.en)
                        picked: NetworkSettings.dnsInfo.tls === modelData.id
                        onClicked: NetworkSettings.setDnsTls(dns.uuid, modelData.id)
                    }
                }
            }
        }

        KitRow {
            visible: NetworkSettings.dnsInfo.resolved !== true
            title: UiState.tr("Включить systemd-resolved", "Turn on systemd-resolved")
            hint: UiState.tr("Откроется терминал с командой sudo systemctl enable --now systemd-resolved: пароль вводите в нём. NetworkManager должен использовать эту службу (dns=systemd-resolved в его настройках).", "A terminal opens with sudo systemctl enable --now systemd-resolved: type the password there. NetworkManager has to use the service (dns=systemd-resolved in its settings).")

            KitButton {
                objectName: "dnsEnableResolved"
                label: UiState.tr("Открыть терминал", "Open a terminal")
                onClicked: NetClients.service("systemd-resolved", true)
            }
        }
    }
}
