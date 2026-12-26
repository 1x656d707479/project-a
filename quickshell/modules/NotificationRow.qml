import Quickshell.Services.Notifications
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "system"
import "."

Rectangle {
    id: row

    property var notif: null
    property string iconSource: ""
    property string timeText: ""

    signal openRequested()
    signal dismissRequested()
    signal focused()

    implicitHeight: 76
    Layout.preferredHeight: 76
    radius: 0
    color: rowMouse.containsMouse || activeFocus ? Theme.surfaceHover : "transparent"
    border.width: activeFocus ? 2 : (notif && notif.urgency === NotificationUrgency.Critical ? 1 : 0)
    border.color: activeFocus ? Theme.accent : Theme.danger
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: notif ? String(notif.summary || notif.appName || "") : ""

    onActiveFocusChanged: if (activeFocus) row.focused()

    Keys.onReturnPressed: row.openRequested()
    Keys.onEnterPressed: row.openRequested()
    Keys.onDeletePressed: row.dismissRequested()

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.borderStrong
    }

    MouseArea {
        id: rowMouse

        anchors.fill: parent
        hoverEnabled: true
        onClicked: row.openRequested()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.topMargin: 7
        anchors.bottomMargin: 7
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: Theme.radius(10)
            color: "transparent"

            IconImage {
                id: iconImage

                anchors.fill: parent
                anchors.margins: 6
                asynchronous: true
                mipmap: true
                source: row.iconSource
            }

            Text {
                anchors.centerIn: parent
                visible: iconImage.status !== Image.Ready
                textFormat: Text.PlainText
                text: "󰂚"
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 17
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 1

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                Text {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: row.notif ? String(row.notif.summary || "").slice(0, 300) : ""
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Theme.boldWeight
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }

                Text {
                    visible: row.notif && row.notif.urgency === NotificationUrgency.Critical
                    textFormat: Text.PlainText
                    text: "●"
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }

                Text {
                    textFormat: Text.PlainText
                    text: row.timeText
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: row.notif && !NotificationSettings.hidesBody(row.notif.appName) ? String(row.notif.body || "").slice(0, 4000) : ""
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                maximumLineCount: 2
                elide: Text.ElideRight
                wrapMode: Text.WrapAnywhere
            }
        }

        NotificationCloseButton {
            objectName: "notifRowClose"
            Layout.alignment: Qt.AlignVCenter
            size: 32
            name: UiState.tr("Удалить уведомление", "Delete notification")
            onClicked: row.dismissRequested()
        }
    }
}
