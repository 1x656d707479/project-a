pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property var profiles: []
    property var plugins: []
    property bool checked: false
    property string lastError: ""
    property string lastResult: ""
    property string pendingPath: ""
    property string chosenType: "wireguard"
    property bool askType: false
    property bool needPlugin: false

    readonly property var active: profiles.filter(p => p.active)
    readonly property bool hasOpenvpn: plugins.indexOf("nm-openvpn-service") >= 0 || plugins.indexOf("openvpn") >= 0
    readonly property var services: hasOpenvpn ? ["wireguard", "openvpn"] : ["wireguard"]

    function validUuid(u) {
        return /^[0-9a-fA-F-]{36}$/.test(String(u))
    }

    function validPath(p) {
        return /^\/[^\n\r\0]+$/.test(String(p))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "vpn", "list"], "list")
        tasks.enqueue([PaBin.path, "vpn", "plugins"], "plugins")
    }

    function parseList(text) {
        profiles = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 4 && validUuid(p[2])).map(p => ({ type: p[0], active: p[1] === "yes", uuid: p[2], name: p.slice(3).join("|") }))
        checked = true
    }

    function toggle(uuid, on) {
        if (!validUuid(uuid))
            return false
        tasks.enqueue([PaBin.path, "vpn", on ? "up" : "down", uuid], "act")
        soon.restart()
        return true
    }

    function remove(uuid) {
        if (!validUuid(uuid))
            return false
        tasks.enqueue([PaBin.path, "vpn", "delete", uuid], "act")
        soon.restart()
        return true
    }

    function pick() {
        if (picker.running)
            return
        lastError = ""
        picker.run([PaBin.path, "wallpaper-pick", Quickshell.env("HOME"), "*.conf *.ovpn *.json *.txt", UiState.tr("Профиль VPN", "VPN profile")])
    }

    function addFrom(path) {
        if (!validPath(path))
            return false
        pendingPath = String(path)
        askType = false
        needPlugin = false
        tasks.enqueue([PaBin.path, "vpn", "detect", String(path)], "detect")
        return true
    }

    function useType(kind) {
        if (services.indexOf(kind) < 0) {
            needPlugin = kind === "openvpn"
            askType = false
            pendingPath = ""
            return false
        }
        const path = pendingPath
        askType = false
        pendingPath = ""
        return importFile(kind, path)
    }

    function cancelType() {
        askType = false
        pendingPath = ""
    }

    function importFile(type, path) {
        if (["wireguard", "openvpn"].indexOf(type) < 0 || !validPath(path))
            return false
        tasks.enqueue([PaBin.path, "vpn", "import", type, String(path)], "act")
        soon.restart()
        return true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            if (tag === "list") {
                if (code === 0 || text.length === 0)
                    root.parseList(output)
            } else if (tag === "detect") {
                const kind = text.split("\n").pop()
                if (code !== 0 || /^error/i.test(kind)) {
                    root.lastError = UiState.tr("Не удалось прочитать файл профиля.", "Could not read the profile file.")
                    root.pendingPath = ""
                } else if (root.pendingPath.length === 0) {
                    root.askType = false
                } else if (kind === "wireguard" || kind === "openvpn") {
                    root.useType(kind)
                } else if (kind === "xray" || kind === "panel-server" || kind === "panel-clients") {
                    const path = root.pendingPath
                    root.pendingPath = ""
                    XrayProfiles.addDetected(kind, path)
                } else {
                    root.chosenType = root.pendingPath.endsWith(".ovpn") && root.hasOpenvpn ? "openvpn" : root.services[0]
                    root.askType = true
                }
            } else if (tag === "plugins") {
                root.plugins = text.split("\n").filter(l => l.length > 0)
            } else if (tag === "act") {
                root.lastResult = text.split("\n").pop()
                root.lastError = code !== 0 || /^error/i.test(root.lastResult) ? root.lastResult : ""
                root.refresh()
            }
        }
    }

    ScriptRunner {
        id: picker

        onFinished: (code, output, errors) => {
            const chosen = String(output).replace(/\n+$/, "").split("\n").pop()
            if (code === 2)
                root.lastError = UiState.tr("Файловый диалог не найден (zenity, kdialog или yad).", "No file dialog found (zenity, kdialog or yad).")
            else if (code === 0 && chosen.length > 0)
                root.addFrom(chosen)
        }
    }

    Timer {
        id: soon

        interval: 1500
        onTriggered: root.refresh()
    }

    Timer {
        interval: 5000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
        }
    }
}
