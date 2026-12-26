import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "Theme.qml"
import "UiState.qml"
import "SharePicker.qml"
import "AppIcon.qml"

Rectangle {
    id: card

    property var item: null
    property bool current: false

    signal chosen()
    signal hovered()

    readonly property var source: card.find(card.item, SharePicker.tab)

    function find(entry, tab) {
        if (!entry)
            return null
        if (tab === "screens")
            return Quickshell.screens.find(s => s.name === entry.name) || null
        if (tab !== "windows" || entry.address === "0")
            return null
        const found = Hyprland.toplevels.values.find(t => t && String(t.address).replace("0x", "") === entry.address)
        return found ? found.wayland : null
    }

    radius: Theme.radius(12)
    color: card.current ? Theme.surfaceHover : Theme.surfaceRaised
    border.width: card.current ? 2 : 0
    border.color: Theme.accent

    Item {
        id: preview

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: caption.top
        anchors.margins: 8

        Loader {
            id: live

            anchors.fill: parent
            active: card.source !== null

            sourceComponent: Item {
                ScreencopyView {
                    id: view

                    anchors.centerIn: parent
                    constraintSize: Qt.size(parent.width, parent.height)
                    captureSource: card.source
                    live: card.current
                }
            }
        }

        AppIcon {
            anchors.centerIn: parent
            visible: card.source === null && SharePicker.tab === "windows"
            name: card.item && card.item["class"] ? card.item["class"] : ""
            size: 40
        }

        Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: card.source === null && SharePicker.tab !== "windows"
            text: SharePicker.tab === "workspaces" ? "󰍺" : (SharePicker.tab === "area" ? (card.item && card.item.part === "draw" ? "󰆞" : "󰘖") : "󰍹")
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 34
        }
    }

    Column {
        id: caption

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 8

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: SharePicker.title(card.item)
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        Text {
            textFormat: Text.PlainText
            width: parent.width
            text: SharePicker.detail(card.item)
            color: Theme.subtle
            font.family: Theme.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: card.hovered()
        onClicked: card.chosen()
    }
}
