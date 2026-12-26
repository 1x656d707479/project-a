import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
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
    implicitWidth: 340 + Theme.fillet
    implicitHeight: body.implicitHeight + 24 + Theme.fillet
    color: "transparent"

    property bool btOn: false
    property var pairedDevices: []
    property var pairedList: []
    property var availableDevices: []
    property var pairedBuffer: []
    property var connectedBuffer: []
    property var allBuffer: []
    property var knownDevices: []
    property var connectedMacs: []
    property bool needScan: true
    property bool stateKnown: false

    function back() {
        UiState.bluetoothPopupOpen = false
        UiState.settingsOpen = true
    }

    function normalizeMac(value) {
        return String(value || "").replace(/[^0-9A-Fa-f]/g, "").toLowerCase()
    }

    function isMacName(name, mac) {
        const raw = String(name || "").trim()
        if (!raw) return true
        if (/^(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test(raw)) return true
        const compact = raw.replace(/[^0-9A-Fa-f]/g, "").toLowerCase()
        if (compact.length === 12 && compact === popup.normalizeMac(mac)) return true
        const lowered = raw.toLowerCase()
        return ["unknown", "unknown device", "unnamed device", "n/a", "none", "-"].includes(lowered)
    }

    function parseDeviceLine(line) {
        const match = line.match(/^Device\s+([0-9A-Fa-f:]{17})(?:\s+(.*))?$/)
        if (!match) return null
        const mac = match[1]
        const name = String(match[2] || "").trim()
        if (popup.isMacName(name, mac)) return null
        return { mac: mac, name: name }
    }

    function buildDevices() {
        const pairedSet = new Set(pairedList.map(d => d.mac))
        const connectedSet = new Set(connectedMacs)

        const merged = {}
        for (const device of knownDevices.concat(pairedList)) {
            if (!device || !device.mac || popup.isMacName(device.name, device.mac)) continue
            merged[device.mac] = {
                mac: device.mac,
                name: device.name,
                paired: pairedSet.has(device.mac),
                connected: connectedSet.has(device.mac)
            }
        }

        const list = Object.values(merged).filter(d => !popup.isMacName(d.name, d.mac))
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1
            if (a.paired !== b.paired) return a.paired ? -1 : 1
            return a.name.localeCompare(b.name, undefined, { sensitivity: "base" })
        })

        const paired = list.filter(d => d.paired)
        const available = btOn ? list.filter(d => !d.paired) : []
        if (JSON.stringify(paired) !== JSON.stringify(popup.pairedDevices))
            popup.pairedDevices = paired
        if (JSON.stringify(available) !== JSON.stringify(popup.availableDevices))
            popup.availableDevices = available
    }

    function poll() {
        checkOn.running = true
        getPaired.running = true
        getConnected.running = true
        getKnown.running = true
    }

    Connections {
        target: UiState

        function onBluetoothPopupOpenChanged() {
            if (!UiState.bluetoothPopupOpen)
                return
            popup.needScan = true
            popup.poll()
        }
    }

    function toggleBluetooth() {
        const next = !btOn
        btOn = next
        Quickshell.execDetached(["bluetoothctl", "power", next ? "on" : "off"])
        if (next) needScan = true
        poll()
    }

    function deviceInfo(mac) {
        return Bluetooth.devices.values.find(d => d && popup.normalizeMac(d.address) === popup.normalizeMac(mac)) || null
    }

    function batteryOf(mac) {
        const info = popup.deviceInfo(mac)
        if (!info || !info.batteryAvailable)
            return -1
        return Math.round(info.battery <= 1 ? info.battery * 100 : info.battery)
    }

    function iconOf(mac) {
        const info = popup.deviceInfo(mac)
        const kind = info ? String(info.icon || "") : ""
        if (kind.indexOf("audio") >= 0) return "󰋋"
        if (kind.indexOf("mouse") >= 0) return "󰍽"
        if (kind.indexOf("keyboard") >= 0) return "󰌌"
        if (kind.indexOf("phone") >= 0) return "󰄜"
        if (kind.indexOf("gaming") >= 0) return "󰊴"
        if (kind.indexOf("video") >= 0) return "󰔂"
        if (kind.indexOf("computer") >= 0) return "󰍹"
        return "󰂯"
    }

    function macOk(mac) {
        return /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(String(mac))
    }

    function toggleDevice(device) {
        if (device && macOk(device.mac))
            Quickshell.execDetached(["bluetoothctl", device.connected ? "disconnect" : "connect", device.mac])
    }

    function forget(mac) {
        if (macOk(mac))
            Quickshell.execDetached(["bluetoothctl", "remove", mac])
    }

    function pair(mac) {
        Quickshell.execDetached([PaBin.path, "bluetooth", "pair-connect", mac])
    }

    Process {
        id: checkOn
        command: [PaBin.path, "bluetooth", "powered"]
        stdout: SplitParser { onRead: (line) => popup.btOn = line.trim() === "on" }
        onExited: {
            popup.stateKnown = true
            if (popup.btOn && popup.needScan && !scanOnce.running) {
                popup.needScan = false
                scanOnce.running = true
            }
        }
    }

    Process {
        id: getPaired
        command: [PaBin.path, "bluetooth", "list", "paired"]
        stdout: SplitParser { onRead: (line) => popup.pairedBuffer.push(line.trim()) }
        onExited: {
            const parsed = []
            for (const line of popup.pairedBuffer) {
                const device = popup.parseDeviceLine(line)
                if (device) parsed.push(device)
            }
            popup.pairedList = parsed
            popup.pairedBuffer = []
            popup.buildDevices()
        }
    }

    Process {
        id: getConnected
        command: [PaBin.path, "bluetooth", "list", "connected"]
        stdout: SplitParser { onRead: (line) => {
            const device = popup.parseDeviceLine(line.trim())
            if (device) popup.connectedBuffer.push(device)
        }}
        onExited: {
            popup.connectedMacs = popup.connectedBuffer.map(d => d.mac)
            popup.connectedBuffer = []
            popup.buildDevices()
        }
    }

    Process {
        id: getKnown
        command: [PaBin.path, "bluetooth", "list", "all"]
        stdout: SplitParser { onRead: (line) => {
            const device = popup.parseDeviceLine(line.trim())
            if (device) popup.allBuffer.push(device)
        }}
        onExited: {
            const parsed = []
            const seen = new Set()
            for (const device of popup.allBuffer) {
                if (!seen.has(device.mac)) {
                    seen.add(device.mac)
                    parsed.push(device)
                }
            }
            popup.knownDevices = parsed
            popup.allBuffer = []
            popup.buildDevices()
        }
    }

    Process {
        id: scanOnce
        command: [PaBin.path, "bluetooth", "scan-quick"]
        onExited: {
            getKnown.running = true
        }
    }

    Timer {
        interval: 2500
        running: popup.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: popup.poll()
    }

    Component.onCompleted: popup.poll()

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.bluetoothPopupOpen

        PopupView {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            values: ({ bt: popup })
            view: PopupStyle.view("bluetooth") === "circles" ? "BluetoothViewCircles.qml" : "BluetoothViewList.qml"
        }
    }
}
