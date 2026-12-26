import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitSection {
    id: grad

    readonly property var motionLabels: ({
        none: ["Нет", "None"],
        cw: ["По часовой", "Clockwise"],
        ccw: ["Против часовой", "Counter-clockwise"],
        pingpong: ["Туда-обратно", "Back and forth"],
        shift: ["Сдвиг", "Shift"]
    })
    readonly property var sourceLabels: ({
        theme: ["Цвета темы", "Theme colors"],
        custom: ["Свои цвета", "Custom colors"]
    })

    signal colorRequested(int index)

    objectName: "gradientSection"
    title: UiState.tr("Градиент (эксперимент)", "Gradient (experimental)")
    foldable: true
    open: false

    KitNote {
        text: UiState.tr("Эксперимент: на ярких или своих цветах текст может плохо читаться, контраст не проверяется. Градиент рисуется на меню, уведомлениях, панели и окне настроек. Рамка экрана и остальные окна пока сплошные. Движение расходует энергию.", "Experimental: text can be hard to read on bright or custom colors, contrast is not checked. The gradient is drawn on menus, notifications, the bar and the settings window. The screen frame and other windows stay solid for now. Motion uses power.")
    }

    KitRow {
        title: UiState.tr("Включить градиент", "Enable gradient")

        KitSwitch {
            objectName: "gradientEnabled"
            checked: GradientStyle.enabled
            onToggled: (value) => GradientStyle.set("enabled", value)
        }
    }

    KitRow {
        title: UiState.tr("Пресет", "Preset")

        Repeater {
            model: GradientStyle.presets

            delegate: KitChip {
                id: presetChip

                required property var modelData

                objectName: "gradientPreset_" + presetChip.modelData.id
                label: UiState.tr(presetChip.modelData.ru, presetChip.modelData.en)
                picked: GradientStyle.source === "theme" && GradientStyle.stops === presetChip.modelData.stops && GradientStyle.angle === presetChip.modelData.angle && GradientStyle.mix === presetChip.modelData.mix
                onClicked: GradientStyle.applyPreset(presetChip.modelData.id)
            }
        }
    }

    KitRow {
        title: UiState.tr("Источник цветов", "Color source")
        hint: UiState.tr("Цвета обоев берутся через тему, когда включена адаптация по обоям.", "Wallpaper colors come through the theme when wallpaper adaptation is on.")

        Repeater {
            model: GradientStyle.sources

            delegate: KitChip {
                id: sourceChip

                required property string modelData

                objectName: "gradientSource_" + sourceChip.modelData
                label: UiState.tr(grad.sourceLabels[sourceChip.modelData][0], grad.sourceLabels[sourceChip.modelData][1])
                picked: GradientStyle.source === sourceChip.modelData
                onClicked: GradientStyle.set("source", sourceChip.modelData)
            }
        }
    }

    KitRow {
        title: UiState.tr("Количество цветов", "Color stops")

        Repeater {
            model: [2, 3]

            delegate: KitChip {
                id: stopsChip

                required property int modelData

                objectName: "gradientStops_" + stopsChip.modelData
                label: String(stopsChip.modelData)
                picked: GradientStyle.stops === stopsChip.modelData
                onClicked: GradientStyle.set("stops", stopsChip.modelData)
            }
        }
    }

    KitRow {
        visible: GradientStyle.source === "theme"
        title: UiState.tr("Сила подмешивания акцента", "Accent mix")

        KitSliderBar {
            objectName: "gradientMix"
            from: 0
            to: 60
            step: 5
            suffix: "%"
            value: Math.round(GradientStyle.mix * 100)
            onMoved: (value) => GradientStyle.set("mix", value / 100)
        }
    }

    Repeater {
        model: GradientStyle.stops

        delegate: KitRow {
            id: stopRow

            required property int index
            readonly property color shown: GradientStyle.stopColor(stopRow.index, Theme.panelBg)

            title: UiState.tr("Цвет ", "Color ") + (stopRow.index + 1)
            hint: GradientStyle.source === "custom" && GradientStyle.custom[stopRow.index] !== "" ? GradientStyle.custom[stopRow.index] : UiState.tr("из темы", "from the theme")

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: Theme.radius(8)
                color: stopRow.shown
                border.width: 1
                border.color: Theme.borderStrong
            }

            KitButton {
                objectName: "gradientPick_" + stopRow.index
                label: UiState.tr("Выбрать цвет", "Pick color")
                onClicked: grad.colorRequested(stopRow.index)
            }

            KitButton {
                objectName: "gradientClear_" + stopRow.index
                visible: GradientStyle.custom[stopRow.index] !== ""
                label: UiState.tr("Из темы", "Theme")
                onClicked: GradientStyle.clearColor(stopRow.index)
            }
        }
    }

    KitRow {
        title: UiState.tr("Угол", "Angle")

        KitSliderBar {
            objectName: "gradientAngle"
            from: 0
            to: 345
            step: 15
            suffix: "°"
            value: (Math.round(GradientStyle.angle / 15) * 15) % 360
            onMoved: (value) => GradientStyle.set("angle", value)
        }
    }

    KitRow {
        title: UiState.tr("Движение", "Motion")

        Repeater {
            model: GradientStyle.motions

            delegate: KitChip {
                id: motionChip

                required property string modelData

                objectName: "gradientMotion_" + motionChip.modelData
                label: UiState.tr(grad.motionLabels[motionChip.modelData][0], grad.motionLabels[motionChip.modelData][1])
                picked: GradientStyle.motion === motionChip.modelData
                onClicked: GradientStyle.set("motion", motionChip.modelData)
            }
        }
    }

    KitRow {
        visible: GradientStyle.motion !== "none"
        title: UiState.tr("Скорость", "Speed")

        KitSliderBar {
            objectName: "gradientSpeed"
            from: 5
            to: 30
            step: 5
            suffix: "°/с"
            value: GradientStyle.speed
            onMoved: (value) => GradientStyle.set("speed", value)
        }
    }

    KitRow {
        title: UiState.tr("Сбросить градиент", "Reset gradient")

        KitButton {
            objectName: "gradientReset"
            label: UiState.tr("Сбросить", "Reset")
            onClicked: GradientStyle.reset()
        }
    }
}
