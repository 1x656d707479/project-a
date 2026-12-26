import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var v: InputSettings.values

    function layoutLabel(code) {
        return InputSettings.choiceName(InputSettings.layoutChoices, code)
    }

    function onOff(value) {
        return value ? UiState.tr("вкл", "on") : UiState.tr("выкл", "off")
    }

    title: UiState.tr("Ввод", "Input")
    subtitle: UiState.tr("Мышь, тачпад и клавиатура. Настройки применяются к композитору сразу и сохраняются; после перезагрузки конфигурации Hyprland они возвращаются автоматически.",
                         "Mouse, touchpad and keyboard. Settings reach the compositor at once and are saved; they are reapplied automatically after Hyprland reloads its configuration.")

    Component.onCompleted: {
        InputSettings.readSystem()
        InputSettings.checkTouchpad()
        InputSettings.loadChoices()
    }

    KitNote {
        visible: InputSettings.lastError.length > 0
        text: InputSettings.lastError
        color: Theme.danger
    }

    KitSection {
        title: UiState.tr("Мышь", "Mouse")

        KitRow {
            title: UiState.tr("Скорость курсора", "Pointer speed")
            hint: UiState.tr("Действует на мышь и тачпад вместе (от −100% до +100%).", "Applies to the mouse and the touchpad together (−100% to +100%).")

            KitSliderBar {
                objectName: "mouseSensitivity"
                from: -1
                to: 1
                step: 0.05
                scale: 100
                suffix: "%"
                value: Number(page.v.sensitivity || 0)
                onMoved: (value) => {
                    InputSettings.set("sensitivity", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Ускорение курсора", "Pointer acceleration")

            KitChip {
                objectName: "mouseAccelAdaptive"
                label: UiState.tr("Адаптивное", "Adaptive")
                picked: page.v.accelProfile !== "flat"
                onClicked: {
                    InputSettings.set("accelProfile", "adaptive")
                }
            }

            KitChip {
                objectName: "mouseAccelFlat"
                label: UiState.tr("Без ускорения", "Flat")
                picked: page.v.accelProfile === "flat"
                onClicked: {
                    InputSettings.set("accelProfile", "flat")
                }
            }
        }

        KitRow {
            title: UiState.tr("Обратная прокрутка колеса", "Reverse wheel scrolling")

            KitSwitch {
                objectName: "mouseNatural"
                checked: page.v.naturalScroll === true
                onToggled: (value) => {
                    InputSettings.set("naturalScroll", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Левая рука: поменять кнопки местами", "Left-handed: swap the buttons")

            KitSwitch {
                objectName: "mouseLeftHanded"
                checked: page.v.leftHanded === true
                onToggled: (value) => {
                    InputSettings.set("leftHanded", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Скорость прокрутки колеса", "Wheel scroll speed")

            KitSliderBar {
                objectName: "mouseScrollFactor"
                from: 0.25
                to: 4
                step: 0.25
                decimals: 2
                suffix: "×"
                value: Number(page.v.scrollFactor || 1)
                onMoved: (value) => InputSettings.set("scrollFactor", value)
            }
        }
    }

    KitSection {
        title: UiState.tr("Тачпад", "Touchpad")

        KitRow {
            title: UiState.tr("Касание вместо нажатия", "Tap to click")
            hint: UiState.tr("Один палец — левая кнопка, два — правая, три — средняя.", "One finger is the left button, two the right, three the middle.")

            KitSwitch {
                objectName: "tpTap"
                checked: page.v.tpTapToClick === true
                onToggled: (value) => {
                    InputSettings.set("tpTapToClick", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Перетаскивание касанием", "Tap and drag")

            KitSwitch {
                objectName: "tpTapDrag"
                checked: page.v.tpTapAndDrag === true
                onToggled: (value) => InputSettings.set("tpTapAndDrag", value)
            }
        }

        KitRow {
            title: UiState.tr("Естественная прокрутка", "Natural scrolling")
            hint: UiState.tr("Содержимое движется за пальцами, как на телефоне.", "The content follows the fingers, like on a phone.")

            KitSwitch {
                objectName: "tpNatural"
                checked: page.v.tpNaturalScroll === true
                onToggled: (value) => {
                    InputSettings.set("tpNaturalScroll", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Отключать при наборе текста", "Disable while typing")

            KitSwitch {
                objectName: "tpTyping"
                checked: page.v.tpDisableWhileTyping === true
                onToggled: (value) => InputSettings.set("tpDisableWhileTyping", value)
            }
        }

        KitRow {
            title: UiState.tr("Скорость прокрутки тачпада", "Touchpad scroll speed")

            KitSliderBar {
                objectName: "tpScrollFactor"
                from: 0.25
                to: 4
                step: 0.25
                decimals: 2
                suffix: "×"
                value: Number(page.v.tpScrollFactor || 1)
                onMoved: (value) => InputSettings.set("tpScrollFactor", value)
            }
        }

        KitRow {
            title: UiState.tr("Отключать тачпад, пока подключена внешняя мышь", "Turn the touchpad off while an external mouse is connected")
            hint: UiState.tr("Оболочка следит за подключением мышей и сама включает и выключает тачпад.", "The shell watches for mice being plugged in and switches the touchpad on and off itself.")

            KitSwitch {
                objectName: "tpAutoOff"
                checked: InputSettings.autoOff
                onToggled: (value) => {
                    InputSettings.set("tpAutoOff", value)
                }
            }
        }

        KitNote {
            objectName: "tpAutoStatus"
            visible: InputSettings.touchpadChecked
            text: UiState.tr("Внешних мышей: ", "External mice: ") + InputSettings.externalMice + UiState.tr(". Тачпадов найдено: ", ". Touchpads found: ") + InputSettings.touchpads.length
                + (InputSettings.autoDisabled ? UiState.tr(". Сейчас тачпад выключен автоматически.", ". The touchpad is switched off automatically now.") : ".")
        }

        KitNote {
            objectName: "tpLegacy"
            visible: InputSettings.legacyWatcher.length > 0
            color: Theme.warn
            text: UiState.tr("Найден посторонний скрипт, который тоже включает и выключает тачпад: ", "Another script that also switches the touchpad was found: ") + InputSettings.legacyWatcher
                + UiState.tr(". Он работает независимо от этого переключателя (обычно его запускает строка autostart в hyprland.lua). Чтобы управлять тачпадом только отсюда, уберите эту строку и завершите скрипт.", ". It works independently of this switch (usually a line in the autostart of hyprland.lua starts it). To control the touchpad only from here, remove that line and stop the script.")
        }
    }

    KitSection {
        title: UiState.tr("Тачпад: дополнительно", "Touchpad: advanced")
        foldable: true
        open: false

        KitRow {
            title: UiState.tr("Удерживать перетаскивание", "Drag lock")

            KitSwitch {
                objectName: "tpDragLock"
                checked: page.v.tpDragLock === true
                onToggled: (value) => InputSettings.set("tpDragLock", value)
            }
        }

        KitRow {
            title: UiState.tr("Кнопка клика по числу пальцев", "Click button by finger count")
            hint: UiState.tr("Нажатие двумя пальцами — правая кнопка, тремя — средняя (вместо зон тачпада).", "A two-finger press is the right button, three is the middle (instead of touchpad zones).")

            KitSwitch {
                objectName: "tpClickfinger"
                checked: page.v.tpClickfinger === true
                onToggled: (value) => InputSettings.set("tpClickfinger", value)
            }
        }

        KitRow {
            title: UiState.tr("Средняя кнопка по одновременному нажатию левой и правой", "Middle button from pressing left and right together")

            KitSwitch {
                objectName: "tpMiddle"
                checked: page.v.tpMiddleEmulation === true
                onToggled: (value) => InputSettings.set("tpMiddleEmulation", value)
            }
        }
    }

    KitSection {
        title: UiState.tr("Клавиатура: раскладки", "Keyboard: layouts")

        Repeater {
            model: InputSettings.layouts

            KitRow {
                id: layoutRow

                required property string modelData
                required property int index

                title: (layoutRow.index + 1) + ".  " + page.layoutLabel(layoutRow.modelData)

                KitButton {
                    objectName: "kbUp" + layoutRow.index
                    implicitHeight: 26
                    label: "↑"
                    active: layoutRow.index > 0
                    onClicked: InputSettings.moveLayout(layoutRow.modelData, -1)
                }

                KitButton {
                    objectName: "kbDown" + layoutRow.index
                    implicitHeight: 26
                    label: "↓"
                    active: layoutRow.index < InputSettings.layouts.length - 1
                    onClicked: InputSettings.moveLayout(layoutRow.modelData, 1)
                }

                KitButton {
                    objectName: "kbRemove" + layoutRow.index
                    implicitHeight: 26
                    label: UiState.tr("Убрать", "Remove")
                    danger: true
                    active: InputSettings.layouts.length > 1
                    onClicked: InputSettings.removeLayout(layoutRow.modelData)
                }
            }
        }

        KitRow {
            title: UiState.tr("Добавить раскладку", "Add a layout")
            hint: UiState.tr("Начните вводить язык или код (de, French…). Первая раскладка в списке используется по умолчанию; варианты (например, dvorak) здесь не выбираются.", "Start typing a language or code (de, French…). The first layout of the list is the default one; variants (for example dvorak) are not chosen here.")

            KitDropdown {
                objectName: "kbAdd"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: InputSettings.layoutChoices.map(c => c.code + " — " + c.name)
                value: ""
                placeholder: UiState.tr("Язык или код", "Language or code")
                onPicked: (name) => InputSettings.addLayout(name.split(" — ")[0])
            }
        }

        KitNote {
            visible: InputSettings.layoutChoices.length === 0
            text: UiState.tr("Список раскладок недоступен: не найден файл правил xkb (xkeyboard-config).", "The layout list is unavailable: the xkb rules file (xkeyboard-config) was not found.")
        }
    }

    KitSection {
        title: UiState.tr("Клавиатура: переключение раскладки", "Keyboard: layout switching")

        KitRow {
            title: UiState.tr("Сочетание клавиш", "Key combination")
            hint: (InputSettings.switchKind === "bind" ? UiState.tr("Привязка Hyprland. ", "Hyprland bind. ") : (InputSettings.switchKind === "xkb" ? UiState.tr("Уровень xkb. ", "xkb level. ") : ""))
                + UiState.tr("Нажмите на поле, затем клавиши: Alt+Shift, Ctrl+Shift, Super+Пробел, Ctrl+Alt+L…", "Click the field, then press the keys: Alt+Shift, Ctrl+Shift, Super+Space, Ctrl+Alt+L…")

            KitKeyCapture {
                id: switchCapture

                objectName: "kbSwitchCapture"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                text: InputSettings.switchLabel
                placeholder: UiState.tr("Нажмите сочетание…  Esc — отмена", "Press the combination…  Esc cancels")
                onCaptured: (codes, label) => InputSettings.setSwitchFromKeys(codes, label)
                onCleared: InputSettings.clearSwitch()
            }
        }

        KitNote {
            text: UiState.tr("Сочетание из одних Alt, Ctrl, Shift, Super, Caps Lock и подобных клавиш работает на уровне раскладки xkb; сочетание с обычной клавишей становится привязкой Hyprland, которую оболочка создаёт сама и создаёт заново после перезагрузки конфигурации.",
                             "A combination of only Alt, Ctrl, Shift, Super, Caps Lock and similar keys works at the xkb layout level; a combination with an ordinary key becomes a Hyprland bind that the shell creates itself and creates again after the configuration reloads.")
        }

        KitNote {
            visible: InputSettings.bindError.length > 0
            objectName: "kbBindError"
            text: InputSettings.bindError
            color: Theme.danger
        }

        KitRow {
            title: UiState.tr("Действия", "Actions")

            KitButton {
                objectName: "kbSwitchClear"
                label: UiState.tr("Убрать сочетание", "Remove the combination")
                active: InputSettings.switchLabel.length > 0
                onClicked: InputSettings.clearSwitch()
            }

            KitButton {
                objectName: "kbSwitchNow"
                label: UiState.tr("Переключить сейчас", "Switch now")
                onClicked: InputSettings.switchLayoutNow()
            }
        }
    }

    KitSection {
        title: UiState.tr("Клавиатура: повтор клавиш", "Keyboard: key repeat")

        KitRow {
            title: UiState.tr("Задержка перед повтором", "Delay before repeat")

            KitSliderBar {
                objectName: "kbDelay"
                from: 150
                to: 1000
                step: 50
                suffix: UiState.tr(" мс", " ms")
                value: Number(page.v.repeatDelay || 600)
                onMoved: (value) => InputSettings.set("repeatDelay", value)
            }
        }

        KitRow {
            title: UiState.tr("Скорость повтора", "Repeat rate")

            KitSliderBar {
                objectName: "kbRate"
                from: 5
                to: 80
                step: 5
                suffix: UiState.tr(" в секунду", " per second")
                value: Number(page.v.repeatRate || 25)
                onMoved: (value) => InputSettings.set("repeatRate", value)
            }
        }

        KitRow {
            title: UiState.tr("Включать NumLock при запуске", "Turn NumLock on at startup")

            KitSwitch {
                objectName: "kbNumlock"
                checked: page.v.numlock === true
                onToggled: (value) => InputSettings.set("numlock", value)
            }
        }
    }

    KitSection {
        title: UiState.tr("Сброс", "Reset")

        KitRow {
            title: UiState.tr("Вернуть настройки системы", "Restore the system values")
            hint: UiState.tr("Сохранённые здесь настройки удаляются, конфигурация Hyprland перечитывается.", "The settings saved here are removed and the Hyprland configuration is reloaded.")

            KitButton {
                objectName: "inputReset"
                label: UiState.tr("Вернуть", "Restore")
                onClicked: InputSettings.resetToSystem()
            }
        }
    }
}
