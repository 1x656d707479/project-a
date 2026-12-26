pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "UiState.qml"

Singleton {
    id: root

    property var entries: []
    property int nextId: 1
    property int maxEntries: 5000
    property int maxTextLength: 1000000
    property int maxTextTotal: 20000000
    property real maxImageTotal: 1073741824
    property bool ready: false
    property string pendingCopyText: ""

    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")
    readonly property string dataDir: dataHome + "/quickshell-clipboard"
    readonly property string imageDir: dataDir + "/images"
    readonly property string historyPath: dataDir + "/history.json"
    readonly property string legacyPath: Quickshell.statePath("clipboard-history.json")

    readonly property int count: entries.length
    readonly property int pinnedCount: entries.filter(entry => entry && entry.pinned).length
    readonly property int imageCount: entries.filter(entry => entry && entry.type === "image").length

    readonly property var displayEntries: {
        const list = entries.slice()
        list.sort((a, b) => {
            if (!!a.pinned !== !!b.pinned)
                return a.pinned ? -1 : 1
            return (Number(b.createdAt) || 0) - (Number(a.createdAt) || 0)
        })
        return list
    }

    function pad2(n) {
        return n < 10 ? "0" + n : String(n)
    }

    function formatTime(ms) {
        const d = new Date(Number(ms) || 0)
        let out = pad2(d.getDate()) + "." + pad2(d.getMonth() + 1)
        if (d.getFullYear() !== new Date().getFullYear())
            out += "." + d.getFullYear()
        return out + " " + pad2(d.getHours()) + ":" + pad2(d.getMinutes())
    }

    function formatSize(bytes) {
        const b = Number(bytes) || 0
        if (b >= 1048576)
            return (b / 1048576).toFixed(1) + UiState.tr(" МБ", " MB")
        return Math.max(1, Math.round(b / 1024)) + UiState.tr(" КБ", " KB")
    }

    function utf8Decode(bytes) {
        let result = ""

        for (let i = 0; i < bytes.length; ++i) {
            const first = bytes[i]
            let code = 0
            let needed = 0

            if (first < 0x80) {
                code = first
            } else if ((first & 0xe0) === 0xc0) {
                code = first & 0x1f
                needed = 1
            } else if ((first & 0xf0) === 0xe0) {
                code = first & 0x0f
                needed = 2
            } else if ((first & 0xf8) === 0xf0) {
                code = first & 0x07
                needed = 3
            } else {
                result += "�"
                continue
            }

            if (needed > 0) {
                if (i + needed >= bytes.length) {
                    result += "�"
                    break
                }

                let valid = true
                for (let j = 1; j <= needed; ++j) {
                    const next = bytes[i + j]
                    if ((next & 0xc0) !== 0x80) {
                        valid = false
                        break
                    }
                    code = (code << 6) | (next & 0x3f)
                }

                if (!valid || code > 0x10ffff || (code >= 0xd800 && code <= 0xdfff)) {
                    result += "�"
                    continue
                }

                i += needed
            }

            if (code <= 0xffff) {
                result += String.fromCharCode(code)
            } else {
                code -= 0x10000
                result += String.fromCharCode(
                    0xd800 + (code >> 10),
                    0xdc00 + (code & 0x3ff)
                )
            }
        }

        return result
    }

    function decodeBase64(value) {
        const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        const bytes = []
        let buffer = 0
        let bits = 0

        const input = String(value || "").replace(/[\r\n\t ]/g, "")
        for (let i = 0; i < input.length; ++i) {
            const ch = input[i]
            if (ch === "=")
                break

            const index = alphabet.indexOf(ch)
            if (index < 0)
                continue

            buffer = (buffer << 6) | index
            bits += 6

            if (bits >= 8) {
                bits -= 8
                bytes.push((buffer >> bits) & 0xff)
            }
        }

        return root.utf8Decode(bytes)
    }

    function sanitizeEntry(entry) {
        if (!entry)
            return null

        const isImage = entry.type === "image"
        if (isImage) {
            if (typeof entry.image !== "string" || entry.image.length === 0)
                return null
        } else if (typeof entry.text !== "string" || entry.text.length === 0) {
            return null
        }

        const createdAt = Number(entry.createdAt) || Date.now()
        const id = Number(entry.id) || root.nextId++

        return {
            id: id,
            type: isImage ? "image" : "text",
            text: isImage ? "" : entry.text,
            image: isImage ? entry.image : "",
            size: Number(entry.size) || 0,
            createdAt: createdAt,
            pinned: !!entry.pinned
        }
    }

    function finishLoad(raw, fromLegacy) {
        let loaded = []
        let corrupt = false

        if (raw && raw.length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (Array.isArray(parsed))
                    loaded = parsed.map(root.sanitizeEntry).filter(entry => entry !== null)
                else
                    corrupt = true
            } catch (error) {
                console.warn("Clipboard history JSON is invalid:", error)
                corrupt = true
            }
        }

        if (corrupt && !fromLegacy)
            Quickshell.execDetached(["cp", "-f", root.historyPath, root.historyPath + ".corrupt." + Date.now()])

        if (!corrupt && !fromLegacy && loaded.length > 0) {
            Quickshell.execDetached(["cp", "-f", root.historyPath, root.historyPath + ".bak"])
            Quickshell.execDetached(["rm", "-f", "--", root.legacyPath])
        }

        root.entries = loaded

        let maximumId = 0
        for (const entry of root.entries)
            maximumId = Math.max(maximumId, Number(entry.id) || 0)
        root.nextId = maximumId + 1
        root.ready = true

        if (fromLegacy || raw === undefined || raw === null || raw.length === 0)
            root.saveHistory()

        clipboardWatch.running = true
        imageWatch.running = true
    }

    function dropBackup() {
        Quickshell.execDetached(["rm", "-f", "--", root.historyPath + ".bak"])
    }

    function saveHistory() {
        if (!root.ready)
            return
        historyFile.setText(JSON.stringify(root.entries))
    }

    function discard(entry) {
        if (!entry || entry.type !== "image")
            return
        const path = String(entry.image || "")
        if (path.indexOf(root.imageDir + "/") === 0 && path.indexOf("..") < 0)
            Quickshell.execDetached(["rm", "-f", "--", path])
    }

    function trimHistory() {
        const sizeOf = entry => entry.type === "image" ? entry.size : entry.text.length
        let room = root.maxEntries
        const left = { text: root.maxTextTotal, image: root.maxImageTotal }

        const full = { text: false, image: false }

        for (const entry of root.entries) {
            if (entry.pinned)
                room--
        }

        const next = root.entries.filter((entry, index) => {
            if (entry.pinned)
                return true
            const size = sizeOf(entry)
            if (room > 0 && (index === 0 || (!full[entry.type] && size <= left[entry.type]))) {
                room--
                left[entry.type] -= size
                return true
            }
            full[entry.type] = true
            root.discard(entry)
            return false
        })

        if (next.length !== root.entries.length)
            root.entries = next
    }

    function pushEntry(fields, isSame) {
        let preservedPinned = false
        const next = []

        for (const entry of root.entries) {
            if (isSame(entry)) {
                preservedPinned = preservedPinned || !!entry.pinned
                continue
            }
            next.push(entry)
        }

        next.unshift({
            id: root.nextId++,
            type: fields.type,
            text: fields.text,
            image: fields.image,
            size: fields.size,
            createdAt: Date.now(),
            pinned: preservedPinned
        })

        root.entries = next
        root.trimHistory()
        root.saveHistory()
    }

    function addEntry(text) {
        if (!root.ready)
            return

        const value = String(text === undefined || text === null ? "" : text)
        if (value.length === 0 || value.length > root.maxTextLength)
            return

        root.pushEntry(
            { type: "text", text: value, image: "", size: 0 },
            entry => entry.type !== "image" && entry.text === value
        )
    }

    function addImageEntry(path, size) {
        if (!root.ready)
            return

        const file = String(path || "")
        if (file.length === 0)
            return

        root.pushEntry(
            { type: "image", text: "", image: file, size: Number(size) || 0 },
            entry => entry.type === "image" && entry.image === file
        )
    }

    function removeEntry(id) {
        const target = root.entries.find(entry => entry.id === id)
        if (!target)
            return

        root.discard(target)
        root.entries = root.entries.filter(entry => entry.id !== id)
        root.dropBackup()
        root.saveHistory()
    }

    function forgetSince(startMs) {
        const gone = root.entries.filter(entry => !entry.pinned && Number(entry.createdAt) >= startMs)
        if (gone.length === 0)
            return 0
        for (const entry of gone)
            root.discard(entry)
        root.entries = root.entries.filter(entry => gone.indexOf(entry) < 0)
        root.dropBackup()
        root.saveHistory()
        return gone.length
    }

    IpcHandler {
        target: "clipboard"

        function forgetSince(startMs: string): string {
            const from = Number(startMs)
            if (!isFinite(from) || from <= 0)
                return "0"
            return String(root.forgetSince(from))
        }
    }

    function togglePinned(id) {
        const next = root.entries.slice()
        for (let i = 0; i < next.length; ++i) {
            if (next[i].id === id) {
                next[i] = Object.assign({}, next[i], { pinned: !next[i].pinned })
                root.entries = next
                root.saveHistory()
                return
            }
        }
    }

    function clearHistory() {
        for (const entry of root.entries) {
            if (!entry.pinned)
                root.discard(entry)
        }
        root.entries = root.entries.filter(entry => entry.pinned)
        root.dropBackup()
        root.saveHistory()
    }

    function copyEntry(entry) {
        if (!entry)
            return

        if (entry.type === "image") {
            Quickshell.execDetached([PaBin.path, "clipboard", "copy-image", String(entry.image)])
            return
        }

        root.pendingCopyText = String(entry.text === undefined || entry.text === null ? "" : entry.text)
        if (root.pendingCopyText.length === 0)
            return

        Quickshell.clipboardText = root.pendingCopyText
    }

    function handleClipboardUpdate(encoded) {
        const text = root.decodeBase64(encoded)
        if (text.length > 0)
            root.addEntry(text)
    }

    function handleImageUpdate(line) {
        const sep = line.lastIndexOf("\t")
        if (sep <= 0)
            return
        root.addImageEntry(line.substring(0, sep), line.substring(sep + 1))
    }

    Process {
        id: initDirs
        command: [PaBin.path, "clipboard", "init", root.dataDir, root.imageDir]
        onExited: historyFile.path = root.historyPath
    }

    FileView {
        id: historyFile
        blockLoading: false
        atomicWrites: true

        onLoaded: root.finishLoad(historyFile.text(), false)
        onLoadFailed: legacyFile.path = root.legacyPath
    }

    FileView {
        id: legacyFile
        blockLoading: false
        atomicWrites: false

        onLoaded: root.finishLoad(legacyFile.text(), true)
        onLoadFailed: root.finishLoad("", false)
    }

    Process {
        id: clipboardWatch
        command: [
            "setpriv", "--pdeathsig", "TERM", "--",
            "wl-paste", "--no-newline", "--type", "text", "--watch",
            PaBin.path, "clipboard", "text-watch"
        ]
        running: false

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (encoded) => root.handleClipboardUpdate(encoded)
        }

        onExited: restartTimer.restart()
    }

    Process {
        id: imageWatch
        command: [
            "setpriv", "--pdeathsig", "TERM", "--",
            "wl-paste", "--type", "image", "--watch",
            PaBin.path, "clipboard", "image-watch", root.imageDir
        ]
        running: false

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => root.handleImageUpdate(line)
        }

        onExited: restartTimer.restart()
    }

    Timer {
        id: restartTimer
        interval: 3000
        onTriggered: {
            if (!root.ready)
                return
            if (!clipboardWatch.running)
                clipboardWatch.running = true
            if (!imageWatch.running)
                imageWatch.running = true
        }
    }

    Component.onCompleted: initDirs.running = true
}
