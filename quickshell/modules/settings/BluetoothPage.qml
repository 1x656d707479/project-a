import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    function status(device) {
        const parts = [device.connected ? UiState.tr("Подключено", "Connected") : UiState.tr("Не подключено", "Not connected")]
        if (device.battery >= 0)
            parts.push(UiState.tr("заряд ", "battery ") + device.battery + "%")
        if (!device.trusted)
            parts.push(UiState.tr("не доверенное", "not trusted"))
        return parts.join(" · ")
    }

    title: UiState.tr("Bluetooth", "Bluetooth")
    subtitle: UiState.tr("Включение адаптера, поиск, подключение и забывание устройств через BlueZ (bluetoothctl).",
                         "Adapter power, search, connecting and forgetting devices through BlueZ (bluetoothctl).")

    Component.onCompleted: BluetoothSettings.watching = visible
    onVisibleChanged: BluetoothSettings.watching = visible
    Component.onDestruction: BluetoothSettings.watching = false

    KitNote {
        visible: BluetoothSettings.checked && !BluetoothSettings.available
        text: UiState.tr("Bluetooth-адаптер не найден или служба bluetooth.service не запущена.", "No Bluetooth adapter was found or the bluetooth.service is not running.")
        color: Theme.danger
    }

    KitNote {
        visible: BluetoothSettings.lastError.length > 0
        objectName: "btError"
        text: BluetoothSettings.lastError
        color: Theme.danger
    }

    KitSection {
        visible: BluetoothSettings.available
        title: UiState.tr("Адаптер", "Adapter")

        KitRow {
            title: UiState.tr("Bluetooth", "Bluetooth")
            hint: BluetoothSettings.alias

            KitSwitch {
                objectName: "btPower"
                checked: BluetoothSettings.powered
                onToggled: (value) => BluetoothSettings.setPower(value)
            }
        }

        KitRow {
            title: UiState.tr("Виден другим устройствам", "Visible to other devices")
            active: BluetoothSettings.powered

            KitSwitch {
                objectName: "btDiscoverable"
                checked: BluetoothSettings.discoverable
                onToggled: (value) => BluetoothSettings.setDiscoverable(value)
            }
        }

        KitRow {
            title: UiState.tr("Разрешить сопряжение", "Allow pairing")
            active: BluetoothSettings.powered

            KitSwitch {
                objectName: "btPairable"
                checked: BluetoothSettings.pairable
                onToggled: (value) => BluetoothSettings.setPairable(value)
            }
        }
    }

    KitSection {
        visible: BluetoothSettings.available
        title: UiState.tr("Сопряжённые устройства", "Paired devices")

        KitNote {
            visible: BluetoothSettings.pairedDevices.length === 0
            text: UiState.tr("Сопряжённых устройств нет.", "There are no paired devices.")
        }

        Repeater {
            model: BluetoothSettings.pairedDevices

            KitRow {
                id: device

                required property var modelData
                required property int index

                objectName: "btToggle" + device.index
                title: BluetoothSettings.icon(device.modelData) + "  " + device.modelData.name
                hint: page.status(device.modelData) + UiState.tr(" · нажмите, чтобы ", " · press to ") + (device.modelData.connected ? UiState.tr("отключить", "disconnect") : UiState.tr("подключить", "connect"))
                active: BluetoothSettings.powered
                interactive: true
                onActivated: BluetoothSettings.act(device.modelData.connected ? "disconnect" : "connect", device.modelData.mac)

                KitButton {
                    objectName: "btForget" + device.index
                    label: UiState.tr("Забыть", "Forget")
                    danger: true
                    implicitHeight: 28
                    onClicked: BluetoothSettings.act("remove", device.modelData.mac)
                }
            }
        }
    }

    KitSection {
        visible: BluetoothSettings.available
        title: UiState.tr("Поиск устройств", "Find devices")

        KitRow {
            title: UiState.tr("Искать устройства", "Search for devices")
            hint: BluetoothSettings.scanning ? UiState.tr("Идёт поиск, около 10 секунд…", "Searching, about 10 seconds…") : UiState.tr("Включите режим сопряжения на устройстве, затем нажмите кнопку.", "Put the device in pairing mode, then press the button.")
            active: BluetoothSettings.powered && !BluetoothSettings.scanning

            KitButton {
                objectName: "btScan"
                label: BluetoothSettings.scanning ? UiState.tr("Поиск…", "Searching…") : UiState.tr("Найти", "Search")
                primary: true
                onClicked: BluetoothSettings.scan()
            }
        }

        Repeater {
            model: BluetoothSettings.nearbyDevices

            KitRow {
                id: near

                required property var modelData
                required property int index

                objectName: "btPair" + near.index
                title: BluetoothSettings.icon(near.modelData) + "  " + (BluetoothSettings.unnamed(near.modelData) ? UiState.tr("Получение имени устройства…", "Getting the device name…") : near.modelData.name)
                interactive: true
                onActivated: BluetoothSettings.pairAndConnect(near.modelData.mac)
            }
        }

        KitNote {
            visible: BluetoothSettings.searched && BluetoothSettings.nearbyDevices.length === 0 && !BluetoothSettings.scanning
            text: UiState.tr("Устройства не найдены.", "No devices found.")
        }
    }
}
