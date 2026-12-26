pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property var profiles: []
    property bool checked: false
    property string lastError: ""
    property string lastAdded: ""
    property string partPath: ""
    property string partKind: ""
    property bool askSecond: false
    property string pickMode: "picture"

    readonly property bool installed: NetClients.clients.some(c => c.id === "xray" && c.installed)
    readonly property bool busy: tasks.busy

    function validName(name) {
        return /^[a-z0-9][a-z0-9-]{0,31}$/.test(String(name))
    }

    function validPath(path) {
        return /^\/[^\n\r\0]+$/.test(String(path))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "xray", "list"], "list")
    }

    function parseList(text) {
        profiles = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 4 && validName(p[0])).map(p => ({ name: p[0], active: p[1] === "active", host: p[2], port: Number(p[3]) || 0 }))
        checked = true
    }

    function errorText(line) {
        const code = String(line).replace(/^error\s*/, "").split(" ")[0]
        switch (code) {
        case "link":
            return UiState.tr("Ссылка повреждена или неполная.", "The link is broken or incomplete.")
        case "unsupported":
            return UiState.tr("Такой тип профиля пока не поддерживается: подходит VLESS поверх tcp, ws или grpc.", "This kind of profile is not supported yet: VLESS over tcp, ws or grpc works.")
        case "incomplete":
            return UiState.tr("В профиле не хватает данных, например ключа или имени сервера Reality.", "The profile lacks data, for example the Reality key or the server name.")
        case "noclient":
            return UiState.tr("В файле клиентов нет подходящей записи.", "No matching client was found in the client export.")
        case "url":
            return UiState.tr("Адрес подписки не подходит.", "The subscription address is not valid.")
        case "fetch":
            return UiState.tr("Не удалось скачать подписку: проверьте адрес и доступность порта.", "Could not download the subscription: check the address and that its port is reachable.")
        case "qr":
            return UiState.tr("На картинке не найден QR-код.", "No QR code was found in the picture.")
        case "noqr":
            return UiState.tr("Не установлена программа zbar (zbarimg).", "The zbar program (zbarimg) is not installed.")
        case "file":
            return UiState.tr("Не удалось прочитать файл.", "Could not read the file.")
        case "write":
            return UiState.tr("Не удалось сохранить профиль.", "Could not save the profile.")
        case "noxray":
            return UiState.tr("Xray не установлен.", "Xray is not installed.")
        case "nosystemd":
            return UiState.tr("Не найден systemd-run для запуска в фоне.", "systemd-run was not found to run it in the background.")
        case "start":
            return UiState.tr("Xray не запустился. Проверьте профиль.", "Xray did not start. Check the profile.")
        case "name":
            return UiState.tr("Профиль не найден.", "The profile was not found.")
        }
        return String(line)
    }

    function addLink(text) {
        const value = String(text).trim()
        if (value.length === 0 || value.length > 4000)
            return false
        lastError = ""
        lastAdded = ""
        tasks.enqueue([PaBin.path, "xray", "import-link"], "import", value)
        return true
    }

    function addDetected(kind, path) {
        if (!validPath(path))
            return false
        lastError = ""
        lastAdded = ""
        if (kind === "xray") {
            tasks.enqueue([PaBin.path, "xray", "import-file", String(path)], "import")
            return true
        }
        if (kind !== "panel-server" && kind !== "panel-clients")
            return false
        partPath = String(path)
        partKind = kind
        askSecond = true
        return true
    }

    function finishPanel(path) {
        const first = partPath
        askSecond = false
        partPath = ""
        partKind = ""
        if (!validPath(first) || !validPath(path))
            return false
        tasks.enqueue([PaBin.path, "xray", "import-panel", first, String(path)], "import")
        return true
    }

    function cancelSecond() {
        askSecond = false
        partPath = ""
        partKind = ""
    }

    function pickSecond() {
        if (picker.running)
            return
        pickMode = "second"
        picker.run([PaBin.path, "wallpaper-pick", Quickshell.env("HOME"), "*.conf *.json *.txt", UiState.tr("Экспорт из панели", "Panel export")])
    }

    function pickPicture() {
        if (picker.running)
            return
        pickMode = "picture"
        lastError = ""
        picker.run([PaBin.path, "wallpaper-pick", Quickshell.env("HOME"), "*.png *.jpg *.jpeg *.webp *.bmp *.gif", UiState.tr("Картинка с QR-кодом", "Picture with a QR code")])
    }

    function importPicture(path) {
        if (!validPath(path))
            return false
        lastError = ""
        lastAdded = ""
        tasks.enqueue([PaBin.path, "xray", "import-qr", String(path)], "import")
        return true
    }

    function toggle(name, on) {
        if (!validName(name))
            return false
        lastError = ""
        tasks.enqueue([PaBin.path, "xray", on ? "up" : "down", String(name)], "act")
        return true
    }

    function remove(name) {
        if (!validName(name))
            return false
        tasks.enqueue([PaBin.path, "xray", "remove", String(name)], "act")
        return true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            const line = text.split("\n").pop()
            if (tag === "list") {
                if (code === 0 || text.length === 0)
                    root.parseList(output)
            } else if (tag === "import") {
                if (code === 0 && /^ok /.test(line)) {
                    const names = line.replace(/^ok /, "").split(" ").filter(n => root.validName(n))
                    root.lastError = ""
                    root.lastAdded = names.join(", ")
                    if (root.installed)
                        names.forEach(n => tasks.enqueue([PaBin.path, "xray", "test", n], "test"))
                } else {
                    root.lastError = root.errorText(line)
                }
                root.refresh()
            } else if (tag === "test") {
                if (code !== 0)
                    root.lastError = UiState.tr("Xray не принял профиль: ", "Xray did not accept the profile: ") + line.replace(/^error config\s*/, "")
            } else if (tag === "act") {
                root.lastError = code !== 0 || /^error/i.test(line) ? root.errorText(line) : ""
                root.refresh()
            }
        }
    }

    ScriptRunner {
        id: picker

        onFinished: (code, output, errors) => {
            const chosen = String(output).replace(/\n+$/, "").split("\n").pop()
            if (code === 2) {
                root.lastError = UiState.tr("Файловый диалог не найден (zenity, kdialog или yad).", "No file dialog found (zenity, kdialog or yad).")
            } else if (code === 0 && chosen.length > 0) {
                if (root.pickMode === "second")
                    root.finishPanel(chosen)
                else
                    root.importPicture(chosen)
            } else if (root.pickMode === "second") {
                root.cancelSecond()
            }
        }
    }

    Timer {
        interval: 4000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
        }
    }
}
