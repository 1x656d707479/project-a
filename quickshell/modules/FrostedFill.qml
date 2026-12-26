import QtQuick
import QtQuick.Effects
import "."
import "system"

Item {
    id: frost

    property Item maskItem: null
    property real alpha: 1
    readonly property bool usable: SurfaceStyle.frost && AccessibilitySettings.values.reduceBlur !== true && WallpaperManager.sourceType === "static" && WallpaperManager.source.length > 0 && alpha < 1
    readonly property url imageUrl: usable ? "file://" + String(WallpaperManager.source).split("/").map(encodeURIComponent).join("/") : ""

    visible: usable && maskItem !== null && picture.status === Image.Ready

    Image {
        id: picture

        anchors.fill: parent
        visible: false
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(256, 160)
        source: frost.imageUrl
    }

    MultiEffect {
        anchors.fill: parent
        source: picture
        autoPaddingEnabled: false
        blurEnabled: true
        blur: SurfaceStyle.frostAmount
        blurMax: 48
        maskEnabled: frost.maskItem !== null
        maskThresholdMin: 0.1
        maskSpreadAtMin: 0.1
        maskThresholdMax: 1
        maskSource: maskCopy
    }

    ShaderEffectSource {
        id: maskCopy

        visible: false
        live: true
        hideSource: false
        sourceItem: frost.maskItem
    }
}
