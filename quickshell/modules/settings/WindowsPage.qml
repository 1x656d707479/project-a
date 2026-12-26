import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var v: WindowSettings.values

    title: UiState.tr("Управление окнами", "Window Management")
    subtitle: UiState.tr("Фокус, отступы, раскладка и эффекты окон в Hyprland. Настройки применяются сразу, сохраняются и возвращаются после перезагрузки конфигурации.",
                         "Focus, gaps, layout and effects of the windows in Hyprland. Settings apply at once, are saved and come back after the configuration reloads.")

    Component.onCompleted: WindowSettings.readSystem()

    KitNote {
        visible: HyprEval.lastError.length > 0
        text: HyprEval.lastError
        color: Theme.danger
    }

    KitCard {
        title: UiState.tr("Фокус и курсор", "Focus and cursor")

        Text {
            text: UiState.tr("Какое окно получает фокус", "Which window gets the focus")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { value: 0, label: UiState.tr("По клику", "On click") },
                    { value: 1, label: UiState.tr("За курсором", "Follows the cursor") },
                    { value: 2, label: UiState.tr("За курсором, но не сразу", "Follows loosely") }
                ]

                KitChip {
                    required property var modelData

                    objectName: "winFollow" + modelData.value
                    label: modelData.label
                    picked: page.v.followMouse === modelData.value
                    onClicked: WindowSettings.set("followMouse", modelData.value)
                }
            }
        }

        KitSwitchRow {
            objectName: "winFocusActivate"
            label: UiState.tr("Переключаться на окно, которое просит внимания", "Switch to a window that asks for attention")
            checked: page.v.focusOnActivate === true
            onToggled: (value) => WindowSettings.set("focusOnActivate", value)
        }

        KitSwitchRow {
            objectName: "winCursorFocus"
            label: UiState.tr("Курсор переходит за фокусом", "The cursor follows the focus")
            hint: UiState.tr("Когда фокус меняется с клавиатуры, указатель перепрыгивает на это окно.", "When the focus changes from the keyboard the pointer jumps to that window.")
            checked: page.v.cursorFollowsFocus !== false
            onToggled: (value) => WindowSettings.set("cursorFollowsFocus", value)
        }

        KitSwitchRow {
            objectName: "winCursorWorkspace"
            label: UiState.tr("Курсор переходит на новый рабочий стол", "The cursor jumps to the new workspace")
            checked: page.v.cursorWarpWorkspace === true
            onToggled: (value) => WindowSettings.set("cursorWarpWorkspace", value)
        }

        KitSwitchRow {
            objectName: "winHideTyping"
            label: UiState.tr("Прятать курсор при наборе текста", "Hide the cursor while typing")
            checked: page.v.hideCursorTyping === true
            onToggled: (value) => WindowSettings.set("hideCursorTyping", value)
        }
    }

    KitCard {
        title: UiState.tr("Отступы, рамка, скругление", "Gaps, border, rounding")

        KitSlider {
            objectName: "winGapsIn"
            label: UiState.tr("Отступ между окнами", "Gap between windows")
            from: 0
            to: 40
            step: 1
            suffix: " px"
            value: Number(page.v.gapsIn || 0)
            onMoved: (value) => WindowSettings.set("gapsIn", value)
        }

        KitSlider {
            objectName: "winGapsOut"
            label: UiState.tr("Отступ от краёв экрана", "Gap from the screen edges")
            from: 0
            to: 80
            step: 1
            suffix: " px"
            value: Number(page.v.gapsOut || 0)
            onMoved: (value) => WindowSettings.set("gapsOut", value)
        }

        KitSlider {
            objectName: "winBorder"
            label: UiState.tr("Толщина рамки", "Border width")
            hint: UiState.tr("Цвет рамки задаётся в hyprland.lua и здесь не меняется.", "The border color is set in hyprland.lua and is not changed here.")
            from: 0
            to: 10
            step: 1
            suffix: " px"
            value: Number(page.v.borderSize || 0)
            onMoved: (value) => WindowSettings.set("borderSize", value)
        }

        KitSlider {
            objectName: "winRounding"
            label: UiState.tr("Скругление окон", "Window rounding")
            from: 0
            to: 40
            step: 1
            suffix: " px"
            value: Number(page.v.rounding || 0)
            onMoved: (value) => WindowSettings.set("rounding", value)
        }
    }

    KitCard {
        title: UiState.tr("Раскладка окон", "Window layout")

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { value: "dwindle", label: UiState.tr("Деление пополам (dwindle)", "Binary split (dwindle)") },
                    { value: "master", label: UiState.tr("Главное окно и стопка (master)", "Master and stack (master)") }
                ]

                KitChip {
                    required property var modelData

                    objectName: "winLayout_" + modelData.value
                    label: modelData.label
                    picked: page.v.layout === modelData.value
                    onClicked: WindowSettings.set("layout", modelData.value)
                }
            }
        }

        KitSwitchRow {
            objectName: "winPreserveSplit"
            visible: page.v.layout !== "master"
            label: UiState.tr("Помнить направление деления", "Remember the split direction")
            checked: page.v.preserveSplit === true
            onToggled: (value) => WindowSettings.set("preserveSplit", value)
        }

        Text {
            visible: page.v.layout !== "master"
            text: UiState.tr("Где появляется новое окно", "Where a new window appears")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Flow {
            visible: page.v.layout !== "master"
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { value: 0, label: UiState.tr("Рядом с курсором", "Near the cursor") },
                    { value: 1, label: UiState.tr("Слева или сверху", "Left or top") },
                    { value: 2, label: UiState.tr("Справа или снизу", "Right or bottom") }
                ]

                KitChip {
                    required property var modelData

                    objectName: "winSplit" + modelData.value
                    label: modelData.label
                    picked: page.v.forceSplit === modelData.value
                    onClicked: WindowSettings.set("forceSplit", modelData.value)
                }
            }
        }

        KitSlider {
            objectName: "winMfact"
            visible: page.v.layout === "master"
            label: UiState.tr("Ширина главного окна", "Width of the master window")
            from: 0.1
            to: 0.9
            step: 0.05
            scale: 100
            suffix: "%"
            value: Number(page.v.mfact || 0.55)
            onMoved: (value) => WindowSettings.set("mfact", value)
        }

        KitSwitchRow {
            objectName: "winMasterTop"
            visible: page.v.layout === "master"
            label: UiState.tr("Новое окно ставится наверх стопки", "A new window goes on top of the stack")
            checked: page.v.masterNewOnTop === true
            onToggled: (value) => WindowSettings.set("masterNewOnTop", value)
        }

        Flow {
            visible: page.v.layout === "master"
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { value: "master", label: UiState.tr("Новое окно — главное", "New window is the master") },
                    { value: "slave", label: UiState.tr("Новое окно — в стопке", "New window goes to the stack") },
                    { value: "inherit", label: UiState.tr("Как у окна рядом", "Like its neighbor") }
                ]

                KitChip {
                    required property var modelData

                    objectName: "winMasterNew_" + modelData.value
                    label: modelData.label
                    picked: page.v.masterNewStatus === modelData.value
                    onClicked: WindowSettings.set("masterNewStatus", modelData.value)
                }
            }
        }
    }

    KitCard {
        title: UiState.tr("Эффекты и перетаскивание", "Effects and dragging")

        KitSwitchRow {
            objectName: "winShadow"
            label: UiState.tr("Тени окон", "Window shadows")
            checked: page.v.shadow !== false
            onToggled: (value) => WindowSettings.set("shadow", value)
        }

        KitSlider {
            objectName: "winActiveOpacity"
            label: UiState.tr("Непрозрачность активного окна", "Opacity of the active window")
            from: 0.3
            to: 1
            step: 0.05
            scale: 100
            suffix: "%"
            value: Number(page.v.activeOpacity || 1)
            onMoved: (value) => WindowSettings.set("activeOpacity", value)
        }

        KitSlider {
            objectName: "winInactiveOpacity"
            label: UiState.tr("Непрозрачность неактивных окон", "Opacity of inactive windows")
            from: 0.3
            to: 1
            step: 0.05
            scale: 100
            suffix: "%"
            value: Number(page.v.inactiveOpacity || 1)
            onMoved: (value) => WindowSettings.set("inactiveOpacity", value)
        }

        KitSwitchRow {
            objectName: "winResizeBorder"
            label: UiState.tr("Менять размер, потянув за границу окна", "Resize by dragging the window border")
            checked: page.v.resizeOnBorder === true
            onToggled: (value) => WindowSettings.set("resizeOnBorder", value)
        }

        KitSlider {
            objectName: "winGrab"
            label: UiState.tr("Зона захвата границы", "Border grab area")
            active: page.v.resizeOnBorder === true
            from: 0
            to: 40
            step: 1
            suffix: " px"
            value: Number(page.v.grabArea || 0)
            onMoved: (value) => WindowSettings.set("grabArea", value)
        }

        KitSwitchRow {
            objectName: "winHoverIcon"
            label: UiState.tr("Менять значок курсора над границей", "Change the cursor icon over the border")
            checked: page.v.hoverIcon !== false
            onToggled: (value) => WindowSettings.set("hoverIcon", value)
        }

        KitSwitchRow {
            objectName: "winSnap"
            label: UiState.tr("Прилипание плавающих окон к краям при перетаскивании", "Snap floating windows to edges while dragging")
            checked: page.v.snapEnabled === true
            onToggled: (value) => WindowSettings.set("snapEnabled", value)
        }

        KitSlider {
            objectName: "winSnapWindow"
            label: UiState.tr("Расстояние прилипания к окнам", "Snap distance to windows")
            active: page.v.snapEnabled === true
            from: 0
            to: 40
            step: 1
            suffix: " px"
            value: Number(page.v.snapWindowGap || 0)
            onMoved: (value) => WindowSettings.set("snapWindowGap", value)
        }

        KitSlider {
            objectName: "winSnapMonitor"
            label: UiState.tr("Расстояние прилипания к краям экрана", "Snap distance to screen edges")
            active: page.v.snapEnabled === true
            from: 0
            to: 40
            step: 1
            suffix: " px"
            value: Number(page.v.snapMonitorGap || 0)
            onMoved: (value) => WindowSettings.set("snapMonitorGap", value)
        }

        KitNote {
            text: UiState.tr("Размытие фона и анимации окон выключаются на странице «Специальные возможности». Правила для отдельных окон пока не настраиваются.",
                             "Blur and window animations are turned off on the Accessibility page. Rules for single windows are not set yet.")
        }
    }

    KitCard {
        title: UiState.tr("Сброс", "Reset")

        KitButton {
            objectName: "winReset"
            label: UiState.tr("Вернуть настройки из hyprland.lua", "Restore the values of hyprland.lua")
            onClicked: WindowSettings.resetToSystem()
        }
    }
}
