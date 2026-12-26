import QtQuick
import "../"

Item {
    id: content

    property string file: ""
    property bool active: true
    readonly property var shapes: active ? ed.items : []
    readonly property var sketch: active ? ed.draft : null
    readonly property alias base: base
    readonly property bool ready: base.status === Image.Ready
    readonly property var ed: ShotEditorState
    readonly property alias hex: probe.hex
    readonly property var blank: ({ tool: "", x1: 0, y1: 0, x2: 0, y2: 0, color: "", color2: "", stroke: 1, text: "", number: 0, points: [], filled: false, file: "" })

    function look(x, y) {
        probe.look(Math.max(0, Math.min(width - 1, x)), Math.max(0, Math.min(height - 1, y)))
    }

    function fileUrl(path) {
        return Screenshot.fileUrl(path)
    }

    function paintSpotlight(ctx) {
        const spots = content.shapes.filter(i => i.tool === "spotlight")
        if (content.sketch && content.sketch.tool === "spotlight")
            spots.push(content.sketch)
        if (spots.length === 0)
            return
        ctx.save()
        ctx.globalAlpha = 0.55
        ctx.fillStyle = String(Theme.pickerBlack)
        ctx.fillRect(0, 0, width, height)
        ctx.restore()
        spots.forEach(i => {
            const n = ed.normalized(i)
            ctx.clearRect(n.x, n.y, n.w, n.h)
        })
    }

    function paintTail(ctx, i) {
        const dx = i.x1 - i.x2
        const dy = i.y1 - i.y2
        const len = Math.sqrt(dx * dx + dy * dy)
        if (len < 1)
            return
        const half = 6 + i.stroke
        const ox = -dy / len * half
        const oy = dx / len * half
        ctx.beginPath()
        ctx.moveTo(i.x1, i.y1)
        ctx.lineTo(i.x2 + ox, i.y2 + oy)
        ctx.lineTo(i.x2 - ox, i.y2 - oy)
        ctx.closePath()
        ctx.fill()
    }

    function outline(ctx, i) {
        const n = ed.normalized(i)
        ctx.setLineDash([6, 4])
        ctx.lineWidth = 1
        ctx.strokeStyle = String(Theme.accent)
        ctx.strokeRect(n.x, n.y, n.w, n.h)
    }

    function contrast(c) {
        const v = Qt.color(c)
        return 0.299 * v.r + 0.587 * v.g + 0.114 * v.b > 0.6 ? Theme.markupColors[7] : Theme.markupColors[6]
    }

    function paintItem(ctx, i) {
        ctx.save()
        ctx.strokeStyle = i.color
        ctx.fillStyle = i.color
        ctx.lineWidth = i.stroke
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        if (i.tool === "rect") {
            const n = ed.normalized(i)
            if (i.filled) {
                ctx.fillStyle = i.color2
                ctx.fillRect(n.x, n.y, n.w, n.h)
            }
            ctx.strokeRect(n.x, n.y, n.w, n.h)
        } else if (i.tool === "ellipse") {
            const n = ed.normalized(i)
            ctx.beginPath()
            ctx.ellipse(n.x, n.y, n.w, n.h)
            if (i.filled) {
                ctx.fillStyle = i.color2
                ctx.fill()
            }
            ctx.stroke()
        } else if (i.tool === "eraser") {
            const n = ed.normalized(i)
            ctx.fillRect(n.x, n.y, n.w, n.h)
        } else if (i.tool === "callout") {
            paintTail(ctx, i)
        } else if ((i.tool === "image" || i.tool === "spotlight") && i === content.sketch) {
            outline(ctx, i)
        } else if (i.tool === "cutout") {
            const upright = Math.abs(i.x2 - i.x1) >= Math.abs(i.y2 - i.y1)
            const n = ed.normalized(i)
            ctx.globalAlpha = 0.45
            ctx.fillStyle = String(Theme.accent)
            if (upright)
                ctx.fillRect(n.x, 0, n.w, height)
            else
                ctx.fillRect(0, n.y, width, n.h)
        } else if (i.tool === "line" || i.tool === "arrow") {
            const dx = i.x2 - i.x1
            const dy = i.y2 - i.y1
            const len = Math.sqrt(dx * dx + dy * dy)
            const head = Math.min(len, 10 + i.stroke * 3)
            const a = Math.atan2(dy, dx)
            const ex = i.tool === "arrow" ? i.x2 - Math.cos(a) * head * 0.6 : i.x2
            const ey = i.tool === "arrow" ? i.y2 - Math.sin(a) * head * 0.6 : i.y2
            ctx.beginPath()
            ctx.moveTo(i.x1, i.y1)
            ctx.lineTo(ex, ey)
            if (i.filled) {
                ctx.strokeStyle = i.color2
                ctx.lineWidth = i.stroke + 4
                ctx.stroke()
                if (i.tool === "arrow" && len > 1) {
                    ctx.beginPath()
                    ctx.moveTo(i.x2, i.y2)
                    ctx.lineTo(i.x2 - Math.cos(a - 0.45) * head, i.y2 - Math.sin(a - 0.45) * head)
                    ctx.lineTo(i.x2 - Math.cos(a + 0.45) * head, i.y2 - Math.sin(a + 0.45) * head)
                    ctx.closePath()
                    ctx.lineWidth = 4
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.moveTo(i.x1, i.y1)
                    ctx.lineTo(ex, ey)
                }
                ctx.strokeStyle = i.color
                ctx.lineWidth = i.stroke
            }
            ctx.stroke()
            if (i.tool === "arrow" && len > 1) {
                ctx.beginPath()
                ctx.moveTo(i.x2, i.y2)
                ctx.lineTo(i.x2 - Math.cos(a - 0.45) * head, i.y2 - Math.sin(a - 0.45) * head)
                ctx.lineTo(i.x2 - Math.cos(a + 0.45) * head, i.y2 - Math.sin(a + 0.45) * head)
                ctx.closePath()
                ctx.fill()
            }
        } else if (ed.isPath(i.tool) && i.points.length > 1) {
            if (i.tool === "marker") {
                ctx.globalAlpha = 0.4
                ctx.lineWidth = i.stroke * 4
            }
            ctx.beginPath()
            ctx.moveTo(i.points[0].x, i.points[0].y)
            for (let k = 1; k < i.points.length; ++k)
                ctx.lineTo(i.points[k].x, i.points[k].y)
            if (i.filled && i.tool !== "marker") {
                ctx.strokeStyle = i.color2
                ctx.lineWidth = i.stroke + 4
                ctx.stroke()
                ctx.strokeStyle = i.color
                ctx.lineWidth = i.stroke
            }
            ctx.stroke()
        } else if (i.tool === "number") {
            const r = ed.numberRadius(i)
            ctx.beginPath()
            ctx.arc(i.x1, i.y1, r, 0, 2 * Math.PI)
            ctx.fill()
            ctx.fillStyle = i.filled ? i.color2 : String(content.contrast(i.color))
            ctx.font = "bold " + Math.round(r * 1.1) + "px sans-serif"
            ctx.textAlign = "center"
            ctx.textBaseline = "middle"
            ctx.fillText(String(i.number), i.x1, i.y1 + 1)
        } else if (i.tool === "crop") {
            const n = ed.normalized(i)
            ctx.setLineDash([6, 4])
            ctx.lineWidth = 2
            ctx.strokeStyle = String(Theme.accent)
            ctx.strokeRect(n.x, n.y, n.w, n.h)
        } else if ((i.tool === "blur" || i.tool === "pixel") && !ed.exporting) {
            const n = ed.normalized(i)
            ctx.setLineDash([6, 4])
            ctx.lineWidth = 1
            ctx.strokeStyle = String(Theme.accent)
            ctx.strokeRect(n.x, n.y, n.w, n.h)
        }
        ctx.restore()
    }

    width: base.implicitWidth
    height: base.implicitHeight

    ShotProbe {
        id: probe

        file: content.file
    }


    Image {
        id: base

        source: content.fileUrl(content.file)
        cache: false
        asynchronous: false
        smooth: true
        mipmap: true
    }

    Repeater {
        model: content.shapes.length

        ShotMask {
            required property int index
            readonly property var modelData: content.shapes[index] || content.blank

            readonly property var n: content.ed.normalized(modelData)

            visible: modelData.tool === "blur" || modelData.tool === "pixel"
            source: base
            kind: modelData.tool
            rx: n.x
            ry: n.y
            rw: Math.max(1, n.w)
            rh: Math.max(1, n.h)
        }
    }

    ShotMask {
        readonly property var d: content.sketch
        readonly property var n: d ? content.ed.normalized(d) : null

        visible: d !== null && (d.tool === "blur" || d.tool === "pixel") && n.w > 1 && n.h > 1
        source: base
        kind: d ? d.tool : "blur"
        rx: n ? n.x : 0
        ry: n ? n.y : 0
        rw: n ? Math.max(1, n.w) : 1
        rh: n ? Math.max(1, n.h) : 1
    }

    Canvas {
        id: painter

        objectName: "shotPainter"
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            content.paintSpotlight(ctx)
            content.shapes.forEach(i => content.paintItem(ctx, i))
            if (content.sketch)
                content.paintItem(ctx, content.sketch)
        }

        Connections {
            target: content.ed

            function onItemsChanged() {
                painter.requestPaint()
            }

            function onDraftChanged() {
                painter.requestPaint()
            }

            function onScreenChanged() {
                painter.requestPaint()
            }

            function onExportingChanged() {
                painter.requestPaint()
            }
        }
    }

    Repeater {
        model: content.shapes.length

        Text {
            required property int index
            readonly property var modelData: content.shapes[index] || content.blank

            visible: modelData.tool === "text"
            x: modelData.x1
            y: modelData.y1
            text: modelData.text
            textFormat: Text.PlainText
            color: modelData.color
            font.family: Theme.fontFamily
            font.pixelSize: content.ed.textSize(modelData)
            font.weight: Theme.boldWeight
            style: Text.Outline
            styleColor: modelData.filled ? modelData.color2 : content.contrast(modelData.color)
        }
    }

    Repeater {
        model: content.shapes.length

        Image {
            required property int index
            readonly property var modelData: content.shapes[index] || content.blank

            readonly property var n: content.ed.normalized(modelData)

            objectName: "shotPlacedImage_" + index
            visible: modelData.tool === "image"
            x: n.x
            y: n.y
            width: Math.max(1, n.w)
            height: Math.max(1, n.h)
            source: visible ? content.fileUrl(modelData.file) : ""
            sourceSize.width: 2048
            sourceSize.height: 2048
            fillMode: Image.PreserveAspectFit
        }
    }

    Repeater {
        model: content.shapes.length

        Text {
            required property int index
            readonly property var modelData: content.shapes[index] || content.blank

            visible: modelData.tool === "emoji"
            x: modelData.x1 - width / 2
            y: modelData.y1 - height / 2
            text: modelData.text
            textFormat: Text.PlainText
            color: Theme.fg
            font.pixelSize: Math.round(content.ed.emojiSize(modelData) * 0.85)
        }
    }

    Repeater {
        model: content.shapes.length

        Rectangle {
            id: balloon

            required property int index
            readonly property var modelData: content.shapes[index] || content.blank

            readonly property var b: content.ed.bubble(modelData)

            visible: modelData.tool === "callout"
            x: b.x
            y: b.y
            width: Math.max(b.w, words.implicitWidth + 24)
            height: b.h
            radius: Theme.radius(10)
            color: modelData.color || "transparent"
            border.width: modelData.filled ? Math.max(2, modelData.stroke / 2) : 0
            border.color: modelData.color2 || "transparent"

            Text {
                id: words

                anchors.centerIn: parent
                text: balloon.modelData.text
                textFormat: Text.PlainText
                color: content.contrast(balloon.modelData.color)
                font.family: Theme.fontFamily
                font.pixelSize: content.ed.textSize(balloon.modelData)
                font.weight: Theme.boldWeight
            }
        }
    }

    Rectangle {
        readonly property var i: content.ed.selected >= 0 && content.ed.selected < content.shapes.length ? content.shapes[content.ed.selected] : null
        readonly property var b: i ? content.ed.bounds(i) : null

        objectName: "shotSelection"
        visible: b !== null && !content.ed.exporting
        x: b ? b.x - 4 : 0
        y: b ? b.y - 4 : 0
        width: b ? b.w + 8 : 0
        height: b ? b.h + 8 : 0
        color: "transparent"
        border.width: 1
        border.color: Theme.accent
        radius: Theme.radius(4)
    }
}
