pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "ScriptRunner.qml"
import "Theme.qml"
import "FrameState.qml"

Item {
    id: root

    property var covered: ({})
    property var monitors: ({})
    property bool again: false
    readonly property var events: ["fullscreen", "workspacev2", "focusedmonv2", "activespecialv2", "openwindow", "closewindow", "movewindowv2", "moveworkspacev2", "configreloaded", "openlayer", "closelayer"]

    function isCovered(screenName) {
        return covered[screenName] === true
    }

    function offset(screenName, barHeight) {
        return isCovered(screenName) ? 0 : barHeight
    }

    function reservedTop(screenName) {
        const list = Array.isArray(monitors) ? monitors : []
        const monitor = list.find(m => m.name === screenName)
        const top = monitor && monitor.reserved ? Number(monitor.reserved[1]) : 0
        return top > 0 ? top : 0
    }

    function barBottom(screenName, barHeight) {
        return isCovered(screenName) ? 0 : Math.max(barHeight, reservedTop(screenName)) + topLip(screenName, barHeight)
    }

    function filledGap(screenName, distance) {
        FrameState.revision
        if (!FrameState.active || !Theme.magneticCorners || isCovered(screenName))
            return 0
        const gaps = FrameState.windowsFor(screenName)
            .filter(w => w.floating === false)
            .map(distance)
            .filter(g => g > 0 && g <= FrameState.gapsOut + 4)
        return gaps.length > 0 ? Math.round(Math.min(...gaps)) : 0
    }

    function topLip(screenName, barHeight) {
        const line = Math.max(barHeight, reservedTop(screenName))
        return filledGap(screenName, w => w.y - line)
    }

    function sideLip(screen) {
        const line = screen.width - Theme.screenBorderWidth
        return filledGap(screen.name, w => line - w.x - w.w)
    }

    function below(window) {
        if (!window)
            return 0
        const name = window.screen ? window.screen.name : ""
        return offset(name, window.height + topLip(name, window.height))
    }

    function coveredBy(window) {
        return !!window && isCovered(window.screen ? window.screen.name : "")
    }

    function bleed(window) {
        if (coveredBy(window))
            return 0
        return Theme.popupEdgeBleed - (window && window.screen ? sideLip(window.screen) : 0)
    }

    function parse(text) {
        try {
            const list = JSON.parse(text)
            return Array.isArray(list) ? list : []
        } catch (e) {
            return []
        }
    }

    function resolve(clients, screens) {
        return FrameGeometry.fullscreenMonitors(clients.filter(c => (c.fullscreen & 2) !== 0), FrameGeometry.monitorMap(screens))
    }

    function refresh() {
        if (monitorRunner.running || clientRunner.running) {
            again = true
            return
        }
        monitorRunner.run(["hyprctl", "-j", "monitors"])
    }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (root.events.indexOf(event.name) >= 0)
                settle.restart()
            if (event.name === "configreloaded")
                late.restart()
        }
    }

    Timer {
        id: late

        interval: 1500
        onTriggered: root.refresh()
    }

    Timer {
        id: settle

        interval: 60
        onTriggered: root.refresh()
    }

    ScriptRunner {
        id: monitorRunner

        onFinished: (code, output, errors) => {
            root.monitors = code === 0 ? root.parse(output) : []
            clientRunner.run(["hyprctl", "-j", "clients"])
        }
    }

    ScriptRunner {
        id: clientRunner

        onFinished: (code, output, errors) => {
            root.covered = code === 0 ? root.resolve(root.parse(output), root.monitors) : ({})
            if (root.again) {
                root.again = false
                settle.restart()
            }
        }
    }
}
