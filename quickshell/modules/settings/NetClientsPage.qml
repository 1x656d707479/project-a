import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: clients

    function stateText(c) {
        if (c.unit.length === 0)
            return ""
        if (c.state === "active")
            return UiState.tr("служба работает", "service is running")
        if (c.state === "enabled")
            return UiState.tr("служба включена, но не запущена", "service is enabled but not running")
        return UiState.tr("служба выключена", "service is off")
    }

    Layout.fillWidth: true
    spacing: 12

    KitNote {
        visible: NetClients.lastError.length > 0
        text: NetClients.lastError
        color: Theme.danger
    }

    KitSection {
        title: UiState.tr("Программы для сети", "Network programs")

        KitNote {
            text: UiState.tr("Установка и включение служб открывают терминал с командой sudo: пароль вводите в нём. Сама оболочка пароль не видит и ничего не ставит без вашего ввода. Настройки Xray, V2Ray, sing-box и Mihomo хранятся в их собственных файлах конфигурации.", "Installing and turning services on open a terminal with a sudo command: type the password there. The shell never sees it and installs nothing without your input. The settings of Xray, V2Ray, sing-box and Mihomo live in their own configuration files.")
        }

        Repeater {
            model: NetClients.clients

            KitRow {
                id: client

                required property var modelData
                required property int index

                objectName: "client_" + client.modelData.id
                title: client.modelData.label
                hint: client.modelData.installed
                    ? [client.modelData.version, clients.stateText(client.modelData)].filter(t => t.length > 0).join(" · ")
                    : UiState.tr("Не установлен · пакет ", "Not installed · package ") + client.modelData.package
                value: client.modelData.installed ? UiState.tr("Установлен", "Installed") : ""

                KitButton {
                    objectName: "clientInstall_" + client.modelData.id
                    visible: !client.modelData.installed
                    label: UiState.tr("Установить", "Install")
                    onClicked: NetClients.install(client.modelData.package)
                }

                KitButton {
                    objectName: "clientService_" + client.modelData.id
                    visible: client.modelData.installed && client.modelData.unit.length > 0
                    label: client.modelData.state === "active" ? UiState.tr("Выключить службу", "Turn the service off") : UiState.tr("Включить службу", "Turn the service on")
                    onClicked: NetClients.service(client.modelData.unit, client.modelData.state !== "active")
                }
            }
        }
    }
}
