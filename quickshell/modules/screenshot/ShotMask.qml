import QtQuick
import QtQuick.Effects

Item {
    id: mask

    property Item source
    property string kind: "blur"
    property real rx: 0
    property real ry: 0
    property real rw: 1
    property real rh: 1
    readonly property int cell: 12

    x: rx
    y: ry
    width: rw
    height: rh
    clip: true

    ShaderEffectSource {
        id: src

        anchors.fill: parent
        sourceItem: mask.source
        sourceRect: Qt.rect(mask.rx, mask.ry, mask.rw, mask.rh)
        textureSize: mask.kind === "pixel"
            ? Qt.size(Math.max(1, Math.round(mask.rw / mask.cell)), Math.max(1, Math.round(mask.rh / mask.cell)))
            : Qt.size(Math.max(1, Math.round(mask.rw / 4)), Math.max(1, Math.round(mask.rh / 4)))
        smooth: mask.kind !== "pixel"
        visible: mask.kind === "pixel"
    }

    MultiEffect {
        anchors.fill: parent
        visible: mask.kind === "blur"
        source: src
        blurEnabled: true
        blur: 1
        blurMax: 48
        autoPaddingEnabled: false
    }
}
