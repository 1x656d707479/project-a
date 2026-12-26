import QtQuick
import QtQuick.Shapes
import "."

Item {
    id: rect

    property real radius: 0
    property color base: Theme.popupBg
    property real alpha: 1
    readonly property real r: Math.max(0, Math.min(radius, width / 2, height / 2))

    Rectangle {
        id: maskRect

        anchors.fill: parent
        visible: false
        radius: rect.r
        color: Theme.bg
        layer.enabled: SurfaceStyle.frost && rect.alpha < 1
    }

    FrostedFill {
        anchors.fill: parent
        alpha: rect.alpha
        maskItem: maskRect
    }

    Rectangle {
        anchors.fill: parent
        visible: !GradientStyle.enabled
        radius: rect.r
        color: Qt.alpha(BackdropSampler.mimic(rect.base), rect.alpha)
    }

    Shape {
        visible: GradientStyle.enabled
        anchors.fill: parent
        antialiasing: true
        preferredRendererType: GradientStyle.moving ? Shape.GeometryRenderer : Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            strokeWidth: -1
            fillGradient: SurfaceGradient {
                w: rect.width
                h: rect.height
                base: rect.base
                alpha: rect.alpha
            }

            startX: rect.r
            startY: 0
            PathLine { x: rect.width - rect.r; y: 0 }
            PathArc { x: rect.width; y: rect.r; radiusX: rect.r; radiusY: rect.r }
            PathLine { x: rect.width; y: rect.height - rect.r }
            PathArc { x: rect.width - rect.r; y: rect.height; radiusX: rect.r; radiusY: rect.r }
            PathLine { x: rect.r; y: rect.height }
            PathArc { x: 0; y: rect.height - rect.r; radiusX: rect.r; radiusY: rect.r }
            PathLine { x: 0; y: rect.r }
            PathArc { x: rect.r; y: 0; radiusX: rect.r; radiusY: rect.r }
        }
    }
}
