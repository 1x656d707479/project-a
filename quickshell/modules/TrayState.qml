pragma Singleton
import Quickshell
import QtQuick
import "UiState.qml"
import "ScriptRunner.qml"

Item {
    id: root

    property var item: null
    property real anchorX: 0
    property var stack: []
    property var pendingItem: null
    property string pendingAddress: ""
    readonly property var current: root.stack.length > 0 ? root.stack[root.stack.length - 1] : null
    readonly property bool canGoBack: root.stack.length > 1

    function openFor(trayItem, x) {
        if (!trayItem || !trayItem.menu)
            return false
        const wasOpen = UiState.trayMenuOpen && root.item === trayItem
        if (!UiState.settingsOpen)
            UiState.closePopups()
        else
            UiState.trayMenuOpen = false
        if (wasOpen)
            return true
        root.item = trayItem
        root.anchorX = x
        root.stack = [trayItem.menu]
        UiState.trayMenuOpen = true
        return true
    }

    Connections {
        target: UiState

        function onSettingsOpenChanged() {
            if (!UiState.settingsOpen)
                UiState.trayMenuOpen = false
        }
    }

    function norm(value) {
        return String(value || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    }

    function keysFor(trayItem) {
        const keys = []
        const raw = [trayItem.id, trayItem.title, trayItem.tooltipTitle]
        for (const value of raw) {
            const whole = root.norm(value)
            if (whole.length >= 3 && keys.indexOf(whole) < 0)
                keys.push(whole)
        }
        return keys
    }

    function tokensFor(trayItem) {
        const tokens = []
        for (const value of [trayItem.id, trayItem.title]) {
            for (const part of String(value || "").toLowerCase().split(/[^a-z0-9]+/)) {
                if (part.length >= 4 && ["client", "desktop", "tray", "status", "indicator", "applet"].indexOf(part) < 0 && tokens.indexOf(part) < 0)
                    tokens.push(part)
            }
        }
        return tokens
    }

    function pickWindow(clients, trayItem) {
        const keys = root.keysFor(trayItem)
        const tokens = root.tokensFor(trayItem)
        let best = null
        let bestScore = 0
        for (const c of clients) {
            if (!c || !c.address || c.mapped === false)
                continue
            const names = [root.norm(c.class), root.norm(c.initialClass)].filter(n => n.length > 0)
            const titles = [root.norm(c.title), root.norm(c.initialTitle)].filter(n => n.length > 0)
            let score = 0
            for (const name of names) {
                for (const key of keys) {
                    if (name === key)
                        score = Math.max(score, 120)
                    else if (name.length >= 4 && (name.indexOf(key) >= 0 || key.indexOf(name) >= 0))
                        score = Math.max(score, 80)
                }
                for (const token of tokens) {
                    if (name.indexOf(token) >= 0)
                        score = Math.max(score, 60)
                }
            }
            for (const title of titles) {
                for (const key of keys) {
                    if (title === key)
                        score = Math.max(score, 50)
                }
            }
            if (score > bestScore) {
                best = c
                bestScore = score
            }
        }
        return best
    }

    function workspaceOf(client) {
        const ws = client && client.workspace ? client.workspace : null
        if (!ws)
            return ""
        const name = String(ws.name || "").trim()
        if (name.indexOf("special:") === 0)
            return name
        const id = Number(ws.id)
        if (isFinite(id) && id > 0)
            return String(id)
        return name.length > 0 ? (name.indexOf("name:") === 0 ? name : "name:" + name) : ""
    }

    function focusApp(trayItem) {
        if (!trayItem || clientsRunner.running)
            return
        root.pendingItem = trayItem
        clientsRunner.run(["hyprctl", "-j", "clients"])
    }

    function onClients(code, output) {
        const trayItem = root.pendingItem
        root.pendingItem = null
        if (code !== 0 || !trayItem)
            return
        let clients = []
        try {
            clients = JSON.parse(output)
        } catch (e) {
            return
        }
        const win = root.pickWindow(clients, trayItem)
        if (!win)
            return
        const ws = root.workspaceOf(win)
        UiState.closePopups()
        if (ws.length > 0)
            Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ workspace = "' + ws.replace(/[\x00-\x1f]/g, "").replace(/[\\"]/g, "\\$&") + '" })'])
        root.pendingAddress = String(win.address)
        focusTimer.restart()
    }

    ScriptRunner {
        id: clientsRunner

        onFinished: (code, output) => root.onClients(code, output)
    }

    Timer {
        id: focusTimer

        interval: 80
        onTriggered: {
            const address = root.pendingAddress
            root.pendingAddress = ""
            if (address.length > 0)
                Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + address.replace(/"/g, '') + '" })'])
        }
    }

    function push(entry) {
        root.stack = root.stack.concat([entry])
    }

    function pop() {
        if (root.stack.length > 1)
            root.stack = root.stack.slice(0, root.stack.length - 1)
    }
}
