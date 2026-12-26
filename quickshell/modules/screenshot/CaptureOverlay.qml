import Quickshell
import Quickshell.Wayland
import QtQuick
import "../"

Scope {
    id: root

    property var screens: []

    RegionOverlay {
        screens: root.screens
    }

    RulerOverlay {
        screens: root.screens
    }

    Variants {
        model: Screenshot.overlayOpen && !Screenshot.tooling && Screenshot.mode !== "measure" ? root.screens : []

        PanelWindow {
            id: win

            required property var modelData

            readonly property var mon: Screenshot.monitorByName(modelData.name)
            readonly property bool primary: Screenshot.focusedScreen() === modelData.name
            readonly property string mode: Screenshot.mode
            readonly property bool regionLike: mode === "region"

            property bool has: false
            property bool dragging: false
            property real ax: 0
            property real ay: 0
            property real selX: 0
            property real selY: 0
            property real selW: 0
            property real selH: 0
            property bool hovered: false

            function clampSel() {
                selW = Math.max(1, Math.min(width, selW))
                selH = Math.max(1, Math.min(height, selH))
                selX = Math.max(0, Math.min(width - selW, selX))
                selY = Math.max(0, Math.min(height - selH, selY))
            }

            function finish() {
                if (mode === "monitor") {
                    Screenshot.select(modelData.name, 0, 0, width, height)
                } else if (has) {
                    Screenshot.select(modelData.name, Math.round(selX), Math.round(selY), Math.round(selW), Math.round(selH))
                } else {
                    Screenshot.select(modelData.name, 0, 0, width, height)
                }
            }

            function step(dx, dy, resize) {
                if (!regionLike)
                    return
                if (!has) {
                    selW = Math.min(400, width)
                    selH = Math.min(300, height)
                    selX = (width - selW) / 2
                    selY = (height - selH) / 2
                    has = true
                    return
                }
                if (resize) {
                    selW += dx
                    selH += dy
                } else {
                    selX += dx
                    selY += dy
                }
                clampSel()
            }

            screen: modelData
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-screenshot"
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Item {
                id: stage

                objectName: "captureStage"
                anchors.fill: parent
                focus: win.primary

                Keys.onPressed: (event) => {
                    const fine = (event.modifiers & Qt.ControlModifier) ? 1 : 10
                    const resize = (event.modifiers & Qt.ShiftModifier) !== 0
                    if (event.key === Qt.Key_Escape) {
                        Screenshot.cancel()
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        win.finish()
                    } else if (event.key === Qt.Key_Left) {
                        win.step(-fine, 0, resize)
                    } else if (event.key === Qt.Key_Right) {
                        win.step(fine, 0, resize)
                    } else if (event.key === Qt.Key_Up) {
                        win.step(0, -fine, resize)
                    } else if (event.key === Qt.Key_Down) {
                        win.step(0, fine, resize)
                    } else {
                        return
                    }
                    event.accepted = true
                }

                Image {
                    anchors.fill: parent
                    source: win.mon && win.mon.file.length > 0 ? "file://" + win.mon.file : ""
                    cache: false
                    asynchronous: false
                    smooth: true
                }

                Rectangle {
                    anchors.fill: parent
                    visible: !win.regionLike || !win.has
                    color: Theme.bg
                    opacity: win.mode === "monitor" && win.hovered ? 0.05 : 0.4
                }

                Item {
                    anchors.fill: parent
                    visible: win.regionLike && win.has

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width
                        height: win.selY
                        color: Theme.bg
                        opacity: 0.4
                    }

                    Rectangle {
                        x: 0
                        y: win.selY + win.selH
                        width: parent.width
                        height: parent.height - y
                        color: Theme.bg
                        opacity: 0.4
                    }

                    Rectangle {
                        x: 0
                        y: win.selY
                        width: win.selX
                        height: win.selH
                        color: Theme.bg
                        opacity: 0.4
                    }

                    Rectangle {
                        x: win.selX + win.selW
                        y: win.selY
                        width: parent.width - x
                        height: win.selH
                        color: Theme.bg
                        opacity: 0.4
                    }

                    Rectangle {
                        objectName: "captureSelection"
                        x: win.selX - 1
                        y: win.selY - 1
                        width: win.selW + 2
                        height: win.selH + 2
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accent
                    }
                }

                Rectangle {
                    visible: win.mode === "monitor" && win.hovered
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 4
                    border.color: Theme.accent
                }

                Rectangle {
                    readonly property string label: win.has ? Math.round(win.selW) + " × " + Math.round(win.selH) : ""
                    visible: label.length > 0
                    x: Math.max(4, Math.min(parent.width - width - 4, win.selX))
                    y: Math.max(4, Math.min(parent.height - height - 4, win.selY + win.selH + 6))
                    width: Math.min(420, sizeText.implicitWidth + 16)
                    height: sizeText.implicitHeight + 8
                    radius: Theme.radius(8)
                    color: Theme.popupBg
                    border.width: 1
                    border.color: Theme.popupBorder

                    Text {
                        id: sizeText

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 404)
                        text: parent.label
                        color: Theme.fg
                        font.family: Theme.monoFamily
                        font.pixelSize: Theme.fontSize
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: win.primary
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 48
                    width: hint.implicitWidth + 28
                    height: hint.implicitHeight + 14
                    radius: height / 2
                    color: Theme.popupBg
                    border.width: 1
                    border.color: Theme.popupBorder

                    Text {
                        id: hint

                        anchors.centerIn: parent
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        text: win.mode === "monitor"
                                ? UiState.tr("Нажмите на монитор · Enter — этот монитор · Esc — отмена", "Click a monitor · Enter this monitor · Esc cancel")
                                : UiState.tr("Выделите область · стрелки двигают, Shift+стрелки меняют размер · Enter — снять (без выделения весь монитор) · Esc — отмена", "Drag a region · arrows move, Shift+arrows resize · Enter capture (no region: whole monitor) · Esc cancel")
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.CrossCursor

                    onEntered: win.hovered = true
                    onExited: win.hovered = false

                    onPositionChanged: (mouse) => {
                        if (!win.dragging)
                            return
                        win.selX = Math.min(win.ax, mouse.x)
                        win.selY = Math.min(win.ay, mouse.y)
                        win.selW = Math.abs(mouse.x - win.ax)
                        win.selH = Math.abs(mouse.y - win.ay)
                        win.has = win.selW >= 2 && win.selH >= 2
                    }

                    onPressed: (mouse) => {
                        if (mouse.button === Qt.RightButton) {
                            Screenshot.cancel()
                            return
                        }
                        stage.forceActiveFocus()
                        if (win.regionLike) {
                            win.dragging = true
                            win.ax = mouse.x
                            win.ay = mouse.y
                            win.has = false
                        }
                    }

                    onReleased: (mouse) => {
                        if (mouse.button !== Qt.LeftButton)
                            return
                        if (win.mode === "monitor") {
                            win.finish()
                            return
                        }
                        win.dragging = false
                        if (win.mode === "region" && win.has)
                            win.finish()
                    }
                }
            }
        }
    }
}
