pragma Singleton
import Quickshell
import QtQuick
import "../"

QtObject {
    id: root

    readonly property var fullTools: ["select", "rect", "ellipse", "line", "arrow", "freehand", "text", "number", "marker", "blur", "pixel", "callout", "image", "emoji", "spotlight", "eraser", "cutout", "crop"]
    readonly property var overlayTools: ["region", "select", "rect", "ellipse", "line", "arrow", "freehand", "text", "number", "marker", "blur", "pixel", "callout", "image", "emoji", "spotlight", "eraser"]
    readonly property var keys: ({ region: "Tab", select: "V", rect: "R", ellipse: "E", line: "L", arrow: "A", freehand: "F", text: "T", number: "N", marker: "H", blur: "B", pixel: "P", callout: "O", image: "I", emoji: "J", spotlight: "S", eraser: "W", cutout: "U", crop: "C" })
    readonly property var icons: ({ region: "󰆞", select: "󰇀", rect: "󰹞", ellipse: "󰺡", line: "󰕞", arrow: "󰁔", freehand: "󰏫", text: "󰊄", number: "󰎤", marker: "󰸱", blur: "󰂵", pixel: "󰋁", callout: "󰍡", image: "󰋩", emoji: "󰞅", spotlight: "󰛨", eraser: "󰇾", cutout: "󰗈", crop: "󰩬" })
    readonly property int recentLimit: 6

    property bool overlay: false
    property string screen: ""
    property string tool: "arrow"
    property string lastDrawTool: "rect"
    property string penColor: Theme.markupColors[0]
    property string fillColor: Theme.markupColors[6]
    property var resizing: null
    readonly property int sizeLimit: 40
    readonly property int undoLimit: 100
    property int magnifierSize: 150
    property int magnifierCount: 15
    property bool magnifierHidden: false
    readonly property int magnifierSmallest: 50
    readonly property int magnifierLargest: 500
    property bool crosshair: false
    property bool filled: false
    property var recentColors: []
    property var pendingCallout: null
    property var pendingSpot: null
    property string sampled: ""
    property string baseFile: ""
    property var moving: null
    property int stroke: 4
    property var toolSettings: ({})
    property string outline: "solid"
    property string folder: ""
    property bool recordSystem: false
    property bool recordMic: false
    property bool recordTimer: false
    property string recordQuality: "medium"
    property int recordFps: 30
    readonly property var recordQualities: ["high", "medium", "low"]
    readonly property var recordRates: [30, 60]
    readonly property int recordCrf: recordQuality === "high" ? 18 : (recordQuality === "low" ? 28 : 23)
    readonly property string recordAudio: recordSystem && recordMic ? "both" : (recordSystem ? "system" : (recordMic ? "mic" : "none"))
    readonly property int defaultStroke: 4
    readonly property var outlines: ["solid", "dash", "ants"]
    property var items: []
    property var draft: null
    property var undoStack: []
    property var redoStack: []
    property rect crop: Qt.rect(0, 0, 0, 0)
    property real baseWidth: 0
    property real baseHeight: 0
    property int selected: -1
    property bool exporting: false
    property bool editingText: false
    property real textX: 0
    property real textY: 0
    property Item areaItem: null

    function areaGeometry() {
        if (!areaItem)
            return null
        const p = areaItem.mapToItem(null, 0, 0)
        return { x: Math.round(p.x), y: Math.round(p.y), w: Math.round(areaItem.width * areaItem.scale), h: Math.round(areaItem.height * areaItem.scale), scale: areaItem.scale }
    }

    readonly property var tools: overlay ? overlayTools : fullTools
    readonly property color color: penColor
    readonly property rect view: crop.width > 0 ? crop : Qt.rect(0, 0, baseWidth, baseHeight)

    signal saveRequested(bool copyOnly)
    signal colorRequested(bool second)
    signal finishRequested()
    signal imageRequested()
    signal emojiRequested()
    signal cutRequested(bool vertical, int from, int to)

    function restore() {
        const stored = AppSettings.get("screenshot", null)
        const known = stored && typeof stored === "object" ? stored : ({})
        crosshair = known.crosshair === true
        recentColors = Array.isArray(known.recent) ? known.recent.filter(c => Theme.validColor(String(c))).slice(0, recentLimit) : []
        outline = outlines.indexOf(known.outline) >= 0 ? known.outline : "solid"
        toolSettings = cleanSettings(known.tools)
        const glass = known.magnifier || ({})
        magnifierSize = Math.max(magnifierSmallest, Math.min(magnifierLargest, Math.round(Number(glass.size)) || 150))
        magnifierCount = oddCount(Math.round(Number(glass.count)) || 15, magnifierSize)
        folder = cleanFolder(known.folder) || ""
        recordSystem = known.recordSystem === true
        recordMic = known.recordMic === true
        recordTimer = known.recordTimer === true
        recordQuality = recordQualities.indexOf(known.recordQuality) >= 0 ? known.recordQuality : "medium"
        recordFps = recordRates.indexOf(known.recordFps) >= 0 ? known.recordFps : 30
        applyTool(settingsTool())
    }

    function cleanSettings(stored) {
        const out = {}
        if (!stored || typeof stored !== "object")
            return out
        fullTools.forEach(t => {
            const one = stored[t]
            if (!one || typeof one !== "object")
                return
            const entry = {}
            const width = Math.round(Number(one.stroke))
            if (width >= 1 && width <= strokeLimit(t))
                entry.stroke = width
            if (Theme.validColor(String(one.color || "")))
                entry.color = String(one.color)
            if (Theme.validColor(String(one.color2 || "")))
                entry.color2 = String(one.color2)
            if (typeof one.filled === "boolean")
                entry.filled = one.filled
            out[t] = entry
        })
        return out
    }

    function settingsTool() {
        if (tool === "select" && selected >= 0 && selected < items.length)
            return items[selected].tool
        return tool === "region" ? lastDrawTool : tool
    }

    function applyTool(t) {
        if (tool === "select" && selected >= 0 && selected < items.length) {
            stroke = items[selected].stroke
            filled = items[selected].filled === true
            penColor = items[selected].color
            fillColor = items[selected].color2 || Theme.markupColors[6]
            return
        }
        const one = toolSettings[t] || ({})
        stroke = one.stroke !== undefined ? one.stroke : defaultStroke
        filled = one.filled === true
        penColor = one.color !== undefined ? one.color : Theme.markupColors[0]
        fillColor = one.color2 !== undefined ? one.color2 : Theme.markupColors[6]
    }

    function keep(t, key, value) {
        const all = Object.assign({}, toolSettings)
        all[t] = Object.assign({}, all[t])
        all[t][key] = value
        toolSettings = all
        persist()
    }

    function persist() {
        const stored = Object.assign({}, AppSettings.get("screenshot", ({})))
        delete stored.color
        delete stored.filled
        stored.crosshair = crosshair
        stored.recent = recentColors
        stored.outline = outline
        stored.tools = toolSettings
        stored.magnifier = { size: magnifierSize, count: magnifierCount }
        stored.folder = folder
        stored.recordSystem = recordSystem
        stored.recordMic = recordMic
        stored.recordTimer = recordTimer
        stored.recordQuality = recordQuality
        stored.recordFps = recordFps
        AppSettings.set("screenshot", stored)
    }

    function setRecordQuality(value) {
        if (recordQualities.indexOf(value) < 0)
            return false
        recordQuality = value
        persist()
        return true
    }

    function setRecordFps(value) {
        if (recordRates.indexOf(value) < 0)
            return false
        recordFps = value
        persist()
        return true
    }

    function setRecordSound(kind, value) {
        if (kind === "system")
            recordSystem = value === true
        else if (kind === "mic")
            recordMic = value === true
        else if (kind === "timer")
            recordTimer = value === true
        else
            return false
        persist()
        return true
    }

    function setOutline(value) {
        if (outlines.indexOf(value) < 0)
            return false
        outline = value
        persist()
        return true
    }

    function cleanFolder(value) {
        let path = String(value || "").trim()
        if (path === "~" || path.indexOf("~/") === 0)
            path = (Quickshell.env("HOME") || "") + path.slice(1)
        if (path.length === 0)
            return ""
        if (path.charAt(0) !== "/" || /[\u0000-\u001f]/.test(path) || path.split("/").indexOf("..") >= 0)
            return null
        const trimmed = path.replace(/\/+$/, "")
        return trimmed.length > 0 ? trimmed : null
    }

    function setFolder(value) {
        const path = cleanFolder(value)
        if (path === null)
            return false
        folder = path
        persist()
        return true
    }

    function resetTools() {
        toolSettings = ({})
        recentColors = []
        magnifierSize = 150
        magnifierCount = 15
        magnifierHidden = false
        applyTool(settingsTool())
        persist()
    }

    function oddCount(wanted, size) {
        let most = Math.max(3, Math.min(35, Math.floor(size / 3)))
        if (most % 2 === 0)
            most -= 1
        let count = Math.max(3, Math.min(most, wanted))
        if (count % 2 === 0)
            count += count < most ? 1 : -1
        return count
    }

    function turnMagnifier(up, zoom) {
        if (magnifierHidden) {
            if (up)
                magnifierHidden = false
            return
        }
        if (zoom) {
            magnifierCount = oddCount(magnifierCount + (up ? -2 : 2), magnifierSize)
        } else {
            const count = magnifierCount + (up ? 2 : -2)
            let size = Math.round(magnifierSize / magnifierCount * count)
            if (size < magnifierSmallest && magnifierSize === magnifierSmallest) {
                magnifierHidden = true
                return
            }
            size = Math.max(magnifierSmallest, Math.min(magnifierLargest, size))
            if (size === magnifierSize)
                return
            magnifierSize = size
            magnifierCount = oddCount(count, size)
        }
        persist()
    }

    function strokeLimit(t) {
        return isSized(t) ? sizeLimit : 12
    }

    function setStroke(value) {
        const t = settingsTool()
        const next = Math.max(1, Math.min(strokeLimit(t), value))
        stroke = next
        keep(t, "stroke", next)
        if (tool === "select" && selected >= 0 && selected < items.length && items[selected].stroke !== next) {
            remember()
            replace(selected, Object.assign({}, items[selected], { stroke: next }))
        }
        if (draft)
            draft = Object.assign({}, draft, { stroke: next })
    }

    function toggleCrosshair() {
        crosshair = !crosshair
        persist()
    }

    function toggleFilled() {
        const t = settingsTool()
        filled = !filled
        if (selected >= 0 && selected < items.length) {
            remember()
            const i = Object.assign({}, items[selected])
            i.filled = filled
            replace(selected, i)
        }
        keep(t, "filled", filled)
    }

    property Connections settingsWatch: Connections {
        target: AppSettings

        function onLoadedChanged() {
            root.restore()
        }
    }

    Component.onCompleted: {
        if (AppSettings.loaded)
            restore()
    }

    readonly property var scanLetters: ({ 38: "A", 46: "L", 27: "R", 26: "E", 43: "H", 28: "T", 57: "N", 56: "B", 33: "P", 54: "C", 52: "Z", 29: "Y", 39: "S", 60: ".", 34: "[", 35: "]", 20: "-", 21: "+", 82: "-", 86: "+", 55: "V", 41: "F", 42: "G", 58: "M", 59: ",", 32: "O", 31: "I", 44: "J", 45: "K", 40: "D", 25: "W", 30: "U", 53: "X" })

    function letterOf(event) {
        return scanLetters[event.nativeScanCode] || (event.text.length === 1 ? event.text.toUpperCase() : "")
    }

    function sharedKey(event) {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0
        const letter = letterOf(event)
        if (ctrl && letter === "Z") {
            if (shift)
                redo()
            else
                undo()
        } else if (ctrl && letter === "Y") {
            redo()
        } else if (ctrl) {
            return false
        } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
            removeSelected()
        } else if (event.key === Qt.Key_Insert) {
            insertDefault()
        } else if (letter === "-") {
            setStroke(stroke - 1)
        } else if (letter === "+" || letter === "=") {
            setStroke(stroke + 1)
        } else if (letter === ",") {
            colorRequested(false)
        } else if (letter === ".") {
            colorRequested(true)
        } else if (letter === "Z") {
            swapColors()
        } else if (letter === "X") {
            toggleFilled()
        } else {
            const t = tools.find(name => keys[name] === letter)
            if (!t)
                return false
            setTool(t)
        }
        return true
    }

    function requestSave(copyOnly) {
        saveRequested(copyOnly)
    }

    function name(t) {
        const names = {
            region: UiState.tr("Область", "Region"),
            select: UiState.tr("Выбор", "Select"),
            rect: UiState.tr("Рамка", "Rectangle"),
            ellipse: UiState.tr("Эллипс", "Ellipse"),
            line: UiState.tr("Линия", "Line"),
            arrow: UiState.tr("Стрелка", "Arrow"),
            freehand: UiState.tr("Карандаш", "Pencil"),
            text: UiState.tr("Текст", "Text"),
            number: UiState.tr("Номер", "Number"),
            marker: UiState.tr("Маркер", "Marker"),
            blur: UiState.tr("Размытие", "Blur"),
            pixel: UiState.tr("Пиксели", "Pixelate"),
            callout: UiState.tr("Выноска", "Callout"),
            image: UiState.tr("Картинка", "Image"),
            emoji: UiState.tr("Эмодзи", "Emoji"),
            spotlight: UiState.tr("Прожектор", "Spotlight"),
            eraser: UiState.tr("Умный ластик", "Smart eraser"),
            cutout: UiState.tr("Вырезать полосу", "Cut out a strip"),
            crop: UiState.tr("Обрезка", "Crop")
        }
        return names[t] || t
    }

    function reset(inOverlay, width, height) {
        overlay = inOverlay
        screen = ""
        magnifierHidden = false
        tool = inOverlay ? "region" : "arrow"
        lastDrawTool = "rect"
        clearShapes()
        baseWidth = width
        baseHeight = height
        applyTool(settingsTool())
    }

    function clearShapes() {
        items = []
        draft = null
        moving = null
        resizing = null
        undoStack = []
        redoStack = []
        crop = Qt.rect(0, 0, 0, 0)
        selected = -1
        exporting = false
        editingText = false
        pendingCallout = null
        pendingSpot = null
        sampled = ""
    }

    function useScreen(name, width, height) {
        if (screen === name)
            return true
        if (items.length > 0 || draft !== null)
            return false
        screen = name
        clearShapes()
        baseWidth = width
        baseHeight = height
        return true
    }

    function setTool(t) {
        if (tools.indexOf(t) < 0)
            return false
        cancelText()
        draft = null
        moving = null
        tool = t
        if (t !== "region")
            lastDrawTool = t
        applyTool(settingsTool())
        return true
    }

    function toggleRegion() {
        return setTool(tool === "region" ? lastDrawTool : "region")
    }

    function swapColors() {
        const t = settingsTool()
        const main = penColor
        penColor = fillColor
        fillColor = main
        keep(t, "color", String(penColor))
        keep(t, "color2", String(fillColor))
        if (selected >= 0 && selected < items.length) {
            remember()
            replace(selected, Object.assign({}, items[selected], { color: String(penColor), color2: String(fillColor) }))
        }
    }

    function setColor(value, second) {
        if (!Theme.validColor(value))
            return false
        const t = settingsTool()
        if (second === true) {
            fillColor = value
            filled = true
            keep(t, "filled", true)
        } else {
            penColor = value
        }
        recentColors = [value].concat(recentColors.filter(c => c !== value)).slice(0, recentLimit)
        keep(t, second === true ? "color2" : "color", value)
        if (selected >= 0 && selected < items.length) {
            remember()
            const change = second === true ? { color2: value, filled: true } : { color: value }
            replace(selected, Object.assign({}, items[selected], change))
        }
        return true
    }

    function itemAt(x, y) {
        for (let k = items.length - 1; k >= 0; --k) {
            const i = items[k]
            const b = bounds(i)
            if (x >= b.x - 6 && y >= b.y - 6 && x <= b.x + b.w + 6 && y <= b.y + b.h + 6)
                return k
        }
        return -1
    }

    function removeAt(x, y) {
        const k = itemAt(x, y)
        if (k < 0)
            return false
        selected = k
        return removeSelected()
    }

    function snapshot() {
        return { items: items.slice(), crop: Qt.rect(crop.x, crop.y, crop.width, crop.height), file: baseFile }
    }

    function applySnapshot(s) {
        items = s.items
        crop = s.crop
        baseFile = s.file
        selected = Math.min(selected, items.length - 1)
    }

    function cropAfterCut(vertical, length) {
        if (crop.width <= 0)
            return Qt.rect(0, 0, 0, 0)
        return Qt.rect(crop.x, crop.y, crop.width - (vertical ? length : 0), crop.height - (vertical ? 0 : length))
    }

    function replaceBase(file, vertical, length) {
        remember()
        baseFile = file
        items = []
        crop = cropAfterCut(vertical === true, length || 0)
        selected = -1
    }

    function remember() {
        const u = undoStack.slice()
        u.push(snapshot())
        undoStack = u.slice(-undoLimit)
        redoStack = []
    }

    function undo() {
        if (undoStack.length === 0)
            return false
        const u = undoStack.slice()
        const s = u.pop()
        const r = redoStack.slice()
        r.push(snapshot())
        redoStack = r
        undoStack = u
        applySnapshot(s)
        return true
    }

    function redo() {
        if (redoStack.length === 0)
            return false
        const r = redoStack.slice()
        const s = r.pop()
        const u = undoStack.slice()
        u.push(snapshot())
        undoStack = u
        redoStack = r
        applySnapshot(s)
        return true
    }

    function nextNumber() {
        let n = 0
        items.forEach(i => {
            if (i.tool === "number")
                n = Math.max(n, i.number)
        })
        return n + 1
    }

    function normalized(i) {
        return { x: Math.min(i.x1, i.x2), y: Math.min(i.y1, i.y2), w: Math.abs(i.x2 - i.x1), h: Math.abs(i.y2 - i.y1) }
    }

    function bounds(i) {
        if (isPath(i.tool) && i.points && i.points.length > 0) {
            let x1 = i.points[0].x, y1 = i.points[0].y, x2 = x1, y2 = y1
            i.points.forEach(p => {
                x1 = Math.min(x1, p.x)
                y1 = Math.min(y1, p.y)
                x2 = Math.max(x2, p.x)
                y2 = Math.max(y2, p.y)
            })
            const pad = i.stroke * 2
            return { x: x1 - pad, y: y1 - pad, w: x2 - x1 + 2 * pad, h: y2 - y1 + 2 * pad }
        }
        if (i.tool === "number") {
            const r = numberRadius(i)
            return { x: i.x1 - r, y: i.y1 - r, w: 2 * r, h: 2 * r }
        }
        if (i.tool === "text")
            return { x: i.x1, y: i.y1, w: Math.max(20, i.text.length * textSize(i) * 0.6), h: textSize(i) * 1.3 }
        if (i.tool === "emoji")
            return { x: i.x1 - emojiSize(i) / 2, y: i.y1 - emojiSize(i) / 2, w: emojiSize(i), h: emojiSize(i) }
        if (i.tool === "callout") {
            const b = bubble(i)
            const x1 = Math.min(b.x, i.x1)
            const y1 = Math.min(b.y, i.y1)
            return { x: x1, y: y1, w: Math.max(b.x + b.w, i.x1) - x1, h: Math.max(b.y + b.h, i.y1) - y1 }
        }
        return normalized(i)
    }

    function emojiSize(i) {
        return 32 + i.stroke * 12
    }

    function bubble(i) {
        const w = Math.max(60, String(i.text).length * textSize(i) * 0.62 + 24)
        const h = textSize(i) * 1.3 + 16
        return { x: i.x2 - w / 2, y: i.y2 - h / 2, w: w, h: h }
    }

    function isPath(t) {
        return t === "marker" || t === "freehand"
    }

    function numberRadius(i) {
        return 12 + i.stroke * 2
    }

    function textSize(i) {
        return 14 + i.stroke * 4
    }

    function make(t, x1, y1, x2, y2) {
        return { tool: t, x1: x1, y1: y1, x2: x2, y2: y2, color: String(color), color2: String(fillColor), stroke: stroke, text: "", number: 0, points: [], filled: filled, file: "", source: null }
    }

    function begin(x, y) {
        if (tool === "region")
            return
        if (tool === "select") {
            selected = itemAt(x, y)
            applyTool(settingsTool())
            moving = selected >= 0 ? { x: x, y: y, remembered: false } : null
            return
        }
        if (tool === "text") {
            beginText(x, y)
            return
        }
        if (tool === "number") {
            const i = make("number", x, y, x, y)
            i.number = nextNumber()
            add(i)
            return
        }
        if (tool === "emoji") {
            pendingSpot = { x1: x, y1: y, x2: x, y2: y }
            emojiRequested()
            return
        }
        const d = make(tool, x, y, x, y)
        if (isPath(tool))
            d.points = [{ x: x, y: y }]
        if (tool === "eraser" && Theme.validColor(sampled))
            d.color = sampled
        draft = d
    }

    function constrained(d, x, y) {
        const dx = x - d.x1
        const dy = y - d.y1
        if (d.tool === "line" || d.tool === "arrow" || isPath(d.tool)) {
            const step = Math.PI / 4
            const angle = Math.round(Math.atan2(dy, dx) / step) * step
            const len = Math.sqrt(dx * dx + dy * dy)
            return { x: d.x1 + Math.cos(angle) * len, y: d.y1 + Math.sin(angle) * len }
        }
        const side = Math.max(Math.abs(dx), Math.abs(dy))
        return { x: d.x1 + (dx < 0 ? -side : side), y: d.y1 + (dy < 0 ? -side : side) }
    }

    function drag(x, y, square) {
        if (moving) {
            const dx = x - moving.x
            const dy = y - moving.y
            if (dx === 0 && dy === 0)
                return
            if (!moving.remembered)
                remember()
            shift(selected, dx, dy)
            moving = { x: x, y: y, remembered: true }
            return
        }
        if (!draft)
            return
        const d = Object.assign({}, draft)
        const to = square ? constrained(d, x, y) : { x: x, y: y }
        d.x2 = to.x
        d.y2 = to.y
        if (isPath(d.tool)) {
            const last = draft.points[draft.points.length - 1]
            if (square)
                d.points = [draft.points[0], { x: to.x, y: to.y }]
            else if (Math.abs(x - last.x) + Math.abs(y - last.y) >= 2)
                d.points = draft.points.concat([{ x: x, y: y }])
        }
        draft = d
    }

    function end() {
        moving = null
        if (!draft)
            return
        const d = draft
        draft = null
        const n = normalized(d)
        const longEnough = Math.abs(d.x2 - d.x1) + Math.abs(d.y2 - d.y1) >= 4
        if (d.tool === "crop") {
            if (n.w >= 4 && n.h >= 4)
                applyCrop(n.x, n.y, n.w, n.h)
            return
        }
        if (isPath(d.tool) ? d.points.length < 2 : !longEnough)
            return
        if (needsArea(d.tool) && (n.w < 3 || n.h < 3))
            return
        if (d.tool === "callout") {
            pendingCallout = d
            beginText(d.x2, d.y2)
            return
        }
        if (d.tool === "image") {
            pendingSpot = d
            imageRequested()
            return
        }
        if (d.tool === "cutout") {
            const upright = Math.abs(d.x2 - d.x1) >= Math.abs(d.y2 - d.y1)
            const low = upright ? view.x : view.y
            const high = low + (upright ? view.width : view.height)
            const from = Math.round(Math.max(low, upright ? n.x : n.y))
            const to = Math.round(Math.min(high, upright ? n.x + n.w : n.y + n.h))
            if (to > from && to - from < high - low)
                cutRequested(upright, from, to)
            return
        }
        add(d)
    }

    function needsArea(t) {
        return ["blur", "pixel", "rect", "ellipse", "spotlight", "eraser", "image"].indexOf(t) >= 0
    }

    function placeImage(file) {
        const d = pendingSpot
        pendingSpot = null
        let path = String(file)
        if (path.indexOf("~/") === 0)
            path = (Quickshell.env("HOME") || "") + path.slice(1)
        if (!d || path.charAt(0) !== "/")
            return false
        const i = Object.assign(make("image", d.x1, d.y1, d.x2, d.y2), { file: path })
        add(i)
        return true
    }

    function placeEmoji(value) {
        const d = pendingSpot
        pendingSpot = null
        if (!d || String(value).length === 0)
            return false
        add(Object.assign(make("emoji", d.x1, d.y1, d.x2, d.y2), { text: String(value) }))
        return true
    }

    function clampRect(x, y, w, h) {
        const v = view
        const x1 = Math.max(v.x, x)
        const y1 = Math.max(v.y, y)
        const x2 = Math.min(v.x + v.width, x + w)
        const y2 = Math.min(v.y + v.height, y + h)
        return Qt.rect(Math.round(x1), Math.round(y1), Math.max(1, Math.round(x2 - x1)), Math.max(1, Math.round(y2 - y1)))
    }

    function edged(from, left, top, right, bottom) {
        const x1 = Math.max(0, Math.min(from.x + from.width - 4, from.x + left))
        const y1 = Math.max(0, Math.min(from.y + from.height - 4, from.y + top))
        const x2 = Math.min(baseWidth, Math.max(x1 + 4, from.x + from.width + right))
        const y2 = Math.min(baseHeight, Math.max(y1 + 4, from.y + from.height + bottom))
        return Qt.rect(Math.round(x1), Math.round(y1), Math.round(x2 - x1), Math.round(y2 - y1))
    }

    function setEdges(next) {
        const v = view
        if (next.x === v.x && next.y === v.y && next.width === v.width && next.height === v.height)
            return false
        remember()
        crop = next.x === 0 && next.y === 0 && next.width === baseWidth && next.height === baseHeight ? Qt.rect(0, 0, 0, 0) : next
        return true
    }

    function pushEdge(dx, dy, outward, amount) {
        const way = outward ? 1 : -1
        return setEdges(edged(view, dx < 0 ? -way * amount : 0, dy < 0 ? -way * amount : 0, dx > 0 ? way * amount : 0, dy > 0 ? way * amount : 0))
    }

    function applyCrop(x, y, w, h) {
        remember()
        crop = clampRect(x, y, w, h)
        return true
    }

    function add(i) {
        remember()
        const list = items.slice()
        list.push(i)
        items = list
        selected = list.length - 1
    }

    function replace(index, i) {
        const list = items.slice()
        list[index] = i
        items = list
    }

    function moveSelected(dx, dy, resize) {
        if (selected < 0 || selected >= items.length)
            return false
        remember()
        const i = Object.assign({}, items[selected])
        if (resize) {
            if (isSized(i.tool)) {
                i.stroke = Math.max(1, Math.min(sizeLimit, i.stroke + (dx + dy > 0 ? 1 : -1)))
            } else {
                i.x2 += dx
                i.y2 += dy
            }
        } else {
            shift(selected, dx, dy)
            return true
        }
        replace(selected, i)
        return true
    }

    function shift(index, dx, dy) {
        const i = Object.assign({}, items[index])
        i.x2 += dx
        i.y2 += dy
        if (i.tool !== "callout") {
            i.x1 += dx
            i.y1 += dy
        }
        if (i.points)
            i.points = i.points.map(p => ({ x: p.x + dx, y: p.y + dy }))
        replace(index, i)
    }

    function removeSelected() {
        if (selected < 0 || selected >= items.length)
            return false
        remember()
        const list = items.slice()
        list.splice(selected, 1)
        items = list
        selected = list.length > 0 ? Math.min(selected, list.length - 1) : -1
        return true
    }

    function selectNext(step) {
        if (items.length === 0) {
            selected = -1
            return
        }
        selected = selected < 0 ? (step > 0 ? 0 : items.length - 1) : (selected + step + items.length) % items.length
        if (tool === "select")
            applyTool(settingsTool())
    }

    function insertDefault() {
        const v = view
        const cx = v.x + v.width / 2
        const cy = v.y + v.height / 2
        const w = Math.min(240, v.width / 2)
        const h = Math.min(140, v.height / 2)
        if (tool === "text") {
            beginText(cx - w / 2, cy)
            return
        }
        if (tool === "number" || tool === "emoji") {
            begin(cx, cy)
            return
        }
        if (tool === "region" || tool === "select")
            return
        if (tool === "crop") {
            applyCrop(cx - w, cy - h, 2 * w, 2 * h)
            return
        }
        const i = make(tool, cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
        if (isPath(tool)) {
            i.points = [{ x: cx - w / 2, y: cy }, { x: cx + w / 2, y: cy }]
            i.y1 = cy
            i.y2 = cy
        }
        if (tool === "eraser" && Theme.validColor(sampled))
            i.color = sampled
        draft = i
        end()
    }

    function isSized(t) {
        return t === "number" || t === "text" || t === "emoji"
    }

    function isJoined(t) {
        return t === "line" || t === "arrow" || t === "callout"
    }

    function extent(i) {
        if (!isPath(i.tool))
            return normalized(i)
        const xs = i.points.map(p => p.x)
        const ys = i.points.map(p => p.y)
        const x = Math.min.apply(null, xs)
        const y = Math.min.apply(null, ys)
        return { x: x, y: y, w: Math.max.apply(null, xs) - x, h: Math.max.apply(null, ys) - y }
    }

    function gripsOf(i) {
        if (!i)
            return []
        if (isJoined(i.tool))
            return [{ ends: "a", x: i.x1, y: i.y1 }, { ends: "b", x: i.x2, y: i.y2 }]
        if (isSized(i.tool)) {
            const b = bounds(i)
            return [{ ends: "size", x: b.x + b.w, y: b.y + b.h }]
        }
        const e = extent(i)
        return [[-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]].map(side => ({ ends: "", side: side, x: e.x + (side[0] + 1) / 2 * e.w, y: e.y + (side[1] + 1) / 2 * e.h }))
    }

    function pulled(i, grip, dx, dy) {
        const out = Object.assign({}, i)
        if (grip.ends === "a") {
            out.x1 += dx
            out.y1 += dy
        } else if (grip.ends === "b") {
            out.x2 += dx
            out.y2 += dy
        } else if (grip.ends === "size") {
            const unit = i.tool === "emoji" ? 6 : (i.tool === "number" ? 2 : 3)
            out.stroke = Math.max(1, Math.min(sizeLimit, Math.round(i.stroke + (dx + dy) / 2 / unit)))
        } else {
            const e = extent(i)
            const left = grip.side[0] < 0 ? Math.min(e.x + dx, e.x + e.w - 4) : e.x
            const top = grip.side[1] < 0 ? Math.min(e.y + dy, e.y + e.h - 4) : e.y
            const right = grip.side[0] > 0 ? Math.max(e.x + e.w + dx, e.x + 4) : e.x + e.w
            const bottom = grip.side[1] > 0 ? Math.max(e.y + e.h + dy, e.y + 4) : e.y + e.h
            if (isPath(i.tool)) {
                const sx = e.w > 0 ? (right - left) / e.w : 1
                const sy = e.h > 0 ? (bottom - top) / e.h : 1
                out.points = i.points.map(p => ({ x: left + (p.x - e.x) * sx, y: top + (p.y - e.y) * sy }))
            }
            out.x1 = left
            out.y1 = top
            out.x2 = right
            out.y2 = bottom
        }
        return out
    }

    function startResize(index) {
        if (selected < 0 || selected >= items.length)
            return false
        const grip = gripsOf(items[selected])[index]
        if (!grip)
            return false
        resizing = { at: selected, from: items[selected], grip: grip, remembered: false }
        return true
    }

    function resizeBy(dx, dy) {
        if (!resizing || resizing.at >= items.length || (dx === 0 && dy === 0 && !resizing.remembered))
            return
        if (!resizing.remembered) {
            remember()
            resizing = Object.assign({}, resizing, { remembered: true })
        }
        replace(resizing.at, pulled(resizing.from, resizing.grip, dx, dy))
    }

    function endResize() {
        resizing = null
        applyTool(settingsTool())
    }

    function beginText(x, y) {
        textX = x
        textY = y
        editingText = true
    }

    function commitText(value) {
        editingText = false
        const callout = pendingCallout
        pendingCallout = null
        const t = String(value)
        if (t.trim().length === 0)
            return
        const i = callout ? Object.assign({}, callout) : make("text", textX, textY, textX, textY)
        i.text = t
        add(i)
    }

    function cancelText() {
        editingText = false
        pendingCallout = null
    }
}
