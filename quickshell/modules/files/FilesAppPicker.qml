import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "FilesApps.qml"
import "FilesStyle.qml"

Item {
    id: root

    property string path: ""

    signal closed()

    visible: false

    function ask(target) {
        path = target
        FilesApps.loadAll()
        visible = true
        Qt.callLater(() => {
            if (holder.item)
                holder.item.openList()
        })
    }

    function close() {
        visible = false
        closed()
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, 0.65)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(root.width - 40, 480)
        height: column.implicitHeight + 36
        radius: Theme.radius(14)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 12

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: UiState.tr("Открыть с помощью", "Open with")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Theme.boldWeight
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: root.path
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideMiddle
            }

            Loader {
                id: holder

                Layout.fillWidth: true
                Layout.preferredHeight: 34
                active: root.visible

                sourceComponent: KitDropdown {
                    objectName: "appPicker"
                    options: FilesApps.allIds
                    labels: FilesApps.allLabels
                    maxRows: 8
                    placeholder: UiState.tr("Найти среди всех установленных приложений", "Search among all installed applications")
                    onPicked: (id) => {
                        const target = root.path
                        root.close()
                        FilesApps.launch(id, target)
                    }
                    onOpenChanged: {
                        if (!open && root.visible)
                            Qt.callLater(() => {
                                if (!open)
                                    root.close()
                            })
                    }
                }
            }
        }
    }
}
