pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property bool available: true
    property bool checked: false
    property bool powered: false
    property bool discoverable: false
    property bool pairable: false
    property bool discovering: false
    property string alias: ""
    property var devices: []
    property string lastError: ""
    property string lastResult: ""
    property bool scanning: false
    property bool searched: false

    readonly property var pairedDevices: devices.filter(d => d.paired)
    readonly property var nearbyDevices: devices.filter(d => !d.paired)

    function validMac(mac) {
        return /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(String(mac))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "bluetooth", "status"], "status")
        tasks.enqueue([PaBin.path, "bluetooth", "devices"], "devices")
    }

    function parseStatus(text) {
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i < 0)
                return
            const key = line.substring(0, i)
            const yes = line.substring(i + 1).trim() === "yes"
            if (key === "Powered")
                powered = yes
            else if (key === "Discoverable")
                discoverable = yes
            else if (key === "Pairable")
                pairable = yes
            else if (key === "Discovering")
                discovering = yes
            else if (key === "Alias")
                alias = line.substring(i + 1).trim()
        })
        available = true
        checked = true
    }

    function parseDevices(text) {
        const list = []
        String(text).split("\n").forEach(line => {
            const p = line.split("|")
            if (p.length < 7 || !validMac(p[0]))
                return
            list.push({
                mac: p[0],
                name: p[1].length > 0 ? p[1] : p[0],
                paired: p[2] === "yes",
                trusted: p[3] === "yes",
                connected: p[4] === "yes",
                icon: p[5],
                battery: p[6].length > 0 ? parseInt(p[6]) : -1,
                blocked: p.length > 7 && p[7] === "yes"
            })
        })
        list.sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
        if (JSON.stringify(list) !== JSON.stringify(devices))
            devices = list
    }

    function unnamed(device) {
        return String(device.name).replace(/-/g, ":").toUpperCase() === String(device.mac).toUpperCase()
    }

    function icon(device) {
        const i = device.icon
        if (i.indexOf("audio") === 0 || i === "audio-headset" || i === "audio-headphones")
            return "󰋋"
        if (i === "input-mouse")
            return "󰍽"
        if (i === "input-keyboard")
            return "󰌌"
        if (i === "input-gaming")
            return "󰊖"
        if (i === "phone")
            return "󰏲"
        if (i === "computer")
            return "󰌢"
        return "󰂯"
    }

    function setPower(value) {
        tasks.enqueue([PaBin.path, "bluetooth", "power", value ? "on" : "off"], "act")
        powered = value
        if (!value)
            searched = false
        refreshSoon.restart()
    }

    function setDiscoverable(value) {
        tasks.enqueue([PaBin.path, "bluetooth", "discoverable", value ? "on" : "off"], "act")
        discoverable = value
        refreshSoon.restart()
    }

    function setPairable(value) {
        tasks.enqueue([PaBin.path, "bluetooth", "pairable", value ? "on" : "off"], "act")
        pairable = value
        refreshSoon.restart()
    }

    function scan() {
        if (scanning || !powered)
            return false
        scanning = true
        tasks.enqueue([PaBin.path, "bluetooth", "scan"], "scan")
        return true
    }

    function act(action, mac) {
        if (!validMac(mac) || ["connect", "disconnect", "pair", "trust", "untrust", "remove", "block", "unblock"].indexOf(action) < 0)
            return false
        tasks.enqueue([PaBin.path, "bluetooth", action, mac], "act")
        refreshSoon.restart()
        return true
    }

    function pairAndConnect(mac) {
        if (!validMac(mac))
            return false
        tasks.enqueue([PaBin.path, "bluetooth", "pair", mac], "act")
        tasks.enqueue([PaBin.path, "bluetooth", "trust", mac], "act")
        tasks.enqueue([PaBin.path, "bluetooth", "connect", mac], "act")
        refreshSoon.restart()
        return true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            if (tag === "status") {
                if (code === 0 && text.indexOf("error") !== 0)
                    root.parseStatus(output)
                else {
                    root.available = false
                    root.checked = true
                }
            } else if (tag === "devices") {
                if (code === 0)
                    root.parseDevices(output)
            } else if (tag === "scan") {
                root.scanning = false
                root.searched = true
                root.refresh()
            } else if (tag === "act") {
                root.lastResult = text.split("\n").pop()
                root.lastError = /fail|error|not available/i.test(root.lastResult) ? root.lastResult : ""
                root.refresh()
            }
        }
    }

    Timer {
        id: refreshSoon

        interval: 900
        onTriggered: root.refresh()
    }

    Timer {
        interval: 3000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
        }
    }
}
