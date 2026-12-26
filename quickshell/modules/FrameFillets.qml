import Quickshell
import QtQuick
import "Theme.qml"
import "SurfaceStyle.qml"
import "FrameState.qml"

Item {
    id: root

    property string monitorName: ""
    property real frameBorder: Theme.screenBorderWidth
    property real frameTop: 0

    readonly property var pieces: {
        FrameState.revision
        if (!Theme.magneticCorners || FrameState.movingOn(root.monitorName))
            return []
        return FrameGeometry.pieces(FrameState.windowsFor(root.monitorName), FrameGeometry.innerRect(root.width, root.height, root.frameBorder, root.frameTop), {
            tolerance: FrameState.gapsOut + 4,
            seam: FrameState.gapsIn * 2 + 4,
            fillet: Theme.fillet,
            rounding: FrameState.rounding
        })
    }

    Rectangle {
        x: 0
        y: 0
        width: FrameState.zone
        height: root.frameTop
        color: Qt.alpha(Theme.screenBorder, SurfaceStyle.bar)
    }

    Rectangle {
        x: root.width - FrameState.zone
        y: 0
        width: FrameState.zone
        height: root.frameTop
        color: Qt.alpha(Theme.screenBorder, SurfaceStyle.bar)
    }

    Repeater {
        model: ScriptModel {
            values: root.pieces
            objectProp: "key"
        }

        delegate: Item {
            id: piece

            required property var modelData

            Rectangle {
                visible: piece.modelData.kind === "bridge"
                x: piece.modelData.x
                y: piece.modelData.y
                width: piece.modelData.w || 0
                height: piece.modelData.h || 0
                color: Qt.alpha(Theme.screenBorder, SurfaceStyle.bar)
            }

            FrameCorner {
                visible: piece.modelData.kind !== "bridge"
                px: piece.modelData.x
                py: piece.modelData.y
                ax: piece.modelData.ax || 0
                ay: piece.modelData.ay || 0
                nx: piece.modelData.nx || 0
                ny: piece.modelData.ny || 0
                size: piece.modelData.r || 0
            }
        }
    }
}
