import Quickshell
import Quickshell.Wayland
import QtQuick
import "../"
import "../kit"

Scope {
    id: root

    property var screens: []
    property string keyScreen: ""

    function nextScreen(from, step) {
        const names = Screenshot.monitors.map(m => m.name)
        if (names.length < 2)
            return false
        keyScreen = names[(names.indexOf(from) + step + names.length) % names.length]
        return true
    }

    Connections {
        target: Screenshot

        function onOverlayOpenChanged() {
            if (!Screenshot.overlayOpen)
                root.keyScreen = ""
        }
    }

    Variants {
        model: Screenshot.overlayOpen && Screenshot.tooling ? root.screens : []

        PanelWindow {
            id: win

            required property var modelData

            readonly property var ed: ShotEditorState
            readonly property var mon: Screenshot.monitorByName(modelData.name)
            readonly property bool primary: (root.keyScreen.length > 0 ? root.keyScreen : Screenshot.focusedScreen()) === modelData.name
            readonly property var winList: Screenshot.windowsOn(modelData.name)
            readonly property bool regionTool: ed.tool === "region"
            readonly property bool own: ed.screen === modelData.name
            readonly property bool foreign: !own && (ed.items.length > 0 || ed.draft !== null)
            readonly property bool busyPointer: pressedDown || anchored
            readonly property real toPixel: canvas.width > 0 && width > 0 ? canvas.width / width : 1

            property bool placed: false
            property real curX: 0
            property real curY: 0
            property bool anchored: false
            property bool pressedDown: false
            property bool has: false
            property real ax: 0
            property real ay: 0
            property real selX: 0
            property real selY: 0
            property real selW: 0
            property real selH: 0
            property int hoverIndex: -1
            property bool taking: false
            property rect wanted: Qt.rect(0, 0, 0, 0)
            property bool warned: false
            property bool carrying: false
            property int level: -1
            readonly property bool asking: imageDialog.open || emojiDialog.open
            readonly property var chain: placed && regionTool && !has ? elementChain(curX, curY) : []
            readonly property var element: level >= 0 && chain.length > 0 ? chain[Math.min(level, chain.length - 1)] : null
            readonly property var targetRect: !regionTool || has ? null
                : (element ? element : (hoverIndex >= 0 && hoverIndex < winList.length ? windowRect(winList[hoverIndex]) : null))

            function elementChain(x, y) {
                const list = Screenshot.elements[modelData.name] || []
                const bound = hoverIndex >= 0 && hoverIndex < winList.length ? windowRect(winList[hoverIndex]) : { x: 0, y: 0, w: width, h: height }
                const out = []
                for (let i = 0; i < list.length; ++i) {
                    const e = { x: list[i].x / toPixel, y: list[i].y / toPixel, w: list[i].w / toPixel, h: list[i].h / toPixel }
                    if (x < e.x || y < e.y || x >= e.x + e.w || y >= e.y + e.h)
                        continue
                    if (e.x < bound.x - 2 || e.y < bound.y - 2 || e.x + e.w > bound.x + bound.w + 2 || e.y + e.h > bound.y + bound.h + 2 || e.w * e.h > bound.w * bound.h * 0.95)
                        continue
                    out.push(e)
                }
                out.sort((a, b) => b.w * b.h - a.w * a.h)
                return out
            }

            function deeper(step) {
                if (!placed) {
                    const r = hoverIndex >= 0 && hoverIndex < winList.length ? windowRect(winList[hoverIndex]) : { x: 0, y: 0, w: width, h: height }
                    point(r.x + r.w / 2, r.y + r.h / 2)
                }
                if (chain.length === 0)
                    return false
                level = Math.max(-1, Math.min(chain.length - 1, level + step))
                return true
            }

            Timer {
                id: warning

                interval: 4000
                onTriggered: win.warned = false
            }

            function warn() {
                warned = true
                warning.restart()
            }

            Timer {
                id: painted

                interval: 120
                onTriggered: win.exportShapes()
            }

            function windowRect(w) {
                const x = Math.max(0, w.x)
                const y = Math.max(0, w.y)
                return { x: x, y: y, w: Math.min(width, w.x + w.w) - x, h: Math.min(height, w.y + w.h) - y }
            }

            function hoverAt(x, y) {
                const w = Screenshot.windowAt(modelData.name, x, y)
                hoverIndex = w ? winList.indexOf(w) : -1
            }

            function cycle(step) {
                if (winList.length === 0)
                    return
                level = -1
                hoverIndex = hoverIndex < 0 ? (step > 0 ? 0 : winList.length - 1) : (hoverIndex + step + winList.length) % winList.length
                const r = windowRect(winList[hoverIndex])
                placed = true
                curX = Math.round(r.x + r.w / 2)
                curY = Math.round(r.y + r.h / 2)
                anchored = false
                has = false
            }

            function take(x, y, w, h) {
                if (taking || w < 2 || h < 2)
                    return
                if (foreign)
                    return warn()
                taking = true
                if (!own || ed.items.length === 0) {
                    Screenshot.select(modelData.name, x, y, w, h)
                    return
                }
                ed.selected = -1
                ed.exporting = true
                wanted = Qt.rect(x, y, w, h)
                painted.restart()
            }

            function exportShapes() {
                const path = Screenshot.workPath("annotated")
                const area = wanted
                const started = canvas.grabToImage(result => {
                    if (!Screenshot.overlayOpen)
                        return
                    if (!result.saveToFile(path)) {
                        Screenshot.fail(UiState.tr("Не удалось записать ", "Cannot write ") + path)
                        return
                    }
                    Screenshot.select(modelData.name, area.x, area.y, area.width, area.height, path)
                }, Qt.size(canvas.width, canvas.height))
                if (!started)
                    Screenshot.fail(UiState.tr("Не удалось записать ", "Cannot write ") + path)
            }

            function commit() {
                if (ed.editingText)
                    ed.commitText(textInput.text)
                if (ed.draft)
                    ed.end()
                pressedDown = false
                if (!regionTool)
                    anchored = false
            }

            function takeMonitor() {
                take(0, 0, width, height)
            }

            function takeWindow() {
                const r = targetRect
                if (!r)
                    return false
                if (!element && hoverIndex >= 0 && hoverIndex < winList.length)
                    Screenshot.pickedWindow = winList[hoverIndex]
                take(Math.round(r.x), Math.round(r.y), Math.round(r.w), Math.round(r.h))
                return true
            }

            function finish() {
                if (!own && (ed.items.length > 0 || ed.draft)) {
                    ed.finishRequested()
                    return
                }
                commit()
                if (has)
                    take(Math.round(selX), Math.round(selY), Math.round(selW), Math.round(selH))
                else if (!regionTool || !takeWindow())
                    takeMonitor()
            }

            function stretch(x, y, square) {
                let w = x - ax
                let h = y - ay
                if (square) {
                    const side = Math.max(Math.abs(w), Math.abs(h))
                    w = w < 0 ? -side : side
                    h = h < 0 ? -side : side
                }
                selX = Math.max(0, Math.min(ax, ax + w))
                selY = Math.max(0, Math.min(ay, ay + h))
                selW = Math.min(width - selX, Math.abs(w))
                selH = Math.min(height - selY, Math.abs(h))
                has = selW >= 4 && selH >= 4
            }

            function point(x, y, square) {
                const nextX = Math.max(0, Math.min(width, x))
                const nextY = Math.max(0, Math.min(height, y))
                if (carrying && pressedDown && has) {
                    ax += nextX - curX
                    ay += nextY - curY
                }
                placed = true
                curX = nextX
                curY = nextY
                if (!(ed.draft && ed.draft.tool === "eraser"))
                    canvas.look(curX * toPixel, curY * toPixel)
                if (regionTool) {
                    if (anchored || pressedDown)
                        stretch(curX, curY, square === true)
                    if (!has) {
                        const before = hoverIndex
                        hoverAt(curX, curY)
                        if (hoverIndex !== before)
                            level = -1
                    }
                } else if (anchored || pressedDown) {
                    ed.drag(curX * toPixel, curY * toPixel, square === true)
                }
            }

            function startAt(x, y) {
                if (foreign) {
                    warn()
                    return false
                }
                if (regionTool) {
                    ax = x
                    ay = y
                    has = false
                    return true
                }
                if (ed.editingText) {
                    if (own)
                        ed.commitText(textInput.text)
                    return false
                }
                if (!ed.useScreen(modelData.name, canvas.width, canvas.height))
                    return false
                ed.begin(x * toPixel, y * toPixel)
                return ed.draft !== null || ed.moving !== null
            }

            function space() {
                if (!placed)
                    point(width / 2, height / 2)
                if (!anchored) {
                    anchored = startAt(curX, curY)
                    return
                }
                anchored = false
                if (!regionTool)
                    ed.end()
                else if (has)
                    finish()
            }

            property real turned: 0

            function scroll(delta, modifiers) {
                if (!regionTool || delta === 0)
                    return
                turned = turned * delta < 0 ? delta : turned + delta
                if (Math.abs(turned) < 120)
                    return
                const up = turned > 0
                turned = 0
                if (modifiers & Qt.AltModifier)
                    deeper(up ? -1 : 1)
                else
                    ed.turnMagnifier(up, (modifiers & Qt.ControlModifier) !== 0)
            }

            function arrow(dx, dy) {
                if (ed.tool === "select" && !anchored && own && ed.selected >= 0) {
                    ed.moveSelected(dx * toPixel, dy * toPixel, false)
                    return
                }
                if (!placed)
                    point(width / 2, height / 2)
                else
                    point(curX + dx, curY + dy)
            }

            function back() {
                if (ed.draft)
                    ed.draft = null
                else if (!anchored && !regionTool && own && placed && ed.removeAt(curX * toPixel, curY * toPixel))
                    return
                else if (!anchored && !has)
                    return Screenshot.cancel()
                anchored = false
                has = false
            }

            function handleKey(event) {
                if (ed.editingText) {
                    event.accepted = true
                    return
                }
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
                const step = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
                const letter = ed.letterOf(event)
                if (event.key === Qt.Key_Escape) {
                    back()
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    finish()
                } else if (event.key === Qt.Key_Space) {
                    if (pressedDown && regionTool)
                        carrying = true
                    else if (!event.isAutoRepeat)
                        space()
                } else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                    if (!root.nextScreen(modelData.name, event.key === Qt.Key_Tab ? 1 : -1))
                        return
                    anchored = false
                    if (!foreign)
                        has = false
                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    if (!regionTool) {
                        anchored = false
                        ed.setTool("region")
                    } else {
                        cycle(event.key === Qt.Key_Tab ? 1 : -1)
                    }
                } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                    const way = event.key === Qt.Key_PageDown ? 1 : -1
                    if (regionTool) {
                        if (!deeper(way))
                            cycle(way)
                    } else if (own)
                        ed.selectNext(way)
                } else if (ctrl && ed.tool === "select" && own && ed.selected >= 0 && (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
                    ed.moveSelected((event.key === Qt.Key_Left ? -step : (event.key === Qt.Key_Right ? step : 0)) * toPixel, (event.key === Qt.Key_Up ? -step : (event.key === Qt.Key_Down ? step : 0)) * toPixel, true)
                } else if (event.key === Qt.Key_Left) {
                    arrow(-step, 0)
                } else if (event.key === Qt.Key_Right) {
                    arrow(step, 0)
                } else if (event.key === Qt.Key_Up) {
                    arrow(0, -step)
                } else if (event.key === Qt.Key_Down) {
                    arrow(0, step)
                } else if (regionTool && (letter === "[" || letter === "]")) {
                    ed.turnMagnifier(letter === "]", ctrl)
                } else if (!ctrl && letter === "G") {
                    ed.toggleCrosshair()
                } else if (!ctrl && regionTool && letter === "M") {
                    takeMonitor()
                } else {
                    if (event.key === Qt.Key_Insert && !ed.useScreen(modelData.name, canvas.width, canvas.height))
                        return
                    if (Screenshot.next === "record" || !ed.sharedKey(event))
                        return
                    if (!regionTool && !ed.draft)
                        anchored = false
                }
                event.accepted = true
            }

            screen: modelData
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-screenshot"
            WlrLayershell.keyboardFocus: (ed.editingText || asking ? own : primary) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            onPrimaryChanged: {
                if (primary)
                    stage.forceActiveFocus()
            }
            onWidthChanged: preselect()
            Component.onCompleted: preselect()

            function preselect() {
                if (Screenshot.mode === "window" && primary && width > 0 && height > 0 && hoverIndex < 0)
                    cycle(1)
            }

            Connections {
                target: win.ed

                function onColorRequested(second) {
                    if (!win.primary)
                        return
                    colorDialog.second = second
                    colorDialog.begin(second ? win.ed.fillColor : win.ed.penColor)
                }

                function onImageRequested() {
                    if (win.own)
                        imageDialog.begin()
                }

                function onEmojiRequested() {
                    if (win.own)
                        emojiDialog.begin()
                }

                function onFinishRequested() {
                    if (win.own)
                        win.finish()
                }

                function onToolChanged() {
                    win.anchored = false
                    win.has = false
                    win.level = -1
                }
            }

            Item {
                id: stage

                objectName: "captureStage"
                anchors.fill: parent
                focus: win.primary && !win.ed.editingText

                Keys.onPressed: (event) => win.handleKey(event)
                Keys.onReleased: (event) => {
                    if (event.key === Qt.Key_Space && !event.isAutoRepeat)
                        win.carrying = false
                }

                Item {
                    width: canvas.width
                    height: canvas.height
                    scale: 1 / win.toPixel
                    transformOrigin: Item.TopLeft

                    ShotCanvas {
                        id: canvas

                        file: win.mon ? win.mon.file : ""
                        active: win.own
                        onHexChanged: {
                            if (!win.placed)
                                return
                            win.ed.sampled = hex
                            if (win.ed.draft && win.ed.draft.tool === "eraser")
                                win.ed.draft = Object.assign({}, win.ed.draft, { color: hex })
                        }

                        ShotTextInput {
                            id: textInput

                            visible: win.own && win.ed.editingText
                            focus: visible
                            returnTo: stage
                        }
                    }
                }

                Item {
                    anchors.fill: parent
                    visible: win.regionTool

                    Rectangle {
                        width: parent.width
                        height: win.has ? win.selY : parent.height
                        color: Theme.pickerBlack
                        opacity: 0.2
                    }

                    Rectangle {
                        visible: win.has
                        y: win.selY + win.selH
                        width: parent.width
                        height: parent.height - y
                        color: Theme.pickerBlack
                        opacity: 0.2
                    }

                    Rectangle {
                        visible: win.has
                        y: win.selY
                        width: win.selX
                        height: win.selH
                        color: Theme.pickerBlack
                        opacity: 0.2
                    }

                    Rectangle {
                        visible: win.has
                        x: win.selX + win.selW
                        y: win.selY
                        width: parent.width - x
                        height: win.selH
                        color: Theme.pickerBlack
                        opacity: 0.2
                    }
                }

                ShotOutline {
                    objectName: "captureSelection"
                    visible: win.has
                    x: win.selX - 1
                    y: win.selY - 1
                    width: win.selW + 2
                    height: win.selH + 2
                }

                ShotOutline {
                    id: target

                    readonly property var r: win.targetRect

                    objectName: "captureWindow"
                    visible: r !== null
                    x: r ? r.x : 0
                    y: r ? r.y : 0
                    width: r ? r.w : 0
                    height: r ? r.h : 0
                    fill: Qt.alpha(Theme.accent, 0.08)
                    corner: Theme.radius(8)
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.CrossCursor

                    onPositionChanged: (mouse) => win.point(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0)
                    onWheel: (wheel) => win.scroll(wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x, wheel.modifiers)
                    onExited: {
                        if (!win.pressedDown && !win.anchored)
                            win.placed = false
                    }

                    onPressed: (mouse) => {
                        stage.forceActiveFocus()
                        if (mouse.button === Qt.MiddleButton) {
                            win.ed.toggleRegion()
                        } else if (mouse.button === Qt.RightButton) {
                            if (!win.own || !win.ed.removeAt(mouse.x * win.toPixel, mouse.y * win.toPixel))
                                Screenshot.cancel()
                        } else {
                            win.anchored = false
                            win.point(mouse.x, mouse.y)
                            win.pressedDown = win.startAt(win.curX, win.curY)
                        }
                    }

                    onReleased: (mouse) => {
                        if (mouse.button !== Qt.LeftButton || !win.pressedDown)
                            return
                        win.pressedDown = false
                        win.carrying = false
                        if (!win.regionTool) {
                            win.ed.end()
                            return
                        }
                        if (win.has)
                            win.finish()
                        else {
                            win.hoverAt(win.curX, win.curY)
                            win.takeWindow()
                        }
                    }
                }

                ShotSelectHandles {
                    visible: win.own && win.ed.tool === "select" && !win.ed.exporting
                    anchors.fill: parent
                    fit: 1 / win.toPixel
                    onUsed: stage.forceActiveFocus()
                }

                ShotToolbar {
                    z: 2
                    visible: win.primary && !win.busyPointer && Screenshot.next !== "record"
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 48
                    limit: stage.width - 32
                    onUsed: stage.forceActiveFocus()
                }

                Rectangle {
                    objectName: "captureHint"
                    visible: win.warned
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 24
                    width: Math.min(parent.width - 32, hint.implicitWidth + 28)
                    height: hint.height + 14
                    radius: Theme.radius(14)
                    color: Theme.popupBg
                    border.width: 1
                    border.color: Theme.popupBorder

                    Text {
                        id: hint

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, stage.width - 60)
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        text: UiState.tr("Фигуры нарисованы на другом мониторе: Enter снимет его, Ctrl+Z уберёт фигуры", "The shapes are on another monitor: Enter captures it, Ctrl+Z removes them")
                    }
                }

                Rectangle {
                    visible: win.ed.crosshair && win.placed
                    x: Math.round(win.curX)
                    width: 1
                    height: parent.height
                    color: Qt.alpha(Theme.pickerWhite, 0.8)

                    Rectangle {
                        x: 1
                        width: 1
                        height: parent.height
                        color: Qt.alpha(Theme.pickerBlack, 0.6)
                    }
                }

                Rectangle {
                    visible: win.ed.crosshair && win.placed
                    y: Math.round(win.curY)
                    width: parent.width
                    height: 1
                    color: Qt.alpha(Theme.pickerWhite, 0.8)

                    Rectangle {
                        y: 1
                        width: parent.width
                        height: 1
                        color: Qt.alpha(Theme.pickerBlack, 0.6)
                    }
                }

                Rectangle {
                    readonly property string size: win.has ? Math.round(win.selW) + " × " + Math.round(win.selH)
                        : (target.r ? Math.round(target.r.w) + " × " + Math.round(target.r.h) : "")
                    readonly property string title: win.has || !target.r ? ""
                        : (win.element ? UiState.tr("Элемент ", "Element ") + (Math.min(win.level, win.chain.length - 1) + 1) + "/" + win.chain.length
                            : (win.hoverIndex >= 0 && win.hoverIndex < win.winList.length ? win.winList[win.hoverIndex].title : ""))
                    readonly property real above: (win.has ? win.selY : (target.r ? target.r.y : 0)) - height - 6

                    objectName: "captureLabel"
                    visible: size.length > 0
                    x: Math.max(4, Math.min(parent.width - width - 4, win.has ? win.selX : (target.r ? target.r.x : 0)))
                    y: Math.max(4, Math.min(parent.height - height - 4, above >= 4 || win.has ? above : (target.r ? target.r.y + 8 : 0)))
                    width: caption.width + 16
                    height: caption.height + 8
                    radius: Theme.radius(8)
                    color: Theme.popupBg
                    border.width: 1
                    border.color: Theme.popupBorder

                    Row {
                        id: caption

                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            visible: text.length > 0
                            width: Math.min(implicitWidth, 300)
                            text: parent.parent.title
                            textFormat: Text.PlainText
                            color: Theme.fg
                            font.family: Theme.monoFamily
                            font.pixelSize: Theme.fontSize
                            elide: Text.ElideRight
                        }

                        Text {
                            text: parent.parent.size
                            color: Theme.fg
                            font.family: Theme.monoFamily
                            font.pixelSize: Theme.fontSize
                        }
                    }
                }

                ShotMagnifier {
                    objectName: "captureMagnifier"
                    visible: win.placed && !win.taking && !win.asking && !(win.regionTool && win.ed.magnifierHidden)
                    size: win.ed.magnifierSize
                    samples: win.ed.magnifierCount
                    source: canvas
                    hex: canvas.hex
                    pointX: win.curX
                    pointY: win.curY
                    pixelX: win.curX * win.toPixel
                    pixelY: win.curY * win.toPixel
                }
            }

            ShotImageDialog {
                id: imageDialog

                objectName: "shotImageDialog"
                anchors.fill: parent
                backdrop: stage
            }

            ShotEmojiDialog {
                id: emojiDialog

                objectName: "shotEmojiDialog"
                anchors.fill: parent
                backdrop: stage
            }

            KitColorDialog {
                id: colorDialog

                recent: win.ed.recentColors

                objectName: "shotColorDialog"
                anchors.fill: parent
                title: UiState.tr("Цвет", "Color")
                backdrop: stage
                property bool second: false

                onPicked: (hex) => win.ed.setColor(hex, second)
            }
        }
    }
}
