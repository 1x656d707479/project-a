import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../"

Scope {
    id: root

    property var screens: []
    property string kind: "spacing"
    property int tolerance: 30
    property string active: ""
    property real cx: 0
    property real cy: 0
    property bool anchored: false
    property bool boxed: false
    property real ax: 0
    property real ay: 0
    property real bx: 0
    property real by: 0
    property string note: ""
    property string reading: ""
    readonly property bool running: Screenshot.overlayOpen && Screenshot.mode === "measure"
    readonly property var kinds: [
        { id: "bounds", icon: "󰩭", label: UiState.tr("Рамка · 1", "Bounds · 1") },
        { id: "spacing", icon: "󰆾", label: UiState.tr("Расстояния · 2", "Spacing · 2") },
        { id: "horizontal", icon: "󰡎", label: UiState.tr("По горизонтали · 3", "Horizontal · 3") },
        { id: "vertical", icon: "󰡏", label: UiState.tr("По вертикали · 4", "Vertical · 4") }
    ]

    onRunningChanged: {
        active = running ? Screenshot.focusedScreen() : ""
        const mon = Screenshot.monitorByName(active)
        cx = mon ? mon.width / 2 : 0
        cy = mon ? mon.height / 2 : 0
        anchored = false
        boxed = false
        note = ""
        reading = ""
    }

    function setKind(value) {
        if (kind === value && value !== "bounds")
            return
        anchored = false
        boxed = false
        reading = ""
        kind = value
    }

    function flash(text) {
        note = text
        fade.restart()
    }

    function adjust(delta) {
        tolerance = Math.max(0, Math.min(255, tolerance + delta))
        flash(UiState.tr("Допуск цвета: ", "Color tolerance: ") + tolerance)
    }

    function moveTo(screen, x, y) {
        if (active !== screen) {
            active = screen
            anchored = false
            boxed = false
        }
        cx = x
        cy = y
        if (anchored) {
            bx = x
            by = y
        }
    }

    function startBox() {
        anchored = true
        boxed = true
        ax = cx
        ay = cy
        bx = cx
        by = cy
    }

    function copy() {
        if (reading.length === 0)
            return
        Screenshot.copyText(reading)
        flash(UiState.tr("Скопировано: ", "Copied: ") + reading)
    }

    function confirm() {
        if (kind !== "bounds") {
            copy()
        } else if (anchored) {
            anchored = false
            copy()
        } else {
            startBox()
        }
    }

    Timer {
        id: fade

        interval: 1200
        onTriggered: root.note = ""
    }

    Variants {
        id: panels

        model: root.running ? root.screens : []

        PanelWindow {
            id: win

            required property var modelData

            readonly property var mon: Screenshot.monitorByName(modelData.name)
            readonly property bool primary: Screenshot.focusedScreen() === modelData.name
            readonly property bool here: root.active === modelData.name
            readonly property real sx: mon && mon.width > 0 ? mon.pixelWidth / mon.width : 1
            readonly property real sy: mon && mon.height > 0 ? mon.pixelHeight / mon.height : 1
            readonly property int px: mon ? Math.max(0, Math.min(mon.pixelWidth - 1, Math.floor(root.cx * sx))) : 0
            readonly property int py: mon ? Math.max(0, Math.min(mon.pixelHeight - 1, Math.floor(root.cy * sy))) : 0
            readonly property string url: mon && mon.file.length > 0 ? "file://" + mon.file : ""
            readonly property bool across: root.kind === "spacing" || root.kind === "horizontal"
            readonly property bool down: root.kind === "spacing" || root.kind === "vertical"
            readonly property bool boxing: root.kind === "bounds"
            property var wide: null
            property var tall: null
            readonly property real boxW: Math.abs(Math.floor(root.bx * sx) - Math.floor(root.ax * sx)) + 1
            readonly property real boxH: Math.abs(Math.floor(root.by * sy) - Math.floor(root.ay * sy)) + 1
            readonly property string value: {
                if (boxing)
                    return root.boxed ? boxW + "x" + boxH : ""
                if (root.kind === "horizontal")
                    return wide ? String(wide.size) : ""
                if (root.kind === "vertical")
                    return tall ? String(tall.size) : ""
                return wide && tall ? wide.size + "x" + tall.size : ""
            }

            function measure() {
                if (!here)
                    return
                wide = row.paintedAt === py ? row.edges(px, root.tolerance) : wide
                tall = column.paintedAt === px ? column.edges(py, root.tolerance) : tall
            }

            function stepBy(dx, dy) {
                const x = Math.max(0, Math.min(mon.pixelWidth - 1, px + dx))
                const y = Math.max(0, Math.min(mon.pixelHeight - 1, py + dy))
                root.moveTo(modelData.name, (x + 0.5) / sx, (y + 0.5) / sy)
            }

            onPxChanged: measure()
            onPyChanged: measure()
            onValueChanged: {
                if (here)
                    root.reading = value
            }
            onHereChanged: {
                measure()
                if (here)
                    root.reading = value
            }

            Connections {
                target: root

                function onToleranceChanged() {
                    win.measure()
                }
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

                objectName: "rulerStage"
                anchors.fill: parent
                focus: win.primary

                Keys.onPressed: (event) => {
                    const step = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
                    const target = panels.instances.find(p => p.modelData.name === root.active) || win
                    if (event.key === Qt.Key_Escape)
                        Screenshot.cancel()
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                        root.confirm()
                    else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4)
                        root.setKind(root.kinds[event.key - Qt.Key_1].id)
                    else if (event.key === Qt.Key_Left)
                        target.stepBy(-step, 0)
                    else if (event.key === Qt.Key_Right)
                        target.stepBy(step, 0)
                    else if (event.key === Qt.Key_Up)
                        target.stepBy(0, -step)
                    else if (event.key === Qt.Key_Down)
                        target.stepBy(0, step)
                    else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal)
                        root.adjust(5)
                    else if (event.key === Qt.Key_Minus)
                        root.adjust(-5)
                    else
                        return
                    event.accepted = true
                }

                RulerStrip {
                    id: row

                    url: win.url
                    span: win.mon ? win.mon.pixelWidth : 1
                    at: win.py
                    onScanned: win.measure()
                }

                RulerStrip {
                    id: column

                    url: win.url
                    vertical: true
                    span: win.mon ? win.mon.pixelHeight : 1
                    at: win.px
                    onScanned: win.measure()
                }

                Image {
                    anchors.fill: parent
                    source: win.url
                    cache: false
                    asynchronous: false
                    smooth: true
                }

                Item {
                    visible: win.here && win.across && win.wide !== null
                    x: win.wide ? win.wide.low / win.sx : 0
                    y: Math.round(root.cy)
                    width: win.wide ? win.wide.size / win.sx : 0

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.danger
                    }

                    Rectangle {
                        y: -6
                        width: 1
                        height: 13
                        color: Theme.danger
                    }

                    Rectangle {
                        x: parent.width - 1
                        y: -6
                        width: 1
                        height: 13
                        color: Theme.danger
                    }
                }

                Item {
                    visible: win.here && win.down && win.tall !== null
                    x: Math.round(root.cx)
                    y: win.tall ? win.tall.low / win.sy : 0
                    height: win.tall ? win.tall.size / win.sy : 0

                    Rectangle {
                        width: 1
                        height: parent.height
                        color: Theme.danger
                    }

                    Rectangle {
                        x: -6
                        width: 13
                        height: 1
                        color: Theme.danger
                    }

                    Rectangle {
                        x: -6
                        y: parent.height - 1
                        width: 13
                        height: 1
                        color: Theme.danger
                    }
                }

                Rectangle {
                    objectName: "rulerBox"
                    visible: win.here && win.boxing && root.boxed
                    x: Math.min(root.ax, root.bx)
                    y: Math.min(root.ay, root.by)
                    width: Math.abs(root.bx - root.ax) + 1
                    height: Math.abs(root.by - root.ay) + 1
                    color: Qt.alpha(Theme.danger, 0.12)
                    border.width: 1
                    border.color: Theme.danger
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.CrossCursor

                    onPositionChanged: (mouse) => root.moveTo(win.modelData.name, mouse.x, mouse.y)
                    onPressed: (mouse) => {
                        if (mouse.button === Qt.RightButton) {
                            Screenshot.cancel()
                            return
                        }
                        stage.forceActiveFocus()
                        root.moveTo(win.modelData.name, mouse.x, mouse.y)
                        if (win.boxing)
                            root.startBox()
                    }
                    onReleased: (mouse) => {
                        if (mouse.button !== Qt.LeftButton)
                            return
                        root.anchored = false
                        if (!win.boxing || win.boxW > 2 || win.boxH > 2)
                            root.copy()
                    }
                    onWheel: (wheel) => root.adjust(wheel.angleDelta.y > 0 ? 5 : -5)
                }

                Rectangle {
                    objectName: "rulerReading"
                    readonly property string label: root.note.length > 0 ? root.note : win.value.replace("x", " × ")
                    visible: win.here && label.length > 0
                    x: Math.max(4, Math.min(parent.width - width - 4, root.cx + 16))
                    y: Math.max(4, Math.min(parent.height - height - 4, root.cy + 16))
                    width: readingText.implicitWidth + 16
                    height: readingText.implicitHeight + 8
                    radius: Theme.radius(8)
                    color: Theme.popupBg
                    border.width: 1
                    border.color: Theme.popupBorder

                    Text {
                        id: readingText

                        anchors.centerIn: parent
                        text: parent.label
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font.family: Theme.monoFamily
                        font.pixelSize: Theme.fontSize
                    }
                }

                Rectangle {
                    visible: win.primary
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 48
                    width: bar.implicitWidth + 12
                    height: bar.implicitHeight + 12
                    radius: Theme.radius(14)
                    color: Theme.popupBg
                    border.width: 1
                    border.color: Theme.popupBorder

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    RowLayout {
                        id: bar

                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: root.kinds

                            ShotMenuButton {
                                required property var modelData

                                objectName: "ruler_" + modelData.id
                                implicitWidth: 36
                                plain: true
                                icon: modelData.icon
                                tip: modelData.label
                                lit: root.kind === modelData.id
                                onClicked: root.setKind(modelData.id)
                            }
                        }

                        ShotMenuButton {
                            objectName: "ruler_close"
                            implicitWidth: 36
                            plain: true
                            icon: "󰅖"
                            tip: UiState.tr("Закрыть · Esc", "Close · Esc")
                            onClicked: Screenshot.cancel()
                        }
                    }
                }
            }
        }
    }
}
