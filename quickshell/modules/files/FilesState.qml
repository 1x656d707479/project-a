pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property var viewModes: ["list", "details", "compact", "grid"]
    readonly property int historyLimit: 50
    readonly property int sidebarWidthMin: 150
    readonly property int sidebarWidthMax: 420
    readonly property int previewWidthMin: 200
    readonly property int previewWidthMax: 640
    readonly property var densityModes: ["compact", "normal", "comfortable"]

    property string viewMode: "list"
    property int gridSize: 104
    property bool showHidden: false
    property string sortField: "name"
    property bool sortReverse: false
    property bool dirsFirst: true
    property var bookmarks: []
    property string lastPath: ""
    property var clipboardPaths: []
    property string clipboardMode: ""
    property bool loaded: false

    property bool sidebarAuto: false
    property bool sidebarPeek: false
    property bool previewOpen: false
    property bool thumbnails: true
    property bool openArchives: true
    property real splitRatio: 0.5
    property int sidebarWidth: 220
    property int previewWidth: 290
    property bool keepHistory: true
    property var history: []
    property var openOverrides: ({})

    property string styleDensity: "normal"
    property int styleRadius: 8

    readonly property string statePath: Quickshell.statePath("files.json")

    function setSidebarWidth(value) {
        sidebarWidth = Math.max(sidebarWidthMin, Math.min(sidebarWidthMax, Math.round(value)))
    }

    function setPreviewWidth(value) {
        previewWidth = Math.max(previewWidthMin, Math.min(previewWidthMax, Math.round(value)))
    }

    function toObject() {
        return {
            version: 2,
            viewMode: viewMode,
            gridSize: gridSize,
            showHidden: showHidden,
            sortField: sortField,
            sortReverse: sortReverse,
            dirsFirst: dirsFirst,
            bookmarks: bookmarks,
            lastPath: lastPath,
            sidebarAuto: sidebarAuto,
            previewOpen: previewOpen,
            thumbnails: thumbnails,
            openArchives: openArchives,
            splitRatio: splitRatio,
            sidebarWidth: sidebarWidth,
            previewWidth: previewWidth,
            keepHistory: keepHistory,
            history: history,
            openOverrides: openOverrides,
            style: styleObject()
        }
    }

    function styleObject() {
        return {
            density: styleDensity,
            radius: styleRadius
        }
    }

    function applyStyleObject(style) {
        if (!style || typeof style !== "object")
            return false
        styleDensity = pickToken(style.density, densityModes, styleDensity)
        if (typeof style.radius === "number")
            styleRadius = Math.max(4, Math.min(16, Math.round(style.radius)))
        return true
    }

    function pickToken(value, allowed, fallback) {
        return allowed.indexOf(value) >= 0 ? value : fallback
    }

    function cleanOverrides(map) {
        const out = {}
        if (!map || typeof map !== "object")
            return out
        const keys = Object.keys(map)
        for (let i = 0; i < keys.length; ++i) {
            const mime = keys[i]
            const id = map[mime]
            if (/^[a-z0-9.+-]+\/[A-Za-z0-9.+_-]+$/.test(mime) && typeof id === "string" && /^[A-Za-z0-9._+-]+\.desktop$/.test(id))
                out[mime] = id
        }
        return out
    }

    function applyState(text) {
        let data = null
        try {
            data = JSON.parse(String(text).trim())
        } catch (e) {
            data = null
        }
        if (data && typeof data === "object") {
            if (viewModes.indexOf(data.viewMode) >= 0)
                viewMode = data.viewMode
            if (typeof data.gridSize === "number")
                gridSize = Math.max(72, Math.min(200, data.gridSize))
            showHidden = data.showHidden === true
            if (["name", "size", "modified", "type"].indexOf(data.sortField) >= 0)
                sortField = data.sortField
            sortReverse = data.sortReverse === true
            dirsFirst = data.dirsFirst !== false
            if (Array.isArray(data.bookmarks))
                bookmarks = data.bookmarks.filter(p => typeof p === "string" && p.charAt(0) === "/")
            if (typeof data.lastPath === "string")
                lastPath = data.lastPath
            sidebarAuto = data.sidebarAuto === true
            previewOpen = data.previewOpen === true
            thumbnails = data.thumbnails !== false
            openArchives = data.openArchives !== false
            if (typeof data.splitRatio === "number")
                splitRatio = Math.max(0.2, Math.min(0.8, data.splitRatio))
            if (typeof data.sidebarWidth === "number")
                setSidebarWidth(data.sidebarWidth)
            if (typeof data.previewWidth === "number")
                setPreviewWidth(data.previewWidth)
            keepHistory = data.keepHistory !== false
            if (Array.isArray(data.history))
                history = data.history.filter(p => typeof p === "string" && p.charAt(0) === "/").slice(0, historyLimit)
            openOverrides = cleanOverrides(data.openOverrides)
            applyStyleObject(data.style)
        }
        loaded = true
    }

    function save() {
        if (loaded)
            saveTimer.restart()
    }

    function isBookmarked(path) {
        return bookmarks.indexOf(path) >= 0
    }

    function addBookmark(path) {
        if (path && path.charAt(0) === "/" && !isBookmarked(path))
            bookmarks = bookmarks.concat([path])
    }

    function toggleBookmark(path) {
        if (isBookmarked(path))
            bookmarks = bookmarks.filter(p => p !== path)
        else
            bookmarks = bookmarks.concat([path])
    }

    function recordVisit(path) {
        if (!keepHistory || !path || path.charAt(0) !== "/")
            return
        history = [path].concat(history.filter(p => p !== path)).slice(0, historyLimit)
    }

    function forgetVisit(path) {
        history = history.filter(p => p !== path)
    }

    function clearHistory() {
        history = []
    }

    function setOverride(mime, desktopId) {
        const map = Object.assign({}, openOverrides)
        map[mime] = desktopId
        openOverrides = cleanOverrides(map)
    }

    function clearOverride(mime) {
        const map = Object.assign({}, openOverrides)
        delete map[mime]
        openOverrides = map
    }

    function resetStyle() {
        styleDensity = "normal"
        styleRadius = 8
    }

    function setClipboard(paths, mode) {
        clipboardPaths = paths
        clipboardMode = mode
    }

    function clearClipboard() {
        clipboardPaths = []
        clipboardMode = ""
    }

    onViewModeChanged: save()
    onGridSizeChanged: save()
    onShowHiddenChanged: save()
    onSortFieldChanged: save()
    onSortReverseChanged: save()
    onDirsFirstChanged: save()
    onBookmarksChanged: save()
    onLastPathChanged: save()
    onSidebarAutoChanged: save()
    onPreviewOpenChanged: save()
    onThumbnailsChanged: save()
    onOpenArchivesChanged: save()
    onSplitRatioChanged: save()
    onSidebarWidthChanged: save()
    onPreviewWidthChanged: save()
    onKeepHistoryChanged: save()
    onHistoryChanged: save()
    onOpenOverridesChanged: save()
    onStyleDensityChanged: save()
    onStyleRadiusChanged: save()

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: saveTimer

        interval: 500
        repeat: false
        onTriggered: {
            const text = JSON.stringify(root.toObject())
            if (writer.running)
                writer.queued = text
            else
                writer.run([PaBin.path, "state-file", "write", root.statePath, text])
        }
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer

        property string queued: ""

        onFinished: {
            if (writer.queued.length > 0) {
                const text = writer.queued
                writer.queued = ""
                writer.run([PaBin.path, "state-file", "write", root.statePath, text])
            }
        }
    }
}
