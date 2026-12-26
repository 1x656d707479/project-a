import QtQuick
import QtQuick.Shapes
import "."

LinearGradient {
    id: grad

    property real w: 0
    property real h: 0
    property color base: Theme.popupBg
    property real alpha: 1
    readonly property color tinted: BackdropSampler.mimic(base)

    readonly property bool active: GradientStyle.enabled
    readonly property real rad: GradientStyle.effectiveAngle * Math.PI / 180
    readonly property real dx: Math.cos(rad)
    readonly property real dy: Math.sin(rad)
    readonly property real half: Math.max(1, (Math.abs(w * dx) + Math.abs(h * dy)) / 2)
    readonly property real shift: GradientStyle.shiftOffset * half * 4

    x1: w / 2 - dx * half + dx * shift
    y1: h / 2 - dy * half + dy * shift
    x2: w / 2 + dx * half + dx * shift
    y2: h / 2 + dy * half + dy * shift
    spread: GradientStyle.motion === "shift" ? ShapeGradient.ReflectSpread : ShapeGradient.PadSpread

    GradientStop {
        position: 0
        color: Qt.alpha(grad.active ? GradientStyle.stopColor(0, grad.tinted) : grad.tinted, grad.alpha)
    }

    GradientStop {
        position: GradientStyle.stops === 3 ? 0.5 : 1
        color: Qt.alpha(grad.active ? GradientStyle.stopColor(1, grad.tinted) : grad.tinted, grad.alpha)
    }

    GradientStop {
        position: 1
        color: Qt.alpha(grad.active ? GradientStyle.stopColor(GradientStyle.stops === 3 ? 2 : 1, grad.tinted) : grad.tinted, grad.alpha)
    }
}
