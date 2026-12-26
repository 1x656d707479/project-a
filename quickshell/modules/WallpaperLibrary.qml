pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    property var entries: []
    property var names: ({})
    property var fileNames: []
    property var thumbNames: ({})
    property var thumbQueue: []
    property var thumbFailed: ({})
    property string thumbWorking: ""
    property string pendingSource: ""
    property bool ready: false
    property string error: ""
    property string detail: ""
    property int revision: 0

    readonly property string dir: Quickshell.dataPath("wallpapers")
    readonly property string indexPath: dir + "/index.json"
    readonly property bool busy: importer.running || remover.running

    signal imported(var entry, bool created)
    signal removed(string id)
    signal failed(string reason, string detail)

    function fileUrl(path) {
        return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
    }

    function entryById(id) {
        for (let i = 0; i < entries.length; ++i) {
            if (entries[i].id === id)
                return entries[i]
        }
        return null
    }

    function entryByPath(path) {
        for (let i = 0; i < entries.length; ++i) {
            if (entries[i].path === path)
                return entries[i]
        }
        return null
    }

    function isManaged(path) {
        return String(path).indexOf(dir + "/files/") === 0
    }

    function rebuild() {
        const list = []
        for (let i = 0; i < fileNames.length; ++i) {
            const file = fileNames[i]
            const dot = file.indexOf(".")
            if (dot !== 16)
                continue
            const id = file.substring(0, 16)
            const path = dir + "/files/" + file
            const type = WallpaperTypes.detect(path)
            if (type.length === 0)
                continue
            const meta = names[id] || {}
            const thumb = thumbNames[id] ? fileUrl(dir + "/thumbs/" + thumbNames[id]) : ""
            list.push({
                id: id,
                file: file,
                path: path,
                name: meta.name || file,
                type: type,
                added: meta.added || 0,
                thumb: thumb
            })
        }
        list.sort((a, b) => b.added - a.added || a.name.localeCompare(b.name))
        entries = list
        revision += 1
        queueThumbs()
    }

    function queueThumbs() {
        const queue = []
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i]
            if (e.thumb.length === 0 && !thumbFailed[e.id] && e.id !== thumbWorking)
                queue.push(e.id)
        }
        thumbQueue = queue
        nextThumb()
    }

    function nextThumb() {
        if (thumbs.running || thumbQueue.length === 0)
            return
        const id = thumbQueue[0]
        thumbQueue = thumbQueue.slice(1)
        const e = entryById(id)
        if (!e)
            return nextThumb()
        thumbWorking = id
        thumbs.run([
            PaBin.path, "wallpaper-sample",
            "preview", e.path, dir + "/thumbs/" + id + ".jpg", "1", "420"
        ])
    }

    function reload() {
        indexReader.run([PaBin.path, "wallpaper-state", "read", indexPath])
    }

    function persistIndex() {
        const map = {}
        for (const id in names)
            map[id] = names[id]
        const text = JSON.stringify({ version: 1, items: map })
        if (indexWriter.running) {
            indexWriter.queuedText = text
            return
        }
        indexWriter.run([PaBin.path, "wallpaper-state", "write", indexPath, text])
    }

    function importFile(path) {
        const clean = WallpaperTypes.normalize(path)
        if (importer.running) {
            error = describe("busy")
            return false
        }
        error = ""
        detail = ""
        pendingSource = clean
        return importer.run([PaBin.path, "wallpaper-library", "import", dir, clean])
    }

    function remove(id) {
        if (remover.running || !/^[0-9a-f]{16}$/.test(id))
            return false
        return remover.run([PaBin.path, "wallpaper-library", "delete", dir, id])
    }

    function describe(reason) {
        switch (reason) {
        case "busy": return "Импорт уже выполняется"
        case "missing": return "Файл не найден"
        case "unreadable": return "Нет доступа к файлу"
        case "unsupported": return "Неподдерживаемый формат файла"
        case "no-hash": return "Не найден sha256sum"
        case "hash": return "Не удалось вычислить контрольную сумму файла"
        case "storage": return "Не удалось создать каталог библиотеки"
        case "copy": return "Не удалось скопировать файл в библиотеку"
        default: return "Ошибка библиотеки: " + reason
        }
    }

    function parseTagged(text) {
        const out = { status: "", id: "", path: "", reason: "", detail: "" }
        const rows = String(text).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i].trim()
            if (row.indexOf("added ") === 0 || row.indexOf("exists ") === 0 || row.indexOf("deleted ") === 0) {
                const parts = row.split(" ")
                out.status = parts[0]
                out.id = parts[1] || ""
                out.path = parts.slice(2).join(" ")
            } else if (row.indexOf("error ") === 0) {
                out.reason = row.substring(6)
            } else if (row.indexOf("detail ") === 0) {
                out.detail = row.substring(7)
            }
        }
        return out
    }

    Component.onCompleted: reload()

    ScriptRunner {
        id: indexReader

        onFinished: (code, output, errors) => {
            let items = {}
            try {
                const data = JSON.parse(String(output).trim())
                if (data && typeof data.items === "object" && data.items !== null)
                    items = data.items
            } catch (e) {
                items = {}
            }
            root.names = items
            scanner.run([PaBin.path, "wallpaper-library", "scan", root.dir])
        }
    }

    ScriptRunner {
        id: scanner

        onFinished: (code, output, errors) => {
            const files = []
            const thumbMap = {}
            const rows = String(output).split("\n")
            for (let i = 0; i < rows.length; ++i) {
                const row = rows[i]
                if (row.indexOf("F ") === 0)
                    files.push(row.substring(2).trim())
                else if (row.indexOf("T ") === 0) {
                    const t = row.substring(2).trim()
                    thumbMap[t.substring(0, 16)] = t
                }
            }
            root.fileNames = files
            root.thumbNames = thumbMap
            root.ready = true
            root.rebuild()
        }
    }

    ScriptRunner {
        id: indexWriter

        property string queuedText: ""

        onFinished: {
            if (indexWriter.queuedText.length > 0) {
                const text = indexWriter.queuedText
                indexWriter.queuedText = ""
                indexWriter.run([PaBin.path, "wallpaper-state", "write", root.indexPath, text])
            }
        }
    }

    ScriptRunner {
        id: importer

        onFinished: (code, output, errors) => {
            const r = root.parseTagged(output)
            if (code === 0 && (r.status === "added" || r.status === "exists") && /^[0-9a-f]{16}$/.test(r.id)) {
                const created = r.status === "added"
                const file = r.path.substring(r.path.lastIndexOf("/") + 1)
                if (root.fileNames.indexOf(file) < 0)
                    root.fileNames = root.fileNames.concat([file])
                const next = Object.assign({}, root.names)
                if (!next[r.id]) {
                    const src = root.pendingSource
                    next[r.id] = { name: src.substring(src.lastIndexOf("/") + 1), added: Date.now() }
                    root.names = next
                    root.persistIndex()
                }
                root.rebuild()
                const entry = root.entryById(r.id)
                if (entry)
                    root.imported(entry, created)
            } else {
                const reason = r.reason.length > 0 ? r.reason : "import-" + code
                const info = r.detail.length > 0 ? r.detail : String(errors).trim().split("\n").pop().substring(0, 200)
                root.error = root.describe(reason)
                root.detail = "op=import file=" + root.pendingSource + " exit=" + code + " reason=" + reason + " detail=" + info
                console.warn("[wallpaper-library] " + root.detail)
                root.failed(reason, info)
            }
        }
    }

    ScriptRunner {
        id: remover

        onFinished: (code, output, errors) => {
            const r = root.parseTagged(output)
            if (code === 0 && r.status === "deleted") {
                root.fileNames = root.fileNames.filter(f => f.substring(0, 16) !== r.id)
                const nextThumbs = Object.assign({}, root.thumbNames)
                delete nextThumbs[r.id]
                root.thumbNames = nextThumbs
                const nextNames = Object.assign({}, root.names)
                delete nextNames[r.id]
                root.names = nextNames
                root.persistIndex()
                root.rebuild()
                root.removed(r.id)
            } else {
                root.error = "Не удалось удалить обои из библиотеки"
                root.detail = "op=delete exit=" + code + " reason=" + r.reason + " stderr=" + String(errors).trim().substring(0, 200)
                console.warn("[wallpaper-library] " + root.detail)
                root.failed(r.reason.length > 0 ? r.reason : "delete-" + code, "")
            }
        }
    }

    ScriptRunner {
        id: thumbs

        onFinished: (code, output, errors) => {
            const id = root.thumbWorking
            root.thumbWorking = ""
            if (code === 0) {
                const next = Object.assign({}, root.thumbNames)
                next[id] = id + ".jpg"
                root.thumbNames = next
            } else {
                const failedMap = Object.assign({}, root.thumbFailed)
                failedMap[id] = true
                root.thumbFailed = failedMap
            }
            root.rebuild()
        }
    }
}
