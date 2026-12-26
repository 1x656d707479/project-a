import QtQuick
import QtQuick.Effects
import "../"

Item {
    id: root

    property string iconName: ""
    property string kind: "file"
    property string label: ""
    property int size: 32
    readonly property string resolved: iconName.length > 0 ? IconResolver.sourceFor(iconName) : ""
    readonly property bool themed: icon.status === Image.Ready
    readonly property bool mono: IconResolver.isMono(resolved)

    width: size
    height: size

    Image {
        id: icon

        anchors.fill: parent
        visible: root.themed && !root.mono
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
        visible: root.themed && root.mono
        source: tint
        maskEnabled: true
        maskSource: icon
    }

    Item {
        anchors.fill: parent
        visible: !root.themed && root.kind === "folder"

        Rectangle {
            x: root.size * 0.06
            y: root.size * 0.14
            width: root.size * 0.42
            height: root.size * 0.24
            radius: Theme.radius(4)
            color: Qt.alpha(Theme.accent, 0.75)
        }

        Rectangle {
            x: root.size * 0.06
            y: root.size * 0.28
            width: root.size * 0.88
            height: root.size * 0.58
            radius: Theme.radius(5)
            color: Theme.accent
        }
    }

    Item {
        anchors.fill: parent
        visible: !root.themed && root.kind === "drive"

        Rectangle {
            x: root.size * 0.05
            y: root.size * 0.28
            width: root.size * 0.9
            height: root.size * 0.44
            radius: Theme.radius(5)
            color: Theme.surfaceStrong
            border.width: 1
            border.color: Theme.borderStrong
        }

        Rectangle {
            x: root.size * 0.78
            y: root.size * 0.45
            width: root.size * 0.1
            height: width
            radius: width / 2
            color: Theme.ok
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: root.size * 0.68
        height: root.size * 0.86
        visible: !root.themed && root.kind === "file"
        radius: Theme.radius(4)
        color: Theme.surfaceStrong
        border.width: 1
        border.color: Theme.borderStrong

        Text {
            textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.size * 0.1
            text: root.label.toUpperCase().slice(0, 4)
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Math.max(7, Math.round(root.size * 0.2))
            font.weight: Theme.boldWeight
        }
    }
}
