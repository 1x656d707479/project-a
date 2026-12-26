import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitDialog {
    id: dlg

    readonly property var ed: ShotEditorState

    function begin() {
        path.text = ""
        Screenshot.loadRecent()
        open = true
        path.focusInput()
    }

    title: UiState.tr("Вставить картинку", "Insert an image")
    message: UiState.tr("Путь к файлу или один из последних снимков (Tab и Enter).", "A file path or one of the recent screenshots (Tab and Enter).")
    acceptLabel: UiState.tr("Вставить", "Insert")
    onAccepted: ed.placeImage(path.text.trim().replace(/^file:\/\//, ""))
    onRejected: ed.pendingSpot = null

    KitField {
        id: path

        objectName: "shotImagePath"
        Layout.fillWidth: true
        placeholder: UiState.tr("Путь к файлу картинки", "Path of the image file")
        onAccepted: dlg.accept()
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: Screenshot.recent.slice(0, 6)

            Rectangle {
                id: tile

                required property string modelData

                function pick() {
                    path.text = modelData
                    dlg.accept()
                }

                objectName: "shotImageRecent"
                width: 128
                height: 78
                radius: Theme.radius(8)
                color: Theme.surfaceRaised
                activeFocusOnTab: true
                border.width: activeFocus ? 2 : 1
                border.color: activeFocus ? Theme.accent : Theme.popupBorder

                Keys.onReturnPressed: pick()
                Keys.onEnterPressed: pick()
                Keys.onSpacePressed: pick()

                Image {
                    anchors.fill: parent
                    anchors.margins: 4
                    source: Screenshot.fileUrl(tile.modelData)
                    sourceSize.width: 256
                    sourceSize.height: 156
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tile.pick()
                }
            }
        }
    }
}
