import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"

Scope {
    id: root

    readonly property var note: NotesState.find(NotesState.currentId)
    property bool preview: false
    property bool syncing: false

    function load() {
        syncing = true
        editor.text = note ? note.text : ""
        syncing = false
    }

    function flush() {
        saveTimer.stop()
        if (note && editor.text !== note.text)
            NotesState.update(note.id, editor.text)
    }

    function keyHandled(event) {
        if (event.key === Qt.Key_Escape) {
            if (NotesState.deleteAsk.length > 0)
                NotesState.deleteAsk = ""
            else if (root.preview)
                root.preview = false
            else
                root.close()
            return true
        }
        if ((event.modifiers & Qt.ControlModifier) === 0)
            return false
        if (LauncherKeys.is(event.key, event.nativeScanCode, "N")) {
            root.flush()
            NotesState.showNew()
            return true
        }
        if (LauncherKeys.is(event.key, event.nativeScanCode, "E")) {
            root.preview = !root.preview
            return true
        }
        if (LauncherKeys.is(event.key, event.nativeScanCode, "W")) {
            root.close()
            return true
        }
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            root.flush()
            NotesState.step(event.key === Qt.Key_Up ? -1 : 1)
            return true
        }
        if (LauncherKeys.is(event.key, event.nativeScanCode, "D") && (event.modifiers & Qt.ShiftModifier) !== 0) {
            root.flush()
            NotesState.askDelete()
            return true
        }
        return false
    }

    function close() {
        root.flush()
        NotesState.hide()
    }

    Connections {
        target: NotesState

        function onCurrentIdChanged() {
            root.load()
        }

        function onWindowOpenChanged() {
            if (NotesState.windowOpen) {
                root.preview = false
                root.load()
                focusTimer.restart()
            }
        }
    }

    Timer {
        id: saveTimer

        interval: 500
        onTriggered: root.flush()
    }

    Timer {
        id: focusTimer

        interval: 150
        onTriggered: editor.forceActiveFocus()
    }

    FloatingWindow {
        id: window

        visible: NotesState.windowOpen
        title: UiState.tr("Project A: заметки", "Project A: Notes")
        color: Theme.popupBg
        implicitWidth: 780
        implicitHeight: 520
        onClosed: root.close()

        FocusScope {
            anchors.fill: parent
            focus: window.visible

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                Rectangle {
                    Layout.preferredWidth: 200
                    Layout.fillHeight: true
                    radius: Theme.radius(10)
                    color: Theme.surfaceInput
                    border.width: 1
                    border.color: Theme.popupBorder

                    ListView {
                        id: list

                        anchors.fill: parent
                        anchors.margins: 6
                        clip: true
                        spacing: 4
                        model: NotesState.notes
                        currentIndex: NotesState.notes.findIndex(n => n.id === NotesState.currentId)
                        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

                        delegate: Rectangle {
                            id: item

                            required property var modelData

                            width: list.width
                            height: 34
                            radius: Theme.radius(8)
                            color: modelData.id === NotesState.currentId ? Theme.launcherSelection : "transparent"

                            Text {
                                textFormat: Text.PlainText
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                text: NotesState.titleOf(item.modelData.text)
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.flush()
                                    NotesState.show(item.modelData.id)
                                    editor.forceActiveFocus()
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radius(10)
                        color: Theme.surfaceInput
                        border.width: 1
                        border.color: editor.activeFocus ? Theme.accent : Theme.popupBorder

                        Flickable {
                            id: flick

                            anchors.fill: parent
                            anchors.margins: 10
                            clip: true
                            contentWidth: width
                            contentHeight: root.preview ? shown.implicitHeight : editor.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds

                            TextEdit {
                                id: editor

                                width: flick.width
                                visible: !root.preview && root.note !== null
                                wrapMode: TextEdit.Wrap
                                color: Theme.fg
                                selectionColor: Theme.accent
                                selectedTextColor: Theme.bg
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                selectByMouse: true
                                focus: visible
                                onTextChanged: if (!root.syncing) saveTimer.restart()
                                onCursorRectangleChanged: {
                                    if (cursorRectangle.y < flick.contentY)
                                        flick.contentY = cursorRectangle.y
                                    else if (cursorRectangle.y + cursorRectangle.height > flick.contentY + flick.height)
                                        flick.contentY = cursorRectangle.y + cursorRectangle.height - flick.height
                                }
                                Keys.onPressed: (event) => event.accepted = root.keyHandled(event)
                            }

                            Text {
                                id: shown

                                width: flick.width
                                visible: root.preview
                                textFormat: Text.MarkdownText
                                wrapMode: Text.Wrap
                                text: editor.text
                                color: Theme.fg
                                linkColor: Theme.accent
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }
                        }

                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            visible: root.note === null
                            text: UiState.tr("Нет заметок. Ctrl+N — новая.", "No notes. Ctrl+N makes one.")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: NotesState.deleteAsk.length > 0 ? Theme.accent : Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        text: NotesState.deleteAsk.length > 0
                              ? UiState.tr("Ctrl+Shift+D ещё раз — удалить заметку; Esc — отмена", "Ctrl+Shift+D again deletes the note; Esc cancels")
                              : UiState.tr("Ctrl+N новая   Ctrl+↑/↓ другая   Ctrl+E просмотр Markdown   Ctrl+Shift+D удалить   Esc закрыть", "Ctrl+N new   Ctrl+Up/Down switch   Ctrl+E Markdown preview   Ctrl+Shift+D delete   Esc closes")
                    }
                }
            }

            Keys.onPressed: (event) => event.accepted = root.keyHandled(event)
        }
    }
}
