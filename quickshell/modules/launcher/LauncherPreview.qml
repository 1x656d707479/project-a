import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: preview

    property var item: null

    readonly property string typeLabel: {
        const t = preview.item ? String(preview.item.type || "") : ""
        const names = {
            "app": UiState.tr("Приложение", "Application"),
            "setting": UiState.tr("Настройка", "Setting"),
            "page": UiState.tr("Страница", "Page"),
            "calc": UiState.tr("Калькулятор", "Calculator"),
            "clip": UiState.tr("Буфер обмена", "Clipboard"),
            "file": UiState.tr("Файл", "File"),
            "game": UiState.tr("Игра Steam", "Steam game"),
            "emoji": UiState.tr("Эмодзи", "Emoji"),
            "note": UiState.tr("Заметка", "Note"),
            "window": UiState.tr("Окно", "Window"),
            "quicklink": UiState.tr("Быстрая ссылка", "Quicklink"),
            "color": UiState.tr("Цвет", "Color"),
            "path": UiState.tr("Путь", "Path"),
            "process": UiState.tr("Процесс", "Process")
        }
        return names[t] || UiState.tr("Команда", "Command")
    }

    readonly property string description: preview.item
        ? String(preview.item.detail || preview.item.subtitle || preview.item.place || "")
        : ""

    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.popupBorder
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10
        visible: preview.item !== null

        AppIcon {
            visible: preview.item !== null && String(preview.item.emoji || "").length === 0
            size: 64
            name: preview.item ? String(preview.item.icon || "") : ""
        }

        Text {
            textFormat: Text.PlainText
            visible: preview.item !== null && String(preview.item.emoji || "").length > 0
            text: preview.item ? String(preview.item.emoji || "") : ""
            font.pixelSize: 44
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: preview.item ? String(preview.item.title || "") : ""
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 16
            font.weight: Theme.boldWeight
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            visible: preview.description.length > 0
            text: preview.description
            color: Theme.subtle
            font.family: Theme.fontFamily
            font.pixelSize: 12
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 14
            rowSpacing: 6

            Text {
                textFormat: Text.PlainText
                text: UiState.tr("Тип", "Type")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: preview.typeLabel
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Text {
                textFormat: Text.PlainText
                visible: preview.item !== null && String(preview.item.command || "").length > 0
                text: UiState.tr("Команда", "Command")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: preview.item !== null && String(preview.item.command || "").length > 0
                text: preview.item ? String(preview.item.command || "") : ""
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
