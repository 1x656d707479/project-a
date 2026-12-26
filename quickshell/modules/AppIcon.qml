import QtQuick
import QtQuick.Effects
import "Theme.qml"
import "IconResolver.qml"

Item {
    id: root

    property string name: ""
    property int size: 28
    readonly property string resolved: IconResolver.sourceFor(name)
    readonly property bool ready: image.status === Image.Ready
    readonly property bool mono: IconResolver.isMono(resolved)

    width: size
    height: size

    Image {
        id: image

        anchors.fill: parent
        visible: root.ready && !root.mono
        layer.enabled: root.mono
        source: root.resolved
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
    }

    Rectangle {
        id: tint

        anchors.fill: parent
        visible: false
        layer.enabled: root.mono
        color: Theme.fg
    }

    MultiEffect {
        anchors.fill: parent
        visible: root.ready && root.mono
        source: tint
        maskEnabled: true
        maskSource: image
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.ready
        radius: Theme.radius(8)
        color: Theme.surface
        border.width: 1
        border.color: Theme.borderStrong

        Text {
            anchors.centerIn: parent
            text: "?"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(10, root.size * 0.5)
            font.weight: Theme.boldWeight
        }
    }
}
