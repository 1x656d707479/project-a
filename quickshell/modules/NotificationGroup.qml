import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "."

Rectangle {
    id: group

    property string appName: ""
    property var items: []
    property string iconSource: ""
    property var nowMs: Date.now()
    property bool expanded: false

    signal openRequested(var notif)
    signal dismissRequested(var notif)
    signal clearRequested()
    signal rowFocused(var item)
    signal toggleRequested()

    function ageText(arrived) {
        const minutes = Math.floor(Math.max(0, group.nowMs - arrived) / 60000)
        if (minutes < 1)
            return UiState.tr("сейчас", "now")
        if (minutes < 60)
            return minutes + UiState.tr(" мин", " min")
        const hours = Math.floor(minutes / 60)
        if (hours < 24)
            return hours + UiState.tr(" ч", " h")
        return Math.floor(hours / 24) + UiState.tr(" д", " d")
    }

    implicitHeight: body.implicitHeight + 8
    radius: 0
    color: "transparent"

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 2
        color: Theme.accent
    }

    ColumnLayout {
        id: body

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 6
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: Theme.radius(8)
                color: Theme.surfaceRaised

                IconImage {
                    id: appIcon

                    anchors.fill: parent
                    anchors.margins: 4
                    asynchronous: true
                    mipmap: true
                    source: group.iconSource
                }

                Text {
                    anchors.centerIn: parent
                    visible: appIcon.status !== Image.Ready
                    textFormat: Text.PlainText
                    text: "󰂚"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                }
            }

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: group.appName.length > 0 ? group.appName.slice(0, 120) : UiState.tr("Неизвестное приложение", "Unknown application")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.preferredWidth: Math.max(22, countText.implicitWidth + 12)
                Layout.preferredHeight: 20
                radius: Theme.radius(BarSettings.buttonRadius)
                color: Theme.accent

                Text {
                    id: countText

                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: String(group.items.length)
                    color: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Theme.boldWeight
                }
            }

            AudioButton {
                objectName: "notifGroupToggle"
                visible: group.items.length > 1
                width: 30
                height: 30
                glyph: group.expanded ? "󰅃" : "󰅀"
                name: group.expanded ? UiState.tr("Свернуть", "Collapse") : UiState.tr("Показать все", "Show all")
                onClicked: group.toggleRequested()
            }

            NotificationCloseButton {
                objectName: "notifGroupClear"
                size: 30
                name: UiState.tr("Удалить все уведомления приложения", "Delete all notifications of this application")
                onClicked: group.clearRequested()
            }
        }

        Repeater {
            model: group.expanded ? group.items : group.items.slice(0, 1)

            NotificationRow {
                required property var modelData

                Layout.fillWidth: true
                notif: modelData.notif
                iconSource: group.iconSource
                timeText: group.ageText(modelData.arrived)
                onOpenRequested: group.openRequested(modelData.notif)
                onDismissRequested: group.dismissRequested(modelData.notif)
                onFocused: group.rowFocused(this)
            }
        }
    }
}
