import QtQuick
import "../"

Item {
    id: root

    readonly property var ed: ShotEditorState
    property real fit: 1
    property real offsetX: 0
    property real offsetY: 0
    readonly property var picked: ed.selected >= 0 && ed.selected < ed.items.length ? ed.items[ed.selected] : null
    readonly property var grips: ed.gripsOf(picked)

    signal used()

    Repeater {
        model: root.grips.length

        Rectangle {
            id: grip

            required property int index
            readonly property var spot: root.grips[index] || ({ x: 0, y: 0 })
            property point from: Qt.point(0, 0)

            objectName: "shotGrip_" + index
            x: root.offsetX + (spot.x - root.ed.view.x) * root.fit - width / 2
            y: root.offsetY + (spot.y - root.ed.view.y) * root.fit - height / 2
            width: touch.pressed || touch.containsMouse ? 16 : 12
            height: width
            radius: width / 2
            color: Theme.accent
            border.width: 2
            border.color: Theme.pickerWhite

            MouseArea {
                id: touch

                anchors.fill: parent
                anchors.margins: -5
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.CrossCursor
                onPressed: (mouse) => {
                    grip.from = mapToItem(root, mouse.x, mouse.y)
                    root.ed.startResize(grip.index)
                }
                onPositionChanged: (mouse) => {
                    const now = mapToItem(root, mouse.x, mouse.y)
                    root.ed.resizeBy((now.x - grip.from.x) / root.fit, (now.y - grip.from.y) / root.fit)
                }
                onReleased: {
                    root.ed.endResize()
                    root.used()
                }
                onCanceled: root.ed.endResize()
            }
        }
    }
}
