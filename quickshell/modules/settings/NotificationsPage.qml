import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var modeNames: [UiState.tr("Обычное", "Normal"), UiState.tr("Без всплывающих окон", "No popups"), UiState.tr("Важное", "Important"), UiState.tr("Блокировать", "Block")]
    readonly property var positionLabels: ({
        "top-right": UiState.tr("Справа сверху", "Top right"),
        "top-left": UiState.tr("Слева сверху", "Top left"),
        "bottom-right": UiState.tr("Справа снизу", "Bottom right"),
        "bottom-left": UiState.tr("Слева снизу", "Bottom left")
    })

    readonly property var osdLabels: ({
        "top": UiState.tr("Сверху", "From the top"),
        "bottom": UiState.tr("Снизу", "From the bottom"),
        "left": UiState.tr("Слева", "From the left"),
        "right": UiState.tr("Справа", "From the right")
    })

    title: UiState.tr("Уведомления", "Notifications")
    subtitle: UiState.tr("Всплывающие окна, режим «Не беспокоить», звук и правила для приложений. Список принятых уведомлений остаётся в центре уведомлений на панели.",
                         "Popup windows, Do not disturb, sound and rules for applications. The list of received notifications stays in the notification center of the bar.")

    Component.onCompleted: NotificationSettings.loadSounds()

    KitSection {
        title: UiState.tr("Всплывающие окна", "Popups")

        KitRow {
            title: UiState.tr("Показывать всплывающие уведомления", "Show popup notifications")
            hint: UiState.tr("Если выключить, уведомления всё равно попадают в центр уведомлений.", "When it is off, notifications still go to the notification center.")

            KitSwitch {
                objectName: "notifPopups"
                checked: NotificationSettings.popupsEnabled
                onToggled: (value) => {
                    NotificationSettings.set("popupsEnabled", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Время показа", "Display time")

            KitSliderBar {
                objectName: "notifDuration"
                from: 2
                to: 30
                step: 0.5
                decimals: 1
                suffix: UiState.tr(" с", " s")
                value: NotificationSettings.duration
                onMoved: (value) => {
                    NotificationSettings.set("duration", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Положение на экране", "Position on the screen")

            Flow {
                Layout.preferredWidth: 340
                spacing: 6

                Repeater {
                    model: NotificationSettings.positions

                    KitChip {
                        required property string modelData

                        objectName: "notifPos_" + modelData
                        label: page.positionLabels[modelData]
                        picked: NotificationSettings.position === modelData
                        onClicked: NotificationSettings.set("position", modelData)
                    }
                }
            }
        }

        KitRow {
            title: UiState.tr("Сжимать при количестве окон", "Compress at this many popups")
            hint: UiState.tr("0 — сжимать только когда окна перестают помещаться на экране.", "0 compresses only when the popups no longer fit on the screen.")

            KitSliderBar {
                objectName: "notifCollapseAt"
                from: 0
                to: 12
                step: 1
                value: NotificationSettings.collapseAt
                onMoved: (value) => {
                    NotificationSettings.set("collapseAt", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Пробное уведомление", "Test notification")

            KitButton {
                objectName: "notifTest"
                label: UiState.tr("Показать", "Show")
                onClicked: NotificationSettings.sendTest()
            }
        }
    }

    KitSection {
        title: UiState.tr("Не беспокоить и концентрация", "Do not disturb and focus")

        KitRow {
            title: UiState.tr("Не беспокоить", "Do not disturb")
            hint: NotificationSettings.dndActive ? UiState.tr("Сейчас включено. Всплывающих окон нет, уведомления копятся в центре.", "On now. No popups; notifications gather in the notification center.") : (NotificationSettings.focusSuppressed ? UiState.tr("Сейчас идёт концентрация.", "Focus mode is running now.") : UiState.tr("Всплывающих окон нет, уведомления копятся в центре.", "No popups; notifications gather in the notification center."))

            KitSwitch {
                objectName: "notifDnd"
                checked: NotificationSettings.dnd
                onToggled: (value) => {
                    NotificationSettings.set("dnd", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Включать по расписанию", "Turn on by a schedule")

            KitSwitch {
                objectName: "notifSchedule"
                checked: NotificationSettings.scheduleEnabled
                onToggled: (value) => NotificationSettings.set("scheduleEnabled", value)
            }
        }

        KitRow {
            title: UiState.tr("Расписание", "Schedule")
            active: NotificationSettings.scheduleEnabled

            Text {
                text: UiState.tr("С", "From")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            KitDropdown {
                objectName: "notifFrom"
                Layout.preferredWidth: 110
                Layout.preferredHeight: 34
                options: NotificationSettings.timeChoices
                value: NotificationSettings.scheduleFrom
                maxRows: 6
                onPicked: (name) => NotificationSettings.set("scheduleFrom", name)
            }

            Text {
                text: UiState.tr("до", "to")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            KitDropdown {
                objectName: "notifTo"
                Layout.preferredWidth: 110
                Layout.preferredHeight: 34
                options: NotificationSettings.timeChoices
                value: NotificationSettings.scheduleTo
                maxRows: 6
                onPicked: (name) => NotificationSettings.set("scheduleTo", name)
            }
        }

        KitRow {
            title: UiState.tr("Подавлять во время концентрации", "Suppress during focus mode")
            hint: UiState.tr("Режим концентрации запускается в таймере на панели.", "Focus mode is started in the timer on the bar.")

            KitSwitch {
                objectName: "notifFocus"
                checked: NotificationSettings.suppressInFocus
                onToggled: (value) => NotificationSettings.set("suppressInFocus", value)
            }
        }

        KitRow {
            title: UiState.tr("Срочные уведомления показывать всегда", "Always show urgent notifications")
            hint: UiState.tr("Срочные — те, что приложение само пометило как критичные.", "Urgent ones are those the application marked as critical.")

            KitSwitch {
                objectName: "notifCritical"
                checked: NotificationSettings.criticalBypass
                onToggled: (value) => NotificationSettings.set("criticalBypass", value)
            }
        }
    }

    KitSection {
        title: UiState.tr("Звук", "Sound")

        KitRow {
            title: UiState.tr("Звук при новом уведомлении", "Sound for a new notification")
            hint: UiState.tr("Играет вместе со всплывающим окном; без окна (Не беспокоить, правила) звука тоже нет.", "It plays together with the popup; without a popup (Do not disturb, rules) there is no sound either.")

            KitSwitch {
                objectName: "notifSound"
                checked: NotificationSettings.soundEnabled
                onToggled: (value) => {
                    NotificationSettings.set("soundEnabled", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Файл звука", "Sound file")

            KitDropdown {
                objectName: "notifSoundFile"
                Layout.preferredWidth: 220
                Layout.preferredHeight: 34
                options: NotificationSettings.soundChoices.map(c => c.name)
                value: NotificationSettings.soundName(NotificationSettings.soundPath)
                placeholder: UiState.tr("Звук", "Sound")
                onPicked: (name) => {
                    const hit = NotificationSettings.soundChoices.find(c => c.name === name)
                    if (hit)
                        NotificationSettings.set("soundFile", hit.path)
                }
            }
        }

        KitRow {
            title: UiState.tr("Громкость", "Volume")

            KitSliderBar {
                objectName: "notifVolume"
                from: 0
                to: 100
                step: 5
                suffix: "%"
                value: NotificationSettings.soundVolume
                onMoved: (value) => {
                    NotificationSettings.set("soundVolume", value)
                }
            }
        }

        KitRow {
            title: UiState.tr("Проверка звука", "Sound check")

            KitButton {
                objectName: "notifSoundTest"
                label: UiState.tr("Проиграть", "Play")
                onClicked: NotificationSettings.playSound()
            }
        }
    }

    KitSection {
        title: UiState.tr("Индикатор громкости и яркости", "Volume and brightness indicator")

        KitRow {
            title: UiState.tr("Показывать индикатор", "Show the indicator")
            hint: UiState.tr("Появляется, когда громкость или яркость меняются клавишами; из окон шелла и настроек не появляется.", "It appears when volume or brightness is changed with keys; it does not appear for changes made in the shell windows or settings.")

            KitSwitch {
                objectName: "osdEnabled"
                checked: OsdState.enabled
                onToggled: (value) => OsdState.set("enabled", value)
            }
        }

        KitRow {
            title: UiState.tr("Откуда появляется", "Appears from")
            active: OsdState.enabled

            Flow {
                Layout.preferredWidth: 340
                spacing: 6

                Repeater {
                    model: OsdState.directions

                    KitChip {
                        required property string modelData

                        objectName: "osdDir_" + modelData
                        label: page.osdLabels[modelData]
                        picked: OsdState.direction === modelData
                        onClicked: OsdState.set("direction", modelData)
                    }
                }
            }
        }

        KitRow {
            title: UiState.tr("Время показа индикатора", "Indicator display time")
            active: OsdState.enabled

            KitSliderBar {
                objectName: "osdDuration"
                from: 1
                to: 5
                step: 0.5
                decimals: 1
                suffix: UiState.tr(" с", " s")
                value: OsdState.duration
                onMoved: (value) => OsdState.set("duration", value)
            }
        }

        KitRow {
            title: UiState.tr("Проверка индикатора", "Indicator check")
            active: OsdState.enabled

            KitButton {
                objectName: "osdTest"
                label: UiState.tr("Показать", "Show")
                onClicked: OsdState.show("volume", SoundSettings.percent(SoundSettings.defaultOutput), SoundSettings.muted(SoundSettings.defaultOutput))
            }
        }
    }

    KitSection {
        title: UiState.tr("Правила для приложений", "Rules for applications")

        KitNote {
            text: UiState.tr("«Без всплывающих окон» — уведомления только в центре. «Важное» — показывать даже при «Не беспокоить» и концентрации. «Блокировать» — сразу выбрасывать. «Скрывать текст» прячет тело уведомления в окне и в центре. Приложение появляется в списке после первого уведомления.",
                             "No popups: notifications only in the center. Important: show even during Do not disturb and focus. Block: throw away at once. Hide the text hides the body of the notification in the popup and in the center. An application appears in the list after its first notification.")
        }

        KitNote {
            visible: NotificationSettings.apps.length === 0
            text: UiState.tr("Пока ни одно приложение не присылало уведомлений.", "No application has sent a notification yet.")
        }

        Repeater {
            model: NotificationSettings.apps

            KitRow {
                id: appRow

                required property string modelData
                required property int index
                readonly property var rule: NotificationSettings.ruleFor(modelData)

                title: appRow.modelData

                KitDropdown {
                    objectName: "notifRule" + appRow.index
                    Layout.preferredWidth: 190
                    Layout.preferredHeight: 34
                    options: page.modeNames
                    value: page.modeNames[Math.max(0, NotificationSettings.modes.indexOf(appRow.rule.mode))]
                    onPicked: (name) => NotificationSettings.setRule(appRow.modelData, NotificationSettings.modes[page.modeNames.indexOf(name)], appRow.rule.hideBody)
                }

                KitChip {
                    objectName: "notifHide" + appRow.index
                    height: 26
                    label: UiState.tr("Скрывать текст", "Hide the text")
                    picked: appRow.rule.hideBody === true
                    onClicked: NotificationSettings.setRule(appRow.modelData, appRow.rule.mode, !appRow.rule.hideBody)
                }

                KitButton {
                    objectName: "notifForget" + appRow.index
                    implicitHeight: 26
                    label: UiState.tr("Забыть", "Forget")
                    onClicked: NotificationSettings.forgetApp(appRow.modelData)
                }
            }
        }
    }
}
