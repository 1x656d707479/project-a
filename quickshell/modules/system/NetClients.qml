pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property bool checked: false
    property var clients: []
    property string lastError: ""

    readonly property var labels: ({
        "wireguard": "WireGuard",
        "openvpn": "OpenVPN",
        "xray": "Xray",
        "v2ray": "V2Ray",
        "sing-box": "sing-box",
        "mihomo": "Mihomo (Clash)",
        "shadowsocks": "Shadowsocks",
        "tailscale": "Tailscale",
        "tor": "Tor"
    })

    function validName(n) {
        return /^[a-z0-9+_.-]+$/.test(String(n)) && String(n).charAt(0) !== "-"
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "netclients", "scan"], "scan")
    }

    function parse(text) {
        clients = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 6 && p[0].length > 0).map(p => ({
            id: p[0],
            label: labels[p[0]] || p[0],
            installed: p[1] === "yes",
            package: p[2],
            unit: p[3],
            state: p[4],
            version: p.slice(5).join("|")
        }))
        checked = true
    }

    function install(pkg) {
        if (!validName(pkg))
            return false
        tasks.enqueue([PaBin.path, "netclients", "terminal", "install", pkg], "act")
        return true
    }

    function service(unit, enable) {
        if (!validName(unit))
            return false
        tasks.enqueue([PaBin.path, "netclients", "terminal", enable ? "enable" : "disable", unit], "act")
        return true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            if (tag === "scan") {
                if (code === 0)
                    root.parse(output)
            } else if (tag === "act") {
                root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
            }
        }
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
