pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property bool checked: false
    property bool installed: false
    property bool running: false
    property int bootstrap: 0
    property string version: ""
    property string lastError: ""

    readonly property int socksPort: 9052
    readonly property string dataDir: Quickshell.statePath("tor").toString().replace(/^file:\/\//, "")
    readonly property bool ready: running && bootstrap >= 100

    function refresh() {
        tasks.enqueue([PaBin.path, "tor", "status", dataDir], "status")
    }

    function start() {
        if (!installed || running)
            return false
        tasks.enqueue([PaBin.path, "tor", "start", dataDir, String(socksPort)], "act")
        soon.restart()
        return true
    }

    function stop() {
        if (!running)
            return false
        tasks.enqueue([PaBin.path, "tor", "stop", dataDir], "act")
        soon.restart()
        return true
    }

    function parse(text) {
        let inst = false
        let run = false
        let boot = 0
        let ver = ""
        String(text).split("\n").forEach(line => {
            const i = line.indexOf("|")
            if (i < 0)
                return
            const key = line.substring(0, i)
            const val = line.substring(i + 1).trim()
            if (key === "installed")
                inst = val === "yes"
            else if (key === "running")
                run = val === "yes"
            else if (key === "bootstrap")
                boot = Number(val) || 0
            else if (key === "version")
                ver = val
        })
        installed = inst
        running = run
        bootstrap = run ? boot : 0
        version = ver
        checked = true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            const text = String(output).trim()
            if (tag === "status") {
                if (code === 0)
                    root.parse(output)
            } else if (tag === "act") {
                root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
                root.refresh()
            }
        }
    }

    Timer {
        id: soon

        interval: 1500
        onTriggered: root.refresh()
    }

    Timer {
        interval: 2000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
        }
    }
}
