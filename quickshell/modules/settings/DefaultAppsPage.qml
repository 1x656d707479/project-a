import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../files"
import "../system"

KitPage {
    id: page

    function line(label, value, good) {
        return { label: label, value: value, good: good === true }
    }

    title: UiState.tr("Приложения по умолчанию", "Default Applications")
    subtitle: UiState.tr("Какое приложение открывает ссылки, письма, папки и файлы. Выбор действует во всей системе (xdg-mime, файл mimeapps.list).",
                         "Which application opens links, mail, folders and files. The choice applies to the whole system (xdg-mime, the mimeapps.list file).")

    Component.onCompleted: {
        DefaultApps.refresh()
        FilesApps.refreshRegistration()
        FilesIntegration.refresh()
        if (DefaultApps.query.length > 0)
            searchField.text = DefaultApps.query
    }

    Connections {
        target: DefaultApps

        function onQueryChanged() {
            if (searchField.text.trim() !== DefaultApps.query)
                searchField.text = DefaultApps.query
        }
    }

    KitNote {
        objectName: "defaultsError"
        visible: DefaultApps.lastError.length > 0
        text: DefaultApps.lastError
        color: Theme.danger
    }

    KitCard {
        title: UiState.tr("Найти тип файла или ссылки", "Find a file type or link type")

        KitField {
            id: searchField

            objectName: "defaultsSearch"
            placeholder: UiState.tr("Расширение (.pdf), тип (image/png) или протокол (mailto)", "An extension (.pdf), a type (image/png) or a protocol (mailto)")
            onAccepted: DefaultApps.search(searchField.text)
            onEdited: (value) => {
                if (value.trim().length === 0)
                    DefaultApps.search("")
            }
        }

        KitNote {
            visible: DefaultApps.notice.length > 0 && DefaultApps.query.length > 0 && DefaultApps.found.length === 0
            text: DefaultApps.notice
        }

        Repeater {
            model: DefaultApps.found

            RowLayout {
                id: hit

                required property var modelData
                required property int index

                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: hit.modelData.mime
                        color: Theme.fg
                        font.family: Theme.monoFamily
                        font.pixelSize: 12
                        elide: Text.ElideMiddle
                    }

                    Text {
                        Layout.fillWidth: true
                        text: hit.modelData.defaultName.length > 0 ? hit.modelData.defaultName : UiState.tr("не назначено", "not assigned")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                KitDropdown {
                    objectName: "defaultsFound" + hit.index
                    Layout.preferredWidth: 240
                    options: DefaultApps.labels(hit.modelData)
                    value: DefaultApps.currentLabel(hit.modelData)
                    placeholder: UiState.tr("Выберите приложение", "Choose an application")
                    onPicked: (name) => {
                        const app = DefaultApps.appByLabel(hit.modelData, name)
                        if (app)
                            DefaultApps.setMime(hit.modelData.mime, app.id)
                    }
                }
            }
        }
    }

    KitCard {
        title: UiState.tr("Основные", "Main")

        Repeater {
            model: DefaultApps.categories

            RowLayout {
                id: row

                required property var modelData
                required property int index
                readonly property var entryData: DefaultApps.entry(modelData)

                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: row.modelData.icon
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    Layout.preferredWidth: 28
                    horizontalAlignment: Text.AlignHCenter
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: UiState.tr(row.modelData.ru, row.modelData.en)
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Theme.boldWeight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: UiState.tr(row.modelData.hintRu, row.modelData.hintEn)
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                KitDropdown {
                    objectName: "defaults_" + row.modelData.id
                    Layout.preferredWidth: 240
                    options: DefaultApps.labels(row.entryData)
                    value: DefaultApps.currentLabel(row.entryData)
                    placeholder: DefaultApps.loaded ? UiState.tr("Не назначено", "Not assigned") : "…"
                    onPicked: (name) => {
                        const app = DefaultApps.appByLabel(row.entryData, name)
                        if (app)
                            DefaultApps.setCategory(row.modelData.id, app.id)
                    }
                }
            }
        }

        KitNote {
            text: UiState.tr("Выбор ставится на все типы строки сразу (у браузера это http, https и HTML), но только на те, которые приложение умеет открывать.",
                             "A choice is set for all the types of a row at once (for a browser: http, https and HTML), but only for those that the application can open.")
        }
    }

    KitCard {
        title: UiState.tr("Файловый менеджер по умолчанию", "Default file manager")
        hint: UiState.tr("папки из других программ", "folders from other programs")

        Repeater {
            model: [
                page.line(UiState.tr("Обработчик папок", "Folder handler"), FilesApps.registration.known ? (FilesApps.registration.active ? "Project A" : (FilesApps.registration.current.length > 0 ? FilesApps.registration.current : UiState.tr("не назначен", "not assigned"))) : "…", FilesApps.registration.active),
                page.line(UiState.tr("Запись в меню приложений", "Application entry"), FilesApps.registration.installed ? "project-a-files.desktop" : UiState.tr("не создана", "not created"), false),
                page.line(UiState.tr("Прежний обработчик", "Previous handler"), FilesApps.registration.previous.length > 0 ? FilesApps.registration.previous : "—", false),
                page.line("D-Bus FileManager1", FilesApps.registration.dbus.length > 0 ? UiState.tr("занят: ", "owned by: ") + FilesApps.registration.dbus : UiState.tr("свободен (Project A его не обслуживает)", "free (Project A does not serve it)"), false)
            ]

            RowLayout {
                required property var modelData

                Layout.fillWidth: true
                spacing: 12

                Text {
                    Layout.preferredWidth: 190
                    text: modelData.label
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.value
                    color: modelData.good ? Theme.ok : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: (modelData.good) ? Theme.boldWeight : Font.Normal
                    elide: Text.ElideRight
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "defaultsFolderInstall"
                label: UiState.tr("Назначить по умолчанию", "Make default")
                primary: true
                active: FilesApps.registration.known && !FilesApps.registration.active && FilesApps.registration.tools["xdg-mime"] === true
                onClicked: FilesApps.installRegistration()
            }

            KitButton {
                objectName: "defaultsFolderRestore"
                label: UiState.tr("Вернуть прежний", "Restore previous")
                active: FilesApps.registration.known && (FilesApps.registration.active || FilesApps.registration.installed)
                onClicked: FilesApps.removeRegistration()
            }
        }

        KitNote {
            visible: FilesApps.registrationNotice.length > 0
            text: FilesApps.registrationNotice
            color: Theme.accent
        }

        KitNote {
            text: UiState.tr("Project A становится обработчиком каталогов (inode/directory) для программ, которые открывают папки через xdg-open, gio или «Открыть с помощью». Меняется только эта ассоциация; кнопка «Вернуть прежний» восстанавливает запомненное значение.",
                             "Project A becomes the folder handler (inode/directory) for programs that open folders through xdg-open, gio or Open with. Only this association changes; the Restore button brings the remembered value back.")
        }
    }

    KitCard {
        title: UiState.tr("Выбор файлов в приложениях", "Choosing files in applications")
        hint: UiState.tr("порталы и FileManager1", "portals and FileManager1")

        Repeater {
            model: [
                page.line(UiState.tr("Портал выбора файлов", "File chooser portal"), FilesIntegration.installed ? UiState.tr("установлен", "installed") : UiState.tr("не установлен", "not installed"), FilesIntegration.installed),
                page.line(UiState.tr("Служба Project A", "Project A service"), FilesIntegration.info.running === "yes" ? UiState.tr("запущена", "running") : UiState.tr("запускается при первом диалоге", "starts at the first dialog"), false),
                page.line(UiState.tr("Показать в папке (FileManager1)", "Show in folder (FileManager1)"), FilesIntegration.info.filemanager1 === "yes" ? (FilesIntegration.info.owner && FilesIntegration.info.owner.length > 0 ? UiState.tr("служба установлена, имя занято: ", "service installed, the name is owned by: ") + FilesIntegration.info.owner : UiState.tr("служба установлена", "service installed")) : UiState.tr("не установлено", "not installed"), false),
                page.line("GTK_USE_PORTAL", FilesIntegration.info.use_portal && FilesIntegration.info.use_portal.length > 0 ? FilesIntegration.info.use_portal : UiState.tr("не задана", "not set"), FilesIntegration.info.use_portal === "1")
            ]

            RowLayout {
                required property var modelData

                Layout.fillWidth: true
                spacing: 12

                Text {
                    Layout.preferredWidth: 190
                    text: modelData.label
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.value
                    color: modelData.good ? Theme.ok : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "defaultsPortalInstall"
                label: FilesIntegration.installed ? UiState.tr("Переустановить", "Reinstall") : UiState.tr("Установить", "Install")
                primary: true
                active: !FilesIntegration.busy && FilesIntegration.info.gobject === "yes"
                onClicked: FilesIntegration.install()
            }

            KitButton {
                objectName: "defaultsPortalRemove"
                label: UiState.tr("Удалить", "Remove")
                active: !FilesIntegration.busy && (FilesIntegration.installed || FilesIntegration.info.filemanager1 === "yes")
                onClicked: FilesIntegration.remove()
            }
        }

        KitNote {
            visible: FilesIntegration.notice.length > 0
            text: FilesIntegration.notice
            color: Theme.accent
        }

        KitNote {
            text: UiState.tr("Установка пишет в ~/.local/share/dbus-1/services, ~/.local/share/xdg-desktop-portal/portals и в файл настроек порталов ~/.config/xdg-desktop-portal (прежний файл сохраняется копией). Чтобы GTK-приложения и браузеры использовали портал, задайте GTK_USE_PORTAL=1 в окружении сессии (в Hyprland: env = GTK_USE_PORTAL,1).",
                             "The install writes to ~/.local/share/dbus-1/services, ~/.local/share/xdg-desktop-portal/portals and the portal settings file in ~/.config/xdg-desktop-portal (the old file is kept as a copy). For GTK applications and browsers to use the portal, set GTK_USE_PORTAL=1 in the session environment (Hyprland: env = GTK_USE_PORTAL,1).")
        }
    }
}
