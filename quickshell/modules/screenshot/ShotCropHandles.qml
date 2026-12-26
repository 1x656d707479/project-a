import QtQuick
import "../"

Item {
    id: root

    readonly property var ed: ShotEditorState
    property real fit: 1
    property rect wanted: Qt.rect(0, 0, 0, 0)
    property bool pulling: false
    readonly property var grips: [[-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]]

    signal used()

    function preview(side, dx, dy) {
        wanted = ed.edged(ed.view, side[0] < 0 ? dx / fit : 0, side[1] < 0 ? dy / fit : 0, side[0] > 0 ? dx / fit : 0, side[1] > 0 ? dy / fit : 0)
        pulling = true
    }

    function apply() {
        if (!pulling)
            return
        pulling = false
        ed.setEdges(wanted)
        used()
    }

    ShotOutline {
        visible: root.pulling
        x: (root.wanted.x - root.ed.view.x) * root.fit
        y: (root.wanted.y - root.ed.view.y) * root.fit
        width: root.wanted.width * root.fit
        height: root.wanted.height * root.fit
    }

    Repeater {
        model: root.grips

        Rectangle {
            id: grip

            required property var modelData
            required property int index
            property point from: Qt.point(0, 0)

            objectName: "shotCropGrip_" + index
            x: (modelData[0] + 1) / 2 * root.width - width / 2
            y: (modelData[1] + 1) / 2 * root.height - height / 2
            width: 16
            height: 16
            radius: Theme.radius(8)
            color: Theme.accent
            border.width: 1
            border.color: Qt.alpha(Theme.pickerBlack, 0.6)

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                preventStealing: true
                cursorShape: grip.modelData[0] === 0 ? Qt.SizeVerCursor : (grip.modelData[1] === 0 ? Qt.SizeHorCursor : (grip.modelData[0] === grip.modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor))
                onPressed: (mouse) => grip.from = mapToItem(root, mouse.x, mouse.y)
                onPositionChanged: (mouse) => {
                    const now = mapToItem(root, mouse.x, mouse.y)
                    root.preview(grip.modelData, now.x - grip.from.x, now.y - grip.from.y)
                }
                onReleased: root.apply()
                onCanceled: root.pulling = false
            }
        }
    }
}
