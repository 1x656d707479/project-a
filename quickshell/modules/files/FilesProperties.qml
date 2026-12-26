import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: root

    property var rows: []
    property string failure: ""

    visible: false

    function humanSize(value) {
        const n = Number(value)
        if (isNaN(n))
            return String(value)
        const units = ["B", "KiB", "MiB", "GiB", "TiB"]
        let size = n
        let index = 0
        while (size >= 1024 && index < units.length - 1) {
            size /= 1024
            index += 1
        }
        return (index === 0 ? String(Math.round(size)) : size.toFixed(1)) + " " + units[index]
    }

    function labelFor(key) {
        switch (key) {
        case "name": return UiState.tr("Имя", "Name")
        case "path": return UiState.tr("Путь", "Path")
        case "type": return UiState.tr("Тип", "Type")
        case "size": return UiState.tr("Размер", "Size")
        case "items": return UiState.tr("Элементов", "Items")
        case "modified": return UiState.tr("Изменён", "Modified")
        case "permissions": return UiState.tr("Права", "Permissions")
        case "owner": return UiState.tr("Владелец", "Owner")
        case "mime": return UiState.tr("MIME-тип", "MIME type")
        default: return key
        }
    }

    onVisibleChanged: {
        if (!visible)
            card.focus = false
    }

    function show(path) {
        rows = []
        failure = ""
        visible = true
        card.forceActiveFocus()
        runner.run([PaBin.path, "files-info", path])
    }

    ScriptRunner {
        id: runner

        onFinished: (code, output, errors) => {
            const list = []
            const lines = String(output).split("\n")
            for (let i = 0; i < lines.length; ++i) {
                const parts = lines[i].split("|||")
                if (parts.length !== 2)
                    continue
                const value = parts[0] === "size" ? root.humanSize(parts[1]) : parts[1]
                list.push({ key: parts[0], label: root.labelFor(parts[0]), value: value })
            }
            root.rows = list
            root.failure = code === 0 ? "" : UiState.tr("Не удалось получить сведения", "Could not read the properties")
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.visible = false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, 0.65)
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(root.width - 40, 480)
        height: column.implicitHeight + 36
        radius: Theme.radius(14)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        Keys.onEscapePressed: root.visible = false

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 8

            Text {
                textFormat: Text.PlainText
                text: UiState.tr("Свойства", "Properties")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Theme.boldWeight
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: root.failure.length > 0
                text: root.failure
                color: Theme.danger
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Repeater {
                model: root.rows

                delegate: RowLayout {
                    id: propRow

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        textFormat: Text.PlainText
                        Layout.preferredWidth: 110
                        Layout.alignment: Qt.AlignTop
                        text: propRow.modelData.label
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: propRow.modelData.value
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        wrapMode: Text.WrapAnywhere
                    }
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignRight
                Layout.preferredHeight: 34
                Layout.preferredWidth: closeText.implicitWidth + 32
                radius: Theme.radius(9)
                color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised

                Text {
                    id: closeText

                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: UiState.tr("Закрыть", "Close")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                }

                MouseArea {
                    id: closeMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.visible = false
                }
            }
        }
    }
}
