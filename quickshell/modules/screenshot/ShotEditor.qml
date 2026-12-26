import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Scope {
    id: root

    property var screens: []

    LazyLoader {
        active: Screenshot.editorOpen

        PanelWindow {
            id: win

            readonly property var ed: ShotEditorState
            readonly property real fit: Math.min(1, viewport.width / Math.max(1, ed.view.width), viewport.height / Math.max(1, ed.view.height))

            function save(copyOnly) {
                if (ed.exporting)
                    return
                if (ed.editingText)
                    ed.commitText(textInput.text)
                if (ed.draft)
                    ed.end()
                ed.exporting = true
                onlyCopy = copyOnly
                painted.restart()
            }

            property bool onlyCopy: false
            property var strip: null
            readonly property bool asking: imageDialog.open || emojiDialog.open

            Timer {
                id: flattened

                interval: 120
                onTriggered: win.cutStrip()
            }

            function cutStrip() {
                const job = strip
                const path = Screenshot.workPath("flat")
                const failed = () => {
                    ed.exporting = false
                    Screenshot.fail(UiState.tr("Не удалось записать ", "Cannot write ") + path)
                }
                const started = canvas.grabToImage(result => {
                    if (!result.saveToFile(path))
                        return failed()
                    Screenshot.cut(path, job.vertical, job.from, job.to)
                }, Qt.size(canvas.width, canvas.height))
                if (!started)
                    failed()
            }

            function exportPicture() {
                const copyOnly = onlyCopy
                const path = Screenshot.workPath(copyOnly ? "copy" : "edited")
                const failed = () => {
                    ed.exporting = false
                    Screenshot.fail(UiState.tr("Не удалось записать ", "Cannot write ") + path)
                }
                const started = exportArea.grabToImage(result => {
                    if (!result.saveToFile(path))
                        return failed()
                    ed.exporting = false
                    Screenshot.keep(path, copyOnly)
                    Screenshot.closeEditor()
                }, Qt.size(ed.view.width, ed.view.height))
                if (!started)
                    failed()
            }

            Timer {
                id: painted

                interval: 120
                onTriggered: win.exportPicture()
            }

            function handleKey(event) {
                if (ed.editingText) {
                    event.accepted = true
                    return
                }
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                const shift = (event.modifiers & Qt.ShiftModifier) !== 0
                const stepSize = ctrl ? 1 : 10
                const letter = ed.letterOf(event)
                if (event.key === Qt.Key_Escape) {
                    if (ed.draft)
                        ed.draft = null
                    else
                        Screenshot.closeEditor()
                } else if (ctrl && letter === "S") {
                    save(false)
                } else if (ctrl && letter === "C") {
                    save(true)
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    save(false)
                } else if (event.key === Qt.Key_Tab) {
                    ed.selectNext(1)
                } else if (event.key === Qt.Key_Backtab) {
                    ed.selectNext(-1)
                } else if (ed.tool === "crop" && (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
                    ed.pushEdge(event.key === Qt.Key_Left ? -1 : (event.key === Qt.Key_Right ? 1 : 0), event.key === Qt.Key_Up ? -1 : (event.key === Qt.Key_Down ? 1 : 0), shift, stepSize)
                } else if (event.key === Qt.Key_Left) {
                    ed.moveSelected(-stepSize, 0, shift)
                } else if (event.key === Qt.Key_Right) {
                    ed.moveSelected(stepSize, 0, shift)
                } else if (event.key === Qt.Key_Up) {
                    ed.moveSelected(0, -stepSize, shift)
                } else if (event.key === Qt.Key_Down) {
                    ed.moveSelected(0, stepSize, shift)
                } else if (!ed.sharedKey(event)) {
                    return
                }
                event.accepted = true
            }

            screen: root.screens.find(s => s.name === Screenshot.editorScreen) || root.screens[0] || null
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-screenshot-editor"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Component.onCompleted: {
                ed.areaItem = exportArea
                ed.reset(false, 0, 0)
                ed.baseFile = Screenshot.editorFile
                if (canvas.ready) {
                    ed.baseWidth = canvas.width
                    ed.baseHeight = canvas.height
                } else {
                    const message = UiState.tr("Не удалось открыть картинку ", "Cannot open the image ") + Screenshot.editorFile
                    Qt.callLater(() => {
                        Screenshot.closeEditor()
                        Screenshot.fail(message)
                    })
                }
            }

            Component.onDestruction: {
                if (ed.areaItem === exportArea)
                    ed.areaItem = null
            }

            Connections {
                target: win.ed

                function onSaveRequested(copyOnly) {
                    win.save(copyOnly)
                }

                function onColorRequested(second) {
                    colorDialog.second = second
                    colorDialog.begin(second ? win.ed.fillColor : win.ed.penColor)
                }

                function onImageRequested() {
                    imageDialog.begin()
                }

                function onEmojiRequested() {
                    emojiDialog.begin()
                }

                function onCutRequested(vertical, from, to) {
                    if (win.ed.exporting)
                        return
                    win.strip = { vertical: vertical, from: from, to: to }
                    win.ed.selected = -1
                    win.ed.exporting = true
                    flattened.restart()
                }
            }

            Connections {
                target: Screenshot

                function onCutDone(file) {
                    win.ed.exporting = false
                    if (file.length > 0)
                        win.ed.replaceBase(file, win.strip.vertical, win.strip.to - win.strip.from)
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.bg
                opacity: 0.94
            }

            Item {
                id: keyRoot

                objectName: "shotEditor"
                anchors.fill: parent
                focus: !win.ed.editingText

                Keys.onPressed: (event) => win.handleKey(event)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    ShotToolbar {
                        z: 2
                        Layout.alignment: Qt.AlignHCenter
                        limit: win.width - 32
                        onUsed: keyRoot.forceActiveFocus()
                    }

                    Item {
                        id: viewport

                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            x: exportArea.x - 1
                            y: exportArea.y - 1
                            width: exportArea.width * win.fit + 2
                            height: exportArea.height * win.fit + 2
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.popupBorder
                        }

                        Item {
                            id: exportArea

                            objectName: "shotArea"
                            width: win.ed.view.width
                            height: win.ed.view.height
                            x: Math.round((viewport.width - width * win.fit) / 2)
                            y: Math.round((viewport.height - height * win.fit) / 2)
                            scale: win.fit
                            transformOrigin: Item.TopLeft
                            clip: true

                            ShotCanvas {
                                id: canvas

                                x: -win.ed.view.x
                                y: -win.ed.view.y
                                file: win.ed.baseFile.length > 0 ? win.ed.baseFile : Screenshot.editorFile
                                onWidthChanged: {
                                    if (width > 0)
                                        win.ed.baseWidth = width
                                }
                                onHeightChanged: {
                                    if (height > 0)
                                        win.ed.baseHeight = height
                                }
                                onHexChanged: {
                                    win.ed.sampled = hex
                                    if (win.ed.draft && win.ed.draft.tool === "eraser")
                                        win.ed.draft = Object.assign({}, win.ed.draft, { color: hex })
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.CrossCursor
                                    acceptedButtons: Qt.LeftButton
                                    hoverEnabled: true

                                    onPressed: (mouse) => {
                                        keyRoot.forceActiveFocus()
                                        if (win.ed.editingText) {
                                            win.ed.commitText(textInput.text)
                                            return
                                        }
                                        canvas.look(mouse.x, mouse.y)
                                        win.ed.begin(mouse.x, mouse.y)
                                    }
                                    onPositionChanged: (mouse) => {
                                        if (!(win.ed.draft && win.ed.draft.tool === "eraser"))
                                            canvas.look(mouse.x, mouse.y)
                                        if (pressed)
                                            win.ed.drag(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                                    }
                                    onReleased: win.ed.end()
                                }

                                ShotTextInput {
                                    id: textInput

                                    returnTo: keyRoot
                                }
                            }
                        }

                        ShotSelectHandles {
                            visible: win.ed.tool === "select" && !win.ed.exporting
                            anchors.fill: parent
                            fit: win.fit
                            offsetX: exportArea.x
                            offsetY: exportArea.y
                            onUsed: keyRoot.forceActiveFocus()
                        }

                        ShotCropHandles {
                            visible: win.ed.tool === "crop" && !win.ed.exporting
                            x: exportArea.x
                            y: exportArea.y
                            width: win.ed.view.width * win.fit
                            height: win.ed.view.height * win.fit
                            fit: win.fit
                            onUsed: keyRoot.forceActiveFocus()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: UiState.tr("Буквы — инструменты · , и . — цвета, Z — поменять местами · - и + — толщина · X — заливка и обводка · U — вырезать полосу · C — обрезка: тяните края, стрелка сдвигает свой край внутрь, Shift+стрелка наружу · Insert — добавить в центр · V — выбор: тяните фигуру или её точки · Tab — выбрать фигуру, стрелки двигают, Shift+стрелки меняют размер, Delete — удалить · Ctrl+Z / Ctrl+Y · Enter — сохранить · Ctrl+C — скопировать · Esc — закрыть",
                                             "Letters pick tools · , and . colors, Z swap · - and + width · X fill and outline · U cuts out a strip · C crop: drag the edges, an arrow moves its edge in, Shift+arrow out · Insert adds in the center · V select: drag a shape or its handles · Tab selects a shape, arrows move, Shift+arrows resize, Delete removes · Ctrl+Z / Ctrl+Y · Enter save · Ctrl+C copy · Esc close")
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            text: Math.round(win.ed.view.width) + " × " + Math.round(win.ed.view.height)
                            color: Theme.subtle
                            font.family: Theme.monoFamily
                            font.pixelSize: 11
                        }

                        KitButton {
                            objectName: "shotCancel"
                            label: UiState.tr("Закрыть", "Close")
                            activeFocusOnTab: false
                            onClicked: Screenshot.closeEditor()
                        }

                        KitButton {
                            objectName: "shotCopy"
                            label: UiState.tr("Скопировать", "Copy")
                            activeFocusOnTab: false
                            onClicked: win.save(true)
                        }

                        KitButton {
                            objectName: "shotSave"
                            label: UiState.tr("Сохранить", "Save")
                            primary: true
                            activeFocusOnTab: false
                            onClicked: win.save(false)
                        }
                    }
                }
            }

            ShotImageDialog {
                id: imageDialog

                objectName: "shotImageDialog"
                anchors.fill: parent
                backdrop: keyRoot
            }

            ShotEmojiDialog {
                id: emojiDialog

                objectName: "shotEmojiDialog"
                anchors.fill: parent
                backdrop: keyRoot
            }

            KitColorDialog {
                id: colorDialog

                recent: win.ed.recentColors

                objectName: "shotColorDialog"
                anchors.fill: parent
                title: UiState.tr("Цвет", "Color")
                backdrop: keyRoot
                property bool second: false

                onPicked: (hex) => win.ed.setColor(hex, second)
            }
        }
    }
}
