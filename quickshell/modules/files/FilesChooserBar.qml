import QtQuick
import QtQuick.Layouts
import "../"
import "FilesStyle.qml"
import "FilesChooser.qml"

Rectangle {
    id: root

    required property var manager

    readonly property bool nameFocused: nameInput.activeFocus

    function releaseFocus() {
        nameInput.focus = false
    }

    function focusName() {
        nameInput.forceActiveFocus()
        nameInput.selectAll()
    }

    implicitHeight: 52
    radius: FilesStyle.radius(12)
    color: Theme.surfaceRow
    border.width: 1
    border.color: FilesStyle.border

    component PushButton: Rectangle {
        id: push

        property string label: ""
        property bool primary: false

        signal clicked()

        implicitHeight: 34
        implicitWidth: pushLabel.implicitWidth + 30
        radius: FilesStyle.radius(10)
        color: primary ? (pushMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent) : (pushMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

        Text {
            id: pushLabel

            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: push.label
            color: push.primary ? Theme.bg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }

        MouseArea {
            id: pushMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: push.clicked()
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        Text {
            textFormat: Text.PlainText
            visible: FilesChooser.mode === "save"
            text: UiState.tr("Имя:", "Name:")
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Rectangle {
            visible: FilesChooser.mode === "save"
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: FilesStyle.radius(10)
            color: Theme.surfaceInput
            border.width: 1
            border.color: nameInput.activeFocus ? Theme.accent : FilesStyle.border

            TextInput {
                id: nameInput

                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                selectionColor: Theme.accent
                selectedTextColor: Theme.bg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                clip: true
                text: FilesChooser.saveName
                onTextEdited: FilesChooser.saveName = text
                onAccepted: root.manager.chooserAccept()
                Keys.onDownPressed: root.manager.focusContent()
                Keys.onUpPressed: (event) => { event.accepted = true }
                Keys.onEscapePressed: FilesChooser.cancel()
            }
        }

        Text {
            textFormat: Text.PlainText
            visible: FilesChooser.mode !== "save"
            Layout.fillWidth: true
            text: FilesChooser.notice.length > 0 ? FilesChooser.notice
                : (FilesChooser.mode === "saveFiles"
                    ? UiState.tr("Файлы будут сохранены в текущую папку: ", "The files will be saved into the current folder: ") + FilesChooser.request.names.join(", ")
                    : (FilesChooser.request.directory
                        ? UiState.tr("Выберите папку или откройте её и нажмите кнопку", "Select a folder, or open it and press the button")
                        : root.manager.selectionText))
            color: FilesChooser.notice.length > 0 ? Theme.danger : Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Rectangle {
            id: filterButton

            visible: FilesChooser.filters.length > 1
            implicitHeight: 34
            implicitWidth: Math.min(260, filterLabel.implicitWidth + 46)
            radius: FilesStyle.radius(10)
            color: filterMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised

            Text {
                id: filterLabel

                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: filterArrow.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: FilesChooser.filters.length > 0 ? FilesChooser.filters[FilesChooser.filterIndex].name : ""
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            Text {
                id: filterArrow

                textFormat: Text.PlainText
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "▾"
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }

            MouseArea {
                id: filterMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const p = filterButton.mapToItem(root.manager.overlayRoot, 0, 0)
                    root.manager.openFilterMenu(p.x, p.y, filterButton.width)
                }
            }
        }

        PushButton {
            label: UiState.tr("Отмена", "Cancel")
            onClicked: FilesChooser.cancel()
        }

        PushButton {
            primary: true
            label: FilesChooser.request.acceptLabel && FilesChooser.request.acceptLabel.length > 0 ? FilesChooser.request.acceptLabel
                : (FilesChooser.saving ? UiState.tr("Сохранить", "Save") : UiState.tr("Открыть", "Open"))
            onClicked: root.manager.chooserAccept()
        }
    }
}
