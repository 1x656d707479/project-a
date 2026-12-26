import QtQuick
import QtQuick.Shapes
import "Theme.qml"
import "SurfaceStyle.qml"

Item {
    id: corner

    property real px: 0
    property real py: 0
    property real ax: 0
    property real ay: 0
    property real nx: 0
    property real ny: 0
    property real size: 0

    readonly property real span: Math.max(0, size)
    readonly property real cx: px + (ax + nx) * span
    readonly property real cy: py + (ay + ny) * span

    x: Math.min(px, cx)
    y: Math.min(py, cy)
    width: span
    height: span
    opacity: 0
    visible: span > 0.5

    Component.onCompleted: opacity = 1

    Behavior on opacity {
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    Shape {
        anchors.fill: parent
        antialiasing: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: Qt.alpha(Theme.screenBorder, SurfaceStyle.bar)
            strokeColor: "transparent"
            strokeWidth: -1

            startX: corner.px - corner.x
            startY: corner.py - corner.y

            PathLine {
                x: corner.px + corner.nx * corner.span - corner.x
                y: corner.py + corner.ny * corner.span - corner.y
            }
            PathArc {
                x: corner.px + corner.ax * corner.span - corner.x
                y: corner.py + corner.ay * corner.span - corner.y
                radiusX: corner.span
                radiusY: corner.span
                direction: corner.ax * corner.ny - corner.ay * corner.nx > 0 ? PathArc.Clockwise : PathArc.Counterclockwise
            }
            PathLine {
                x: corner.px - corner.x
                y: corner.py - corner.y
            }
        }
    }
}
