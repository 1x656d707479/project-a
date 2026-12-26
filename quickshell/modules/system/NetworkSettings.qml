pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property bool wifiEnabled: true
    property bool wwanEnabled: true
    property var devices: []
    property var accessPoints: []
    property var saved: []
    property var details: ({})
    property string detailsDevice: ""
    property string askSsid: ""
    property string draftPassword: ""
    property string detailUuid: ""
    property string detailSsid: ""
    property var detailInfo: ({})
    property string secret: ""
    property bool secretKnown: false
    property var dnsInfo: ({})
    property bool dnsWatching: false
    property string lastError: ""
    property string lastResult: ""
    property bool scanning: false
    property bool checked: false
    property bool nmAvailable: true

    readonly property var virtualName: /^(veth|docker|br-|virbr|vnet|vmnet|vboxnet|lxc|lxd|podman|cni|flannel|tun|tap)/
    readonly property var wiredDevices: devices.filter(d => d.type === "ethernet" && !virtualName.test(d.name))
    readonly property var wifiDevices: devices.filter(d => d.type === "wifi")
    readonly property bool hasWifi: wifiDevices.length > 0
    readonly property var savedNetworks: saved.filter(c => c.type === "802-11-wireless" || c.type === "802-3-ethernet")
    readonly property var activeDevice: wifiDevices.concat(wiredDevices).find(d => d.state === "connected") || null
    readonly property var activeSaved: activeDevice ? saved.find(c => c.name === activeDevice.connection && (c.type === "802-11-wireless" || c.type === "802-3-ethernet")) || null : null
    readonly property bool airplane: !wifiEnabled && !wwanEnabled
    readonly property var savedWireless: saved.filter(c => c.type === "802-11-wireless")
    readonly property var outOfRange: savedWireless.filter(c => !accessPoints.some(e => e.ssid === c.name))
    readonly property var dnsPresets: [
        { id: "cloudflare", ru: "Cloudflare", en: "Cloudflare", servers: ["1.1.1.1", "1.0.0.1", "2606:4700:4700::1111", "2606:4700:4700::1001"] },
        { id: "google", ru: "Google", en: "Google", servers: ["8.8.8.8", "8.8.4.4", "2001:4860:4860::8888", "2001:4860:4860::8844"] },
        { id: "quad9", ru: "Quad9 (с защитой)", en: "Quad9 (filtering)", servers: ["9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9"] },
        { id: "adguard", ru: "AdGuard (без рекламы)", en: "AdGuard (no ads)", servers: ["94.140.14.14", "94.140.15.15", "2a10:50c0::ad1:ff", "2a10:50c0::ad2:ff"] }
    ]
    readonly property var dnsCurrent: {
        const list = (dnsInfo.v4 || []).concat(dnsInfo.v6 || [])
        return list
    }
    readonly property string dnsMode: {
        if (dnsCurrent.length === 0)
            return "auto"
        const hit = dnsPresets.find(p => p.servers.length === dnsCurrent.length && p.servers.every(a => dnsCurrent.indexOf(a) >= 0))
        return hit ? hit.id : "custom"
    }

    function validUuid(u) {
        return /^[0-9a-fA-F-]{36}$/.test(String(u))
    }

    function validDevice(d) {
        return /^[A-Za-z0-9_.:-]+$/.test(String(d))
    }

    function validDns(list) {
        return list.length >= 1 && list.length <= 6 && list.every(a => /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.test(a) ? a.split(".").every(n => Number(n) <= 255) : /^[0-9a-fA-F]*:[0-9a-fA-F:]*:[0-9a-fA-F:]*$/.test(a))
    }

    function signature(list) {
        return JSON.stringify(list.map(e => [e.ssid, Math.round(e.signal / 20), e.security, e.inUse, e.known, e.uuid]))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "network", "status"], "status")
        tasks.enqueue([PaBin.path, "network", "devices"], "devices")
        tasks.enqueue([PaBin.path, "network", "wifi-list"], "wifi")
        tasks.enqueue([PaBin.path, "network", "saved"], "saved")
        if (activeDevice)
            tasks.enqueue([PaBin.path, "network", "details", activeDevice.name], "details")
        if (activeSaved && dnsWatching)
            tasks.enqueue([PaBin.path, "network", "dns-info", activeSaved.uuid], "dnsinfo")
    }

    function rescan() {
        if (!wifiEnabled || scanning)
            return false
        scanning = true
        tasks.enqueue([PaBin.path, "network", "rescan"], "rescan")
        return true
    }

    function parseStatus(text) {
        String(text).split("\n").forEach(line => {
            const p = line.trim().split(" ")
            if (p[0] === "wifi")
                wifiEnabled = p[1] === "enabled"
            else if (p[0] === "wwan")
                wwanEnabled = p[1] === "enabled"
        })
    }

    function parseDevices(text) {
        devices = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 4 && p[0].length > 0).map(p => ({ name: p[0], type: p[1], state: p[2], connection: p.slice(3).join("|") }))
    }

    function parseWifi(text) {
        const best = {}
        String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 4 && p.slice(3).join("|").length > 0).forEach(p => {
            const ssid = p.slice(3).join("|")
            const entry = { ssid: ssid, signal: parseInt(p[1]) || 0, security: p[2], inUse: p[0] === "*" }
            if (!best[ssid] || best[ssid].signal < entry.signal || entry.inUse)
                best[ssid] = entry
        })
        const list = Object.keys(best).map(k => best[k])
        list.forEach(e => {
            const hit = saved.find(c => c.type === "802-11-wireless" && c.name === e.ssid)
            e.uuid = hit ? hit.uuid : ""
            e.known = hit !== undefined
        })
        list.sort((a, b) => (b.inUse - a.inUse) || (b.known - a.known) || (Math.round(b.signal / 20) - Math.round(a.signal / 20)) || a.ssid.localeCompare(b.ssid))
        if (signature(list) !== signature(accessPoints))
            accessPoints = list
    }

    function parseSaved(text) {
        saved = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 4 && validUuid(p[2])).map(p => ({ type: p[0], autoconnect: p[1] === "yes", uuid: p[2], name: p.slice(3).join("|") }))
        const marked = accessPoints.map(e => {
            const hit = saved.find(c => c.type === "802-11-wireless" && c.name === e.ssid)
            return Object.assign({}, e, { uuid: hit ? hit.uuid : "", known: hit !== undefined })
        })
        if (signature(marked) !== signature(accessPoints))
            accessPoints = marked
    }

    function parseDetails(text) {
        const d = {}
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i < 0)
                return
            const key = line.substring(0, i)
            const val = line.substring(i + 1).trim()
            if (val.length === 0)
                return
            if (key.indexOf("IP4.DNS") === 0)
                d.dns = (d.dns || []).concat([val])
            else
                d[key] = val
        })
        details = d
    }

    function signalIcon(signal) {
        return signal >= 75 ? "󰤨" : (signal >= 50 ? "󰤥" : (signal >= 25 ? "󰤢" : "󰤟"))
    }

    function setWifi(value) {
        tasks.enqueue([PaBin.path, "network", "radio", value ? "on" : "off"], "act")
        wifiEnabled = value
        soon.restart()
    }

    function setAirplane(value) {
        tasks.enqueue([PaBin.path, "network", "airplane", value ? "on" : "off"], "act")
        wifiEnabled = !value
        wwanEnabled = !value
        soon.restart()
    }

    function connectNetwork(entry) {
        if (!entry)
            return false
        if (entry.known && validUuid(entry.uuid)) {
            tasks.enqueue([PaBin.path, "network", "connect-saved", entry.uuid], "act")
        } else if (entry.security.length === 0) {
            tasks.enqueue([PaBin.path, "network", "connect", entry.ssid], "act")
        } else {
            askPassword(entry.ssid)
            return true
        }
        askSsid = ""
        soon.restart()
        return true
    }

    function askPassword(ssid) {
        if (askSsid !== ssid)
            draftPassword = ""
        askSsid = ssid
    }

    function cancelPassword() {
        askSsid = ""
        draftPassword = ""
    }

    function connectWithPassword(ssid, password) {
        if (ssid.length === 0 || password.length < 8 || password.length > 63)
            return false
        tasks.enqueue([PaBin.path, "network", "connect", ssid, "stdin"], "act", password)
        askSsid = ""
        draftPassword = ""
        soon.restart()
        return true
    }

    function forget(uuid) {
        if (!validUuid(uuid))
            return false
        tasks.enqueue([PaBin.path, "network", "forget", uuid], "act")
        soon.restart()
        return true
    }

    function setAutoconnect(uuid, value) {
        if (!validUuid(uuid))
            return false
        tasks.enqueue([PaBin.path, "network", "autoconnect", uuid, value ? "yes" : "no"], "act")
        soon.restart()
        return true
    }

    function deviceAction(name, connect) {
        if (!validDevice(name))
            return false
        tasks.enqueue([PaBin.path, "network", connect ? "dev-connect" : "disconnect", name], "act")
        soon.restart()
        return true
    }

    function setDns(uuid, text) {
        if (!validUuid(uuid))
            return false
        const list = String(text).trim().split(/[\s,]+/).filter(s => s.length > 0)
        if (list.length === 0)
            return autoDns(uuid)
        if (!validDns(list))
            return false
        tasks.enqueue([PaBin.path, "network", "dns", uuid].concat(list), "act")
        tasks.enqueue([PaBin.path, "network", "dns-info", uuid], "dnsinfo")
        soon.restart()
        return true
    }

    function autoDns(uuid) {
        if (!validUuid(uuid))
            return false
        tasks.enqueue([PaBin.path, "network", "dns", uuid, "auto"], "act")
        tasks.enqueue([PaBin.path, "network", "dns-info", uuid], "dnsinfo")
        soon.restart()
        return true
    }

    function applyPreset(uuid, id) {
        const hit = dnsPresets.find(p => p.id === id)
        return hit ? setDns(uuid, hit.servers.join(" ")) : false
    }

    function setDnsTls(uuid, mode) {
        if (!validUuid(uuid) || ["default", "no", "opportunistic", "yes"].indexOf(mode) < 0)
            return false
        tasks.enqueue([PaBin.path, "network", "dns-tls", uuid, mode], "act")
        tasks.enqueue([PaBin.path, "network", "dns-info", uuid], "dnsinfo")
        soon.restart()
        return true
    }

    function readDns(uuid) {
        if (!validUuid(uuid))
            return false
        tasks.enqueue([PaBin.path, "network", "dns-info", uuid], "dnsinfo")
        return true
    }

    function parseDnsInfo(text) {
        const d = { v4: [], v6: [], tls: "default", resolved: false }
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i < 0)
                return
            const key = line.substring(0, i)
            const val = line.substring(i + 1).trim()
            const list = val.split(/[\s,]+/).filter(x => x.length > 0)
            if (key === "ipv4.dns")
                d.v4 = list
            else if (key === "ipv6.dns")
                d.v6 = list
            else if (key === "connection.dns-over-tls")
                d.tls = val === "1" ? "opportunistic" : (val === "2" ? "yes" : (val === "0" ? "no" : "default"))
            else if (key === "resolved")
                d.resolved = val === "yes"
        })
        dnsInfo = d
    }

    function openDetail(ssid, uuid) {
        detailSsid = ssid
        detailUuid = validUuid(uuid) ? uuid : ""
        detailInfo = ({})
        hideSecret()
        if (detailUuid.length > 0)
            tasks.enqueue([PaBin.path, "network", "wifi-info", detailUuid], "wifiinfo")
    }

    function closeDetail() {
        detailSsid = ""
        detailUuid = ""
        detailInfo = ({})
        hideSecret()
    }

    function revealSecret() {
        if (!validUuid(detailUuid))
            return false
        tasks.enqueue([PaBin.path, "network", "secret", detailUuid], "secret")
        return true
    }

    function hideSecret() {
        secret = ""
        secretKnown = false
    }

    function parseWifiInfo(text) {
        const d = {}
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i > 0)
                d[line.substring(0, i)] = line.substring(i + 1).trim()
        })
        detailInfo = { ssid: d["802-11-wireless.ssid"] || detailSsid, hidden: d["802-11-wireless.hidden"] === "yes", keyMgmt: d["802-11-wireless-security.key-mgmt"] || "" }
    }

    function escapeQr(text) {
        return String(text).replace(/([\\;,:"])/g, "\\$1")
    }

    function wifiQrText() {
        const open = !detailInfo.keyMgmt
        if (!open && !secretKnown)
            return ""
        return "WIFI:T:" + (open ? "nopass" : "WPA") + ";S:" + escapeQr(detailInfo.ssid || detailSsid) + ";" + (open ? "" : "P:" + escapeQr(secret) + ";") + (detailInfo.hidden ? "H:true;" : "") + ";"
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            if (tag === "status") {
                if (code === 0)
                    root.parseStatus(output)
                root.nmAvailable = code === 0 || text.indexOf("error nmcli") !== 0
                root.checked = true
            } else if (tag === "devices") {
                if (code === 0)
                    root.parseDevices(output)
            } else if (tag === "wifi") {
                if (code === 0)
                    root.parseWifi(output)
            } else if (tag === "saved") {
                if (code === 0)
                    root.parseSaved(output)
            } else if (tag === "details") {
                if (code === 0)
                    root.parseDetails(output)
            } else if (tag === "dnsinfo") {
                if (code === 0)
                    root.parseDnsInfo(output)
            } else if (tag === "wifiinfo") {
                if (code === 0)
                    root.parseWifiInfo(output)
            } else if (tag === "secret") {
                if (code === 0) {
                    root.secret = text.split("\n")[0] || ""
                    root.secretKnown = true
                    hideTimer.restart()
                }
            } else if (tag === "rescan") {
                root.scanning = false
                const denied = UiState.tr("Система заблокировала поиск сетей: нужно подтверждение. Список всё равно обновляется сам.", "The system blocked the scan because it needs confirmation. The list still refreshes on its own.")
                if (text.split("\n").pop() === "error auth")
                    root.lastError = denied
                else if (root.lastError === denied)
                    root.lastError = ""
                root.refresh()
            } else if (tag === "act") {
                root.lastResult = text.split("\n").pop()
                root.lastError = code !== 0 || /^error/i.test(root.lastResult) ? root.lastResult : ""
                root.refresh()
            }
        }
    }

    Timer {
        id: hideTimer

        interval: 30000
        onTriggered: root.hideSecret()
    }

    Timer {
        id: soon

        interval: 1200
        onTriggered: root.refresh()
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
