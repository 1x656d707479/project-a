pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property string onlyScreen: Quickshell.env("PROJECT_A_SCREEN") || ""

    property string baseDir: ""
    readonly property string saveDir: ShotEditorState.folder.length > 0 ? ShotEditorState.folder : baseDir
    onSaveDirChanged: recent = []
    property string workDir: ""
    property bool busy: false
    property bool recording: false
    property string recordFile: ""
    property bool preparing: false
    property bool abandoned: false
    property string mode: ""
    property string next: ""
    property bool instantMenu: false
    property var settled: null
    readonly property int menuSettle: 360
    readonly property int popupSettle: 560
    property bool overlayOpen: false
    property var monitors: []
    property var windows: []
    property var elements: ({})
    property var elementQueue: []
    property string elementName: ""

    signal cutDone(string file)

    function fileUrl(path) {
        return String(path).length > 0 ? "file://" + String(path).replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F") : ""
    }

    property string elementFile: ""

    function findElements() {
        elements = ({})
        elementQueue = monitors.filter(m => m.file.length > 0).map(m => ({ name: m.name, file: m.file }))
        nextElements()
    }

    function nextElements() {
        if (elementRunner.running || elementQueue.length === 0)
            return
        const job = elementQueue[0]
        elementQueue = elementQueue.slice(1)
        elementName = job.name
        elementFile = job.file
        elementRunner.run([PaBin.path, "screenshot", "elements", job.file, workPath("elements")])
    }

    function parseElements(text) {
        const out = []
        String(text).split("\n").forEach(line => {
            const n = line.split(" ").map(Number)
            if (n.length === 4 && n.every(v => isFinite(v) && v >= 0))
                out.push({ x: n[0], y: n[1], w: n[2], h: n[3] })
        })
        return out
    }

    function cut(source, vertical, from, to) {
        cutTarget = workPath("cut")
        cutRunner.run([PaBin.path, "screenshot", "cut", source, cutTarget, vertical ? "columns" : "rows", String(from), String(to)])
    }

    property string cutTarget: ""

    ScriptRunner {
        id: elementRunner

        onFinished: (code, output, errors) => {
            const current = root.monitorByName(root.elementName)
            if (code === 0 && root.overlayOpen && current && current.file === root.elementFile) {
                const next = Object.assign({}, root.elements)
                next[root.elementName] = root.parseElements(output)
                root.elements = next
            }
            Qt.callLater(root.nextElements)
        }
    }

    ScriptRunner {
        id: cutRunner

        onFinished: (code, output, errors) => {
            if (code !== 0)
                notifier.message(UiState.tr("Полоса не вырезана", "The strip was not cut out"), errors.trim())
            root.cutDone(code === 0 ? root.cutTarget : "")
        }
    }
    property var lastRegion: null
    property int serial: 0

    property bool editorOpen: false
    property string editorFile: ""
    property string editorScreen: ""

    property string lastSaved: ""
    property string lastText: ""
    property string lastError: ""
    property var log: []
    property var recent: []

    function loadRecent() {
        if (saveDir.length > 0)
            recentRunner.run([PaBin.path, "screenshot", "recent", saveDir, "24"])
    }

    function note(entry) {
        const list = log.slice(-30)
        list.push(entry)
        log = list
    }

    function allowed(name) {
        return onlyScreen.length === 0 || name === onlyScreen
    }

    readonly property bool tooling: (mode === "region" || mode === "window") && next !== "ocr" && !(next === "record" && mode === "region")

    function appName(value) {
        const clean = String(value || "").replace(/[\u0000-\u0020\/\\:*?"<>|]+/g, "-").replace(/^[-.]+|[-.]+$/g, "").slice(0, 48)
        return clean.length > 0 ? clean : "screen"
    }

    function appUnder(monitorName, x, y) {
        const found = windowAt(monitorName, x, y)
        return appName(found ? found.cls : "")
    }

    function appInFront(monitorName) {
        const list = windowsOn(monitorName).slice().sort((a, b) => a.order - b.order)
        return appName(list.length > 0 ? list[0].cls : "")
    }

    function appOfFile(path) {
        const found = /([^\/]+)-\d\d-\d\d-\d\d(-\d+)?\.png$/.exec(String(path))
        return appName(found ? found[1] : "")
    }

    function newSavePath(app) {
        const now = new Date()
        const name = appName(app) + "-" + Qt.formatDateTime(now, "dd-HH-mm")
        return saveDir + "/" + Qt.formatDateTime(now, "yyyy-MM") + "/" + name + ".png"
    }

    function workPath(tag) {
        serial += 1
        return workDir + "/" + tag + "-" + Date.now() + "-" + serial + ".png"
    }

    function uncover(then) {
        const menuOnly = UiState.screenshotMenuOpen
        const covered = UiState.anyPopupOpen
        instantMenu = true
        UiState.closePopups()
        instantMenu = false
        if (!covered)
            return then()
        settled = then
        settle.interval = menuOnly ? menuSettle : popupSettle
        settle.restart()
    }

    Timer {
        id: settle

        onTriggered: {
            const then = root.settled
            root.settled = null
            if (then)
                then()
        }
    }

    function dropped() {
        if (!abandoned)
            return false
        abandoned = false
        preparing = false
        busy = false
        tidy()
        return true
    }

    function fail(message) {
        busy = false
        preparing = false
        abandoned = false
        overlayOpen = false
        lastError = message
        note("error:" + message)
        notifier.message(UiState.tr("Скриншот не удался", "Screenshot failed"), message)
        tidy()
    }

    function captureScreen() {
        if (busy || overlayOpen || editorOpen)
            return false
        busy = true
        mode = "screen"
        next = "save"
        prepare()
        return true
    }

    function capture(kind, after) {
        if (busy || overlayOpen || editorOpen)
            return false
        busy = true
        mode = kind
        next = after
        pickedWindow = null
        uncover(prepare)
        return true
    }

    function captureLast() {
        if (!lastRegion)
            return capture("region", "save")
        return capture("last", "save")
    }

    function prepare() {
        preparing = true
        abandoned = false
        if (baseDir.length === 0)
            dirRunner.run([PaBin.path, "screenshot", "dir"])
        else
            workRunner.run([PaBin.path, "screenshot", "work"])
    }

    function parseMonitors(text) {
        let list = []
        try {
            list = JSON.parse(text)
        } catch (e) {
            list = []
        }
        return list.filter(m => allowed(m.name) && !m.disabled).map(m => {
            const scale = Number(m.scale) || 1
            const portrait = (m.transform % 2) === 1
            const pw = portrait ? m.height : m.width
            const ph = portrait ? m.width : m.height
            return {
                name: m.name,
                x: m.x,
                y: m.y,
                width: Math.round(pw / scale),
                height: Math.round(ph / scale),
                pixelWidth: pw,
                pixelHeight: ph,
                focused: m.focused === true,
                workspace: m.activeWorkspace ? String(m.activeWorkspace.name || "") : "",
                special: m.specialWorkspace ? String(m.specialWorkspace.name || "") : "",
                file: ""
            }
        })
    }

    function parseWindows(text) {
        let list = []
        try {
            list = JSON.parse(text)
        } catch (e) {
            list = []
        }
        const out = []
        list.forEach(c => {
            if (!c.mapped || c.hidden || !c.at || !c.size)
                return
            const ws = c.workspace ? String(c.workspace.name || "") : ""
            const special = ws === "special" || ws.indexOf("special:") === 0
            const mon = ws.length > 0 ? monitors.find(m => (special ? m.special : m.workspace) === ws) : null
            if (!mon)
                return
            out.push({
                monitor: mon.name,
                x: c.at[0] - mon.x,
                y: c.at[1] - mon.y,
                w: c.size[0],
                h: c.size[1],
                title: String(c.title || ""),
                cls: String(c["class"] || ""),
                pid: Number(c.pid) || 0,
                layer: (c.fullscreen ? 0 : (special ? 1 : (c.floating ? 2 : 3))),
                order: Number(c.focusHistoryID)
            })
        })
        out.sort((a, b) => a.layer - b.layer || a.order - b.order)
        return out
    }

    function monitorByName(name) {
        return monitors.find(m => m.name === name) || null
    }

    function windowsOn(name) {
        return windows.filter(w => w.monitor === name)
    }

    function windowAt(name, x, y) {
        const list = windowsOn(name)
        for (let i = 0; i < list.length; ++i) {
            const w = list[i]
            if (x >= w.x && y >= w.y && x < w.x + w.w && y < w.y + w.h)
                return w
        }
        return null
    }

    function toPixels(mon, x, y, w, h) {
        const sx = mon.pixelWidth / mon.width
        const sy = mon.pixelHeight / mon.height
        const px = Math.max(0, Math.min(mon.pixelWidth - 1, Math.round(x * sx)))
        const py = Math.max(0, Math.min(mon.pixelHeight - 1, Math.round(y * sy)))
        const pw = Math.max(1, Math.min(mon.pixelWidth - px, Math.round(w * sx)))
        const ph = Math.max(1, Math.min(mon.pixelHeight - py, Math.round(h * sy)))
        return Qt.rect(px, py, pw, ph)
    }

    function afterFreeze() {
        preparing = false
        busy = false
        if (mode === "last") {
            const mon = monitorByName(lastRegion.monitor)
            if (!mon)
                return fail(UiState.tr("Монитор последней области не найден", "The monitor of the last region is gone"))
            return select(mon.name, lastRegion.x, lastRegion.y, lastRegion.w, lastRegion.h)
        }
        if (mode === "all") {
            const front = monitors.find(m => m.focused) || monitors[0]
            pendingSave = newSavePath(front ? appInFront(front.name) : "")
            busy = true
            allRunner.run([PaBin.path, "screenshot", "all", pendingSave])
            return
        }
        ShotEditorState.reset(tooling, 0, 0)
        overlayOpen = true
        note("overlay:" + mode)
        if (tooling)
            findElements()
        else
            elements = ({})
    }

    function cancel() {
        settle.stop()
        settled = null
        overlayOpen = false
        note("cancel")
        if (preparing) {
            abandoned = true
            return
        }
        if (screenRunner.running || allRunner.running || saveRunner.running || cropRunner.running || ocrRunner.running || storeRunner.running)
            return
        busy = false
        tidy()
    }

    function select(monitorName, x, y, w, h, source) {
        if (!source && tooling && ShotEditorState.screen === monitorName && ShotEditorState.items.length > 0) {
            note("refused")
            return
        }
        const mon = monitorByName(monitorName)
        overlayOpen = false
        if (!mon || w < 2 || h < 2) {
            note("empty")
            return
        }
        if ((mode === "region" || mode === "window" || mode === "last") && next !== "record")
            lastRegion = { monitor: monitorName, x: x, y: y, w: w, h: h }
        const crop = toPixels(mon, x, y, w, h)
        note("select:" + monitorName + ":" + crop.x + "," + crop.y + "," + crop.width + "x" + crop.height)
        if (next === "record") {
            pendingArea = [monitorName, String(crop.x), String(crop.y), String(crop.width), String(crop.height)]
            pendingShape = [x, y, w, h]
            const picked = pickedWindow
            pickedWindow = null
            recordWindowSound = picked ? ["--app-pid=" + picked.pid, "--app-class=" + picked.cls] : []
            tidy()
            recordDelay.restart()
            return
        }
        if (next === "ocr") {
            const out = workPath("ocr")
            busy = true
            pendingOcr = out
            cropRunner.run([PaBin.path, "screenshot", "crop", mon.file, String(crop.x), String(crop.y), String(crop.width), String(crop.height), out])
            return
        }
        editedApp = appUnder(monitorName, x + w / 2, y + h / 2)
        pendingSave = newSavePath(editedApp)
        busy = true
        saveRunner.run([PaBin.path, "screenshot", "crop", source || mon.file, String(crop.x), String(crop.y), String(crop.width), String(crop.height), pendingSave])
    }

    ScriptRunner {
        id: saveRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            if (code !== 0)
                return root.fail(errors.trim() || "ffmpeg")
            root.saved(output.trim() || root.pendingSave, false)
        }
    }

    property string pendingOcr: ""

    property string editedApp: ""

    function openEditor(file) {
        editedApp = appOfFile(file)
        editorFile = file
        editorScreen = focusedScreen()
        editorOpen = true
        note("editor:open")
    }

    function openFile(path) {
        if (busy || overlayOpen || editorOpen)
            return false
        const file = String(path).replace(/^file:\/\//, "")
        if (file.length === 0 || file.charAt(0) !== "/")
            return false
        UiState.closePopups()
        openEditor(file)
        return true
    }

    property var pendingArea: []
    property var pendingShape: []
    property bool paused: false
    property string recordMonitor: ""
    property var recordShape: []

    property int countdown: 0
    property var counted: []
    readonly property bool starting: recordDelay.running

    function cancelCountdown() {
        countTimer.stop()
        countdown = 0
        counted = []
    }

    Timer {
        id: countTimer

        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown -= 1
            if (root.countdown > 0)
                return
            stop()
            const waiting = root.counted
            root.counted = []
            root.uncover(() => root.startRecording(waiting[0], waiting[1], waiting[2]))
        }
    }

    property int stopTries: 0

    function stopRecording() {
        stopTries = 0
        recordStopper.run([PaBin.path, "record", "stop"])
        stopRetry.restart()
    }

    function toggleRecording() {
        if (countdown > 0) {
            cancelCountdown()
            return
        }
        if (starting)
            return
        if (recording) {
            stopRecording()
            return
        }
        recordWindowSound = []
        beginRecording(focusedScreen(), [], [])
    }

    property var recordWindowSound: []
    property var pickedWindow: null
    property bool adopted: false

    function adopt(state) {
        if (state === "recording" || state === "paused") {
            adopted = true
            recording = true
            paused = state === "paused"
        } else if (adopted) {
            adopted = false
            recording = false
            paused = false
        }
    }

    ScriptRunner {
        id: statusRunner

        onFinished: (code, output) => {
            if (code === 0 && !recordRunner.running)
                root.adopt(output.trim())
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.adopted
        onTriggered: statusRunner.run([PaBin.path, "record", "status"])
    }

    function recordScreen() {
        if (starting || recording || countdown > 0 || settle.running)
            return
        recordWindowSound = []
        uncover(() => root.beginRecording(root.focusedScreen(), [], []))
    }

    function pauseRecording() {
        if (!recording || starting)
            return
        recordPauser.run([PaBin.path, "record", "pause"])
    }

    ScriptRunner {
        id: recordPauser

        onFinished: (code, output) => {
            if (code === 0)
                root.paused = output.trim() === "paused"
        }
    }

    Timer {
        id: stopRetry

        interval: 600
        repeat: true
        onTriggered: {
            root.stopTries += 1
            if (!root.recording || root.stopTries > 8) {
                stop()
                return
            }
            recordStopper.run([PaBin.path, "record", "stop"])
        }
    }

    function recordArea(kind) {
        if (countdown > 0) {
            cancelCountdown()
            return false
        }
        if (starting)
            return false
        if (recording) {
            stopRecording()
            return false
        }
        return capture(kind, "record")
    }

    function beginRecording(screenName, area, shape) {
        if (saveDir.length === 0 || recording || countdown > 0)
            return
        if (ShotEditorState.recordTimer) {
            counted = [screenName, area, shape]
            countdown = 3
            countTimer.restart()
            UiState.screenshotMenuOpen = true
            return
        }
        startRecording(screenName, area, shape)
    }

    function startRecording(screenName, area, shape) {
        const now = new Date()
        const stamp = Qt.formatDateTime(now, "yyyy-MM") + "/recording-" + Qt.formatDateTime(now, "dd-HH-mm-ss") + ".mp4"
        recordFile = saveDir + "/" + stamp
        paused = false
        recordMonitor = screenName
        recordShape = shape
        adopted = false
        recording = true
        recordRunner.run([PaBin.path, "record", "start", screenName, recordFile, "0", String(ShotEditorState.recordFps)].concat(area, ["--audio=" + ShotEditorState.recordAudio, "--crf=" + ShotEditorState.recordCrf], recordWindowSound))
    }

    Timer {
        id: recordDelay

        interval: 300
        onTriggered: {
            const area = root.pendingArea
            const shape = root.pendingShape
            root.pendingArea = []
            root.pendingShape = []
            if (area.length === 5)
                root.beginRecording(area[0], area.slice(1), shape)
        }
    }

    ScriptRunner {
        id: recordRunner

        onFinished: (code, output, errors) => {
            stopRetry.stop()
            root.recording = false
            root.paused = false
            if (code === 0)
                notifier.message(UiState.tr("Запись сохранена", "Recording saved"), root.recordFile)
            else
                notifier.message(UiState.tr("Запись не удалась", "The recording failed"), errors.trim())
        }
    }

    ScriptRunner {
        id: recordStopper
    }

    function focusedScreen() {
        const mon = monitors.find(m => m.focused) || monitors[0]
        if (mon)
            return mon.name
        const screens = Quickshell.screens.filter(s => allowed(s.name))
        return screens.length > 0 ? screens[0].name : ""
    }

    function closeEditor() {
        editorOpen = false
        note("editor:closed")
        tidy()
    }

    function keep(path, copyOnly) {
        if (copyOnly)
            return saved(path, true)
        busy = true
        pendingSave = newSavePath(editedApp)
        storeRunner.run([PaBin.path, "screenshot", "store", path, pendingSave])
    }

    function tidy() {
        if (busy || overlayOpen || editorOpen || copier.running || copyRunner.pending.length > 0)
            return
        cleaner.run([PaBin.path, "screenshot", "clean"])
    }

    ScriptRunner {
        id: cleaner
    }

    ScriptRunner {
        id: storeRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            if (code !== 0)
                return root.fail(errors.trim() || "store")
            root.saved(output.trim() || root.pendingSave, false)
        }
    }

    function saved(path, copyOnly) {
        lastSaved = copyOnly ? lastSaved : path
        note((copyOnly ? "copied:" : "saved:") + path)
        copyRunner.queue(path, copyOnly)
    }

    function pickColor() {
        if (settle.running)
            return
        uncover(() => pickRunner.run([PaBin.path, "screenshot", "pick"]))
    }

    function measure() {
        return capture("measure", "measure")
    }

    function copyText(text) {
        lastText = text
        note("text:" + text)
        textRunner.run([PaBin.path, "screenshot", "text"], text)
    }

    Component.onCompleted: {
        initRunner.run([PaBin.path, "screenshot", "dir"])
        statusRunner.run([PaBin.path, "record", "status"])
    }

    ScriptRunner {
        id: initRunner

        onFinished: (code, output, errors) => {
            if (code === 0 && root.baseDir.length === 0)
                root.baseDir = output.trim()
            initWork.run([PaBin.path, "screenshot", "work"])
        }
    }

    ScriptRunner {
        id: initWork

        onFinished: (code, output, errors) => {
            if (code === 0 && root.workDir.length === 0)
                root.workDir = output.trim()
        }
    }

    ScriptRunner {
        id: dirRunner

        onFinished: (code, output, errors) => {
            if (root.dropped())
                return
            if (code !== 0)
                return root.fail(errors.trim() || "screenshot dir")
            root.baseDir = output.trim()
            workRunner.run([PaBin.path, "screenshot", "work"])
        }
    }

    ScriptRunner {
        id: workRunner

        onFinished: (code, output, errors) => {
            if (root.dropped())
                return
            if (code !== 0)
                return root.fail(errors.trim() || "screenshot work")
            root.workDir = output.trim()
            if (root.mode === "screen")
                cursorRunner.run(["hyprctl", "cursorpos", "-j"])
            else
                monitorRunner.run(["hyprctl", "monitors", "-j"])
        }
    }

    property var cursor: null

    ScriptRunner {
        id: cursorRunner

        onFinished: (code, output, errors) => {
            if (root.dropped())
                return
            try {
                root.cursor = JSON.parse(output)
            } catch (e) {
                root.cursor = null
            }
            monitorRunner.run(["hyprctl", "monitors", "-j"])
        }
    }

    ScriptRunner {
        id: monitorRunner

        onFinished: (code, output, errors) => {
            if (root.dropped())
                return
            root.monitors = root.parseMonitors(code === 0 ? output : "[]")
            if (root.monitors.length === 0)
                return root.fail(UiState.tr("Нет мониторов для снимка", "No monitors to capture"))
            clientRunner.run(["hyprctl", "clients", "-j"])
        }
    }

    property string pendingSave: ""

    ScriptRunner {
        id: screenRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            if (code !== 0)
                return root.fail(errors.trim() || "grim")
            root.saved(output.trim() || root.pendingSave, false)
        }
    }

    ScriptRunner {
        id: clientRunner

        onFinished: (code, output, errors) => {
            if (root.dropped())
                return
            root.windows = root.parseWindows(code === 0 ? output : "[]")
            if (root.mode === "screen") {
                root.preparing = false
                const c = root.cursor
                let mon = c ? root.monitors.find(m => c.x >= m.x && c.y >= m.y && c.x < m.x + m.width && c.y < m.y + m.height) : null
                mon = mon || root.monitors.find(m => m.focused) || root.monitors[0]
                const path = root.newSavePath(root.appInFront(mon.name))
                root.pendingSave = path
                screenRunner.run([PaBin.path, "screenshot", "output", mon.name, path])
                return
            }
            const argv = [PaBin.path, "screenshot", "freeze"]
            const mons = root.monitors.slice()
            mons.forEach(m => {
                m.file = root.workPath("frame-" + m.name)
                argv.push(m.name)
                argv.push(m.file)
            })
            root.monitors = mons
            freezeRunner.run(argv)
        }
    }

    ScriptRunner {
        id: freezeRunner

        onFinished: (code, output, errors) => {
            if (root.dropped())
                return
            if (code !== 0)
                return root.fail(errors.trim() || "grim")
            root.afterFreeze()
        }
    }

    ScriptRunner {
        id: allRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            if (code !== 0)
                return root.fail(errors.trim() || "grim")
            root.saved(output.trim() || root.pendingSave, false)
        }
    }

    ScriptRunner {
        id: cropRunner

        onFinished: (code, output, errors) => {
            if (code !== 0)
                return root.fail(errors.trim() || "ffmpeg")
            ocrRunner.run([PaBin.path, "screenshot", "ocr", root.pendingOcr])
        }
    }

    ScriptRunner {
        id: ocrRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            if (code !== 0)
                return root.fail(errors.trim() || "tesseract")
            const text = output.replace(/\s+$/, "")
            if (text.trim().length === 0) {
                root.note("ocr:empty")
                notifier.message(UiState.tr("Текст не найден", "No text found"), "")
                root.tidy()
                return
            }
            root.copyText(text)
            root.tidy()
            notifier.message(UiState.tr("Текст скопирован", "Text copied"), UiState.tr("Символов: ", "Characters: ") + text.length)
        }
    }

    ScriptRunner {
        id: textRunner
    }

    ScriptRunner {
        id: pickRunner

        onFinished: (code, output, errors) => {
            const hex = output.trim()
            if (code !== 0 || !/^#[0-9A-Fa-f]{6}$/.test(hex)) {
                if (code !== 0 && errors.trim().length > 0) {
                    root.lastError = errors.trim()
                    root.note("error:" + root.lastError)
                    notifier.message(UiState.tr("Пипетка не сработала", "The color picker failed"), root.lastError)
                }
                return
            }
            root.copyText(hex)
            notifier.message(UiState.tr("Цвет скопирован", "Color copied"), hex)
        }
    }

    Item {
        id: copyRunner

        property var pending: []

        function queue(path, copyOnly) {
            pending = pending.concat([{ path: path, copyOnly: copyOnly }])
            pump()
        }

        function pump() {
            if (copier.running || pending.length === 0)
                return
            const job = pending[0]
            pending = pending.slice(1)
            copier.job = job
            copier.run([PaBin.path, "screenshot", "copy", job.path])
        }

        ScriptRunner {
            id: copier

            property var job: null

            onFinished: (code, output, errors) => {
                if (code !== 0)
                    notifier.message(UiState.tr("Снимок не скопирован", "The screenshot was not copied"), errors.trim())
                else
                    shutter.run([PaBin.path, "screenshot", "shutter"])
                copyRunner.pump()
                Qt.callLater(root.tidy)
            }
        }
    }

    Item {
        id: notifier

        function message(title, body) {
            const runner = runnerComponent.createObject(notifier)
            runner.run([PaBin.path, "screenshot", "message", title, body])
        }

        Component {
            id: runnerComponent

            ScriptRunner {
                id: notifyRunner

                onFinished: (code, output, errors) => notifyRunner.destroy()
            }
        }
    }

    ScriptRunner {
        id: shutter
    }

    ScriptRunner {
        id: recentRunner

        onFinished: (code, output, errors) => root.recent = output.split("\n").filter(l => l.length > 0)
    }
}
