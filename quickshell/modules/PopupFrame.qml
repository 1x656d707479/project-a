import QtQuick
import QtQuick.Shapes
import "Theme.qml"
import "UiState.qml"
import "SurfaceStyle.qml"
import "GradientStyle.qml"

Item {
    id: frame

    property bool open: false
    property real progress: open ? 1 : 0
    property int radius: Theme.radius(18)
    property int duration: 260
    property bool animateSize: true
    property bool rightSide: false
    property bool centered: false
    property bool flatLeft: false
    property bool escapeCloses: true
    property bool bordered: false
    property bool toBottom: false
    property int cornerRadius: 0
    property bool slide: false
    property bool reportsHeight: false

    readonly property int fillet: (rightSide || centered) ? Theme.fillet : 0
    readonly property int leftInset: flatLeft ? 0 : fillet
    readonly property int rightInset: centered ? fillet : 0
    readonly property int bottomInset: ((rightSide && !toBottom) || (centered && flatLeft)) ? fillet : 0

    readonly property real vProgress: slide ? 1 : progress
    readonly property real slideX: slide ? Math.round((1 - progress) * frame.width) : 0

    readonly property real bodyWidth: frame.width - leftInset - rightInset
    property real wantedHeight: -1
    property real heldHeight: 0
    readonly property bool sizeAnimates: frame.animateSize && frame.open && frame.progress === 1
    readonly property real bodyHeight: (frame.wantedHeight >= 0 ? frame.wantedHeight : frame.height) - bottomInset
    readonly property real windowHeight: Math.max(frame.wantedHeight, frame.heldHeight)
    property real shownHeight: bodyHeight

    onWantedHeightChanged: {
        if (frame.wantedHeight < frame.heldHeight && frame.sizeAnimates) {
            holdTimer.restart()
            return
        }
        holdTimer.stop()
        frame.heldHeight = frame.wantedHeight
    }

    Timer {
        id: holdTimer
        interval: 270
        onTriggered: frame.heldHeight = frame.wantedHeight
    }

    Behavior on shownHeight {
        enabled: frame.sizeAnimates
        NumberAnimation { duration: 260; easing.type: Easing.InOutCubic }
    }

    readonly property real reportedHeight: (frame.rightSide || frame.reportsHeight) && frame.open && !frame.toBottom ? frame.bodyHeight : 0
    onReportedHeightChanged: UiState.reportPopupHeight(frame, frame.reportedHeight)

    default property alias content: holder.data

    clip: true

    focus: true
    Keys.onEscapePressed: (event) => {
        if (!frame.escapeCloses)
            return
        UiState.closePopups()
        UiState.launcherOpen = false
        event.accepted = true
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: frame.open && frame.escapeCloses
        onActivated: {
            UiState.closePopups()
            UiState.launcherOpen = false
        }
    }

    Behavior on progress {
        NumberAnimation { duration: frame.duration; easing.type: Easing.InOutCubic }
    }

    Rectangle {
        visible: !frame.rightSide && !frame.centered
        x: 0
        y: -frame.radius
        width: frame.width
        height: Math.round((frame.shownHeight + frame.bottomInset) * frame.vProgress) + frame.radius
        radius: frame.radius
        color: "transparent"
        border.width: frame.bordered ? 1 : 0
        border.color: Theme.popupBorder
        transform: Translate { x: frame.slideX }

        GradientRect {
            z: -1
            anchors.fill: parent
            radius: parent.radius
            alpha: SurfaceStyle.popups
        }
    }

    FrostedFill {
        anchors.fill: shape
        visible: shape.visible && usable
        alpha: SurfaceStyle.popups
        maskItem: shape
        transform: Translate { x: frame.slideX }
    }

    Shape {
        id: shape
        visible: frame.rightSide && !frame.toBottom
        anchors.fill: parent
        transform: Translate { x: frame.slideX }
        antialiasing: true
        preferredRendererType: GradientStyle.moving ? Shape.GeometryRenderer : Shape.CurveRenderer

        readonly property real w: frame.width
        readonly property real f: frame.fillet
        readonly property real h: Math.round(frame.shownHeight * frame.vProgress)

        readonly property real rt: Math.max(0, Math.min(f, h / 2))
        readonly property real rf: rt
        readonly property real rb: Math.max(0, Math.min(frame.radius, h / 2))

        ShapePath {
            fillGradient: SurfaceGradient {
                w: shape.w
                h: shape.h
                alpha: SurfaceStyle.popups
            }
            strokeColor: "transparent"
            strokeWidth: -1

            startX: shape.f - shape.rt
            startY: 0
            PathLine { x: shape.w; y: 0 }
            PathLine { x: shape.w; y: shape.h + shape.rf }
            PathArc {
                x: shape.w - shape.rf; y: shape.h
                radiusX: shape.rf; radiusY: shape.rf
                direction: PathArc.Counterclockwise
            }
            PathLine { x: shape.f + shape.rb; y: shape.h }
            PathArc {
                x: shape.f; y: shape.h - shape.rb
                radiusX: shape.rb; radiusY: shape.rb
                direction: PathArc.Clockwise
            }
            PathLine { x: shape.f; y: shape.rt }
            PathArc {
                x: shape.f - shape.rt; y: 0
                radiusX: shape.rt; radiusY: shape.rt
                direction: PathArc.Counterclockwise
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: frame.bordered ? Theme.popupBorder : "transparent"
            strokeWidth: 1

            startX: shape.f - shape.rt
            startY: 0
            PathArc {
                x: shape.f; y: shape.rt
                radiusX: shape.rt; radiusY: shape.rt
                direction: PathArc.Clockwise
            }
            PathLine { x: shape.f; y: shape.h - shape.rb }
            PathArc {
                x: shape.f + shape.rb; y: shape.h
                radiusX: shape.rb; radiusY: shape.rb
                direction: PathArc.Counterclockwise
            }
            PathLine { x: shape.w - shape.rf; y: shape.h }
            PathArc {
                x: shape.w; y: shape.h + shape.rf
                radiusX: shape.rf; radiusY: shape.rf
                direction: PathArc.Clockwise
            }
        }
    }

    FrostedFill {
        anchors.fill: cShape
        visible: cShape.visible && usable
        alpha: SurfaceStyle.popups
        maskItem: cShape
        transform: Translate { x: frame.slideX }
    }

    Shape {
        id: cShape
        visible: frame.centered
        anchors.fill: parent
        transform: Translate { x: frame.slideX }
        antialiasing: true
        preferredRendererType: GradientStyle.moving ? Shape.GeometryRenderer : Shape.CurveRenderer

        readonly property real w: frame.width
        readonly property real f: frame.fillet
        readonly property real h: Math.round(frame.shownHeight * frame.vProgress)
        readonly property real rt: Math.max(0, Math.min(f, h / 2))
        readonly property real rb: Math.max(0, Math.min(frame.radius, h / 2))
        readonly property real lf: frame.flatLeft ? 0 : f
        readonly property real rtl: frame.flatLeft ? 0 : rt
        readonly property real bx: frame.flatLeft ? rt : f + rb
        readonly property real ex: frame.flatLeft ? 0 : f
        readonly property real ey: frame.flatLeft ? h + rt : h - rb
        readonly property real er: frame.flatLeft ? rt : rb

        ShapePath {
            fillGradient: SurfaceGradient {
                w: cShape.w
                h: cShape.h
                alpha: SurfaceStyle.popups
            }
            strokeColor: "transparent"
            strokeWidth: -1

            startX: cShape.lf - cShape.rtl
            startY: 0
            PathLine { x: cShape.w - cShape.f + cShape.rt; y: 0 }
            PathArc {
                x: cShape.w - cShape.f; y: cShape.rt
                radiusX: cShape.rt; radiusY: cShape.rt
                direction: PathArc.Counterclockwise
            }
            PathLine { x: cShape.w - cShape.f; y: cShape.h - cShape.rb }
            PathArc {
                x: cShape.w - cShape.f - cShape.rb; y: cShape.h
                radiusX: cShape.rb; radiusY: cShape.rb
                direction: PathArc.Clockwise
            }
            PathLine { x: cShape.bx; y: cShape.h }
            PathArc {
                x: cShape.ex; y: cShape.ey
                radiusX: cShape.er; radiusY: cShape.er
                direction: frame.flatLeft ? PathArc.Counterclockwise : PathArc.Clockwise
            }
            PathLine { x: cShape.lf; y: cShape.rtl }
            PathArc {
                x: cShape.lf - cShape.rtl; y: 0
                radiusX: cShape.rtl; radiusY: cShape.rtl
                direction: PathArc.Counterclockwise
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: frame.bordered ? Theme.popupBorder : "transparent"
            strokeWidth: 1

            startX: cShape.w - cShape.f + cShape.rt
            startY: 0
            PathArc {
                x: cShape.w - cShape.f; y: cShape.rt
                radiusX: cShape.rt; radiusY: cShape.rt
                direction: PathArc.Counterclockwise
            }
            PathLine { x: cShape.w - cShape.f; y: cShape.h - cShape.rb }
            PathArc {
                x: cShape.w - cShape.f - cShape.rb; y: cShape.h
                radiusX: cShape.rb; radiusY: cShape.rb
                direction: PathArc.Clockwise
            }
            PathLine { x: cShape.bx; y: cShape.h }
            PathArc {
                x: cShape.ex; y: cShape.ey
                radiusX: cShape.er; radiusY: cShape.er
                direction: frame.flatLeft ? PathArc.Counterclockwise : PathArc.Clockwise
            }
            PathLine { x: cShape.lf; y: cShape.rtl }
            PathArc {
                x: cShape.lf - cShape.rtl; y: 0
                radiusX: cShape.rtl; radiusY: cShape.rtl
                direction: PathArc.Counterclockwise
            }
        }
    }

    FrostedFill {
        anchors.fill: bShape
        visible: bShape.visible && usable
        alpha: SurfaceStyle.popups
        maskItem: bShape
        transform: Translate { x: frame.slideX }
    }

    Shape {
        id: bShape
        visible: frame.rightSide && frame.toBottom
        anchors.fill: parent
        antialiasing: true
        preferredRendererType: GradientStyle.moving ? Shape.GeometryRenderer : Shape.CurveRenderer
        transform: Translate { x: frame.slideX }

        readonly property real w: frame.width
        readonly property real f: frame.fillet
        readonly property real h: Math.round(frame.shownHeight * frame.vProgress)
        readonly property real rt: Math.max(0, Math.min(f, h / 2))
        readonly property real rf: rt
        readonly property real rc: Math.max(0, Math.min(frame.cornerRadius, h / 2, w - f))

        ShapePath {
            fillGradient: SurfaceGradient {
                w: bShape.w
                h: bShape.h
                alpha: SurfaceStyle.popups
            }
            strokeColor: "transparent"
            strokeWidth: -1

            startX: bShape.f - bShape.rt
            startY: 0
            PathLine { x: bShape.w; y: 0 }
            PathLine { x: bShape.w; y: bShape.h - bShape.rc }
            PathArc {
                x: bShape.w - bShape.rc; y: bShape.h
                radiusX: bShape.rc; radiusY: bShape.rc
                direction: PathArc.Clockwise
            }
            PathLine { x: bShape.f - bShape.rf; y: bShape.h }
            PathArc {
                x: bShape.f; y: bShape.h - bShape.rf
                radiusX: bShape.rf; radiusY: bShape.rf
                direction: PathArc.Counterclockwise
            }
            PathLine { x: bShape.f; y: bShape.rt }
            PathArc {
                x: bShape.f - bShape.rt; y: 0
                radiusX: bShape.rt; radiusY: bShape.rt
                direction: PathArc.Counterclockwise
            }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: frame.bordered ? Theme.popupBorder : "transparent"
            strokeWidth: 1

            startX: bShape.f - bShape.rt
            startY: 0
            PathArc {
                x: bShape.f; y: bShape.rt
                radiusX: bShape.rt; radiusY: bShape.rt
                direction: PathArc.Clockwise
            }
            PathLine { x: bShape.f; y: bShape.h - bShape.rf }
            PathArc {
                x: bShape.f - bShape.rf; y: bShape.h
                radiusX: bShape.rf; radiusY: bShape.rf
                direction: PathArc.Clockwise
            }
        }
    }

    Item {
        id: reveal
        transform: Translate { x: frame.slideX }
        x: frame.leftInset
        width: frame.bodyWidth
        height: Math.round(frame.shownHeight * frame.vProgress)
        clip: true

        Item {
            id: holder
            width: frame.bodyWidth
            height: frame.bodyHeight
            y: reveal.height - frame.shownHeight
            opacity: Math.min(1, frame.progress * 1.8)
        }
    }
}
