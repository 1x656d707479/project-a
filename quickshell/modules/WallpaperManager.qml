pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import Quickshell.Services.UPower
import "Theme.qml"
import "UiState.qml"
import "PaletteManager.qml"
import "WallpaperLibrary.qml"
import "ScriptRunner.qml"
import "WallpaperBackend.qml"
import "WallpaperAnalyzer.qml"

Item {
    id: root

    property string source: ""
    property string sourceType: ""
    property string backendId: ""
    property string backendTool: ""
    property bool adaptiveEnabled: false
    property string paletteMode: "auto"
    property int dynamicIntervalSec: 15
    property string paletteScheme: "auto"
    property bool restoreOnStart: true
    property string fillMode: "fill"
    property bool fillPending: false
    property bool playSound: false
    property bool playLoop: true
    property bool pauseCovered: true
    property bool pauseBattery: true
    property int engineFps: 60
    property bool pausePending: false
    property var tools: ({})
    property bool toolsKnown: false
    property string packageManager: "none"
    property bool slideshowEnabled: false
    property var slideshowIds: []
    property int slideshowMinutes: 30
    property string slideshowOrder: "sequence"
    property int slideshowCursor: -1

    property string previewSource: ""
    property string lastError: ""
    property string paletteError: ""
    property string diagnostic: ""
    property bool applying: false
    property bool analyzing: false
    property bool loaded: false

    property string pendingPath: ""
    property string pendingType: ""
    property bool restoring: false
    property bool analysisQueued: false
    property int sampleOffset: 0
    property int analysisCount: 0
    property int previewCounter: 0

    readonly property string statePath: Quickshell.statePath("wallpaper.json")
    readonly property string name: WallpaperLibrary.entryByPath(source) ? WallpaperLibrary.entryByPath(source).name : WallpaperTypes.baseName(source)
    readonly property string typeLabel: WallpaperTypes.label(sourceType, UiState.language)
    readonly property var backends: [staticBackend, videoBackend, interactiveBackend]
    readonly property var intervalOptions: [5, 10, 15, 30]
    readonly property var slideshowMinuteOptions: [1, 5, 15, 30, 60, 180, 360, 1440]
    readonly property var slideshowEntries: {
        const revision = WallpaperLibrary.revision
        const list = []
        for (let i = 0; i < slideshowIds.length; ++i) {
            const entry = WallpaperLibrary.entryById(slideshowIds[i])
            if (entry && entry.type === "static")
                list.push(entry)
        }
        return list
    }
    readonly property bool batteryPaused: pauseBattery && UPower.onBattery && WallpaperTypes.isDynamic(sourceType) && source.length > 0
    readonly property bool dynamicActive: paletteMode === "dynamic" || (paletteMode === "auto" && WallpaperTypes.isDynamic(sourceType))

    function describe(reason) {
        switch (reason) {
        case "empty": return UiState.tr("Путь не указан", "No path given")
        case "missing": return UiState.tr("Файл не найден", "File not found")
        case "unreadable": return UiState.tr("Нет доступа к файлу", "No access to the file")
        case "short-output": return UiState.tr("Анализатор вернул слишком мало данных", "The analyzer returned too little data")
        case "unsupported": return UiState.tr("Неподдерживаемый формат файла", "Unsupported file format")
        case "no-backend": return UiState.tr("Нет backend для этого типа обоев", "No backend for this wallpaper type")
        case "no-tool": return UiState.tr("Не найден инструмент установки обоев (awww, swww, hyprpaper или swaybg)", "No wallpaper tool found (awww, swww, hyprpaper or swaybg)")
        case "backend-unavailable": return UiState.tr("Backend недоступен: нужен mpvpaper (видео) или linux-wallpaperengine (интерактивные)", "Backend unavailable: mpvpaper (video) or linux-wallpaperengine (interactive) is needed")
        case "not-implemented": return UiState.tr("Backend интерактивных обоев ещё не реализован", "Interactive backend is not implemented yet")
        case "no-output": return UiState.tr("Не удалось определить мониторы для интерактивных обоев", "Could not find the monitors for the interactive wallpaper")
        case "decode": return UiState.tr("Не удалось прочитать изображение или кадр", "Could not read the image or frame")
        case "no-decoder": return UiState.tr("Для анализа нужен ffmpeg или ImageMagick", "Analysis needs ffmpeg or ImageMagick")
        case "not-enough-pixels": return UiState.tr("Недостаточно данных для анализа", "Not enough data to analyze")
        default: return UiState.tr("Ошибка: ", "Error: ") + reason
        }
    }

    function backendFor(type) {
        for (let i = 0; i < backends.length; ++i) {
            if (backends[i].supports(type))
                return backends[i]
        }
        return null
    }

    function supportedTypes() {
        const out = []
        for (let i = 0; i < backends.length; ++i) {
            for (let t = 0; t < backends[i].types.length; ++t) {
                if (out.indexOf(backends[i].types[t]) < 0)
                    out.push(backends[i].types[t])
            }
        }
        return out
    }

    function fileUrl(path) {
        return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
    }

    function clearError() {
        lastError = ""
        diagnostic = ""
    }

    function report(operation, path, code, reason, detail) {
        diagnostic = "op=" + operation + " file=" + path + " exit=" + code + " reason=" + reason + (detail ? " detail=" + detail : "")
        console.warn("[wallpaper] " + diagnostic)
    }

    function addWallpaper(input) {
        const path = WallpaperTypes.normalize(input)
        if (path.length === 0) {
            lastError = describe("empty")
            return false
        }

        const type = WallpaperTypes.detect(path)
        if (type.length === 0) {
            lastError = describe("unsupported")
            return false
        }

        if (type === "interactive" || WallpaperLibrary.isManaged(path))
            return setWallpaper(path)

        lastError = ""
        diagnostic = ""
        applying = true
        return WallpaperLibrary.importFile(path)
    }

    function selectEntry(id) {
        const entry = WallpaperLibrary.entryById(id)
        if (!entry) {
            lastError = describe("missing")
            return false
        }
        return setWallpaper(entry.path)
    }

    function removeEntry(id) {
        const entry = WallpaperLibrary.entryById(id)
        if (!entry)
            return false
        if (entry.path === source) {
            lastError = UiState.tr("Нельзя удалить текущие обои. Сначала выберите другие.", "You cannot delete the current wallpaper. Pick another one first.")
            return false
        }
        lastError = ""
        const started = WallpaperLibrary.remove(id)
        if (started)
            forgetSlideshowId(id)
        return started
    }

    function forgetSlideshowId(id) {
        if (slideshowIds.indexOf(id) < 0)
            return false
        slideshowIds = slideshowIds.filter(x => x !== id)
        persistState()
        return true
    }

    function fillColorHex() {
        const text = String(Theme.bg)
        return text.replace("#", "").slice(-6)
    }

    function pushFill() {
        for (let i = 0; i < backends.length; ++i) {
            backends[i].fillMode = fillMode
            backends[i].fillColor = fillColorHex()
            backends[i].sound = playSound
            backends[i].loop = playLoop
            backends[i].autoPause = pauseCovered
            backends[i].fps = engineFps
        }
    }

    function requiredTool(type) {
        if (type === "static") {
            const order = ["awww", "swww", "hyprpaper", "swaybg"]
            for (let i = 0; i < order.length; ++i) {
                if (tools[order[i]] === true)
                    return order[i]
            }
            return "awww"
        }
        if (type === "interactive")
            return "linux-wallpaperengine"
        return "mpvpaper"
    }

    function toolReady(type) {
        return type.length === 0 || tools[requiredTool(type)] === true
    }

    function installCommand(tool) {
        const verbs = { pacman: "sudo pacman -S ", apt: "sudo apt install ", dnf: "sudo dnf install ", zypper: "sudo zypper install " }
        return verbs[packageManager] !== undefined ? verbs[packageManager] + tool : tool
    }

    function copyInstallCommand(tool) {
        Quickshell.execDetached(["wl-copy", "--", installCommand(tool)])
    }

    function refreshTools() {
        if (!toolsRunner.running)
            toolsRunner.run([PaBin.path, "wallpaper-tools"])
    }

    function setPlayOption(name, value) {
        const known = { playSound: "bool", playLoop: "bool", pauseCovered: "bool", pauseBattery: "bool", engineFps: "fps" }
        if (known[name] === undefined)
            return
        if (known[name] === "fps" && value !== 30 && value !== 60)
            return
        if (known[name] === "bool" && typeof value !== "boolean")
            return
        if (root[name] === value)
            return
        root[name] = value
        persistState()
        if (name === "pauseBattery" || !WallpaperTypes.isDynamic(sourceType))
            return
        if (applying) {
            fillPending = true
            return
        }
        reapplyFill()
    }

    function setFillMode(mode) {
        if (["fill", "fit", "stretch", "center"].indexOf(mode) < 0 || mode === fillMode)
            return
        fillMode = mode
        persistState()
        if (applying) {
            fillPending = true
            return
        }
        reapplyFill()
    }

    function reapplyFill() {
        const backend = backendFor(sourceType)
        if (backend && source.length > 0) {
            pushFill()
            restoring = true
            backend.apply(source)
        }
    }

    function flushFill() {
        if (!fillPending)
            return
        fillPending = false
        reapplyFill()
    }

    function setWallpaper(input) {
        const path = WallpaperTypes.normalize(input)
        if (path.length === 0) {
            lastError = describe("empty")
            return false
        }

        const type = WallpaperTypes.detect(path)
        if (type.length === 0) {
            lastError = describe("unsupported")
            return false
        }

        const backend = backendFor(type)
        if (!backend) {
            lastError = describe("no-backend")
            return false
        }

        lastError = ""
        applying = true
        restoring = false
        pendingPath = path
        pendingType = type
        pushFill()
        backend.apply(path)
        return true
    }

    function syncPause() {
        if (pauser.running) {
            pausePending = true
            return
        }
        pauser.run([PaBin.path, "wallpaper-pause", batteryPaused ? "stop" : "cont"])
    }

    function pauseNow() {
        if (batteryPaused)
            syncPause()
    }

    function handleApplied(backend, path, tool) {
        applying = false
        backendTool = tool
        Qt.callLater(root.pauseNow)

        if (restoring) {
            restoring = false
            flushFill()
            return
        }

        source = path
        sourceType = path === pendingPath ? pendingType : WallpaperTypes.detect(path)
        backendId = backend.backendId
        lastError = ""
        sampleOffset = 0
        analysisCount = 0
        updatePreview()
        persistState()
        requestAnalysis()
        flushFill()
    }

    function handleFailed(path, reason, detail) {
        applying = false
        restoring = false
        lastError = describe(reason)
        report("apply", path, "-", reason, detail)
        fillPending = false
    }

    function updatePreview() {
        if (source.length === 0) {
            previewSource = ""
            return
        }

        if (sourceType === "static" || sourceType === "animated") {
            previewSource = fileUrl(source)
            return
        }

        previewSource = ""
        if (sourceType === "video") {
            previewCounter += 1
            analyzer.preview(source, Quickshell.statePath("wallpaper-preview-" + (previewCounter % 2) + ".png"), 1)
        }
    }

    function requestAnalysis() {
        if (!adaptiveEnabled || source.length === 0)
            return
        if (analyzer.sampling) {
            analysisQueued = true
            return
        }
        analyzing = analyzer.sample(source, sampleOffset, sourceType)
    }

    function finishAnalysis() {
        analyzing = false
        if (analysisQueued) {
            analysisQueued = false
            requestAnalysis()
        }
    }

    function setAdaptiveEnabled(value) {
        adaptiveEnabled = !!value
        paletteError = ""
        PaletteManager.setEnabled(adaptiveEnabled)
        if (adaptiveEnabled)
            requestAnalysis()
        persistState()
    }

    function setPaletteMode(mode) {
        paletteMode = mode === "change" || mode === "dynamic" ? mode : "auto"
        persistState()
    }

    function setDynamicInterval(seconds) {
        const n = Number(seconds)
        dynamicIntervalSec = intervalOptions.indexOf(n) >= 0 ? n : 15
        persistState()
    }

    function setPaletteScheme(value) {
        paletteScheme = value === "dark" || value === "light" ? value : "auto"
        PaletteManager.setScheme(paletteScheme)
        if (adaptiveEnabled && !PaletteManager.rebuild())
            requestAnalysis()
        persistState()
    }

    function isInSlideshow(id) {
        return slideshowIds.indexOf(id) >= 0
    }

    function toggleSlideshowId(id) {
        const next = slideshowIds.slice()
        const at = next.indexOf(id)
        if (at >= 0)
            next.splice(at, 1)
        else
            next.push(id)
        slideshowIds = next
        persistState()
    }

    function setSlideshowEnabled(value) {
        slideshowEnabled = !!value
        persistState()
    }

    function setSlideshowMinutes(minutes) {
        const n = Number(minutes)
        slideshowMinutes = slideshowMinuteOptions.indexOf(n) >= 0 ? n : 30
        slideshowTimer.restart()
        persistState()
    }

    function setSlideshowOrder(order) {
        slideshowOrder = order === "random" ? "random" : "sequence"
        persistState()
    }

    function slideshowNext() {
        const list = slideshowEntries
        if (list.length < 2 || applying)
            return false
        let at = slideshowCursor >= 0 && slideshowCursor < list.length ? slideshowCursor : list.findIndex(e => e.path === source)
        let next = 0
        if (slideshowOrder === "random") {
            next = Math.floor(Math.random() * (at >= 0 ? list.length - 1 : list.length))
            if (at >= 0 && next >= at)
                next += 1
        } else {
            next = (at + 1) % list.length
        }
        slideshowCursor = next
        slideshowTimer.restart()
        return setWallpaper(list[next].path)
    }

    function setRestoreOnStart(value) {
        restoreOnStart = !!value
        persistState()
    }

    function reanalyze() {
        paletteError = ""
        requestAnalysis()
    }

    function openPicker() {
        if (picker.running)
            return
        const dir = source.length > 0 ? source.substring(0, source.lastIndexOf("/")) : ""
        picker.run([PaBin.path, "wallpaper-pick", dir, WallpaperTypes.patterns(supportedTypes())])
    }

    function stateObject() {
        return {
            version: 1,
            source: source,
            type: sourceType,
            backend: backendId,
            restoreOnStart: restoreOnStart,
            fillMode: fillMode,
            play: {
                sound: playSound,
                loop: playLoop,
                pauseCovered: pauseCovered,
                pauseBattery: pauseBattery,
                fps: engineFps
            },
            adaptive: {
                enabled: adaptiveEnabled,
                mode: paletteMode,
                intervalSec: dynamicIntervalSec,
                scheme: paletteScheme
            },
            slideshow: {
                enabled: slideshowEnabled,
                ids: slideshowIds,
                minutes: slideshowMinutes,
                order: slideshowOrder
            },
            palette: PaletteManager.palette
        }
    }

    function persistState() {
        if (!loaded)
            return
        if (stateWriter.running) {
            stateWriter.queued = true
            return
        }
        stateWriter.run([
            PaBin.path, "wallpaper-state",
            "write", statePath, JSON.stringify(stateObject())
        ])
    }

    function applyState(text) {
        const raw = String(text || "").trim()
        if (raw.length === 0)
            return

        let data = null
        try {
            data = JSON.parse(raw)
        } catch (e) {
            return
        }
        if (!data || typeof data !== "object")
            return

        const adaptive = data.adaptive && typeof data.adaptive === "object" ? data.adaptive : {}

        source = typeof data.source === "string" ? data.source : ""
        const detected = WallpaperTypes.detect(source)
        sourceType = detected.length > 0 ? detected : ""
        backendId = typeof data.backend === "string" ? data.backend : ""
        restoreOnStart = data.restoreOnStart !== false
        fillMode = ["fill", "fit", "stretch", "center"].indexOf(data.fillMode) >= 0 ? data.fillMode : "fill"
        const play = data.play && typeof data.play === "object" ? data.play : {}
        playSound = play.sound === true
        playLoop = play.loop !== false
        pauseCovered = play.pauseCovered !== false
        pauseBattery = play.pauseBattery !== false
        engineFps = Number(play.fps) === 30 ? 30 : 60
        paletteMode = adaptive.mode === "change" || adaptive.mode === "dynamic" ? adaptive.mode : "auto"
        dynamicIntervalSec = intervalOptions.indexOf(Number(adaptive.intervalSec)) >= 0 ? Number(adaptive.intervalSec) : 15
        paletteScheme = adaptive.scheme === "dark" || adaptive.scheme === "light" ? adaptive.scheme : "auto"
        PaletteManager.setScheme(paletteScheme)

        const show = data.slideshow && typeof data.slideshow === "object" ? data.slideshow : {}
        slideshowEnabled = !!show.enabled
        slideshowIds = Array.isArray(show.ids) ? show.ids.filter(x => typeof x === "string") : []
        slideshowMinutes = slideshowMinuteOptions.indexOf(Number(show.minutes)) >= 0 ? Number(show.minutes) : 30
        slideshowOrder = show.order === "random" ? "random" : "sequence"

        adaptiveEnabled = !!adaptive.enabled
        PaletteManager.restore(data.palette)
        PaletteManager.setEnabled(adaptiveEnabled)

        updatePreview()
        loaded = true

        if (source.length > 0 && restoreOnStart)
            restoreTimer.start()
        else if (adaptiveEnabled && !PaletteManager.hasPalette)
            requestAnalysis()
    }

    Component.onCompleted: {
        refreshTools()
        stateReader.run([PaBin.path, "wallpaper-state", "read", root.statePath])
    }

    Timer {
        id: restoreTimer
        interval: 1500
        repeat: false
        onTriggered: {
            const backend = root.backendFor(root.sourceType)
            if (backend && root.source.length > 0) {
                root.restoring = true
                root.pushFill()
                backend.apply(root.source)
            }
            if (root.adaptiveEnabled && !PaletteManager.hasPalette)
                root.requestAnalysis()
        }
    }

    Timer {
        id: slideshowTimer
        interval: root.slideshowMinutes * 60000
        repeat: true
        running: root.slideshowEnabled && root.loaded && root.slideshowEntries.length >= 2
        onTriggered: root.slideshowNext()
    }

    Timer {
        id: dynamicTimer
        interval: root.dynamicIntervalSec * 1000
        repeat: true
        running: root.adaptiveEnabled && root.source.length > 0 && root.dynamicActive
        onTriggered: {
            root.sampleOffset += root.dynamicIntervalSec
            root.analysisCount += 1
            root.requestAnalysis()
        }
    }

    ScriptRunner {
        id: toolsRunner

        onFinished: (code, output, errors) => {
            const map = {}
            let manager = "none"
            String(output).split("\n").forEach(line => {
                const parts = line.trim().split(" ")
                if (parts.length !== 2)
                    return
                if (parts[0] === "manager")
                    manager = parts[1]
                else
                    map[parts[0]] = parts[1] === "yes"
            })
            root.tools = map
            root.packageManager = manager
            root.toolsKnown = true
        }
    }

    ScriptRunner {
        id: pauser

        onFinished: {
            if (root.pausePending) {
                root.pausePending = false
                root.syncPause()
            }
        }
    }

    onBatteryPausedChanged: {
        if (loaded)
            syncPause()
    }

    ScriptRunner {
        id: stateReader

        onFinished: (code, output, errors) => {
            root.applyState(output)
            root.loaded = true
            root.syncPause()
        }
    }

    ScriptRunner {
        id: stateWriter

        property bool queued: false

        onFinished: {
            if (stateWriter.queued) {
                stateWriter.queued = false
                root.persistState()
            }
        }
    }

    ScriptRunner {
        id: picker

        onFinished: (code, output, errors) => {
            const chosen = String(output).trim().split("\n").pop().trim()
            if (code === 0 && chosen.length > 0) {
                root.addWallpaper(chosen)
            } else if (code === 2) {
                root.lastError = UiState.tr("Файловый диалог не найден (zenity, kdialog или yad).",
                                            "No file dialog found (zenity, kdialog or yad).")
            }
        }
    }

    Connections {
        target: WallpaperLibrary

        function onImported(entry, created) {
            root.applying = false
            root.setWallpaper(entry.path)
        }

        function onFailed(reason, detail) {
            root.applying = false
            root.lastError = WallpaperLibrary.error
            root.diagnostic = WallpaperLibrary.detail
        }
    }

    WallpaperAnalyzer {
        id: analyzer

        onSampled: (lines, path) => {
            if (path !== root.source) {
                root.analyzing = false
                root.requestAnalysis()
                return
            }
            const result = PaletteManager.process(lines)
            if (result === "failed") {
                root.paletteError = root.describe(PaletteManager.error)
                root.report("palette", path, 0, PaletteManager.error, "rows=" + lines.length)
            } else {
                root.paletteError = ""
            }
            if (result === "updated")
                root.persistState()
            root.finishAnalysis()
        }

        onFailed: (reason, detail, path) => {
            root.paletteError = root.describe(reason)
            root.report("sample", path, "-", reason, detail)
            root.finishAnalysis()
        }

        onPreviewReady: (path, forSource) => {
            if (forSource === root.source)
                root.previewSource = root.fileUrl(path)
        }
    }

    WallpaperBackend {
        id: staticBackend
        backendId: "static"
        label: "Static"
        mode: "static"
        types: ["static"]
        onApplied: (path, tool) => root.handleApplied(staticBackend, path, tool)
        onFailed: (path, reason, detail) => root.handleFailed(path, reason, detail)
    }

    WallpaperBackend {
        id: videoBackend
        backendId: "video"
        label: "Video"
        mode: "video"
        types: ["animated", "video"]
        onApplied: (path, tool) => root.handleApplied(videoBackend, path, tool)
        onFailed: (path, reason, detail) => root.handleFailed(path, reason, detail)
    }

    WallpaperBackend {
        id: interactiveBackend
        backendId: "interactive"
        label: "Interactive"
        mode: "interactive"
        types: ["interactive"]
        onApplied: (path, tool) => root.handleApplied(interactiveBackend, path, tool)
        onFailed: (path, reason, detail) => root.handleFailed(path, reason, detail)
    }
}
