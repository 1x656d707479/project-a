import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    title: UiState.tr("Приложения по умолчанию", "Default Applications")
    subtitle: UiState.tr("Какое приложение открывает ссылки, письма, папки и файлы. Выбор действует во всей системе (xdg-mime, файл mimeapps.list).",
                         "Which application opens links, mail, folders and files. The choice applies to the whole system (xdg-mime, the mimeapps.list file).")

    Component.onCompleted: {
        DefaultApps.refresh()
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
}
