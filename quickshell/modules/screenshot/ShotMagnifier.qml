import QtQuick
import QtQuick.Effects
import "../"

Item {
    id: glass

    property Item source
    property real pixelX: 0
    property real pixelY: 0
    property real pointX: 0
    property real pointY: 0
    property string hex: ""
    property int samples: 15
    property int size: 150

    width: size
    height: size + caption.height + 8
    x: pointX + 28 + width > parent.width ? pointX - 28 - width : pointX + 28
    y: pointY - 28 - height < 0 ? pointY + 28 : pointY - 28 - height

    ShaderEffectSource {
        id: zoom

        width: glass.size
        height: glass.size
        sourceItem: glass.source
        sourceRect: Qt.rect(Math.floor(glass.pixelX) - (glass.samples - 1) / 2, Math.floor(glass.pixelY) - (glass.samples - 1) / 2, glass.samples, glass.samples)
        textureSize: Qt.size(glass.samples, glass.samples)
        smooth: false
        visible: false
    }

    Rectangle {
        id: round

        width: glass.size
        height: glass.size
        radius: width / 2
        color: Theme.pickerBlack
        layer.enabled: true
        visible: false
    }

    MultiEffect {
        width: glass.size
        height: glass.size
        source: zoom
        maskEnabled: true
        maskSource: round
    }

    Repeater {
        model: glass.samples - 1

        Item {
            required property int index

            readonly property real at: (index + 1) * glass.size / glass.samples
            readonly property real reach: Math.sqrt(Math.max(0, Math.pow(glass.size / 2, 2) - Math.pow(at - glass.size / 2, 2)))

            Rectangle {
                x: Math.round(parent.at)
                y: glass.size / 2 - parent.reach
                width: 1
                height: parent.reach * 2
                color: Qt.alpha(Theme.pickerWhite, 0.15)
            }

            Rectangle {
                x: glass.size / 2 - parent.reach
                y: Math.round(parent.at)
                width: parent.reach * 2
                height: 1
                color: Qt.alpha(Theme.pickerWhite, 0.15)
            }
        }
    }

    Rectangle {
        width: glass.size
        height: glass.size
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.pickerWhite

        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: width / 2
            color: "transparent"
            border.width: 1
            border.color: Theme.pickerBlack
        }
    }

    Rectangle {
        width: glass.size / glass.samples + 2
        height: width
        x: (glass.size - width) / 2
        y: x
        color: "transparent"
        border.width: 1
        border.color: Theme.pickerWhite

        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            color: "transparent"
            border.width: 1
            border.color: Theme.pickerBlack
        }
    }

    Rectangle {
        id: caption

        anchors.horizontalCenter: parent.horizontalCenter
        y: glass.size + 8
        width: position.implicitWidth + 16
        height: position.implicitHeight + 8
        radius: Theme.radius(8)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        Text {
            id: position

            anchors.centerIn: parent
            text: "X " + Math.floor(glass.pixelX) + "  Y " + Math.floor(glass.pixelY) + (glass.hex.length > 0 ? "  " + glass.hex : "")
            color: Theme.fg
            font.family: Theme.monoFamily
            font.pixelSize: 12
        }
    }
}
