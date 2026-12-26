import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "system"
import "BarPlace.qml"
import "PopupStyle.qml"

PopupWindow {
    id: panel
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
    implicitWidth: 300 + Theme.fillet
    implicitHeight: body.implicitHeight + 24 + Theme.fillet
    color: "transparent"

    property int brightness: 50

    function set(value) {
        const next = Math.max(5, Math.min(100, Math.round(value)))
        brightness = next
        OsdState.markInternal("brightness")
        Quickshell.execDetached(["brightnessctl", "set", next + "%"])
    }

    function back() {
        UiState.brightnessPanelOpen = false
        UiState.settingsOpen = true
    }

    Process {
        id: getBrightness
        command: ["brightnessctl", "-m"]
        stdout: SplitParser {
            onRead: (line) => {
                const parts = line.split(",")
                if (parts.length > 3) panel.brightness = parseInt(parts[3]) || 0
            }
        }
    }

    Timer {
        interval: 1000
        running: panel.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: getBrightness.running = true
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.brightnessPanelOpen

        PopupView {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            values: ({ light: panel })
            view: PopupStyle.view("brightness") === "line" ? "BrightnessViewLine.qml" : "BrightnessViewScale.qml"
        }
    }
}
