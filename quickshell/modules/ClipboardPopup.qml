import Quickshell
import QtQuick
import QtQuick.Layouts
import "system"
import "Theme.qml"
import "UiState.qml"
import "ClipboardState.qml"
import "PopupFrame.qml"
import "BarPlace.qml"

PopupWindow {
    id: panel

    property var anchorWindow

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? anchorWindow.width - 1 + BarPlace.bleed(anchorWindow) : 0
    anchor.rect.y: BarPlace.below(anchorWindow) - 1
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.adjustment: PopupAdjustment.None
    implicitWidth: 340 + Theme.fillet
    implicitHeight: body.implicitHeight + 24 + Theme.fillet
    color: "transparent"

    property string query: ""
    readonly property var shown: query.length === 0 ? ClipboardState.displayEntries
        : ClipboardState.displayEntries.filter(e => e.type !== "image" && String(e.text || "").toLowerCase().indexOf(query.toLowerCase()) >= 0)

    function copy(entry) {
        if (!entry)
            return
        ClipboardState.copyEntry(entry)
        UiState.clipboardPopupOpen = false
    }

    onVisibleChanged: {
        if (!visible)
            return
        search.text = ""
        historyList.currentIndex = 0
        search.forceActiveFocus()
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.clipboardPopupOpen

        ColumnLayout {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: Theme.radius(8)
                    color: Theme.surfaceInput

                    TextInput {
                        id: search

                        objectName: "clipboardSearch"
                        anchors.fill: parent
                        leftPadding: 10
                        rightPadding: 10
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        onTextChanged: {
                            panel.query = text
                            historyList.currentIndex = 0
                        }
                        Keys.onDownPressed: historyList.incrementCurrentIndex()
                        Keys.onUpPressed: historyList.decrementCurrentIndex()
                        Keys.onReturnPressed: panel.copy(panel.shown[historyList.currentIndex])
                        Keys.onEnterPressed: panel.copy(panel.shown[historyList.currentIndex])
                        Keys.onPressed: (event) => {
                            const entry = panel.shown[historyList.currentIndex]
                            if (!entry)
                                return
                            if (event.key === Qt.Key_Delete && search.text.length === 0) {
                                ClipboardState.removeEntry(entry.id)
                                event.accepted = true
                            } else if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
                                ClipboardState.togglePinned(entry.id)
                                event.accepted = true
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        visible: search.text.length === 0
                        textFormat: Text.PlainText
                        text: UiState.tr("Поиск в буфере", "Search the clipboard")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                AudioButton {
                    objectName: "clipboardClear"
                    filled: true
                    enabled: ClipboardState.count > ClipboardState.pinnedCount
                    opacity: enabled ? 1 : 0.4
                    glyph: "󰆴"
                    name: UiState.tr("Очистить", "Clear")
                    onClicked: ClipboardState.clearHistory()
                }
            }

            ListView {
                id: historyList

                ScrollBoost {}

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(330, contentHeight)
                visible: count > 0
                clip: true
                spacing: 2
                model: panel.shown
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: entry

                    required property var modelData
                    required property int index
                    readonly property bool isImage: modelData.type === "image"
                    readonly property bool marked: ListView.isCurrentItem || over.hovered

                    objectName: "clipboardEntry" + index
                    width: ListView.view.width
                    height: isImage ? 56 : 34
                    radius: Theme.radius(8)
                    color: marked ? Theme.surfaceHover : "transparent"

                    HoverHandler {
                        id: over
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.copy(entry.modelData)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 4
                        spacing: 9

                        Text {
                            textFormat: Text.PlainText
                            text: entry.modelData.pinned ? "󰐃" : (entry.isImage ? "󰋩" : "󰈙")
                            color: entry.modelData.pinned ? Theme.accent : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                        }

                        Image {
                            visible: entry.isImage
                            Layout.preferredWidth: 80
                            Layout.preferredHeight: 48
                            source: entry.isImage ? "file://" + entry.modelData.image : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            sourceSize.width: 160
                            sourceSize.height: 96
                        }

                        Text {
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                            text: entry.isImage ? ClipboardState.formatSize(entry.modelData.size)
                                : String(entry.modelData.text || "").replace(/\s+/g, " ").slice(0, 200)
                            color: entry.isImage ? Theme.dim : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }

                        Row {
                            visible: entry.marked

                            AudioButton {
                                width: 26
                                height: 26
                                activeFocusOnTab: false
                                glyph: entry.modelData.pinned ? "󰐄" : "󰐃"
                                name: UiState.tr("Закрепить", "Pin")
                                onClicked: ClipboardState.togglePinned(entry.modelData.id)
                            }

                            AudioButton {
                                width: 26
                                height: 26
                                activeFocusOnTab: false
                                glyph: "󰅖"
                                name: UiState.tr("Удалить", "Delete")
                                onClicked: ClipboardState.removeEntry(entry.modelData.id)
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: 14
                Layout.bottomMargin: 14
                visible: historyList.count === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                text: ClipboardState.count === 0 ? UiState.tr("Здесь появятся скопированные тексты и скриншоты", "Copied text and screenshots will appear here")
                    : UiState.tr("Ничего не найдено", "Nothing found")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Text {
                Layout.fillWidth: true
                visible: ClipboardState.count > 0
                textFormat: Text.PlainText
                text: UiState.tr("Enter копирует · Del удаляет · Ctrl+P закрепляет", "Enter copies · Del deletes · Ctrl+P pins")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
