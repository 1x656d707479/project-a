import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var mon: DisplaySettings.current
    readonly property var trial: DisplaySettings.trial
    readonly property var others: DisplaySettings.monitors.filter(m => m.name !== DisplaySettings.selected && !m.disabled)
    readonly property var pos: DisplaySettings.positionOf(DisplaySettings.selected)
    readonly property bool lit: mon !== null && !mon.disabled
    property string anchorName: ""
    readonly property string anchorOk: others.some(m => m.name === anchorName) ? anchorName : (others.length > 0 ? others[0].name : "")

    function rateLabel(m) {
        return (m.custom ? String(m.hz) : m.hz.toFixed(2)) + UiState.tr(" Гц", " Hz")
    }

    function currentRates() {
        return DisplaySettings.ratesAll(mon, DisplaySettings.currentResolution(mon))
    }

    function currentRate() {
        if (!mon)
            return ""
        const hit = currentRates().find(m => Math.abs(m.hz - mon.hz) < 0.05)
        return hit ? rateLabel(hit) : mon.hz.toFixed(2) + UiState.tr(" Гц", " Hz")
    }

    function resolutionLabel(res) {
        return res
    }

    function resolutionOf(label) {
        return String(label).split(" ")[0]
    }

    title: UiState.tr("Экран", "Display")
    subtitle: UiState.tr("Разрешение, частота, масштаб, поворот, расположение и яркость мониторов. После изменения режима появляется окно подтверждения: без ответа через 20 секунд всё вернётся.",
                         "Resolution, refresh rate, scale, rotation, arrangement and brightness of the monitors. After a mode change a confirmation window appears: without an answer in 20 seconds everything is restored.")

    Component.onCompleted: {
        DisplaySettings.readMonitors()
        DisplaySettings.readBrightness()
    }

    KitNote {
        objectName: "displayTrialNote"
        visible: page.trial !== null
        text: UiState.tr("Подтвердите изменение в окне посреди экрана: Enter — оставить, Esc — вернуть. Через ", "Confirm the change in the window in the middle of the screen: Enter keeps, Esc restores. In ") + DisplaySettings.countdown + UiState.tr(" с всё вернётся само.", " s everything comes back by itself.")
        color: Theme.warn
    }

    KitNote {
        visible: DisplaySettings.lastError.length > 0
        text: DisplaySettings.lastError
        color: Theme.danger
    }

    KitNote {
        visible: DisplaySettings.monitors.length === 0
        text: UiState.tr("Список мониторов недоступен: нужен Hyprland (hyprctl).", "The monitor list is unavailable: Hyprland (hyprctl) is required.")
    }

    KitSection {
        objectName: "displayLayout"
        visible: DisplaySettings.enabledMonitors.length > 1
        title: UiState.tr("Расположение мониторов", "Monitor layout")

        KitNote {
            text: UiState.tr("Перетащите монитор мышью (края прилипают к соседним, с зажатым Ctrl положение округляется до сетки в 80 пикселей) или выберите его и двигайте стрелками: 10 пикселей, с Shift 1, с Ctrl 100. Enter применяет, Esc сбрасывает. Цифры 1-9 выбирают монитор.", "Drag a monitor with the mouse (edges stick to the neighbors, with Ctrl held the position snaps to an 80 pixel grid) or select it and move it with the arrows: 10 pixels, 1 with Shift, 100 with Ctrl. Enter applies, Esc resets. Digits 1-9 select a monitor.")
        }

        DisplayArrange {
            objectName: "displayCanvas"
        }

        KitNote {
            objectName: "displayOverlapNote"
            visible: DisplaySettings.draft !== null && DisplaySettings.draftOverlaps()
            text: UiState.tr("Мониторы не должны перекрываться: такое положение применить нельзя.", "Monitors must not overlap: this position cannot be applied.")
            color: Theme.danger
        }

        KitNote {
            objectName: "displayDetachedNote"
            visible: DisplaySettings.draft !== null && !DisplaySettings.draftOverlaps() && DisplaySettings.draftDetached()
            text: UiState.tr("Монитор не касается других: курсор не сможет перейти на него.", "The monitor does not touch the others: the pointer cannot cross to it.")
            color: Theme.warn
        }

        KitRow {
            title: UiState.tr("Координаты монитора ", "Monitor coordinates ") + (page.mon ? page.mon.name : "")
            hint: UiState.tr("Положение левого верхнего угла в логических пикселях (после масштаба). Применение идёт через окно подтверждения.", "Position of the top-left corner in logical pixels (after scale). Applying goes through the confirmation window.")
            active: page.trial === null

            RowLayout {
                spacing: 8

                Text {
                    text: "X"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                KitField {
                    objectName: "displayPosX"
                    Layout.preferredWidth: 80
                    text: String(page.pos.x)
                    onEdited: (value) => {
                        if (/^-?\d{1,5}$/.test(value))
                            DisplaySettings.setDraft(DisplaySettings.selected, Number(value), page.pos.y, 0)
                    }
                    onAccepted: DisplaySettings.applyDraft()
                }

                Text {
                    text: "Y"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                KitField {
                    objectName: "displayPosY"
                    Layout.preferredWidth: 80
                    text: String(page.pos.y)
                    onEdited: (value) => {
                        if (/^-?\d{1,5}$/.test(value))
                            DisplaySettings.setDraft(DisplaySettings.selected, page.pos.x, Number(value), 0)
                    }
                    onAccepted: DisplaySettings.applyDraft()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "displayApplyPosition"
                label: UiState.tr("Применить положение", "Apply position")
                primary: true
                active: page.trial === null && DisplaySettings.draftMoved() && !DisplaySettings.draftOverlaps()
                onClicked: DisplaySettings.applyDraft()
            }

            KitButton {
                objectName: "displayResetPosition"
                label: UiState.tr("Сбросить", "Reset")
                active: DisplaySettings.hasDrafts
                onClicked: DisplaySettings.clearDraft()
            }
        }
    }

    KitSection {
        title: DisplaySettings.monitors.length > 1 ? UiState.tr("Настройки монитора ", "Monitor settings ") + (page.mon ? page.mon.name : "") : UiState.tr("Экран", "Display")
        visible: DisplaySettings.monitors.length > 0

        KitRow {
            visible: DisplaySettings.monitors.length > 1
            title: UiState.tr("Монитор", "Monitor")
            hint: page.mon ? page.mon.description : ""

            Flow {
                Layout.preferredWidth: 360
                spacing: 6

                Repeater {
                    model: DisplaySettings.monitors

                    KitChip {
                        required property var modelData
                        required property int index

                        objectName: "displayMonitor" + index
                        label: modelData.name + (modelData.disabled ? UiState.tr(" (выключен)", " (off)") : "")
                        picked: modelData.name === DisplaySettings.selected
                        onClicked: DisplaySettings.selected = modelData.name
                    }
                }
            }
        }

        KitRow {
            visible: DisplaySettings.monitors.length > 1
            title: UiState.tr("Включён", "Enabled")
            hint: UiState.tr("Последний включённый монитор выключить нельзя.", "The last enabled monitor cannot be turned off.")
            active: page.trial === null && page.mon !== null && (page.mon.disabled || DisplaySettings.enabledMonitors.length > 1)

            KitSwitch {
                objectName: "displayEnabled"
                checked: page.mon !== null && !page.mon.disabled
                onToggled: (value) => DisplaySettings.setEnabled(page.mon.name, value)
            }
        }

        KitRow {
            visible: page.lit
            title: UiState.tr("Разрешение", "Resolution")
            hint: UiState.tr("Часть режимов экран сам не объявляет: они пробуются как нестандартные. Если экран их не примет, через 20 секунд вернётся прежний режим.", "Some modes are not announced by the screen: they are tried as non-standard ones. If the screen does not accept one, the previous mode returns in 20 seconds.")

            KitDropdown {
                objectName: "displayResolution"
                Layout.preferredWidth: 220
                Layout.preferredHeight: 34
                options: DisplaySettings.resolutions(page.mon).map(r => page.resolutionLabel(r))
                value: page.resolutionLabel(DisplaySettings.currentResolution(page.mon))
                placeholder: UiState.tr("Разрешение", "Resolution")
                onPicked: (name) => {
                    if (page.trial === null)
                        DisplaySettings.setResolution(page.mon.name, page.resolutionOf(name))
                }
            }
        }

        KitRow {
            visible: page.lit
            title: UiState.tr("Частота обновления", "Refresh rate")
            hint: UiState.tr("Меньшая частота экономит заряд батареи.", "A lower rate saves battery.")

            KitDropdown {
                objectName: "displayRate"
                Layout.preferredWidth: 220
                Layout.preferredHeight: 34
                options: page.currentRates().map(m => page.rateLabel(m))
                value: page.currentRate()
                placeholder: UiState.tr("Частота", "Refresh rate")
                onPicked: (name) => {
                    const hit = page.currentRates().find(m => page.rateLabel(m) === name)
                    if (hit && page.trial === null)
                        DisplaySettings.setRate(page.mon.name, hit.mode)
                }
            }
        }

        KitRow {
            visible: page.lit
            title: UiState.tr("Масштаб", "Scale")
            hint: UiState.tr("Текущий масштаб: ", "Current scale: ") + (page.mon ? Math.round(page.mon.scale * 100) : 0) + UiState.tr("%. Если Hyprland не принимает дробный масштаб для этого разрешения, он выберет ближайший допустимый.", "%. If Hyprland does not accept a fractional scale for this resolution it picks the nearest valid one.")

            Flow {
                Layout.preferredWidth: 340
                spacing: 6

                Repeater {
                    model: DisplaySettings.scalePresets

                    KitChip {
                        required property real modelData

                        objectName: "displayScale" + Math.round(modelData * 100)
                        label: Math.round(modelData * 100) + "%"
                        picked: page.mon !== null && Math.abs(page.mon.scale - modelData) < 0.01
                        onClicked: {
                            if (page.trial === null)
                                DisplaySettings.setScale(page.mon.name, modelData)
                        }
                    }
                }
            }
        }

        KitRow {
            visible: page.lit
            title: UiState.tr("Поворот", "Rotation")

            Flow {
                Layout.preferredWidth: 340
                spacing: 6

                Repeater {
                    model: DisplaySettings.transforms

                    KitChip {
                        required property int modelData

                        objectName: "displayRotate" + modelData
                        label: [UiState.tr("Обычный", "Normal"), UiState.tr("90°", "90°"), UiState.tr("180°", "180°"), UiState.tr("270°", "270°")][modelData]
                        picked: page.mon !== null && page.mon.transform === modelData
                        onClicked: {
                            if (page.trial === null)
                                DisplaySettings.setTransform(page.mon.name, modelData)
                        }
                    }
                }
            }
        }
    }

    KitSection {
        objectName: "displayArrange"
        visible: page.lit && page.others.length > 0
        title: UiState.tr("Расположение", "Arrangement")

        KitRow {
            title: UiState.tr("Относительно монитора", "Relative to the monitor")
            hint: page.mon ? page.mon.x + ", " + page.mon.y : ""

            KitDropdown {
                Layout.preferredWidth: 220
                Layout.preferredHeight: 34
                options: page.others.map(m => m.name)
                value: page.anchorOk
                placeholder: UiState.tr("Монитор", "Monitor")
                onPicked: (name) => page.anchorName = name
            }
        }

        KitRow {
            title: UiState.tr("Поставить этот монитор", "Put this monitor")
            hint: UiState.tr("Быстрая расстановка рядом с выбранным монитором. Зеркалирование пока не сделано.", "Quick placement next to the chosen monitor. Mirroring is not done yet.")

            Flow {
                Layout.preferredWidth: 380
                spacing: 6

                Repeater {
                    model: [
                        { side: "left", label: UiState.tr("Слева", "Left") },
                        { side: "right", label: UiState.tr("Справа", "Right") },
                        { side: "above", label: UiState.tr("Над", "Above") },
                        { side: "below", label: UiState.tr("Под", "Below") }
                    ]

                    KitButton {
                        required property var modelData

                        objectName: "displayPlace_" + modelData.side
                        label: modelData.label
                        active: page.trial === null
                        onClicked: {
                            if (page.trial === null)
                                DisplaySettings.place(page.mon.name, page.anchorOk, modelData.side)
                        }
                    }
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Яркость и частота кадров", "Brightness and frame rate")

        KitRow {
            visible: DisplaySettings.brightnessKnown
            title: UiState.tr("Яркость встроенного экрана", "Built-in screen brightness")
            hint: UiState.tr("Меньше 5% не выбирается, чтобы экран не стал чёрным.", "Values below 5% are not offered, so the screen cannot go black.")

            KitSliderBar {
                objectName: "displayBrightness"
                from: 5
                to: 100
                step: 5
                suffix: "%"
                value: Math.max(5, DisplaySettings.brightness)
                onMoved: (value) => {
                    DisplaySettings.setBrightness(value)
                }
            }
        }

        KitNote {
            visible: !DisplaySettings.brightnessKnown
            text: UiState.tr("Подсветка экрана не найдена (brightnessctl): внешние мониторы яркостью не управляются.", "No screen backlight was found (brightnessctl): brightness of external monitors is not controlled here.")
        }

        KitRow {
            title: UiState.tr("Переменная частота кадров (VRR)", "Variable refresh rate (VRR)")
            hint: UiState.tr("Ночной свет здесь не настраивается: для него нужна отдельная программа (например, hyprsunset), её в системе нет.", "Night light is not set here: it needs a separate program (for example hyprsunset), which is not installed.")

            Flow {
                Layout.preferredWidth: 420
                spacing: 6

                Repeater {
                    model: [UiState.tr("Выключена", "Off"), UiState.tr("Включена", "On"), UiState.tr("Только в полноэкранном режиме", "Fullscreen only")]

                    KitChip {
                        required property string modelData
                        required property int index

                        objectName: "displayVrr" + index
                        label: modelData
                        picked: DisplaySettings.vrr === index
                        onClicked: DisplaySettings.setVrr(index)
                    }
                }
            }
        }
    }
}
