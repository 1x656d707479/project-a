pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property bool cupsInstalled: true
    property bool schedulerRunning: false
    property bool checked: false
    property var printers: []
    property var jobs: []
    property string lastError: ""
    property string lastResult: ""

    readonly property bool cupsMissing: checked && !cupsInstalled


    Component.onCompleted: refresh()

    function validName(n) {
        return /^[A-Za-z0-9_-]{1,127}$/.test(String(n))
    }

    function validJob(j) {
        return /^[A-Za-z0-9_-]+-\d+$/.test(String(j))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "printers", "status"], "status")
        if (cupsInstalled && schedulerRunning) {
            tasks.enqueue([PaBin.path, "printers", "list"], "list")
            tasks.enqueue([PaBin.path, "printers", "jobs"], "jobs")
        }
    }

    function parseStatus(code, text) {
        const out = String(text).trim()
        cupsInstalled = !(code === 3 || out.indexOf("error cups") === 0)
        schedulerRunning = out.indexOf("scheduler yes") === 0
        checked = true
        if (!schedulerRunning) {
            printers = []
            jobs = []
        }
    }

    function parsePrinters(text) {
        printers = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 3 && validName(p[0])).map(p => ({ name: p[0], state: p[1], isDefault: p[2] === "yes", uri: p.slice(3).join("|") }))
    }

    function parseJobs(text) {
        jobs = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 4 && validJob(p[0])).map(p => ({ id: p[0], printer: p[1], user: p[2], size: parseInt(p[3]) || 0 }))
    }

    function act(action, target) {
        const printerActions = ["default", "cancel-all", "test", "enable", "disable", "remove"]
        if (printerActions.indexOf(action) >= 0 && !validName(target))
            return false
        if (action === "cancel" && !validJob(target))
            return false
        if (printerActions.concat(["cancel"]).indexOf(action) < 0)
            return false
        tasks.enqueue([PaBin.path, "printers", action, target], "act")
        soon.restart()
        return true
    }

    function startService() {
        tasks.enqueue([PaBin.path, "printers", "start-service"], "act")
        soon.restart()
        return true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            if (tag === "status")
                root.parseStatus(code, output)
            else if (tag === "list" && code === 0)
                root.parsePrinters(output)
            else if (tag === "jobs" && code === 0)
                root.parseJobs(output)
            else if (tag === "act") {
                root.lastResult = String(output + errors).trim().split("\n").pop()
                root.lastError = code !== 0 || /^error/i.test(root.lastResult) ? root.lastResult : ""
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
        interval: 60000
        running: root.cupsMissing && !root.watching
        repeat: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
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
