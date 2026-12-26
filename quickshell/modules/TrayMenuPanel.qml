import Quickshell
import QtQml
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "TrayState.qml"

ColumnLayout {
    id: panel

    property bool active: false
    property bool embedded: false
    readonly property int rowHeight: 28
    readonly property var level: {
        const revision = levels.count
        return levels.objectAt(TrayState.stack.length - 1)
    }
    readonly property var childrenModel: panel.level ? panel.level.children : null

    function firstEnabled(from, step) {
        const model = panel.childrenModel
        const count = model ? model.values.length : 0
        for (let i = from; i >= 0 && i < count; i += step) {
            const entry = model.values[i]
            if (entry && !entry.isSeparator && entry.enabled)
                return i
        }
        return -1
    }

    function activate(entry) {
        if (!entry || entry.isSeparator || !entry.enabled)
            return
        if (entry.hasChildren) {
            TrayState.push(entry)
            return
        }
        entry.triggered()
        if (panel.embedded)
            UiState.trayMenuOpen = false
        else
            UiState.closePopups()
    }

    Instantiator {
        id: levels

        model: TrayState.stack

        delegate: QsMenuOpener {
            required property var modelData

            menu: modelData
        }
    }

    Connections {
        target: TrayState

        function onCurrentChanged() {
            list.currentIndex = panel.firstEnabled(0, 1)
        }
    }

    RowLayout {
        id: header

        objectName: "trayMenuHeader"
        Layout.fillWidth: true
        spacing: 8

        Text {
            textFormat: Text.PlainText
            visible: TrayState.canGoBack
            text: "󰁍"
            color: backMouse.containsMouse ? Theme.accent : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize

            MouseArea {
                id: backMouse

                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: TrayState.pop()
            }
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: TrayState.item ? String(TrayState.item.tooltipTitle || TrayState.item.title || TrayState.item.id || "") : ""
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
        }
    }

    ListView {
        id: list

        objectName: "trayMenuList"
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: Math.min(300, contentHeight)
        clip: true
        focus: panel.active
        interactive: contentHeight > height
        onVisibleChanged: if (visible && panel.active) forceActiveFocus()
        model: panel.childrenModel
        currentIndex: -1
        boundsBehavior: Flickable.StopAtBounds
        onCountChanged: list.currentIndex = panel.firstEnabled(0, 1)

        Rectangle {
            parent: list
            x: list.width - 4
            y: list.height * list.visibleArea.yPosition
            width: 3
            height: list.height * list.visibleArea.heightRatio
            radius: width / 2
            visible: list.contentHeight > list.height + 1
            color: Theme.dim
            opacity: 0.8
            z: 5
        }

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Down) {
                const next = panel.firstEnabled(list.currentIndex + 1, 1)
                if (next >= 0)
                    list.currentIndex = next
                event.accepted = true
            } else if (event.key === Qt.Key_Up) {
                const prev = panel.firstEnabled(list.currentIndex - 1, -1)
                if (prev >= 0)
                    list.currentIndex = prev
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Right || event.key === Qt.Key_Space) {
                if (list.currentIndex >= 0)
                    panel.activate(panel.childrenModel.values[list.currentIndex])
                event.accepted = true
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
                if (TrayState.canGoBack)
                    TrayState.pop()
                else
                    UiState.trayMenuOpen = false
                event.accepted = true
            }
        }

        delegate: Rectangle {
            id: entryRow

            required property var modelData
            required property int index

            objectName: "trayMenuEntry" + entryRow.index
            width: ListView.view.width
            height: entryRow.modelData.isSeparator ? 9 : panel.rowHeight
            radius: Theme.radius(8)
            color: !entryRow.modelData.isSeparator && ListView.isCurrentItem ? Theme.surfaceHover : "transparent"

            Rectangle {
                visible: entryRow.modelData.isSeparator
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                height: 1
                color: Theme.popupBorder
            }

            RowLayout {
                visible: !entryRow.modelData.isSeparator
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    textFormat: Text.PlainText
                    Layout.preferredWidth: 16
                    horizontalAlignment: Text.AlignHCenter
                    text: entryRow.modelData.buttonType === 2 ? (entryRow.modelData.checkState === 2 ? "󰄴" : "") : (entryRow.modelData.buttonType === 1 ? (entryRow.modelData.checkState === 2 ? "󰄲" : "󰄱") : "")
                    visible: text.length > 0
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSize
                }

                Image {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    visible: String(entryRow.modelData.icon || "").length > 0 && status === Image.Ready
                    source: entryRow.modelData.icon || ""
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: String(entryRow.modelData.text || "").replace(/&/g, "")
                    color: entryRow.modelData.enabled ? Theme.fg : Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    elide: Text.ElideRight
                }

                Text {
                    textFormat: Text.PlainText
                    visible: entryRow.modelData.hasChildren
                    text: "󰅂"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSize
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !entryRow.modelData.isSeparator
                hoverEnabled: true
                cursorShape: entryRow.modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: {
                    if (entryRow.modelData.enabled)
                        list.currentIndex = entryRow.index
                }
                onClicked: panel.activate(entryRow.modelData)
            }
        }
    }
}
