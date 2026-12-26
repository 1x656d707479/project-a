import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitPage {
    id: page

    readonly property var systemLabels: labelMap(allLocales, LocaleStore.systemLocales)

    function labelMap(list, created) {
        const map = {}
        for (const name of list) {
            const base = name.split(".")[0]
            const text = base === "C" || base === "POSIX" ? UiState.tr("Без языка (C)", "No language (C)") + " · " + name : LocaleStore.describe(name)
            map[name] = created.indexOf(name) >= 0 ? text : text + " · " + UiState.tr("не создана", "not created")
        }
        return map
    }

    function pickSystem(name) {
        if (LocaleStore.systemLocales.indexOf(name) >= 0)
            LocaleStore.setSystem(name)
        else
            LocaleStore.copyEnableCommand(name)
    }

    readonly property var allLocales: LocaleStore.systemLocales.concat(LocaleStore.availableLocales.filter(n => LocaleStore.systemLocales.indexOf(n) < 0 && n.split(".")[0] !== "C" && n.split(".")[0] !== "POSIX"))

    readonly property string systemName: LocaleStore.systemLocale.length > 0 ? (systemLabels[LocaleStore.systemLocale] || LocaleStore.systemLocale) : UiState.tr("не определён", "unknown")

    function describe(code) {
        if (code === "bad")
            return UiState.tr("Файл не подходит: нужен JSON с полями code (например de), name и strings.", "The file does not fit: it must be JSON with the fields code (for example de), name and strings.")
        if (code === "file")
            return UiState.tr("Файл не найден или он больше 4 МБ.", "The file was not found or it is larger than 4 MB.")
        if (code === "dialog")
            return UiState.tr("Файловый диалог не найден (zenity, kdialog или yad).", "No file dialog found (zenity, kdialog or yad).")
        if (code === "copy")
            return UiState.tr("Не удалось скопировать файл в папку языков.", "The file could not be copied to the languages folder.")
        if (code === "template")
            return UiState.tr("Не удалось создать шаблон (ошибка pa locales template).", "The template could not be created (pa locales template failed).")
        return ""
    }

    title: UiState.tr("Язык", "Language")
    subtitle: UiState.tr("Язык Project A, язык системы и свои переводы из файла.", "The language of Project A, the system language and your own translations from a file.")

    Component.onCompleted: {
        LocaleStore.reload()
        LocaleStore.refreshSystem()
        LocaleStore.loadSystemLocales()
        LocaleStore.loadAvailableLocales()
    }

    KitCard {
        title: UiState.tr("Язык Project A", "Project A language")
        hint: LocaleStore.nameOf(UiState.language)

        Flow {
            Layout.fillWidth: true
            spacing: 8

            KitChip {
                objectName: "langChip-ru"
                label: "Русский"
                picked: UiState.language === "ru"
                onClicked: UiState.language = "ru"
            }

            KitChip {
                objectName: "langChip-en"
                label: "English"
                picked: UiState.language === "en"
                onClicked: UiState.language = "en"
            }

            Repeater {
                model: LocaleStore.languages

                delegate: KitChip {
                    required property var modelData

                    objectName: "langChip-" + modelData.code
                    label: modelData.name
                    picked: UiState.language === modelData.code
                    onClicked: UiState.language = modelData.code
                }
            }
        }

        KitNote {
            text: UiState.tr("Строки, которых нет в переводе, показываются по-английски.", "Strings that are missing from a translation are shown in English.")
            visible: UiState.language !== "ru" && UiState.language !== "en"
        }
    }

    KitCard {
        title: UiState.tr("Язык системы", "System language")
        hint: page.systemName

        KitDropdown {
            objectName: "langSystem"
            options: page.allLocales
            labels: page.systemLabels
            value: LocaleStore.systemLocale
            maxRows: 10
            placeholder: UiState.tr("Выберите или найдите язык: название или код (русский, ru_RU)", "Choose or find a language: a name or a code (Russian, ru_RU)")
            onPicked: (name) => page.pickSystem(name)
        }

        KitNote {
            visible: LocaleStore.enableCommandCopied.length > 0 && LocaleStore.enableCommandCopied !== "failed"
            text: UiState.tr("✓ Команда скопирована в буфер обмена. Выполните её в терминале, затем нажмите «Обновить список»:\n", "✓ The command was copied to the clipboard. Run it in a terminal, then press “Refresh the list”:\n") + LocaleStore.enableCommandCopied
        }

        KitNote {
            visible: LocaleStore.enableCommandCopied === "failed"
            text: UiState.tr("Не удалось скопировать команду (нужен wl-copy).", "The command could not be copied (wl-copy is needed).")
            color: Theme.danger
        }

        KitButton {
            objectName: "langSystemRefresh"
            label: UiState.tr("Обновить список", "Refresh the list")
            onClicked: LocaleStore.reloadSystemLocales()
        }

        KitNote {
            text: UiState.tr("Изменение требует авторизации (polkit) и действует после следующего входа в систему. В списке и созданные, и ещё не созданные локали; в том же списке можно искать (печатайте название или код) и выбирать ещё не созданные: для них копируется команда для терминала (sudo, locale-gen), программа сама sudo не запускает.", "Changing it needs authorization (polkit) and takes effect after the next login. The list has the created and the not yet created locales; the same list can be searched (type a name or a code) and also offers the ones that are not created yet: for them a command for the terminal (sudo, locale-gen) is copied, the program never runs sudo itself.")
        }

        KitNote {
            visible: LocaleStore.systemError.length > 0
            text: LocaleStore.systemError === "unknown" ? UiState.tr("Такой локали нет в системе", "That locale does not exist on this system") : UiState.tr("Не удалось изменить: нужна авторизация или localectl недоступен", "Could not change it: authorization is required or localectl is unavailable")
            color: Theme.danger
        }

        KitNote {
            visible: LocaleStore.systemLocales.length === 0
            text: UiState.tr("Список локалей недоступен: нужен localectl (systemd).", "The list of locales is unavailable: localectl (systemd) is required.")
        }
    }

    KitCard {
        title: UiState.tr("Свои языки", "Your own languages")
        hint: LocaleStore.folder

        KitNote {
            text: UiState.tr("Язык это файл JSON в папке выше: поля code (например de), name (название) и strings (английская строка → перевод). Создайте шаблон со всеми строками, переведите их и выберите файл кнопкой ниже.", "A language is a JSON file in the folder above: the fields code (for example de), name (the title) and strings (an English string → its translation). Create the template with all the strings, translate them and choose the file with the button below.")
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "langTemplate"
                label: UiState.tr("Создать шаблон", "Create a template")
                active: !LocaleStore.busy
                onClicked: LocaleStore.makeTemplate()
            }

            KitButton {
                objectName: "langPick"
                label: UiState.tr("Выбрать файл…", "Choose a file…")
                primary: true
                active: !LocaleStore.busy
                onClicked: LocaleStore.pickFile()
            }

            KitButton {
                objectName: "langFolder"
                label: UiState.tr("Открыть папку", "Open the folder")
                active: LocaleStore.folder.length > 0
                onClicked: LocaleStore.openFolder()
            }
        }

        KitNote {
            visible: LocaleStore.notice === "template"
            text: UiState.tr("Шаблон создан: ", "The template was created: ") + LocaleStore.templatePath
                  + (LocaleStore.templateCopied === "yes" ? "\n" + UiState.tr("✓ Путь скопирован в буфер обмена.", "✓ The path was copied to the clipboard.")
                     : (LocaleStore.templateCopied === "no" ? "\n" + UiState.tr("Путь не удалось скопировать (нужен wl-copy).", "The path could not be copied (wl-copy is needed).") : ""))
        }

        KitNote {
            visible: LocaleStore.notice.length > 0 && LocaleStore.notice !== "template"
            text: UiState.tr("Язык добавлен: ", "The language was added: ") + LocaleStore.nameOf(LocaleStore.notice)
        }

        KitNote {
            visible: LocaleStore.error.length > 0
            text: page.describe(LocaleStore.error)
            color: Theme.danger
        }

        Repeater {
            model: LocaleStore.languages

            delegate: KitRow {
                required property var modelData

                title: modelData.name
                hint: modelData.code + " · " + modelData.count + UiState.tr(" строк", " strings")

                KitButton {
                    objectName: "langRemove-" + modelData.code
                    label: UiState.tr("Удалить", "Remove")
                    danger: true
                    active: !LocaleStore.busy
                    onClicked: LocaleStore.removeLanguage(modelData.code)
                }
            }
        }
    }
}
