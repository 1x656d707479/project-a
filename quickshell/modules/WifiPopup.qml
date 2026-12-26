import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "ScriptRunner.qml"
import "BarPlace.qml"
import "PopupStyle.qml"

PopupWindow {
    id: popup
    property var anchorWindow

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? anchorWindow.width - 1 + BarPlace.bleed(anchorWindow) : 0
    anchor.rect.y: BarPlace.below(anchorWindow) - 1
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.adjustment: PopupAdjustment.None
    implicitWidth: (PopupStyle.view("wifi") === "dense" ? 300 : 340) + Theme.fillet
    implicitHeight: body.implicitHeight + 24 + Theme.fillet
    color: "transparent"

    property bool wifiOn: false
    property var networks: []
    property string currentSsid: ""
    property string linkSpeed: ""
    property var networkBuffer: []
    property var knownNames: []
    property var parsedNetworks: []
    property string passwordDraft: ""
    property int emptyReads: 0
    property int tick: 0
    property string pendingKnown: ""

    function back() {
        UiState.selectedWifiSsid = ""
        UiState.wifiPopupOpen = false
        UiState.settingsOpen = true
    }

    function wifiIcon(signal) {
        if (signal >= 80) return "󰤨"
        if (signal >= 60) return "󰤥"
        if (signal >= 40) return "󰤢"
        if (signal >= 20) return "󰤟"
        return "󰤯"
    }

    function refreshList() {
        if (getNetworks.running)
            return
        networkBuffer = []
        getNetworks.running = true
        if (!getKnown.running)
            getKnown.running = true
    }

    function requestRescan() {
        if (!rescanProc.running)
            rescanProc.running = true
        refreshList()
    }

    function rebuild() {
        const known = knownNames
        const list = parsedNetworks.map(n => ({ ssid: n.ssid, signal: n.signal, security: n.security, inUse: n.inUse, known: known.indexOf(n.ssid) >= 0 }))
        if (UiState.selectedWifiSsid.length > 0) {
            const order = networks.map(n => n.ssid)
            list.sort((a, b) => {
                const ia = order.indexOf(a.ssid)
                const ib = order.indexOf(b.ssid)
                return (ia < 0 ? 999 : ia) - (ib < 0 ? 999 : ib)
            })
        }
        networks = list
        const active = list.find(n => n.inUse)
        currentSsid = active ? active.ssid : ""
    }

    function connectKnown(ssid) {
        UiState.selectedWifiSsid = ""
        passwordDraft = ""
        pendingKnown = ssid
        knownRunner.run(["nmcli", "connection", "up", "id", ssid])
    }

    function askPassword(ssid) {
        passwordDraft = ""
        UiState.selectedWifiSsid = UiState.selectedWifiSsid === ssid ? "" : ssid
    }

    function toggleWifi() {
        const next = !wifiOn
        wifiOn = next
        UiState.selectedWifiSsid = ""
        Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"])
        if (next) requestRescan()
    }

    function connectOpen(ssid) {
        UiState.selectedWifiSsid = ""
        Quickshell.execDetached([PaBin.path, "network", "connect", ssid])
        requestRescan()
    }

    function connectSecure(ssid, password) {
        if (!password || password.length === 0) return
        secureRunner.run([PaBin.path, "network", "connect", ssid, "stdin"], password)
        UiState.selectedWifiSsid = ""
        passwordDraft = ""
    }

    function disconnectFrom(ssid) {
        knownRunner.run(["nmcli", "connection", "down", "id", ssid])
        pendingKnown = ""
    }

    function forget(ssid) {
        secureRunner.run(["nmcli", "connection", "delete", "id", ssid])
    }

    function cancelPassword() {
        UiState.selectedWifiSsid = ""
    }

    Process {
        id: getWifiState
        command: ["nmcli", "radio", "wifi"]
        stdout: SplitParser { onRead: (line) => popup.wifiOn = line.trim() === "enabled" }
    }

    Connections {
        target: UiState

        function onSelectedWifiSsidChanged() {
            popup.passwordDraft = ""
        }

        function onWifiPopupOpenChanged() {
            if (!UiState.wifiPopupOpen)
                return
            getWifiState.running = true
            popup.requestRescan()
            getLinkSpeed.running = true
        }
    }

    ScriptRunner {
        id: secureRunner

        onFinished: popup.refreshList()
    }

    ScriptRunner {
        id: knownRunner

        onFinished: (code) => {
            if (code === 0) {
                popup.refreshList()
            } else {
                popup.passwordDraft = ""
                UiState.selectedWifiSsid = popup.pendingKnown
            }
        }
    }

    Process {
        id: rescanProc
        command: [PaBin.path, "network", "rescan"]
        onExited: rescanDelay.restart()
    }

    Timer {
        id: rescanDelay
        interval: 2500
        onTriggered: popup.refreshList()
    }

    Process {
        id: getKnown
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const names = []
                for (const line of text.split("\n")) {
                    const cut = line.lastIndexOf(":")
                    if (cut < 0 || line.substring(cut + 1).trim() !== "802-11-wireless")
                        continue
                    names.push(line.substring(0, cut).replace(/\\:/g, ":"))
                }
                popup.knownNames = names
                popup.rebuild()
            }
        }
    }

    Process {
        id: getNetworks
        command: ["nmcli", "-m", "multiline", "-f", "SSID,SIGNAL,SECURITY,IN-USE",
                  "device", "wifi", "list", "--rescan", "no"]
        stdout: SplitParser { onRead: (line) => popup.networkBuffer.push(line) }
        onExited: {
            let parsed = []
            let cur = null
            for (let raw of popup.networkBuffer) {
                const idx = raw.indexOf(":")
                if (idx === -1) continue
                const key = raw.substring(0, idx).trim()
                const val = raw.substring(idx + 1).trim()
                if (key === "SSID") {
                    if (cur) parsed.push(cur)
                    cur = { ssid: val, signal: 0, security: "", inUse: false }
                } else if (key === "SIGNAL" && cur) {
                    cur.signal = parseInt(val, 10) || 0
                } else if (key === "SECURITY" && cur) {
                    cur.security = val
                } else if (key === "IN-USE" && cur) {
                    cur.inUse = val === "*"
                }
            }
            if (cur) parsed.push(cur)

            const bySsid = {}
            for (const network of parsed) {
                if (!network.ssid.length) continue
                if (!bySsid[network.ssid] || network.signal > bySsid[network.ssid].signal || network.inUse)
                    bySsid[network.ssid] = network
            }

            const sorted = Object.values(bySsid).sort((a, b) => {
                if (a.inUse !== b.inUse) return a.inUse ? -1 : 1
                const bucket = Math.round(b.signal / 10) - Math.round(a.signal / 10)
                return bucket !== 0 ? bucket : a.ssid.localeCompare(b.ssid)
            })
            popup.networkBuffer = []

            if (sorted.length === 0 && popup.parsedNetworks.length > 0 && popup.emptyReads < 3) {
                popup.emptyReads += 1
                return
            }
            popup.emptyReads = 0
            popup.parsedNetworks = sorted
            popup.rebuild()
        }
    }

    Process {
        id: getLinkSpeed
        command: [PaBin.path, "wifi-speed"]
        stdout: SplitParser { onRead: (line) => popup.linkSpeed = line.trim() }
    }

    Timer {
        interval: 2000
        running: popup.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            getWifiState.running = true
            if (popup.wifiOn) {
                if (popup.networks.length === 0 || (popup.visible && ++popup.tick % 4 === 0))
                    popup.requestRescan()
                else
                    popup.refreshList()
                if (popup.visible) getLinkSpeed.running = true
            }
        }
    }

    Component.onCompleted: {
        getWifiState.running = true
        requestRescan()
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.wifiPopupOpen

        WifiView {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            wifi: popup
            dense: PopupStyle.view("wifi") === "dense"
        }
    }
}
