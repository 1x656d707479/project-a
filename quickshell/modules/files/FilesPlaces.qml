pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property var places: []
    property var devices: []
    property var volumes: []
    property var accessStates: ({})
    property string home: ""
    readonly property string trashPath: {
        for (let i = 0; i < places.length; ++i) {
            if (places[i].key === "TRASH")
                return places[i].path
        }
        return ""
    }
    property bool active: false

    signal mountedAndOpen(string mountpoint)
    signal mountLost(string mountpoint)

    property var knownMounts: []
    property string deviceMessage: ""
    property bool deviceError: false
    property string deviceBusy: ""

    function refreshDevices() {
        if (!deviceLister.running)
            deviceLister.run([PaBin.path, "files-devices", "list"])
    }

    function namedRoot(path) {
        const roots = []
        if (trashPath.length > 0)
            roots.push({ path: trashPath, label: UiState.tr("Корзина", "Trash") })
        if (home.length > 1)
            roots.push({ path: home, label: UiState.tr("Домашняя папка", "Home") })
        for (let i = 0; i < devices.length; ++i) {
            const d = devices[i]
            if (d.mounted && d.mountpoint.length > 1)
                roots.push({ path: d.mountpoint, label: d.title })
        }
        let best = null
        for (let i = 0; i < roots.length; ++i) {
            const r = roots[i]
            if ((path === r.path || path.indexOf(r.path + "/") === 0) && (best === null || r.path.length > best.path.length))
                best = r
        }
        return best
    }

    function mountDevice(path, openAfter) {
        if (deviceAction.running)
            return
        deviceAction.openAfter = openAfter === true
        deviceMessage = ""
        deviceBusy = UiState.tr("Монтирование…", "Mounting…")
        deviceAction.run([PaBin.path, "files-devices", "mount", path])
    }

    function unmountDevice(path) {
        if (deviceAction.running)
            return
        deviceAction.openAfter = false
        deviceMessage = ""
        deviceBusy = UiState.tr("Отмонтирование…", "Unmounting…")
        deviceAction.run([PaBin.path, "files-devices", "unmount", path])
    }

    function describeFailure(text) {
        if (/NotAuthorized|Not authorized|Dismissed|dismissed/.test(text))
            return UiState.tr("Нет прав: авторизация отклонена или отменена", "Not allowed: authentication was refused or canceled")
        if (text.indexOf("error timeout") >= 0)
            return UiState.tr("Время ожидания истекло", "The operation timed out")
        if (text.indexOf("error no-udisksctl") >= 0)
            return UiState.tr("Не найден udisksctl (udisks2)", "udisksctl (udisks2) not found")
        if (/AlreadyMounted|already mounted/.test(text))
            return UiState.tr("Том уже смонтирован", "The volume is already mounted")
        if (/NotSupported|unknown filesystem|wrong fs type/.test(text))
            return UiState.tr("Файловая система не поддерживается или повреждена", "The file system is not supported or damaged")
        return text.split("\n").pop()
    }

    function placeTitle(key) {
        switch (key) {
        case "HOME": return UiState.tr("Домашняя папка", "Home")
        case "DESKTOP": return UiState.tr("Рабочий стол", "Desktop")
        case "DOCUMENTS": return UiState.tr("Документы", "Documents")
        case "DOWNLOAD": return UiState.tr("Загрузки", "Downloads")
        case "PICTURES": return UiState.tr("Изображения", "Pictures")
        case "MUSIC": return UiState.tr("Музыка", "Music")
        case "VIDEOS": return UiState.tr("Видео", "Videos")
        case "TRASH": return UiState.tr("Корзина", "Trash")
        default: return key
        }
    }

    function placeIcon(key) {
        switch (key) {
        case "HOME": return "user-home"
        case "DESKTOP": return "user-desktop"
        case "DOCUMENTS": return "folder-documents"
        case "DOWNLOAD": return "folder-download"
        case "PICTURES": return "folder-pictures"
        case "MUSIC": return "folder-music"
        case "VIDEOS": return "folder-videos"
        case "TRASH": return "user-trash"
        default: return "folder"
        }
    }

    function parsePlaces(text) {
        const list = []
        const rows = String(text).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const parts = rows[i].split("|||")
            if (parts.length !== 2 || parts[1].length === 0)
                continue
            if (parts[0] === "HOME")
                home = parts[1]
            list.push({ key: parts[0], title: placeTitle(parts[0]), icon: placeIcon(parts[0]), path: parts[1] })
        }
        list.push({ key: "ROOT", title: UiState.tr("Файловая система", "File system"), icon: "drive-harddisk", path: "/" })
        places = list
    }

    function parseDevices(text, failed) {
        const list = FilesDevices.parseVolumes(text)
        volumes = list
        deviceError = failed === true
        const mounts = []
        const allMounts = []
        for (let i = 0; i < list.length; ++i) {
            if (list[i].mounted)
                mounts.push(list[i].mountpoint)
            for (let j = 0; j < list[i].mounts.length; ++j)
                allMounts.push(list[i].mounts[j])
        }
        if (!failed && list.length > 0) {
            const gone = knownMounts.filter(m => allMounts.indexOf(m) < 0)
            knownMounts = allMounts
            for (let i = 0; i < gone.length; ++i)
                mountLost(gone[i])
        }
        if (mounts.length === 0)
            applyAccess({})
        else if (accessChecker.running)
            applyAccess(accessStates)
        else
            accessChecker.run([PaBin.path, "files-devices", "access"].concat(mounts))
    }

    function applyAccess(map) {
        accessStates = map
        devices = volumes.map(v => {
            const state = v.locked ? "locked" : (!v.mounted ? "unmounted" : (map[v.mountpoint] || "ok"))
            return Object.assign({}, v, { state: state })
        })
    }

    Component.onCompleted: {
        placesReader.run([PaBin.path, "files-places"])
        refreshDevices()
    }

    onActiveChanged: {
        if (active)
            refreshDevices()
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.active
        onTriggered: root.refreshDevices()
    }

    ScriptRunner {
        id: placesReader

        onFinished: (code, output, errors) => root.parsePlaces(code === 0 ? output : "")
    }

    ScriptRunner {
        id: deviceLister

        onFinished: (code, output, errors) => root.parseDevices(code === 0 ? output : "", code !== 0 || String(output).indexOf("error ") === 0)
    }

    ScriptRunner {
        id: accessChecker

        onFinished: (code, output, errors) => root.applyAccess(FilesDevices.accessMap(output))
    }

    ScriptRunner {
        id: deviceAction

        property bool openAfter: false

        onFinished: (code, output, errors) => {
            const text = String(output).trim()
            root.deviceBusy = ""
            root.deviceMessage = code === 0 ? "" : root.describeFailure(text)
            if (deviceAction.openAfter) {
                const m = code === 0 ? text.match(/^Mounted \S+ at (\/.*?)\.?\s*$/m) : text.match(/already mounted at `(\/.*)'\.?\s*$/m)
                if (m) {
                    root.deviceMessage = ""
                    root.mountedAndOpen(m[1])
                }
            }
            deviceAction.openAfter = false
            root.refreshDevices()
        }
    }
}
