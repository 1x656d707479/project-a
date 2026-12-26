import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "BarSettings.qml"

BarGroup {
    id: root

    objectName: "workspaceGroup"
    gap: BarSettings.groupGap
    inset: BarSettings.groupPadding

    MouseArea {
        id: groupMouse

        parent: root
        x: 0
        y: 0
        width: root.width
        height: root.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            for (let i = 0; i < tiles.count; ++i) {
                const tile = tiles.itemAt(i)
                if (tile && tile.hot)
                    Hyprland.dispatch("hl.dsp.focus({workspace=" + tile.modelData.id + "})")
            }
        }
    }

    Repeater {
        id: tiles

        model: ScriptModel {
            values: [...Hyprland.workspaces.values]
                .filter(ws => ws.id > 0)
                .sort((a, b) => a.id - b.id)
            objectProp: "id"
        }

        delegate: Rectangle {
            id: tile

            required property var modelData

            readonly property bool isActive: modelData.active
            readonly property real half: root.gap / 2
            readonly property real pointerX: groupMouse.mouseX - parent.x
            readonly property bool hot: groupMouse.containsMouse && pointerX >= x - half && pointerX < x + width + half
            readonly property int side: Math.max(BarSettings.buttonSize, BarSettings.groupHeight - 4)

            objectName: "workspaceButton" + modelData.id
            Layout.preferredWidth: Math.max(side, 22) + (isActive ? 4 : 0)
            Layout.preferredHeight: side
            radius: Theme.radius(BarSettings.buttonRadius)
            color: isActive
                ? Theme.accent
                : (tile.hot ? Theme.groupHover : "transparent")

            Behavior on Layout.preferredWidth {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: String(tile.modelData.id)
                color: tile.isActive ? Theme.bg : (tile.hot ? Theme.fg : Theme.subtle)
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: (tile.isActive) ? Theme.boldWeight : Font.Normal
            }
        }
    }
}
