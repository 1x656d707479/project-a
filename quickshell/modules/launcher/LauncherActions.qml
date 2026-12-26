import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: panel

    readonly property bool shown: LauncherState.actionsOpen && !LauncherState.aliasTarget

    visible: shown
    width: 250
    readonly property real room: parent ? parent.height - 54 : 300

    height: Math.max(44, Math.min(Math.min(LauncherState.actionList.length, 10) * 32 + 12, room))
    radius: Theme.radius(12)
    color: Theme.surfaceRaised
    border.width: 1
    border.color: Theme.borderStrong

    ListView {
        id: list

        anchors.fill: parent
        anchors.margins: 6
        clip: true
        spacing: 0
        boundsBehavior: Flickable.StopAtBounds
        model: LauncherState.actionList
        currentIndex: LauncherState.actionSelected
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            id: item

            required property var modelData
            required property int index
            readonly property bool picked: index === LauncherState.actionSelected

            width: parent.width
            height: 32
            radius: Theme.radius(8)
            color: picked ? Theme.launcherSelection : (itemMouse.containsMouse ? Theme.surfaceHover : "transparent")

            Row {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Item {
                    width: 18
                    height: parent.height

                    AppIcon {
                        visible: String(item.modelData.icon || "").length > 0
                        anchors.centerIn: parent
                        size: 16
                        name: String(item.modelData.icon || "")
                    }

                    Text {
                        textFormat: Text.PlainText
                        visible: String(item.modelData.icon || "").length === 0
                        anchors.centerIn: parent
                        text: String(item.modelData.glyph || "")
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    width: parent.width - 26
                    height: parent.height
                    text: LauncherState.confirming === item.modelData.id
                          ? UiState.tr("Подтвердить: ", "Confirm: ") + item.modelData.title
                          : item.modelData.title
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }

            MouseArea {
                id: itemMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: LauncherState.actionSelected = item.index
                onClicked: LauncherState.runAction(item.modelData)
            }
        }
    }
}
