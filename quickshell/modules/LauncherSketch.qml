import QtQuick
import "Theme.qml"

Column {
    id: sketch

    property string variant: "current"
    readonly property bool dense: variant !== "current"
    readonly property bool preview: variant !== "single"

    spacing: 6

    Rectangle {
        width: parent.width
        height: 30
        radius: Theme.radius(9)
        color: Theme.surfaceInput
    }

    Row {
        width: parent.width
        spacing: 8

        Column {
            width: sketch.preview ? parent.width * 0.62 : parent.width
            spacing: 3

            Repeater {
                model: sketch.dense ? 6 : 4

                Rectangle {
                    required property int index

                    width: parent.width
                    height: sketch.dense ? 24 : 36
                    radius: Theme.radius(8)
                    color: index === 0 ? Theme.surfaceSelected : Theme.surfaceRow

                    Rectangle {
                        x: 7
                        anchors.verticalCenter: parent.verticalCenter
                        width: sketch.dense ? 14 : 22
                        height: width
                        radius: Theme.radius(8)
                        color: Theme.accent
                    }

                    Rectangle {
                        x: 36
                        y: sketch.dense ? 10 : 11
                        width: parent.width * 0.35
                        height: 4
                        radius: height / 2
                        color: Theme.fg
                    }

                    Rectangle {
                        x: sketch.dense ? parent.width - width - 8 : 36
                        y: sketch.dense ? 10 : 22
                        width: parent.width * 0.2
                        height: 4
                        radius: height / 2
                        color: Theme.dim
                    }
                }
            }
        }

        Rectangle {
            visible: sketch.preview
            width: parent.width * 0.38 - 8
            height: 165
            radius: Theme.radius(9)
            color: Theme.surface
        }
    }
}
