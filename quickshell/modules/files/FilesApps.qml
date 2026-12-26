pragma Singleton
import Quickshell
import QtQuick
import "../"
import "FilesState.qml"

Item {
    id: root

    readonly property var commonTypes: [
        { mime: "text/plain", ru: "Текст", en: "Plain text" },
        { mime: "text/markdown", ru: "Markdown", en: "Markdown" },
        { mime: "application/pdf", ru: "PDF", en: "PDF" },
        { mime: "image/png", ru: "Изображение PNG", en: "PNG image" },
        { mime: "image/jpeg", ru: "Изображение JPEG", en: "JPEG image" },
        { mime: "image/webp", ru: "Изображение WebP", en: "WebP image" },
        { mime: "image/gif", ru: "Изображение GIF", en: "GIF image" },
        { mime: "image/svg+xml", ru: "Изображение SVG", en: "SVG image" },
        { mime: "video/mp4", ru: "Видео MP4", en: "MP4 video" },
        { mime: "video/x-matroska", ru: "Видео MKV", en: "MKV video" },
        { mime: "video/webm", ru: "Видео WebM", en: "WebM video" },
        { mime: "audio/mpeg", ru: "Аудио MP3", en: "MP3 audio" },
        { mime: "audio/flac", ru: "Аудио FLAC", en: "FLAC audio" },
        { mime: "application/zip", ru: "Архив ZIP", en: "ZIP archive" },
        { mime: "text/html", ru: "HTML", en: "HTML" },
        { mime: "application/json", ru: "JSON", en: "JSON" }
    ]

    property var extraTypes: []
    property string selectedMime: ""
    property string systemId: ""
    property string systemName: ""
    property var candidates: []
    property string notice: ""
    property var allApps: []
    property bool loading: false
    property string terminal: ""
    property bool terminalChecked: false
    property var registration: ({ known: false, installed: false, active: false, current: "", previous: "", dbus: "", tools: ({}) })
    property string registrationNotice: ""

    readonly property var allIds: allApps.map(a => a.id)
    readonly property var allLabels: {
        const map = ({})
        for (let i = 0; i < allApps.length; ++i)
            map[allApps[i].id] = allApps[i].name
        return map
    }
    readonly property var allTypes: commonTypes.concat(extraTypes.map(m => ({ mime: m, ru: m, en: m })))

    function validMime(value) {
        return /^[A-Za-z0-9.+-]+\/[A-Za-z0-9.+_-]+$/.test(String(value))
    }

    function validId(value) {
        return /^[A-Za-z0-9._+-]+\.desktop$/.test(String(value))
    }

    function parseApps(text) {
        const list = []
        const rows = String(text).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const p = rows[i].split("|")
            if (p[0] === "app" && validId(p[1]))
                list.push({ id: p[1], name: p.slice(2).join("|") || p[1] })
        }
        return list
    }

    function loadAll() {
        allJob.submit([PaBin.path, "files-apps", "all"], (code, text) => {
            allApps = code === 0 ? parseApps(text) : []
        })
    }

    function parseMime(text) {
        const rows = String(text).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].indexOf("mime|") === 0 && validMime(rows[i].substring(5)))
                return rows[i].substring(5)
        }
        return ""
    }

    function typeTitle(mime) {
        const found = commonTypes.find(t => t.mime === mime)
        return found ? UiState.tr(found.ru, found.en) + " · " + mime : mime
    }

    function select(mime) {
        if (!validMime(mime))
            return
        selectedMime = mime
        notice = ""
        loading = true
        systemId = ""
        systemName = ""
        candidates = []
        defaultJob.submit([PaBin.path, "files-apps", "default", mime], (code, text) => {
            const found = parseApps(text)
            systemId = found.length > 0 ? found[0].id : ""
            systemName = found.length > 0 ? found[0].name : ""
        })
        appsJob.submit([PaBin.path, "files-apps", "apps", mime], (code, text) => {
            candidates = parseApps(text)
            loading = false
        })
    }

    function addType(mime) {
        const clean = String(mime).trim().toLowerCase()
        if (!validMime(clean)) {
            notice = UiState.tr("Неверный MIME-тип (пример: image/png)", "Invalid MIME type (example: image/png)")
            return false
        }
        if (!allTypes.some(t => t.mime === clean))
            extraTypes = extraTypes.concat([clean])
        select(clean)
        return true
    }

    function useHere(mime, id) {
        if (!validMime(mime) || !validId(id))
            return
        FilesState.setOverride(mime, id)
        notice = UiState.tr("Назначено в файловом менеджере", "Assigned in the file manager")
    }

    function resetHere(mime) {
        FilesState.clearOverride(mime)
        notice = UiState.tr("Возвращено системное значение", "System default restored")
    }

    function useSystem(mime, id) {
        if (!validMime(mime) || !validId(id))
            return
        setJob.submit([PaBin.path, "files-apps", "setdefault", mime, id], (code, text) => {
            notice = code === 0
                ? UiState.tr("Системное приложение изменено (xdg-mime)", "System default changed (xdg-mime)")
                : UiState.tr("Не удалось изменить системное приложение", "Could not change the system default")
            select(mime)
        })
    }

    function effectiveName(mime) {
        const id = FilesState.openOverrides[mime]
        if (!id)
            return systemName
        const found = candidates.find(c => c.id === id) || allApps.find(c => c.id === id)
        return found ? found.name : id
    }

    function lookup(path, callback) {
        mimeJob.submit([PaBin.path, "files-apps", "mime", path], (code, text) => {
            const mime = code === 0 ? parseMime(text) : ""
            if (mime.length === 0) {
                callback("", [])
                return
            }
            appsJob.submit([PaBin.path, "files-apps", "apps", mime], (c, t) => callback(mime, parseApps(t)))
        })
    }

    function launch(id, path) {
        if (!validId(id)) {
            plain(path)
            return
        }
        Quickshell.execDetached(["gtk-launch", id, FilesPaths.pathToUrl(path)])
    }

    function plain(path) {
        Quickshell.execDetached(["xdg-open", path])
    }

    function open(path) {
        if (Object.keys(FilesState.openOverrides).length === 0) {
            plain(path)
            return
        }
        mimeJob.submit([PaBin.path, "files-apps", "mime", path], (code, text) => {
            const mime = code === 0 ? parseMime(text) : ""
            const id = mime.length > 0 ? FilesState.openOverrides[mime] : undefined
            if (id)
                launch(id, path)
            else
                plain(path)
        })
    }

    function openTerminal(directory, onError) {
        const start = () => {
            if (terminal.length === 0) {
                onError(UiState.tr("Терминал не найден (проверьте переменную TERMINAL)", "No terminal found (check the TERMINAL variable)"))
                return
            }
            Quickshell.execDetached({ command: [terminal], workingDirectory: directory })
        }
        if (terminalChecked) {
            start()
            return
        }
        terminalJob.submit([PaBin.path, "detect-terminal"], (code, text) => {
            const value = String(text).trim()
            terminal = code === 0 && value.indexOf("error") !== 0 ? value : ""
            terminalChecked = true
            start()
        })
    }

    function refreshRegistration() {
        regJob.submit([PaBin.path, "files-register", "status"], (code, text) => {
            const info = { known: code === 0, installed: false, active: false, current: "", previous: "", dbus: "", tools: ({}) }
            const rows = String(text).split("\n")
            for (let i = 0; i < rows.length; ++i) {
                const p = rows[i].split("|")
                if (p[0] === "desktop")
                    info.installed = p[1] === "yes"
                else if (p[0] === "default")
                    info.current = p[1] === "none" ? "" : p[1]
                else if (p[0] === "previous")
                    info.previous = p[1] === "none" ? "" : p[1]
                else if (p[0] === "active")
                    info.active = p[1] === "yes"
                else if (p[0] === "dbus")
                    info.dbus = p[1] === "none" ? "" : p[1]
                else if (p[0] === "tool")
                    info.tools[p[1]] = p[2] === "yes"
            }
            registration = info
        })
    }

    function installRegistration() {
        regJob.submit([PaBin.path, "files-register", "install", PaBin.path, Quickshell.shellDir], (code, text) => {
            registrationNotice = code === 0
                ? UiState.tr("Project A назначен обработчиком каталогов", "Project A is now the handler for folders")
                : UiState.tr("Не удалось назначить: ", "Could not assign: ") + String(text).trim().split("\n").pop()
            refreshRegistration()
        })
    }

    function removeRegistration() {
        regJob.submit([PaBin.path, "files-register", "uninstall"], (code, text) => {
            registrationNotice = code === 0
                ? UiState.tr("Прежний обработчик каталогов восстановлен", "The previous folder handler is restored")
                : UiState.tr("Не удалось восстановить: ", "Could not restore: ") + String(text).trim().split("\n").pop()
            refreshRegistration()
        })
    }

    component Job: ScriptRunner {
        property var callback: null
        property var queued: null

        function submit(argv, cb) {
            if (running) {
                queued = { argv: argv, cb: cb }
                return
            }
            callback = cb
            run(argv)
        }

        onFinished: (code, output, errors) => {
            const cb = callback
            callback = null
            if (cb)
                cb(code, String(output))
            if (queued) {
                const next = queued
                queued = null
                submit(next.argv, next.cb)
            }
        }
    }

    Job { id: mimeJob }
    Job { id: defaultJob }
    Job { id: appsJob }
    Job { id: allJob }
    Job { id: setJob }
    Job { id: regJob }
    Job { id: terminalJob }
}
