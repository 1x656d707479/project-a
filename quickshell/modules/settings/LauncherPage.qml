import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../launcher"
import "../launcher/providers"

KitPage {
    id: page

    readonly property var sensitivityLabels: ({
        "low": UiState.tr("Низкая: только точные совпадения", "Low: exact matches only"),
        "medium": UiState.tr("Средняя", "Medium"),
        "high": UiState.tr("Высокая: допускает пропуски букв", "High: allows skipped letters")
    })
    readonly property var delayLabels: ({
        "0": UiState.tr("Сразу", "Immediately"),
        "30": UiState.tr("Через 30 секунд", "After 30 seconds"),
        "90": UiState.tr("Через 90 секунд", "After 90 seconds"),
        "300": UiState.tr("Через 5 минут", "After 5 minutes"),
        "-1": UiState.tr("Никогда", "Never")
    })
    readonly property var navigationLabels: ({
        "all": UiState.tr("Все сочетания", "All bindings"),
        "arrows": UiState.tr("Только стрелки и Tab", "Arrows and Tab only"),
        "emacs": UiState.tr("Emacs: Ctrl+N и Ctrl+P", "Emacs: Ctrl+N and Ctrl+P"),
        "vim": UiState.tr("Vim: Ctrl+J, Alt+J и Alt+K", "Vim: Ctrl+J, Alt+J and Alt+K")
    })
    readonly property var pasteLabels: ({
        "paste": UiState.tr("Вставлять в окно", "Paste into the window"),
        "copy": UiState.tr("Только копировать", "Copy only")
    })

    readonly property var retentionLabels: ({
        "day": UiState.tr("День", "One day"),
        "week": UiState.tr("Неделя", "One week"),
        "month": UiState.tr("Месяц", "One month"),
        "quarter": UiState.tr("Три месяца", "Three months"),
        "forever": UiState.tr("Без ограничения", "Unlimited")
    })

    readonly property var gapLabels: ({
        "0": UiState.tr("Без отступов", "No gap"),
        "4": "4 px",
        "8": "8 px",
        "16": "16 px",
        "24": "24 px"
    })
    readonly property var cycleLabels: ({
        "off": UiState.tr("Выключен", "Off"),
        "on": UiState.tr("Половина, треть, две трети", "Half, third, two thirds")
    })

    readonly property var fileSearchLabels: ({
        "on": UiState.tr("Искать файлы в домашней папке", "Search files in the home folder"),
        "off": UiState.tr("Не искать файлы", "Do not search files")
    })

    title: UiState.tr("Лаунчер", "Launcher")
    subtitle: UiState.tr("Поиск, возврат к корню и клавиши навигации. Команды, которые вы отключили или которым задали псевдоним, можно вернуть здесь.",
                         "Search, returning to the root and navigation keys. Commands you disabled or gave an alias can be restored here.")

    KitSection {
        title: UiState.tr("Поиск", "Search")

        KitRow {
            title: UiState.tr("Чувствительность поиска", "Search sensitivity")
            hint: UiState.tr("Насколько неточное совпадение ещё считается найденным.", "How inexact a match may be and still be found.")

            KitDropdown {
                objectName: "launcherSensitivity"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.sensitivityChoices
                labels: page.sensitivityLabels
                value: LauncherRegistry.sensitivity
                onPicked: (name) => LauncherRegistry.set("sensitivity", name)
            }
        }

        KitRow {
            title: UiState.tr("Вернуться к корню", "Pop to root")
            hint: UiState.tr("Через сколько после закрытия лаунчер забывает запрос и открывается пустым.", "How long after closing the launcher clears the query.")

            KitDropdown {
                objectName: "launcherPopDelay"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.popDelayChoices
                labels: page.delayLabels
                value: String(LauncherRegistry.popDelay)
                onPicked: (name) => LauncherRegistry.set("popDelay", name)
            }
        }
    }

    KitSection {
        title: UiState.tr("Клавиши", "Keys")

        KitRow {
            title: UiState.tr("Привязки навигации", "Navigation bindings")
            hint: UiState.tr("Стрелки и Tab работают всегда. Ctrl+K открывает панель действий.", "Arrows and Tab always work. Ctrl+K opens the action panel.")

            KitDropdown {
                objectName: "launcherNavigation"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.navigationChoices
                labels: page.navigationLabels
                value: LauncherRegistry.navigation
                onPicked: (name) => LauncherRegistry.set("navigation", name)
            }
        }
    }

    KitSection {
        title: UiState.tr("Сниппеты", "Snippets")

        KitRow {
            title: UiState.tr("Что делает Enter на сниппете и в истории буфера", "What Enter does on a snippet and in the clipboard history")
            hint: UiState.tr("Вставка посылает Ctrl+V окну, которое было активно (в терминалах Ctrl+Shift+V). Копирование только кладёт текст в буфер.", "Pasting sends Ctrl+V to the window that was active (Ctrl+Shift+V in terminals). Copying only puts the text on the clipboard.")

            KitDropdown {
                objectName: "launcherSnippetPaste"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.snippetPasteChoices
                labels: page.pasteLabels
                value: LauncherRegistry.snippetPaste
                onPicked: (name) => LauncherRegistry.set("snippetPaste", name)
            }
        }
    }

    KitSection {
        title: UiState.tr("История буфера обмена", "Clipboard history")

        KitRow {
            title: UiState.tr("Срок хранения", "Retention")
            hint: UiState.tr("Старше этого срока записи удаляются, закреплённые остаются.", "Entries older than this are deleted; pinned ones stay.")

            KitDropdown {
                objectName: "launcherRetention"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.retentionChoices
                labels: page.retentionLabels
                value: LauncherRegistry.clipboardRetention
                onPicked: (name) => LauncherRegistry.set("clipboardRetention", name)
            }
        }
    }

    KitSection {
        title: UiState.tr("Файлы", "Files")

        KitRow {
            title: UiState.tr("Поиск файлов из корня", "File search from the root")
            hint: UiState.tr("Список имён строится командой find по домашней папке без скрытых каталогов (до 100 000 записей) и обновляется раз в полчаса. Недавние файлы берутся из recently-used.xbel.", "The list of names is built by find over the home folder without hidden directories (up to 100,000 entries) and refreshed every half hour. Recent files come from recently-used.xbel.")

            KitDropdown {
                objectName: "launcherFileSearch"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.fileSearchChoices
                labels: page.fileSearchLabels
                value: LauncherRegistry.fileSearch
                onPicked: (name) => LauncherRegistry.set("fileSearch", name)
            }
        }
    }

    KitSection {
        title: UiState.tr("Скрипт-команды", "Script commands")

        KitNote {
            text: UiState.tr("Исполняемые файлы с заголовком # @raycast.schemaVersion 1 в этих папках становятся командами лаунчера. Папка по умолчанию: ", "Executable files with a # @raycast.schemaVersion 1 header in these folders become launcher commands. The default folder: ") + ScriptsProvider.defaultDir
        }

        Repeater {
            model: LauncherRegistry.scriptDirs

            KitRow {
                required property string modelData

                title: modelData

                KitButton {
                    objectName: "launcherScriptDirRemove"
                    label: UiState.tr("Убрать", "Remove")
                    onClicked: LauncherRegistry.removeScriptDir(modelData)
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Горячие клавиши команд", "Command hotkeys")

        KitNote {
            text: UiState.tr("Wayland не даёт лаунчеру слушать клавиши, поэтому сочетание нужно вписать в конфиг компоновщика. Задайте его в панели действий (Ctrl+K), затем скопируйте готовые строки отсюда.", "Wayland does not let the launcher listen to keys, so the combination has to go into the compositor config. Set it in the action panel (Ctrl+K), then copy the ready lines from here.")
        }

        Repeater {
            model: Object.keys(LauncherRegistry.hotkeys)

            KitRow {
                required property string modelData

                title: LauncherState.titleOf(modelData)
                hint: LauncherRegistry.hotkeys[modelData]

                KitButton {
                    objectName: "launcherHotkeyRemove"
                    label: UiState.tr("Убрать", "Remove")
                    onClicked: LauncherRegistry.setHotkey(modelData, "")
                }
            }
        }

        KitRow {
            title: UiState.tr("Скопировать все привязки", "Copy all bindings")
            visible: Object.keys(LauncherRegistry.hotkeys).length > 0

            KitButton {
                objectName: "launcherHotkeysCopyHyprland"
                label: "Hyprland"
                onClicked: Quickshell.execDetached(["wl-copy", "--", LauncherHotkeys.block(LauncherRegistry.hotkeys, "hyprland")])
            }

            KitButton {
                objectName: "launcherHotkeysCopyNiri"
                label: "niri"
                onClicked: Quickshell.execDetached(["wl-copy", "--", LauncherHotkeys.block(LauncherRegistry.hotkeys, "niri")])
            }
        }
    }

    KitSection {
        title: UiState.tr("Управление окнами", "Window management")

        KitNote {
            text: UiState.tr("Команды работают с активным окном. Окно в плитке сначала становится плавающим; «Восстановить» возвращает его.", "The commands act on the active window. A tiled window becomes floating first; Restore brings it back.")
        }

        KitRow {
            title: UiState.tr("Отступ между окнами", "Gap between windows")
            hint: UiState.tr("Отступ от краёв рабочей области и между соседними раскладками.", "The gap from the edges of the work area and between neighboring layouts.")

            KitDropdown {
                objectName: "launcherWindowGap"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.windowGapChoices
                labels: page.gapLabels
                value: LauncherRegistry.windowGap
                onPicked: (name) => LauncherRegistry.set("windowGap", name)
            }
        }

        KitRow {
            title: UiState.tr("Цикл половин", "Cycle halves")
            hint: UiState.tr("Повторная команда «Левая половина» даёт первую треть, потом первые две трети (так же справа).", "Repeating Left Half gives the first third, then the first two thirds (the same on the right).")

            KitDropdown {
                objectName: "launcherWindowCycle"
                Layout.preferredWidth: 260
                Layout.preferredHeight: 34
                options: LauncherRegistry.windowCycleChoices
                labels: page.cycleLabels
                value: LauncherRegistry.windowCycle
                onPicked: (name) => LauncherRegistry.set("windowCycle", name)
            }
        }
    }

    KitSection {
        title: UiState.tr("Запасные команды", "Fallback commands")

        KitNote {
            text: UiState.tr("Показываются под результатами, когда есть запрос: Enter ищет введённый текст. Порядок — как в списке включённых.", "Shown under the results when there is a query: Enter searches the typed text. They appear in the order of the enabled list.")
        }

        Repeater {
            model: LauncherState.fallbackChoices

            KitRow {
                id: fallbackRow

                required property var modelData
                readonly property int place: LauncherRegistry.fallbacks.indexOf(modelData.id)

                title: modelData.title
                hint: place >= 0 ? UiState.tr("Место ", "Position ") + (place + 1) : ""

                KitButton {
                    objectName: "launcherFallbackUp_" + fallbackRow.modelData.id
                    visible: fallbackRow.place > 0
                    label: "↑"
                    onClicked: LauncherRegistry.moveFallback(fallbackRow.modelData.id, -1)
                }

                KitButton {
                    objectName: "launcherFallbackDown_" + fallbackRow.modelData.id
                    visible: fallbackRow.place >= 0 && fallbackRow.place < LauncherRegistry.fallbacks.length - 1
                    label: "↓"
                    onClicked: LauncherRegistry.moveFallback(fallbackRow.modelData.id, 1)
                }

                KitSwitch {
                    objectName: "launcherFallback_" + fallbackRow.modelData.id
                    checked: fallbackRow.place >= 0
                    onToggled: (value) => LauncherRegistry.setFallback(fallbackRow.modelData.id, value)
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Избранное", "Favorites")

        KitNote {
            visible: LauncherRegistry.favorites.length === 0
            text: UiState.tr("Пусто. Выберите команду в лаунчере и нажмите Ctrl+K.", "Empty. Select a command in the launcher and press Ctrl+K.")
        }

        Repeater {
            model: LauncherRegistry.favorites

            KitRow {
                required property string modelData

                title: LauncherState.titleOf(modelData)

                KitButton {
                    objectName: "launcherUnfavorite"
                    label: UiState.tr("Убрать", "Remove")
                    onClicked: LauncherRegistry.toggleFavorite(modelData)
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Псевдонимы", "Aliases")

        KitNote {
            visible: Object.keys(LauncherRegistry.aliases).length === 0
            text: UiState.tr("Нет псевдонимов. Задайте в панели действий (Ctrl+K).", "No aliases. Set one in the action panel (Ctrl+K).")
        }

        Repeater {
            model: Object.keys(LauncherRegistry.aliases)

            KitRow {
                required property string modelData

                title: LauncherState.titleOf(modelData)
                hint: LauncherRegistry.aliases[modelData]

                KitButton {
                    objectName: "launcherUnalias"
                    label: UiState.tr("Убрать", "Remove")
                    onClicked: LauncherRegistry.setAlias(modelData, "")
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Отключённые команды", "Disabled commands")

        KitNote {
            visible: LauncherRegistry.disabled.length === 0
            text: UiState.tr("Ничего не отключено.", "Nothing is disabled.")
        }

        Repeater {
            model: LauncherRegistry.disabled

            KitRow {
                required property string modelData

                title: LauncherState.titleOf(modelData)

                KitButton {
                    objectName: "launcherEnable"
                    label: UiState.tr("Включить", "Enable")
                    onClicked: LauncherRegistry.setDisabled(modelData, false)
                }
            }
        }
    }
}
