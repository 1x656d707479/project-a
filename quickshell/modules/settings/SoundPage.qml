import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var outNode: SoundSettings.defaultOutput
    readonly property var inNode: SoundSettings.defaultInput

    title: UiState.tr("Звук", "Sound")
    subtitle: UiState.tr("Устройства вывода и ввода, громкость и громкость отдельных приложений через PipeWire.",
                         "Output and input devices, volume and the volume of single applications through PipeWire.")

    KitNote {
        visible: !SoundSettings.ready
        text: UiState.tr("PipeWire не отвечает: звуковые настройки недоступны.", "PipeWire does not answer: the sound settings are unavailable.")
        color: Theme.danger
    }

    KitNote {
        visible: SoundSettings.lastError.length > 0
        text: SoundSettings.lastError
        color: Theme.danger
    }

    KitSection {
        title: UiState.tr("Вывод", "Output")

        KitRow {
            title: UiState.tr("Устройство вывода", "Output device")
            hint: SoundSettings.nodeName(page.outNode)

            KitDropdown {
                objectName: "soundOutputDevice"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: SoundSettings.labels(SoundSettings.outputs)
                value: page.outNode ? SoundSettings.labelOf(page.outNode, SoundSettings.outputs) : ""
                placeholder: UiState.tr("Устройство вывода", "Output device")
                onPicked: (name) => SoundSettings.setDefault(SoundSettings.nodeByLabel(SoundSettings.outputs, name))
            }
        }

        KitRow {
            title: UiState.tr("Громкость", "Volume")
            active: page.outNode !== null

            KitSliderBar {
                objectName: "soundOutputVolume"
                from: 0
                to: 100
                step: 5
                suffix: "%"
                value: SoundSettings.percent(page.outNode)
                onMoved: (value) => {
                    SoundSettings.setVolume(page.outNode, value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Отключить звук", "Mute")
            active: page.outNode !== null

            KitSwitch {
                objectName: "soundOutputMute"
                checked: SoundSettings.muted(page.outNode)
                onToggled: (value) => {
                    SoundSettings.setMuted(page.outNode, value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Проверка звука", "Sound check")

            KitButton {
                objectName: "soundTest"
                label: UiState.tr("Проиграть", "Play")
                onClicked: SoundSettings.playTest()
            }
        }
    }

    KitSection {
        title: UiState.tr("Ввод", "Input")

        KitRow {
            title: UiState.tr("Устройство ввода", "Input device")
            hint: SoundSettings.nodeName(page.inNode)

            KitDropdown {
                objectName: "soundInputDevice"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: SoundSettings.labels(SoundSettings.inputs)
                value: page.inNode ? SoundSettings.labelOf(page.inNode, SoundSettings.inputs) : ""
                placeholder: UiState.tr("Устройство ввода", "Input device")
                onPicked: (name) => SoundSettings.setDefault(SoundSettings.nodeByLabel(SoundSettings.inputs, name))
            }
        }

        KitRow {
            title: UiState.tr("Громкость микрофона", "Microphone volume")
            active: page.inNode !== null

            KitSliderBar {
                objectName: "soundInputVolume"
                from: 0
                to: 100
                step: 5
                suffix: "%"
                value: SoundSettings.percent(page.inNode)
                onMoved: (value) => SoundSettings.setVolume(page.inNode, value)
            }
        }

        KitRow {
            title: UiState.tr("Отключить микрофон", "Mute the microphone")
            active: page.inNode !== null

            KitSwitch {
                objectName: "soundInputMute"
                checked: SoundSettings.muted(page.inNode)
                onToggled: (value) => SoundSettings.setMuted(page.inNode, value)
            }
        }
    }

    KitSection {
        title: UiState.tr("Приложения: воспроизведение", "Applications: playback")

        KitNote {
            visible: SoundSettings.outputApps.length === 0
            text: UiState.tr("Сейчас ни одно приложение не воспроизводит звук.", "No application is playing sound right now.")
        }

        Repeater {
            model: SoundSettings.outputApps

            KitRow {
                id: appOut

                required property var modelData
                required property int index

                title: SoundSettings.nodeName(appOut.modelData)

                KitSliderBar {
                    objectName: "soundApp" + appOut.index
                    from: 0
                    to: 100
                    step: 5
                    suffix: "%"
                    value: SoundSettings.percent(appOut.modelData)
                    onMoved: (value) => SoundSettings.setVolume(appOut.modelData, value)
                }

                KitSwitch {
                    objectName: "soundAppMute" + appOut.index
                    checked: SoundSettings.muted(appOut.modelData)
                    onToggled: (value) => SoundSettings.setMuted(appOut.modelData, value)
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Приложения: запись", "Applications: recording")
        visible: SoundSettings.inputApps.length > 0

        Repeater {
            model: SoundSettings.inputApps

            KitRow {
                id: appIn

                required property var modelData
                required property int index

                title: SoundSettings.nodeName(appIn.modelData)

                KitSliderBar {
                    objectName: "soundRecApp" + appIn.index
                    from: 0
                    to: 100
                    step: 5
                    suffix: "%"
                    value: SoundSettings.percent(appIn.modelData)
                    onMoved: (value) => SoundSettings.setVolume(appIn.modelData, value)
                }

                KitSwitch {
                    checked: SoundSettings.muted(appIn.modelData)
                    onToggled: (value) => SoundSettings.setMuted(appIn.modelData, value)
                }
            }
        }
    }

    KitNote {
        text: UiState.tr("Баланс каналов, шумоподавление и звуки событий пока не настраиваются здесь: для них нужны отдельные службы PipeWire. Переключатель справа в строке приложения глушит приложение.",
                         "Channel balance, noise suppression and event sounds are not set here yet: they need separate PipeWire services. The switch at the right of an application row mutes it.")
    }
}
