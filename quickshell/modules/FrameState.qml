pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "Theme.qml"
import "ScriptRunner.qml"

Item {
    id: root

    property var windows: ({})
    property var fullscreen: ({})
    property var moving: ({})
    property int revision: 0
    property int gapsOut: 0
    property int gapsIn: 0
    property int rounding: 0
    readonly property bool active: Theme.screenBorderEnabled
    readonly property int zone: active ? Math.max(0, Theme.screenBorderWidth - gapsOut) : 0

    Binding {
        target: Theme
        property: "frameZone"
        value: root.zone
    }

    function fullscreenOn(name) {
        return fullscreen[name] === true
    }

    function movingOn(name) {
        return moving[name] === true
    }

    function windowsFor(name) {
        return windows[name] || []
    }

    function readOptions() {
        gapRunner.run(["hyprctl", "-j", "getoption", "general:gaps_out"])
    }

    function consume(line) {
        let snapshot = null
        try {
            snapshot = JSON.parse(line)
        } catch (e) {
            return
        }
        const monitors = FrameGeometry.monitorMap(snapshot.monitors || [])
        windows = FrameGeometry.buildWindows(snapshot.clients || [], monitors)
        fullscreen = FrameGeometry.fullscreenMonitors(snapshot.clients || [], monitors)
        const sliding = {}
        for (const m of snapshot.monitors || [])
            sliding[m.name] = m.moving === true
        moving = sliding
        revision++
    }

    onActiveChanged: {
        if (active) {
            readOptions()
        } else {
            windows = ({})
            fullscreen = ({})
            moving = ({})
            revision++
        }
    }

    Component.onCompleted: readOptions()

    Process {
        command: [PaBin.path, "frame-watch"]
        running: root.active && Theme.magneticCorners
        stdout: SplitParser {
            onRead: line => root.consume(line)
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.readOptions()
        }
    }

    ScriptRunner {
        id: gapRunner
        onFinished: (code, output, errors) => {
            if (code === 0)
                root.gapsOut = FrameGeometry.parseGap(output)
            roundingRunner.run(["hyprctl", "-j", "getoption", "decoration:rounding"])
        }
    }

    ScriptRunner {
        id: roundingRunner
        onFinished: (code, output, errors) => {
            if (code === 0)
                root.rounding = FrameGeometry.parseInt0(output)
            gapsInRunner.run(["hyprctl", "-j", "getoption", "general:gaps_in"])
        }
    }

    ScriptRunner {
        id: gapsInRunner
        onFinished: (code, output, errors) => {
            if (code === 0)
                root.gapsIn = FrameGeometry.parseGap(output)
        }
    }
}
