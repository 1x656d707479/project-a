import QtQuick
import QtQuick.Layouts
import "../"
import "FilesState.qml"
import "FilesPlaces.qml"
import "FilesStyle.qml"

Rectangle {
    id: root

    required property var manager

    property int kbdIndex: -1
    readonly property int rowCount: FilesPlaces.places.length + FilesState.bookmarks.length + FilesPlaces.devices.length

    function moveKbd(delta) {
        if (rowCount === 0)
            return
        const start = kbdIndex < 0 ? (delta > 0 ? -1 : rowCount) : kbdIndex
        kbdIndex = Math.max(0, Math.min(rowCount - 1, start + delta))
    }

    function jumpKbd(index) {
        kbdIndex = rowCount === 0 ? -1 : Math.max(0, Math.min(rowCount - 1, index))
    }

    function openDevice(dev) {
        const usable = dev.mounted && dev.state === "ok"
        const broken = dev.mounted && dev.state !== "ok" && !dev.locked
        if (dev.locked)
            FilesPlaces.deviceMessage = UiState.tr("Том зашифрован: разблокируйте его другим средством", "The volume is encrypted: unlock it with another tool")
        else if (usable)
            root.manager.navigate(dev.mountpoint)
        else if (broken)
            FilesPlaces.deviceMessage = UiState.tr("Точка монтирования недоступна: ", "The mount point is unavailable: ") + dev.mountpoint
        else
            FilesPlaces.mountDevice(dev.device, true)
    }

    function activateKbd() {
        const places = FilesPlaces.places.length
        const marks = FilesState.bookmarks.length
        if (kbdIndex < 0 || kbdIndex >= rowCount)
            return
        if (kbdIndex < places)
            root.manager.navigate(FilesPlaces.places[kbdIndex].path)
        else if (kbdIndex < places + marks)
            root.manager.navigate(FilesState.bookmarks[kbdIndex - places])
        else
            openDevice(FilesPlaces.devices[kbdIndex - places - marks])
    }

    function removeKbd() {
        const places = FilesPlaces.places.length
        const marks = FilesState.bookmarks.length
        if (kbdIndex >= places && kbdIndex < places + marks) {
            FilesState.toggleBookmark(FilesState.bookmarks[kbdIndex - places])
            kbdIndex = Math.min(kbdIndex, rowCount - 1)
        }
    }

    function zoneHit(ox, oy) {
        if (!bookmarkZone.visible || !manager.sidebarSettled)
            return false
        const p = bookmarkZone.mapFromItem(manager.overlayRoot, ox, oy)
        return p.x >= 0 && p.y >= 0 && p.x <= bookmarkZone.width && p.y <= bookmarkZone.height
    }

    Connections {
        target: FilesPlaces

        function onMountedAndOpen(mountpoint) {
            root.manager.navigate(mountpoint)
        }
    }

    color: FilesStyle.sidebar
    radius: FilesStyle.radius(12)
    border.width: 1
    border.color: FilesStyle.border

    component Section: Text {
        Layout.fillWidth: true
        Layout.topMargin: 6
        color: Theme.subtle
        font.family: Theme.fontFamily
        font.pixelSize: 10
        font.weight: Theme.boldWeight
        font.letterSpacing: 1
    }

    component PlaceRow: Rectangle {
        id: row

        property var manager: null
        property string title: ""
        property string path: ""
        property string icon: ""
        property string glyphKind: "folder"
        property string detail: ""
        property bool detailDanger: false
        property bool removable: false
        property string actionLabel: ""
        property bool dropsEnabled: true
        property bool kbd: false
        readonly property bool current: manager !== null && manager.currentPath === path && path.length > 0

        signal clicked()
        signal removed()
        signal action()

        Layout.fillWidth: true
        Layout.preferredHeight: 32
        radius: FilesStyle.radius(9)
        color: current ? FilesStyle.selection : (rowHover.hovered || drop.containsDrag || kbd ? Theme.surfaceHover : "transparent")
        border.width: drop.containsDrag ? 2 : (kbd ? 1 : 0)
        border.color: Theme.accent

        FileGlyph {
            id: glyph

            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            size: 20
            iconName: row.icon
            kind: row.glyphKind
        }

        Text {
            textFormat: Text.PlainText
            anchors.left: glyph.right
            anchors.leftMargin: 8
            anchors.right: extra.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: row.title
            color: row.current ? FilesStyle.accent : FilesStyle.text
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Row {
            id: extra

            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Text {
                textFormat: Text.PlainText
                visible: row.detail.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: row.detail
                color: row.detailDanger ? Theme.danger : Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }

            Rectangle {
                visible: row.actionLabel.length > 0 && rowHover.hovered
                height: 20
                width: actionText.implicitWidth + 12
                radius: Theme.radius(7)
                color: actionMouse.containsMouse ? Theme.surfaceStrong : Theme.surfaceRaised

                Text {
                    id: actionText

                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: row.actionLabel
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }

                MouseArea {
                    id: actionMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.action()
                }
            }

            Text {
                textFormat: Text.PlainText
                visible: row.removable && rowHover.hovered
                anchors.verticalCenter: parent.verticalCenter
                text: "×"
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 14
                font.weight: Theme.boldWeight

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.removed()
                }
            }
        }

        HoverHandler {
            id: rowHover
        }

        MouseArea {
            id: hover

            anchors.fill: parent
            z: -1
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.MiddleButton) {
                    if (row.path.length > 0 && row.manager)
                        row.manager.addTab(row.path)
                } else {
                    row.clicked()
                }
            }
        }

        DropArea {
            id: drop

            anchors.fill: parent
            enabled: row.dropsEnabled && row.path.length > 0 && row.manager.sidebarSettled && !row.manager.zoneHot
            keys: ["files"]
            onDropped: (event) => {
                row.manager.dropOn(row.path, event.source.paths)
                event.accept()
            }
        }
    }

    Flickable {
        ScrollBoost {}

        anchors.fill: parent
        anchors.margins: 8
        contentWidth: width
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: column

            width: parent.width
            spacing: 2

            Section {
                text: UiState.tr("МЕСТА", "PLACES")
            }

            Repeater {
                model: FilesPlaces.places

                delegate: PlaceRow {
                    required property var modelData
                    required property int index

                    kbd: root.kbdIndex === index
                    manager: root.manager
                    title: modelData.title
                    path: modelData.path
                    icon: modelData.icon
                    dropsEnabled: modelData.key !== "TRASH"
                    onClicked: root.manager.navigate(modelData.path)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6

                Section {
                    Layout.topMargin: 0
                    text: UiState.tr("ЗАКЛАДКИ", "BOOKMARKS")
                }

                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: Theme.radius(7)
                    color: addMouse.containsMouse ? Theme.surfaceHover : "transparent"

                    Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: FilesState.isBookmarked(root.manager.currentPath) ? "★" : "+"
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: addMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: FilesState.toggleBookmark(root.manager.currentPath)
                    }
                }
            }

            Rectangle {
                id: bookmarkZone

                readonly property bool hot: zoneDrop.containsDrag || (root.manager.tabDrag !== null && root.manager.tabDrag.mode === "bookmark")

                Layout.fillWidth: true
                Layout.preferredHeight: 52
                visible: root.manager.dragActive || root.manager.tabDrag !== null
                radius: FilesStyle.radius(9)
                color: Theme.bg
                border.width: hot ? 2 : 1
                border.color: hot ? Theme.accent : FilesStyle.border

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: bookmarkZone.hot ? Theme.surfaceHover : "transparent"
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.fill: parent
                    anchors.margins: 6
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: UiState.tr("Сюда — только добавить в закладки (файлы не переносятся)", "Drop here to only add to bookmarks (nothing is moved)")
                    color: bookmarkZone.hot ? Theme.accent : Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }

                DropArea {
                    id: zoneDrop

                    anchors.fill: parent
                    enabled: root.manager.sidebarSettled
                    onContainsDragChanged: root.manager.zoneHot = containsDrag
                    keys: ["files"]
                    onDropped: (event) => {
                        root.manager.bookmarkPaths(event.source.paths)
                        event.accept()
                    }
                }
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: FilesState.bookmarks.length === 0
                text: UiState.tr("Нажмите + чтобы добавить текущую папку", "Press + to add the current folder")
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            Repeater {
                model: FilesState.bookmarks

                delegate: PlaceRow {
                    required property string modelData
                    required property int index

                    kbd: root.kbdIndex === FilesPlaces.places.length + index
                    manager: root.manager
                    title: modelData.substring(modelData.lastIndexOf("/") + 1) || "/"
                    path: modelData
                    icon: "folder"
                    removable: true
                    onClicked: root.manager.navigate(modelData)
                    onRemoved: FilesState.toggleBookmark(modelData)
                }
            }

            Section {
                text: UiState.tr("УСТРОЙСТВА", "DEVICES")
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: FilesPlaces.devices.length === 0
                text: FilesPlaces.deviceError ? UiState.tr("Не удалось получить список дисков (lsblk)", "Could not read the drive list (lsblk)") : UiState.tr("Других дисков и разделов нет", "No other drives or partitions")
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            Repeater {
                model: FilesPlaces.devices

                delegate: PlaceRow {
                    id: deviceRow

                    required property var modelData
                    required property int index

                    readonly property bool usable: modelData.mounted && modelData.state === "ok"
                    readonly property bool broken: modelData.mounted && modelData.state !== "ok" && !modelData.locked

                    kbd: root.kbdIndex === FilesPlaces.places.length + FilesState.bookmarks.length + index
                    manager: root.manager
                    title: modelData.title
                    path: usable ? modelData.mountpoint : ""
                    icon: modelData.kind === "optical" ? "drive-optical" : (modelData.removable ? "drive-removable-media" : "drive-harddisk")
                    glyphKind: "drive"
                    opacity: modelData.mounted || modelData.locked ? 1 : 0.78
                    detailDanger: broken
                    detail: modelData.locked ? UiState.tr("зашифрован", "encrypted")
                        : (broken ? UiState.tr("недоступен", "unavailable")
                            : modelData.size + (modelData.fstype.length > 0 ? " · " + modelData.fstype : ""))
                    actionLabel: modelData.locked ? "" : (modelData.mounted ? UiState.tr("Отмонт.", "Unmount") : UiState.tr("Монтир.", "Mount"))
                    onClicked: root.openDevice(modelData)
                    onAction: {
                        if (modelData.mounted)
                            FilesPlaces.unmountDevice(modelData.device)
                        else
                            FilesPlaces.mountDevice(modelData.device, false)
                    }
                }
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: FilesPlaces.deviceBusy.length > 0
                text: FilesPlaces.deviceBusy
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: FilesPlaces.deviceMessage.length > 0
                text: FilesPlaces.deviceMessage
                color: Theme.danger
                font.family: Theme.fontFamily
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }
    }
}
