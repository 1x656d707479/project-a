import Quickshell
import Quickshell.Wayland
import QtQuick
import "Theme.qml"
import "Privacy.qml"

Scope {
    id: root

    property var screens: []
    property bool suppressed: false
    readonly property int thickness: 3
    readonly property var edges: ["top", "bottom", "left", "right"]

    function targets(list, monitors) {
        const found = []
        list.forEach(screen => {
            if (monitors.indexOf(screen.name) >= 0)
                root.edges.forEach(edge => found.push({ screen: screen, edge: edge }))
        })
        return found
    }

    function areaStrips(list, areas) {
        const found = []
        const t = root.thickness
        areas.forEach(area => {
            const screen = list.find(s => s.name === area.monitor)
            if (!screen)
                return
            if (area.y >= t)
                found.push({ screen: screen, x: area.x - t, y: area.y - t, w: area.w + 2 * t, h: t })
            if (area.y + area.h + t <= screen.height)
                found.push({ screen: screen, x: area.x - t, y: area.y + area.h, w: area.w + 2 * t, h: t })
            if (area.x >= t)
                found.push({ screen: screen, x: area.x - t, y: area.y, w: t, h: area.h })
            if (area.x + area.w + t <= screen.width)
                found.push({ screen: screen, x: area.x + area.w, y: area.y, w: t, h: area.h })
        })
        return found
    }

    Variants {
        model: root.suppressed ? [] : root.areaStrips(root.screens, Privacy.frameAreas)

        PanelWindow {
            id: box

            required property var modelData

            screen: modelData.screen
            color: Qt.alpha(Theme.privacy, 0.75)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-share-frame"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: Math.max(1, box.modelData.w)
            implicitHeight: Math.max(1, box.modelData.h)
            mask: Region {}

            margins {
                left: Math.max(0, Math.round(box.modelData.x))
                top: Math.max(0, Math.round(box.modelData.y))
            }

            anchors {
                top: true
                left: true
            }
        }
    }

    Variants {
        model: root.suppressed ? [] : root.targets(root.screens, Privacy.frameMonitors)

        PanelWindow {
            id: strip

            required property var modelData
            readonly property string edge: modelData.edge
            readonly property bool flat: edge === "top" || edge === "bottom"

            screen: modelData.screen
            color: Qt.alpha(Theme.privacy, 0.75)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-share-frame"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: strip.flat ? strip.modelData.screen.width : root.thickness
            implicitHeight: strip.flat ? root.thickness : strip.modelData.screen.height
            mask: Region {}

            anchors {
                top: strip.edge !== "bottom"
                bottom: strip.edge !== "top"
                left: strip.edge !== "right"
                right: strip.edge !== "left"
            }
        }
    }
}
