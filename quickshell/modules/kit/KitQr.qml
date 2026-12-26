import QtQuick
import "../"

Item {
    id: root

    property string text: ""
    property int quiet: 3
    property var code: null
    property int serial: 0
    readonly property bool valid: code !== null

    implicitWidth: 220
    implicitHeight: 220

    function refresh() {
        const mine = ++root.serial
        if (root.text.length === 0) {
            root.code = null
            return
        }
        PaWorker.call("qr", [root.text], result => {
            if (mine === root.serial)
                root.code = result === undefined ? null : result
        })
    }

    onTextChanged: refresh()
    Component.onCompleted: refresh()
    onCodeChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    Canvas {
        id: canvas

        anchors.fill: parent
        antialiasing: false

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.fillStyle = Theme.qrPaper
            ctx.fillRect(0, 0, width, height)
            const c = root.code
            if (!c)
                return
            const total = c.size + root.quiet * 2
            const cell = Math.floor(Math.min(width, height) / total)
            const offset = Math.floor((Math.min(width, height) - cell * total) / 2) + root.quiet * cell
            ctx.fillStyle = Theme.qrInk
            for (let y = 0; y < c.size; ++y) {
                for (let x = 0; x < c.size; ++x) {
                    if (c.modules[y].charAt(x) === "1")
                        ctx.fillRect(offset + x * cell, offset + y * cell, cell, cell)
                }
            }
        }
    }
}
