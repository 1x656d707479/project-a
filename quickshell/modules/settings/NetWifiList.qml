import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: list

    signal detailRequested()

    function describe(ap) {
        const parts = []
        if (ap.known)
            parts.push(UiState.tr("Сохранена", "Saved"))
        parts.push(ap.security.length > 0 ? ap.security : UiState.tr("Открытая", "Open"))
        parts.push(ap.signal + "%")
        return parts.join(" · ")
    }

    function pick(ap) {
        if (ap.inUse) {
            NetworkSettings.openDetail(ap.ssid, ap.uuid)
            list.detailRequested()
        } else {
            NetworkSettings.connectNetwork(ap)
        }
    }

    function openInfo(ssid, uuid) {
        NetworkSettings.openDetail(ssid, uuid)
        list.detailRequested()
    }

    Layout.fillWidth: true
    spacing: 12

    KitSection {
        title: UiState.tr("Доступные сети", "Available networks")

        KitRow {
            title: UiState.tr("Поиск сетей", "Searching")
            hint: UiState.tr("Список обновляется сам; кнопка запускает новый поиск в эфире.", "The list updates on its own; the button scans again.")

            KitButton {
                objectName: "netRescan"
                label: NetworkSettings.scanning ? UiState.tr("Поиск…", "Searching…") : UiState.tr("Найти сети", "Find networks")
                active: NetworkSettings.wifiEnabled && !NetworkSettings.scanning
                onClicked: NetworkSettings.rescan()
            }
        }

        KitNote {
            visible: NetworkSettings.wifiEnabled && NetworkSettings.accessPoints.length === 0
            text: UiState.tr("Сети не найдены.", "No networks found.")
        }

        KitNote {
            visible: !NetworkSettings.wifiEnabled
            text: UiState.tr("Wi-Fi выключен.", "Wi-Fi is off.")
        }

        Repeater {
            model: NetworkSettings.wifiEnabled ? NetworkSettings.accessPoints : []

            KitRow {
                id: ap

                required property var modelData
                required property int index

                objectName: "netAp" + ap.index
                title: NetworkSettings.signalIcon(ap.modelData.signal) + "  " + ap.modelData.ssid
                hint: list.describe(ap.modelData)
                value: ap.modelData.inUse ? UiState.tr("Подключено", "Connected") : ""
                interactive: true
                onActivated: list.pick(ap.modelData)

                KitButton {
                    objectName: "netApInfo" + ap.index
                    visible: ap.modelData.known
                    label: UiState.tr("Свойства", "Properties")
                    implicitHeight: 28
                    onClicked: list.openInfo(ap.modelData.ssid, ap.modelData.uuid)
                }
            }
        }
    }

    KitSection {
        objectName: "netSavedAway"
        visible: NetworkSettings.outOfRange.length > 0
        title: UiState.tr("Сохранённые, вне зоны", "Saved, out of range")

        Repeater {
            model: NetworkSettings.outOfRange

            KitRow {
                id: away

                required property var modelData
                required property int index

                objectName: "netAway" + away.index
                title: away.modelData.name
                value: away.modelData.autoconnect ? UiState.tr("Автоподключение", "Autoconnect") : ""
                interactive: true
                chevron: true
                onActivated: list.openInfo(away.modelData.name, away.modelData.uuid)
            }
        }
    }
}
