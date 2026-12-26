import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

Item {
    id: arrange

    readonly property var rects: DisplaySettings.layoutRects()
    readonly property var frame: DisplayLayout.bounds(DisplaySettings.committedRects())
    readonly property var map: DisplayLayout.view(frame, width, height)
    readonly property bool busy: DisplaySettings.trial !== null

    function indexOf(name) {
        return DisplaySettings.monitors.findIndex(m => m.name === name) + 1
    }

    function sizeText(name) {
        const mon = DisplaySettings.monitors.find(m => m.name === name)
        return mon ? mon.width + "×" + mon.height : ""
    }

    function stepFor(event) {
        if (event.modifiers & Qt.ControlModifier)
            return 100
        if (event.modifiers & Qt.ShiftModifier)
            return 1
        return 10
    }

    Layout.fillWidth: true
    implicitHeight: 230
    activeFocusOnTab: true

    Keys.onPressed: (event) => {
        if (arrange.busy || DisplaySettings.selected.length === 0)
            return
        const name = DisplaySettings.selected
        const step = arrange.stepFor(event)
        if (event.key === Qt.Key_Left)
            DisplaySettings.nudgeDraft(name, -step, 0)
        else if (event.key === Qt.Key_Right)
            DisplaySettings.nudgeDraft(name, step, 0)
        else if (event.key === Qt.Key_Up)
            DisplaySettings.nudgeDraft(name, 0, -step)
        else if (event.key === Qt.Key_Down)
            DisplaySettings.nudgeDraft(name, 0, step)
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            DisplaySettings.applyDraft()
        else if (event.key === Qt.Key_Escape && DisplaySettings.hasDrafts)
            DisplaySettings.clearDraft()
        else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && event.key - Qt.Key_1 < DisplaySettings.monitors.length)
            DisplaySettings.selected = DisplaySettings.monitors[event.key - Qt.Key_1].name
        else
            return
        event.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius(12)
        color: Theme.surfaceInput
        border.width: arrange.activeFocus ? 2 : 1
        border.color: arrange.activeFocus ? Theme.accent : Theme.popupBorder
    }

    Repeater {
        model: ScriptModel {
            values: arrange.rects
            objectProp: "name"
        }

        delegate: Rectangle {
            id: tile

            required property var modelData

            readonly property bool picked: modelData.name === DisplaySettings.selected
            readonly property bool bad: picked && DisplaySettings.draft !== null && DisplaySettings.draftOverlaps()
            property real startX: 0
            property real startY: 0
            property real pressX: 0
            property real pressY: 0

            objectName: "arrangeTile_" + modelData.name
            x: arrange.map.ox + modelData.x * arrange.map.k
            y: arrange.map.oy + modelData.y * arrange.map.k
            width: Math.max(8, modelData.w * arrange.map.k)
            height: Math.max(8, modelData.h * arrange.map.k)
            radius: Theme.radius(6)
            color: bad ? Theme.surfaceDanger : (picked ? Theme.accent : Theme.surfaceRaised)
            border.width: picked ? 2 : 1
            border.color: bad ? Theme.danger : (picked ? Theme.fg : Theme.borderStrong)
            z: picked ? 2 : 1

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: arrange.indexOf(tile.modelData.name)
                    color: tile.picked ? Theme.bg : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.max(12, Math.min(28, tile.height * 0.3))
                    font.weight: Theme.boldWeight
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: tile.height > 56
                    text: tile.modelData.name
                    color: tile.picked ? Theme.bg : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: arrange.busy ? Qt.ArrowCursor : Qt.SizeAllCursor
                onPressed: (mouse) => {
                    arrange.forceActiveFocus()
                    DisplaySettings.selected = tile.modelData.name
                    const pos = DisplaySettings.positionOf(tile.modelData.name)
                    const at = mapToItem(arrange, mouse.x, mouse.y)
                    tile.startX = pos.x
                    tile.startY = pos.y
                    tile.pressX = at.x
                    tile.pressY = at.y
                }
                onPositionChanged: (mouse) => {
                    if (!pressed || arrange.busy)
                        return
                    const at = mapToItem(arrange, mouse.x, mouse.y)
                    DisplaySettings.setDraft(tile.modelData.name, tile.startX + (at.x - tile.pressX) / arrange.map.k, tile.startY + (at.y - tile.pressY) / arrange.map.k, DisplaySettings.snapPixels / arrange.map.k, (mouse.modifiers & Qt.ControlModifier) ? DisplaySettings.gridPixels : 0)
                }
            }
        }
    }
}
