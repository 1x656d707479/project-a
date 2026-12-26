pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property bool available: true
    property bool checked: false
    property string mode: "none"
    property string httpHost: ""
    property int httpPort: 8080
    property string httpsHost: ""
    property int httpsPort: 0
    property string socksHost: ""
    property int socksPort: 0
    property string ignore: "localhost,127.0.0.0/8,::1"
    property string autoUrl: ""
    property string lastError: ""

    readonly property string summary: {
        if (mode === "manual") {
            if (socksHost.length > 0)
                return "SOCKS " + socksHost + ":" + socksPort
            if (httpHost.length > 0)
                return "HTTP " + httpHost + ":" + httpPort
            return UiState.tr("Вручную, адрес не задан", "Manual, no address set")
        }
        if (mode === "auto")
            return UiState.tr("Автонастройка", "Auto-configuration")
        return UiState.tr("Выключен", "Off")
    }
    readonly property string envText: {
        if (mode !== "manual")
            return ""
        const lines = []
        if (httpHost.length > 0)
            lines.push("export http_proxy=http://" + httpHost + ":" + httpPort)
        if (httpsHost.length > 0)
            lines.push("export https_proxy=http://" + httpsHost + ":" + httpsPort)
        else if (httpHost.length > 0)
            lines.push("export https_proxy=http://" + httpHost + ":" + httpPort)
        if (socksHost.length > 0)
            lines.push("export all_proxy=socks5://" + socksHost + ":" + socksPort)
        if (ignore.length > 0)
            lines.push("export no_proxy=" + ignore)
        return lines.join("\n")
    }

    function validHost(h) {
        return /^[A-Za-z0-9.:_-]*$/.test(String(h))
    }

    function validPort(p) {
        const n = Number(p)
        return p === "" || (Number.isInteger(n) && n >= 0 && n <= 65535)
    }

    function validIgnore(t) {
        return /^[*A-Za-z0-9.:/_,-]*$/.test(String(t))
    }

    function validUrl(u) {
        return u === "" || (/^(https?|file):\/\/[^\s'"\\]+$/.test(String(u)))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "proxy", "get"], "get")
    }

    function parse(text) {
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i < 0)
                return
            const key = line.substring(0, i)
            const val = line.substring(i + 1).trim()
            if (key === "mode")
                mode = ["none", "manual", "auto"].indexOf(val) >= 0 ? val : "none"
            else if (key === "http-host")
                httpHost = val
            else if (key === "http-port")
                httpPort = Number(val) || 0
            else if (key === "https-host")
                httpsHost = val
            else if (key === "https-port")
                httpsPort = Number(val) || 0
            else if (key === "socks-host")
                socksHost = val
            else if (key === "socks-port")
                socksPort = Number(val) || 0
            else if (key === "ignore")
                ignore = val
            else if (key === "auto-url")
                autoUrl = val
        })
    }

    function apply(values) {
        const v = Object.assign({ mode: mode, httpHost: httpHost, httpPort: httpPort, httpsHost: httpsHost, httpsPort: httpsPort, socksHost: socksHost, socksPort: socksPort, ignore: ignore, autoUrl: autoUrl }, values)
        if (["none", "manual", "auto"].indexOf(v.mode) < 0 || !validHost(v.httpHost) || !validHost(v.httpsHost) || !validHost(v.socksHost))
            return false
        if (!validPort(String(v.httpPort)) || !validPort(String(v.httpsPort)) || !validPort(String(v.socksPort)) || !validIgnore(v.ignore) || !validUrl(v.autoUrl))
            return false
        tasks.enqueue([PaBin.path, "proxy", "set", v.mode, v.httpHost, String(v.httpPort), v.httpsHost, String(v.httpsPort), v.socksHost, String(v.socksPort), v.ignore, v.autoUrl], "set")
        mode = v.mode
        httpHost = v.httpHost
        httpPort = Number(v.httpPort)
        httpsHost = v.httpsHost
        httpsPort = Number(v.httpsPort)
        socksHost = v.socksHost
        socksPort = Number(v.socksPort)
        ignore = v.ignore
        autoUrl = v.autoUrl
        return true
    }

    function useSocks(host, port) {
        return apply({ mode: "manual", socksHost: host, socksPort: port })
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            if (tag === "get") {
                if (code === 0)
                    root.parse(output)
                root.available = code === 0 || text.indexOf("error") !== 0
                root.checked = true
            } else if (tag === "set") {
                root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
            }
        }
    }

    Timer {
        interval: 6000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
        }
    }
}
