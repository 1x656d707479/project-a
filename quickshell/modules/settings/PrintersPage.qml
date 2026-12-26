import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    title: UiState.tr("Принтеры", "Printers")
    subtitle: UiState.tr("Принтеры и очередь печати через CUPS.", "Printers and the print queue through CUPS.")

    Component.onCompleted: PrinterSettings.watching = visible
    onVisibleChanged: PrinterSettings.watching = visible
    Component.onDestruction: PrinterSettings.watching = false

    KitNote {
        objectName: "printerError"
        visible: PrinterSettings.lastError.length > 0
        text: PrinterSettings.lastError
        color: Theme.danger
    }

    KitCard {
        objectName: "printerNoCups"
        visible: PrinterSettings.checked && !PrinterSettings.cupsInstalled
        title: UiState.tr("CUPS не установлен", "CUPS is not installed")

        KitNote {
            text: UiState.tr("Для печати нужна система печати CUPS. Установите её в терминале: sudo pacman -S cups, затем включите службу кнопкой ниже или командой sudo systemctl enable --now cups.socket. Для принтеров с поиском в сети пригодятся также cups-browsed и avahi.",
                             "Printing needs the CUPS print system. Install it in a terminal: sudo pacman -S cups, then switch the service on with the button below or with sudo systemctl enable --now cups.socket. Network printers also need cups-browsed and avahi.")
        }
    }

    KitCard {
        objectName: "printerService"
        visible: PrinterSettings.checked && PrinterSettings.cupsInstalled && !PrinterSettings.schedulerRunning
        title: UiState.tr("Служба печати не запущена", "The print service is not running")

        KitButton {
            objectName: "printerStart"
            label: UiState.tr("Запустить CUPS", "Start CUPS")
            primary: true
            onClicked: PrinterSettings.startService()
        }

        KitNote {
            text: UiState.tr("Запуск требует авторизации (polkit).", "Starting needs authorization (polkit).")
        }
    }

    KitCard {
        visible: PrinterSettings.schedulerRunning
        title: UiState.tr("Принтеры", "Printers")
        hint: String(PrinterSettings.printers.length)

        KitNote {
            visible: PrinterSettings.printers.length === 0
            text: UiState.tr("Принтеры не настроены. Добавьте принтер в веб-интерфейсе CUPS (http://localhost:631/admin) или программой system-config-printer.", "No printers are set up. Add one in the CUPS web interface (http://localhost:631/admin) or with system-config-printer.")
        }

        Repeater {
            model: PrinterSettings.printers

            ColumnLayout {
                id: pr

                required property var modelData
                required property int index

                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰐪"
                        color: pr.modelData.state === "disabled" ? Theme.dim : Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconSize
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: pr.modelData.name + (pr.modelData.isDefault ? "  ·  " + UiState.tr("по умолчанию", "default") : "")
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: [UiState.tr("готов", "idle"), UiState.tr("печатает", "printing"), UiState.tr("отключён", "disabled")][["idle", "printing", "disabled"].indexOf(pr.modelData.state)] + (pr.modelData.uri.length > 0 ? "  ·  " + pr.modelData.uri : "")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                        }
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    KitButton {
                        objectName: "printerDefault" + pr.index
                        implicitHeight: 26
                        label: UiState.tr("По умолчанию", "Make default")
                        active: !pr.modelData.isDefault
                        onClicked: PrinterSettings.act("default", pr.modelData.name)
                    }

                    KitButton {
                        objectName: "printerTest" + pr.index
                        implicitHeight: 26
                        label: UiState.tr("Пробная страница", "Test page")
                        active: pr.modelData.state !== "disabled"
                        onClicked: PrinterSettings.act("test", pr.modelData.name)
                    }

                    KitButton {
                        objectName: "printerToggle" + pr.index
                        implicitHeight: 26
                        label: pr.modelData.state === "disabled" ? UiState.tr("Включить", "Enable") : UiState.tr("Отключить", "Disable")
                        onClicked: PrinterSettings.act(pr.modelData.state === "disabled" ? "enable" : "disable", pr.modelData.name)
                    }

                    KitButton {
                        objectName: "printerRemove" + pr.index
                        implicitHeight: 26
                        label: UiState.tr("Удалить", "Remove")
                        danger: true
                        onClicked: PrinterSettings.act("remove", pr.modelData.name)
                    }
                }
            }
        }
    }

    KitCard {
        visible: PrinterSettings.schedulerRunning
        title: UiState.tr("Очередь печати", "Print queue")
        hint: String(PrinterSettings.jobs.length)

        KitNote {
            visible: PrinterSettings.jobs.length === 0
            text: UiState.tr("Очередь пуста.", "The queue is empty.")
        }

        Repeater {
            model: PrinterSettings.jobs

            RowLayout {
                id: job

                required property var modelData
                required property int index

                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: job.modelData.id + "  ·  " + job.modelData.user + "  ·  " + job.modelData.size + " B"
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                KitButton {
                    objectName: "printerCancel" + job.index
                    implicitHeight: 26
                    label: UiState.tr("Отменить", "Cancel")
                    danger: true
                    onClicked: PrinterSettings.act("cancel", job.modelData.id)
                }
            }
        }
    }
}
