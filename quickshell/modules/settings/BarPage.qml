import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitPage {
    id: page

    readonly property var styleLabels: ({
        "groups": UiState.tr("Три группы с фоном", "Groups with a background"),
        "one": UiState.tr("Одна общая группа", "One shared group"),
        "flat": UiState.tr("Без фона", "No background")
    })
    readonly property var powerLabels: ({
        "left": UiState.tr("Слева, со списком", "On the left, with a list"),
        "right": UiState.tr("Справа", "On the right"),
        "none": UiState.tr("Нет", "None")
    })
    readonly property var heightLabels: ({
        "32": "32 px",
        "36": "36 px",
        "40": "40 px",
        "44": "44 px",
        "48": "48 px",
        "custom": UiState.tr("Своё значение", "Custom value")
    })
    property bool customOpen: false
    readonly property bool isPreset: BarSettings.heightPresets.indexOf(BarSettings.barHeight) >= 0

    function applyHeight(text) {
        const n = parseInt(String(text).trim(), 10)
        if (isFinite(n))
            BarSettings.setBarHeight(n)
        heightField.text = String(BarSettings.barHeight)
    }

    title: UiState.tr("Панель", "Bar")
    subtitle: UiState.tr("Высота панели, оформление правой части и кнопка питания. Размеры считаются в логических пикселях: масштаб монитора задаёт Hyprland.",
                         "Bar height, the look of the right side and the power button. Sizes are in logical pixels: the monitor scale is set by Hyprland.")

    KitSection {
        title: UiState.tr("Размер", "Size")

        KitRow {
            title: UiState.tr("Высота панели", "Bar height")
            hint: UiState.tr("Готовые значения или своё число от 28 до 96.", "A preset or your own number from 28 to 96.")

            KitDropdown {
                objectName: "barHeightPreset"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: ["32", "36", "40", "44", "48", "custom"]
                labels: page.heightLabels
                value: page.isPreset && !page.customOpen ? String(BarSettings.barHeight) : "custom"
                onPicked: (name) => {
                    if (name === "custom") {
                        page.customOpen = true
                        Qt.callLater(() => heightField.forceActiveFocus())
                    } else {
                        page.customOpen = false
                        BarSettings.setBarHeight(Number(name))
                    }
                }
            }
        }

        KitRow {
            objectName: "barHeightCustomRow"
            visible: !page.isPreset || page.customOpen
            title: UiState.tr("Своё значение высоты", "Custom height")
            hint: UiState.tr("Введите число и нажмите Enter.", "Type a number and press Enter.")

            KitField {
                id: heightField

                objectName: "barHeightField"
                Layout.preferredWidth: 120
                Layout.preferredHeight: 34
                text: String(BarSettings.barHeight)
                onAccepted: page.applyHeight(text)
            }
        }
    }

    KitSection {
        title: UiState.tr("Оформление", "Look")

        KitRow {
            title: UiState.tr("Правая часть панели", "Right side of the bar")
            hint: UiState.tr("Как выделены дата, время, буфер обмена, настройки и уведомления.", "How the date, time, clipboard, settings and notifications are set apart.")

            KitDropdown {
                objectName: "barRightStyle"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: BarSettings.rightStyles
                labels: page.styleLabels
                value: BarSettings.rightStyle
                onPicked: (name) => BarSettings.setRightStyle(name)
            }
        }

        KitRow {
            title: UiState.tr("Кнопка питания", "Power button")
            hint: UiState.tr("Открывает список: заблокировать, сон, выйти, перезагрузить, выключить.", "Opens a list: lock, sleep, log out, restart, shut down.")

            KitDropdown {
                objectName: "barPowerPosition"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: BarSettings.powerPositions
                labels: page.powerLabels
                value: BarSettings.powerPosition
                onPicked: (name) => BarSettings.setPowerPosition(name)
            }
        }
    }
}
