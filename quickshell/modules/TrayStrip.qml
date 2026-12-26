import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "TrayState.qml"

Rectangle {
    id: root

    property real windowX: 0
    readonly property int shownCount: SystemTray.items.values.filter(i => i && i.status !== Status.Passive).length

    objectName: "trayStrip"
    visible: root.shownCount > 0
    Layout.fillWidth: true
    Layout.preferredHeight: root.visible ? 38 : 0
    implicitHeight: 38
    radius: Theme.radius(10)
    color: Theme.surfaceRow

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 10

        Text {
            textFormat: Text.PlainText
            text: "󰀻"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: UiState.tr("Приложения на фоне", "Background apps")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            elide: Text.ElideRight
        }

        Row {
            spacing: 8

            Repeater {
                model: SystemTray.items

                delegate: Rectangle {
                    id: cell

                    required property var modelData
                    required property int index

                    objectName: "trayItem" + cell.index
                    visible: cell.modelData.status !== Status.Passive
                    width: 26
                    height: 26
                    radius: Theme.radius(8)
                    color: cellMouse.containsMouse ? Theme.surfaceHover : "transparent"

                    function openMenu() {
                        TrayState.openFor(cell.modelData, cell.mapToItem(null, cell.width / 2, 0).x + root.windowX)
                    }

                    Image {
                        id: glyph

                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        source: cell.modelData.icon
                        sourceSize: Qt.size(36, 36)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        visible: glyph.status !== Image.Ready
                        text: String(cell.modelData.title || cell.modelData.id || "?").charAt(0).toUpperCase()
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.weight: Theme.boldWeight
                    }

                    Rectangle {
                        visible: cell.modelData.status === Status.NeedsAttention
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 3
                        width: 6
                        height: 6
                        radius: width / 2
                        color: Theme.danger
                    }

                    MouseArea {
                        id: cellMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.MiddleButton) {
                                cell.modelData.secondaryActivate()
                            } else if (mouse.button === Qt.RightButton || cell.modelData.onlyMenu) {
                                cell.openMenu()
                            } else {
                                TrayState.focusApp(cell.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
