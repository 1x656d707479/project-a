import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    maxContentWidth: 860

    readonly property int connectedBluetooth: BluetoothSettings.devices.filter(d => d.connected).length
    readonly property string batteryText: {
        const pct = UPower.displayDevice.percentage <= 1 ? UPower.displayDevice.percentage * 100 : UPower.displayDevice.percentage
        const charging = UPower.displayDevice.state === UPowerDeviceState.Charging
        return Math.round(pct) + "%" + (charging ? UiState.tr(", заряжается", ", charging") : "")
    }
    readonly property var suggestions: {
        const list = []
        if (InputSettings.touchpads.length > 0 && InputSettings.externalMice > 0 && !InputSettings.autoOff)
            list.push({ id: "touchpad", text: UiState.tr("Подключена мышь: выключать тачпад, пока она есть?", "A mouse is connected: turn the touchpad off while it is there?"), action: () => {
                InputSettings.set("tpAutoOff", true)
                page.settleFocus()
            } })
        if (TimeZone.loaded && !TimeZone.ntp)
            list.push({ id: "ntp", text: UiState.tr("Автоматическая синхронизация времени выключена.", "Automatic time synchronization is off."), action: () => {
                if (TimeZone.busy)
                    return
                TimeZone.setNtp(true)
                page.settleFocus()
            } })
        return list
    }

    function settleFocus() {
        Qt.callLater(() => page.focusFirstTile())
    }

    function focusFirstTile() {
        const tiles = [wifiTile, btTile, airTile, dndTile, soundTile, tpTile]
        const first = tiles.find(t => t.visible)
        if (first)
            first.forceActiveFocus()
    }

    function onOff(value) {
        return value ? UiState.tr("Включено", "On") : UiState.tr("Выключено", "Off")
    }

    title: UiState.tr("Главная", "Home")
    subtitle: UiState.tr("Быстрые переключатели, рекомендации и состояние системы.", "Quick switches, suggestions and the system status.")

    function look() {
        NetworkSettings.refresh()
        BluetoothSettings.refresh()
        InputSettings.checkTouchpad()
    }

    Component.onCompleted: look()
    onVisibleChanged: {
        if (visible)
            look()
    }

    KitSection {
        card: true
        title: UiState.tr("Быстрые настройки", "Quick settings")

        GridLayout {
            Layout.fillWidth: true
            columns: Math.max(1, Math.min(3, Math.floor((width + 8) / 208)))
            columnSpacing: 8
            rowSpacing: 8
            uniformCellWidths: true

            KitTile {
                id: wifiTile

                objectName: "homeTile_wifi"
                visible: NetworkSettings.hasWifi
                title: "Wi-Fi"
                icon: "󰖩"
                status: page.onOff(NetworkSettings.wifiEnabled)
                picked: NetworkSettings.wifiEnabled
                active: NetworkSettings.nmAvailable
                onToggled: {
                    NetworkSettings.setWifi(!NetworkSettings.wifiEnabled)
                }
            }

            KitTile {
                id: btTile

                objectName: "homeTile_bluetooth"
                visible: BluetoothSettings.available
                title: "Bluetooth"
                icon: "󰂯"
                status: page.onOff(BluetoothSettings.powered)
                picked: BluetoothSettings.powered
                active: BluetoothSettings.available
                onToggled: {
                    BluetoothSettings.setPower(!BluetoothSettings.powered)
                }
            }

            KitTile {
                id: airTile

                objectName: "homeTile_airplane"
                visible: NetworkSettings.hasWifi || BluetoothSettings.available
                title: UiState.tr("Режим полёта", "Airplane mode")
                icon: "󰀝"
                status: page.onOff(NetworkSettings.airplane)
                picked: NetworkSettings.airplane
                active: NetworkSettings.nmAvailable
                onToggled: {
                    NetworkSettings.setAirplane(!NetworkSettings.airplane)
                }
            }

            KitTile {
                id: dndTile

                objectName: "homeTile_dnd"
                title: UiState.tr("Не беспокоить", "Do not disturb")
                icon: "󰂛"
                status: page.onOff(NotificationSettings.dnd)
                picked: NotificationSettings.dnd
                onToggled: {
                    NotificationSettings.set("dnd", !NotificationSettings.dnd)
                }
            }

            KitTile {
                id: soundTile

                objectName: "homeTile_sound"
                title: UiState.tr("Звук уведомлений", "Notification sound")
                icon: "󰕾"
                status: page.onOff(NotificationSettings.soundEnabled)
                picked: NotificationSettings.soundEnabled
                onToggled: {
                    NotificationSettings.set("soundEnabled", !NotificationSettings.soundEnabled)
                }
            }

            KitTile {
                id: tpTile

                objectName: "homeTile_touchpad"
                visible: InputSettings.touchpads.length > 0
                title: UiState.tr("Тачпад и мышь", "Touchpad and mouse")
                icon: "󰍽"
                status: InputSettings.autoOff ? UiState.tr("Тачпад выключается при мыши", "Touchpad off with a mouse") : UiState.tr("Тачпад всегда включён", "Touchpad always on")
                picked: InputSettings.autoOff
                onToggled: {
                    InputSettings.set("tpAutoOff", !InputSettings.autoOff)
                }
            }
        }
    }

    KitSection {
        visible: page.suggestions.length > 0
        title: UiState.tr("Рекомендуется", "Suggested")

        Repeater {
            model: page.suggestions

            KitRow {
                id: suggestion

                required property var modelData
                required property int index

                title: suggestion.modelData.text

                KitButton {
                    objectName: "homeSuggest" + suggestion.index
                    label: UiState.tr("Включить", "Turn on")
                    primary: true
                    onClicked: suggestion.modelData.action()
                }
            }
        }
    }

    KitSection {
        card: true
        title: UiState.tr("Состояние", "Status")

        GridLayout {
            Layout.fillWidth: true
            columns: width >= 640 ? 2 : 1
            columnSpacing: 8
            rowSpacing: 8
            uniformCellWidths: true

            KitRow {
                Layout.fillHeight: true
                objectName: "homeStatusNetwork"
                interactive: true
                chevron: true
                onActivated: UiState.requestedSettingsPage = "network"
                title: UiState.tr("Сеть", "Network")
                hint: NetworkSettings.activeDevice ? NetworkSettings.activeDevice.connection + " · " + NetworkSettings.activeDevice.name : (NetworkSettings.wifiEnabled ? UiState.tr("Нет подключения", "Not connected") : UiState.tr("Wi-Fi выключен", "Wi-Fi is off"))
            }

            KitRow {
                Layout.fillHeight: true
                objectName: "homeStatusBluetooth"
                visible: BluetoothSettings.available
                interactive: true
                chevron: true
                onActivated: UiState.requestedSettingsPage = "bluetooth"
                title: "Bluetooth"
                hint: !BluetoothSettings.available ? UiState.tr("Недоступен", "Unavailable")
                    : !BluetoothSettings.powered ? UiState.tr("Выключен", "Off")
                    : page.connectedBluetooth > 0 ? UiState.tr("Подключено устройств: ", "Connected devices: ") + page.connectedBluetooth
                    : UiState.tr("Нет подключённых устройств", "No connected devices")
            }

            KitRow {
                Layout.fillHeight: true
                objectName: "homeStatusSound"
                interactive: true
                chevron: true
                onActivated: UiState.requestedSettingsPage = "sound"
                title: UiState.tr("Звук", "Sound")
                hint: !SoundSettings.defaultOutput ? UiState.tr("Нет устройства вывода", "No output device")
                    : (SoundSettings.muted(SoundSettings.defaultOutput) ? UiState.tr("Без звука", "Muted") : SoundSettings.percent(SoundSettings.defaultOutput) + "%") + " · " + SoundSettings.nodeName(SoundSettings.defaultOutput)
            }

            KitRow {
                Layout.fillHeight: true
                objectName: "homeStatusBattery"
                visible: UPower.displayDevice.isPresent && UPower.displayDevice.isLaptopBattery
                title: UiState.tr("Батарея", "Battery")
                hint: page.batteryText
            }

            KitRow {
                Layout.fillHeight: true
                objectName: "homeStatusTime"
                interactive: true
                chevron: true
                onActivated: UiState.requestedSettingsPage = "datetime"
                title: UiState.tr("Время", "Time")
                hint: TimeZone.zone + " · " + (TimeZone.ntp ? UiState.tr("время по сети", "time from the network") : UiState.tr("время вручную", "time set manually"))
            }

            KitRow {
                Layout.fillHeight: true
                objectName: "homeStatusNotifications"
                interactive: true
                chevron: true
                onActivated: UiState.requestedSettingsPage = "notifications"
                title: UiState.tr("Уведомления", "Notifications")
                hint: NotificationSettings.dnd ? UiState.tr("Не беспокоить", "Do not disturb") : UiState.tr("Показываются", "Shown")
            }
        }
    }
}
