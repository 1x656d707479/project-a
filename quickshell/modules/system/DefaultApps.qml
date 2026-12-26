pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property var categories: [
        { id: "browser", icon: "󰖟", ru: "Браузер", en: "Web browser", hintRu: "ссылки http и https, страницы HTML", hintEn: "http and https links, HTML pages", mimes: ["x-scheme-handler/http", "x-scheme-handler/https", "text/html", "application/xhtml+xml"] },
        { id: "mail", icon: "󰇮", ru: "Почта", en: "Email", hintRu: "ссылки mailto", hintEn: "mailto links", mimes: ["x-scheme-handler/mailto"] },
        { id: "folders", icon: "󰉋", ru: "Папки", en: "Folders", hintRu: "открытие папок", hintEn: "opening folders", mimes: ["inode/directory"] },
        { id: "text", icon: "󰈙", ru: "Текст", en: "Text", hintRu: "обычный текст и Markdown", hintEn: "plain text and Markdown", mimes: ["text/plain", "text/markdown"] },
        { id: "pdf", icon: "󰈦", ru: "PDF", en: "PDF", hintRu: "документы PDF", hintEn: "PDF documents", mimes: ["application/pdf"] },
        { id: "images", icon: "󰋩", ru: "Изображения", en: "Images", hintRu: "PNG, JPEG, WebP, GIF, SVG, BMP", hintEn: "PNG, JPEG, WebP, GIF, SVG, BMP", mimes: ["image/png", "image/jpeg", "image/webp", "image/gif", "image/svg+xml", "image/bmp"] },
        { id: "video", icon: "󰕧", ru: "Видео", en: "Video", hintRu: "MP4, MKV, WebM, MOV, AVI", hintEn: "MP4, MKV, WebM, MOV, AVI", mimes: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo"] },
        { id: "audio", icon: "󰎆", ru: "Музыка", en: "Music", hintRu: "MP3, FLAC, OGG, WAV, M4A", hintEn: "MP3, FLAC, OGG, WAV, M4A", mimes: ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-wav", "audio/mp4"] },
        { id: "archives", icon: "󰗄", ru: "Архивы", en: "Archives", hintRu: "ZIP, TAR, GZ, 7Z, RAR", hintEn: "ZIP, TAR, GZ, 7Z, RAR", mimes: ["application/zip", "application/x-tar", "application/gzip", "application/x-7z-compressed", "application/vnd.rar", "application/x-compressed-tar"] }
    ]

    property var info: ({})
    property var found: []
    property string query: ""
    property bool loaded: false
    property bool busy: false
    property string notice: ""
    property string lastError: ""


    function validMime(m) {
        return /^[A-Za-z0-9.+-]+\/[A-Za-z0-9.+_-]+$/.test(String(m))
    }

    function validId(i) {
        return /^[A-Za-z0-9._+-]+\.desktop$/.test(String(i))
    }

    function category(id) {
        return categories.find(c => c.id === id) || null
    }

    function primary(cat) {
        return cat.mimes[0]
    }

    function parseOverview(text) {
        const out = {}
        let current = null
        String(text).split("\n").forEach(line => {
            const p = line.split("|")
            if (p[0] === "type" && validMime(p[1])) {
                current = { mime: p[1], defaultId: "", defaultName: "", apps: [] }
                out[p[1]] = current
            } else if (p[0] === "default" && current && p.length >= 3 && validId(p[1])) {
                current.defaultId = p[1]
                current.defaultName = p.slice(2).join("|")
            } else if (p[0] === "app" && current && validId(p[1])) {
                current.apps.push({ id: p[1], name: p.slice(2).join("|") || p[1] })
            }
        })
        return out
    }

    function refresh() {
        const mimes = categories.map(c => primary(c))
        tasks.enqueue([PaBin.path, "files-apps", "overview"].concat(mimes), "overview")
    }

    function entry(cat) {
        return info[primary(cat)] || { mime: primary(cat), defaultId: "", defaultName: "", apps: [] }
    }

    function labelOf(app, apps) {
        return apps.filter(a => a.name === app.name).length > 1 ? app.name + " (" + app.id.replace(/\.desktop$/, "") + ")" : app.name
    }

    function labels(entryData) {
        return entryData.apps.map(a => labelOf(a, entryData.apps))
    }

    function appByLabel(entryData, label) {
        return entryData.apps.find(a => labelOf(a, entryData.apps) === label) || null
    }

    function currentLabel(entryData) {
        const hit = entryData.apps.find(a => a.id === entryData.defaultId)
        return hit ? labelOf(hit, entryData.apps) : (entryData.defaultName || "")
    }

    function setCategory(catId, appId) {
        const cat = category(catId)
        if (!cat || !validId(appId))
            return false
        tasks.enqueue([PaBin.path, "files-apps", "setmany", appId].concat(cat.mimes), "set")
        return true
    }

    function setMime(mime, appId) {
        if (!validMime(mime) || !validId(appId))
            return false
        tasks.enqueue([PaBin.path, "files-apps", "setmany", appId, mime], "set")
        return true
    }

    function search(text) {
        query = String(text).trim()
        if (query.length === 0) {
            found = []
            return false
        }
        if (query.length > 60)
            return false
        tasks.enqueue([PaBin.path, "files-apps", "lookup", query], "lookup")
        return true
    }

    function parseLookup(text) {
        const mimes = String(text).split("\n").filter(l => l.indexOf("mime|") === 0).map(l => l.substring(5)).filter(validMime)
        if (mimes.length === 0) {
            found = []
            notice = UiState.tr("Ничего не найдено: введите расширение (.pdf), тип (image/png) или протокол (mailto).", "Nothing found: type an extension (.pdf), a type (image/png) or a protocol (mailto).")
            return
        }
        notice = ""
        tasks.enqueue([PaBin.path, "files-apps", "overview"].concat(mimes), "foundInfo")
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            if (tag === "overview" && code === 0) {
                root.info = root.parseOverview(output)
                root.loaded = true
            } else if (tag === "lookup") {
                if (code === 0)
                    root.parseLookup(output)
                else {
                    root.found = []
                    root.notice = UiState.tr("Не удалось разобрать запрос.", "Cannot read the query.")
                }
            } else if (tag === "foundInfo" && code === 0) {
                const data = root.parseOverview(output)
                root.found = Object.keys(data).map(k => data[k])
            } else if (tag === "set") {
                const last = String(output).trim().split("\n").pop()
                root.lastError = code !== 0 || /^error/i.test(last) ? last : ""
                root.refresh()
                if (root.query.length > 0)
                    root.search(root.query)
            }
        }
    }
}
