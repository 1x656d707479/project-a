import QtQuick
import QtQuick.Shapes
import "../"
import "../system"

Item {
    id: outline

    property color fill: "transparent"
    property real corner: 0
    readonly property string look: ShotEditorState.outline
    readonly property bool dashed: look !== "solid"
    readonly property int cycle: 500
    readonly property bool moving: look === "ants" && !AccessibilitySettings.values.reduceMotion

    Rectangle {
        anchors.fill: parent
        color: outline.fill
        radius: outline.corner
        border.width: outline.dashed ? 0 : 2
        border.color: Theme.accent

        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            visible: !outline.dashed
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Theme.pickerBlack, 0.6)
            radius: outline.corner
        }
    }

    Shape {
        anchors.fill: parent
        visible: outline.dashed && outline.width > 2 && outline.height > 2

        ShapePath {
            strokeColor: Qt.alpha(Theme.pickerBlack, 0.6)
            strokeWidth: 2
            fillColor: "transparent"

            PathRectangle {
                x: 1
                y: 1
                width: Math.max(0, outline.width - 2)
                height: Math.max(0, outline.height - 2)
                radius: outline.corner
            }
        }

        ShapePath {
            id: dashes

            strokeColor: Theme.accent
            strokeWidth: 2
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            capStyle: ShapePath.FlatCap
            fillColor: "transparent"

            PathRectangle {
                x: 1
                y: 1
                width: Math.max(0, outline.width - 2)
                height: Math.max(0, outline.height - 2)
                radius: outline.corner
            }
        }
    }

    NumberAnimation {
        target: dashes
        property: "dashOffset"
        from: 7
        to: 0
        duration: outline.cycle
        loops: Animation.Infinite
        running: outline.visible && outline.moving
    }
}
