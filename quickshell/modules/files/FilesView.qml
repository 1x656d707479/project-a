import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import "../"
import "FilesState.qml"
import "FilesStyle.qml"

Item {
    id: root

    required property var manager

    readonly property string mode: FilesState.viewMode
    readonly property bool gridMode: mode === "grid"
    readonly property bool compactMode: mode === "compact"
    readonly property bool detailsMode: mode === "details"
    readonly property bool tableMode: mode === "list" || mode === "details"
    readonly property var activeView: gridMode ? grid : (compactMode ? compact : list)
    readonly property int columns: gridMode ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1
    readonly property int perColumn: compactMode ? Math.max(1, Math.floor(compact.height / compact.cellHeight)) : 1
    readonly property int stepUp: gridMode ? columns : 1
    readonly property int stepLeft: compactMode ? perColumn : 1
    readonly property int pageStep: gridMode
        ? Math.max(1, Math.floor(grid.height / grid.cellHeight)) * columns
        : (compactMode ? perColumn * Math.max(1, Math.floor(compact.width / compact.cellWidth)) : Math.max(1, Math.floor(list.height / FilesStyle.rowHeight)))
    property int hoverIndex: -1
    property int pressIndex: -1
    property real pressX: 0
    property real pressY: 0
    property bool dragCandidate: false
    property bool dragging: false
    property bool pressShift: false
    property bool bandCandidate: false
    property bool banding: false
    property var bandBase: ({})
    property real bandX0: 0
    property real bandY0: 0
    property real bandX1: 0
    property real bandY1: 0

    readonly property var imageSuffixes: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif"]
    readonly property var videoSuffixes: ["mp4", "mkv", "webm", "mov", "avi", "m4v", "ogv"]
    readonly property var audioSuffixes: ["mp3", "flac", "ogg", "wav", "opus", "m4a"]
    readonly property var archiveSuffixes: ["zip", "gz", "xz", "zst", "bz2", "7z", "rar", "tar", "tgz", "txz", "tbz2", "tzst"]
    readonly property var codeSuffixes: ["sh", "py", "js", "qml", "lua", "c", "cpp", "h", "rs", "go", "json", "xml", "html", "css"]

    function lastSuffix(suffix) {
        const parts = String(suffix).toLowerCase().split(".")
        return parts[parts.length - 1]
    }

    function iconFor(isDir, suffix) {
        if (isDir)
            return "folder"
        const s = lastSuffix(suffix)
        if (imageSuffixes.indexOf(s) >= 0)
            return "image-x-generic"
        if (videoSuffixes.indexOf(s) >= 0)
            return "video-x-generic"
        if (audioSuffixes.indexOf(s) >= 0)
            return "audio-x-generic"
        if (s === "pdf")
            return "application-pdf"
        if (archiveSuffixes.indexOf(s) >= 0)
            return "package-x-generic"
        if (codeSuffixes.indexOf(s) >= 0)
            return "text-x-script"
        return "text-x-generic"
    }

    function typeLabel(isDir, suffix) {
        if (isDir)
            return UiState.tr("Папка", "Folder")
        const s = lastSuffix(suffix)
        const up = String(suffix).toUpperCase()
        if (s.length === 0)
            return UiState.tr("Файл", "File")
        if (imageSuffixes.indexOf(s) >= 0)
            return UiState.tr("Изображение ", "Image ") + up
        if (videoSuffixes.indexOf(s) >= 0)
            return UiState.tr("Видео ", "Video ") + up
        if (audioSuffixes.indexOf(s) >= 0)
            return UiState.tr("Аудио ", "Audio ") + up
        if (s === "pdf")
            return "PDF"
        if (archiveSuffixes.indexOf(s) >= 0)
            return UiState.tr("Архив ", "Archive ") + up
        if (codeSuffixes.indexOf(s) >= 0)
            return UiState.tr("Код ", "Code ") + up
        return UiState.tr("Файл ", "File ") + up
    }

    function isImage(suffix) {
        return imageSuffixes.indexOf(lastSuffix(suffix)) >= 0
    }

    function isVideo(suffix) {
        return videoSuffixes.indexOf(lastSuffix(suffix)) >= 0
    }

    function formatSize(bytes) {
        const units = ["B", "KiB", "MiB", "GiB", "TiB"]
        let size = bytes
        let index = 0
        while (size >= 1024 && index < units.length - 1) {
            size /= 1024
            index += 1
        }
        return (index === 0 ? String(size) : size.toFixed(1)) + " " + units[index]
    }

    function formatDate(value) {
        if (value === 0 || value === undefined)
            return "—"
        return Qt.formatDateTime(new Date(value), "yyyy-MM-dd HH:mm")
    }

    function indexAtPoint(x, y) {
        const v = activeView
        return v.indexAt(x + v.contentX, y + v.contentY)
    }

    function applyBand() {
        const v = activeView
        const left = Math.min(bandX0, bandX1)
        const right = Math.max(bandX0, bandX1)
        const top = Math.min(bandY0, bandY1)
        const bottom = Math.max(bandY0, bandY1)
        const map = Object.assign({}, bandBase)
        let first = -1
        let last = -1
        for (let i = 0; i < manager.count; ++i) {
            const item = v.itemAtIndex(i)
            if (!item)
                continue
            const x = item.x
            const y = item.y
            if (x + item.width < left || x > right || y + item.height < top || y > bottom)
                continue
            map[manager.pathAt(i)] = true
            if (first < 0)
                first = i
            last = i
        }
        manager.selected = map
        if (first >= 0) {
            manager.anchorIndex = first
            manager.cursorIndex = last
        }
    }

    function itemPoint(index) {
        const v = activeView
        ensureVisible(index)
        const item = v.itemAtIndex(index)
        if (item) {
            const p = item.mapToItem(manager.overlayRoot, Math.min(item.width * 0.35, 120), item.height * 0.7)
            return { x: p.x, y: p.y }
        }
        const c = root.mapToItem(manager.overlayRoot, root.width * 0.3, root.height * 0.3)
        return { x: c.x, y: c.y }
    }

    function ensureVisible(index) {
        if (index < 0)
            return
        if (gridMode)
            grid.positionViewAtIndex(index, GridView.Contain)
        else if (compactMode)
            compact.positionViewAtIndex(index, GridView.Contain)
        else
            list.positionViewAtIndex(index, ListView.Contain)
    }

    component Header: Rectangle {
        id: head

        property string label: ""
        property string field: ""

        signal clicked()

        Layout.fillHeight: true
        color: headMouse.containsMouse ? Theme.surfaceHover : "transparent"
        radius: FilesStyle.radius(8)

        Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: head.label + (FilesState.sortField === head.field ? (FilesState.sortReverse ? "  ▼" : "  ▲") : "")
            color: FilesState.sortField === head.field ? FilesStyle.accent : FilesStyle.textDim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Theme.boldWeight
        }

        MouseArea {
            id: headMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: head.clicked()
        }
    }

    RowLayout {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.tableMode ? 28 : 0
        visible: root.tableMode
        spacing: 0

        Header {
            Layout.fillWidth: true
            label: UiState.tr("Имя", "Name")
            field: "name"
            onClicked: root.manager.setSort("name")
        }

        Header {
            Layout.preferredWidth: 96
            label: UiState.tr("Размер", "Size")
            field: "size"
            onClicked: root.manager.setSort("size")
        }

        Header {
            Layout.preferredWidth: root.detailsMode ? 150 : 0
            visible: root.detailsMode
            label: UiState.tr("Тип", "Type")
            field: "type"
            onClicked: root.manager.setSort("type")
        }

        Header {
            Layout.preferredWidth: 150
            label: UiState.tr("Изменён", "Modified")
            field: "modified"
            onClicked: root.manager.setSort("modified")
        }
    }

    ListView {
        id: list

        ScrollBoost {}

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        visible: root.tableMode
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.tableMode ? root.manager.viewModel : null
        reuseItems: true

        delegate: Item {
            id: rowItem

            required property int index
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            required property var fileSize
            required property var fileModified
            required property string fileSuffix

            readonly property bool picked: !!root.manager.selected[filePath]

            width: list.width
            height: FilesStyle.rowHeight

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                radius: FilesStyle.radius(8)
                color: rowItem.picked ? FilesStyle.selection : (root.hoverIndex === rowItem.index || rowDrop.containsDrag ? FilesStyle.hover : "transparent")
                border.width: rowDrop.containsDrag ? 1 : 0
                border.color: FilesStyle.accent
                opacity: root.manager.isCut(rowItem.filePath) ? 0.5 : 1

                FileGlyph {
                    id: rowGlyph

                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    size: Math.min(22, FilesStyle.rowHeight - 8)
                    iconName: root.iconFor(rowItem.fileIsDir, rowItem.fileSuffix)
                    kind: rowItem.fileIsDir ? "folder" : "file"
                    label: rowItem.fileSuffix
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.left: rowGlyph.right
                    anchors.leftMargin: 10
                    anchors.right: sizeText.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: rowItem.fileName
                    color: rowItem.picked ? FilesStyle.accent : FilesStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }

                Text {
                    id: sizeText

                    textFormat: Text.PlainText
                    anchors.right: typeText.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 96
                    leftPadding: 8
                    text: rowItem.fileIsDir ? "—" : root.formatSize(rowItem.fileSize)
                    color: FilesStyle.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    id: typeText

                    textFormat: Text.PlainText
                    anchors.right: dateText.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.detailsMode ? 150 : 0
                    visible: root.detailsMode
                    leftPadding: 8
                    text: root.typeLabel(rowItem.fileIsDir, rowItem.fileSuffix)
                    color: FilesStyle.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Text {
                    id: dateText

                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 150
                    leftPadding: 8
                    text: root.formatDate(rowItem.fileModified)
                    color: FilesStyle.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            DropArea {
                id: rowDrop

                anchors.fill: parent
                enabled: rowItem.fileIsDir && !rowItem.picked && !root.manager.inArchive
                keys: ["files"]
                onDropped: (event) => {
                    root.manager.dropOn(rowItem.filePath, event.source.paths)
                    event.accept()
                }
            }
        }
    }

    GridView {
        id: compact

        ScrollBoost {}

        anchors.fill: parent
        visible: root.compactMode
        clip: true
        flow: GridView.FlowTopToBottom
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: 232
        cellHeight: FilesStyle.denseHeight + 4
        model: root.compactMode ? root.manager.viewModel : null
        reuseItems: true

        delegate: Item {
            id: dense

            required property int index
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            required property string fileSuffix

            readonly property bool picked: !!root.manager.selected[filePath]

            width: compact.cellWidth
            height: compact.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: FilesStyle.radius(7)
                color: dense.picked ? FilesStyle.selection : (root.hoverIndex === dense.index || denseDrop.containsDrag ? FilesStyle.hover : "transparent")
                border.width: denseDrop.containsDrag ? 1 : 0
                border.color: FilesStyle.accent
                opacity: root.manager.isCut(dense.filePath) ? 0.5 : 1

                FileGlyph {
                    id: denseGlyph

                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    size: Math.max(14, FilesStyle.denseHeight - 8)
                    iconName: root.iconFor(dense.fileIsDir, dense.fileSuffix)
                    kind: dense.fileIsDir ? "folder" : "file"
                    label: dense.fileSuffix
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.left: denseGlyph.right
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: dense.fileName
                    color: dense.picked ? FilesStyle.accent : FilesStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                }
            }

            DropArea {
                id: denseDrop

                anchors.fill: parent
                enabled: dense.fileIsDir && !dense.picked && !root.manager.inArchive
                keys: ["files"]
                onDropped: (event) => {
                    root.manager.dropOn(dense.filePath, event.source.paths)
                    event.accept()
                }
            }
        }
    }

    GridView {
        id: grid

        ScrollBoost {}

        anchors.fill: parent
        visible: root.gridMode
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: FilesState.gridSize + 20
        cellHeight: FilesState.gridSize + 44
        model: root.gridMode ? root.manager.viewModel : null
        reuseItems: true

        delegate: Item {
            id: cell

            required property int index
            required property string fileName
            required property string filePath
            required property url fileUrl
            required property bool fileIsDir
            required property string fileSuffix

            readonly property bool picked: !!root.manager.selected[filePath]

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: FilesStyle.radius(11)
                color: cell.picked ? FilesStyle.selection : (root.hoverIndex === cell.index || cellDrop.containsDrag ? FilesStyle.hover : "transparent")
                border.width: cellDrop.containsDrag ? 1 : 0
                border.color: FilesStyle.accent
                opacity: root.manager.isCut(cell.filePath) ? 0.5 : 1

                Item {
                    id: thumbBox

                    anchors.top: parent.top
                    anchors.topMargin: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: FilesState.gridSize
                    height: FilesState.gridSize * 0.8

                    Image {
                        id: thumb

                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: FilesState.thumbnails && !cell.fileIsDir && root.isImage(cell.fileSuffix) ? cell.fileUrl : ""
                        sourceSize: Qt.size(256, 256)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                    }

                    FileGlyph {
                        anchors.centerIn: parent
                        visible: thumb.status !== Image.Ready
                        size: Math.round(FilesState.gridSize * 0.62)
                        iconName: root.iconFor(cell.fileIsDir, cell.fileSuffix)
                        kind: cell.fileIsDir ? "folder" : "file"
                        label: cell.fileSuffix
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.top: thumbBox.bottom
                    anchors.topMargin: 4
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.fileName
                    color: cell.picked ? FilesStyle.accent : FilesStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            DropArea {
                id: cellDrop

                anchors.fill: parent
                enabled: cell.fileIsDir && !cell.picked && !root.manager.inArchive
                keys: ["files"]
                onDropped: (event) => {
                    root.manager.dropOn(cell.filePath, event.source.paths)
                    event.accept()
                }
            }
        }
    }

    Text {
        textFormat: Text.PlainText
        anchors.centerIn: parent
        visible: root.manager.count === 0 && root.manager.archiveState !== "loading"
        horizontalAlignment: Text.AlignHCenter
        text: root.manager.searchText.length > 0
            ? UiState.tr("Ничего не найдено", "Nothing found")
            : (root.manager.inArchive ? UiState.tr("В этой папке архива пусто", "This archive folder is empty") : UiState.tr("Папка пуста", "This folder is empty"))
        color: FilesStyle.textDim
        font.family: Theme.fontFamily
        font.pixelSize: 14
    }

    Rectangle {
        id: bandBox

        readonly property real viewX: root.activeView.contentX
        readonly property real viewY: root.activeView.contentY

        visible: root.banding
        x: interaction.x + Math.min(root.bandX0, root.bandX1) - viewX
        y: interaction.y + Math.min(root.bandY0, root.bandY1) - viewY
        width: Math.abs(root.bandX1 - root.bandX0)
        height: Math.abs(root.bandY1 - root.bandY0)
        z: 5
        color: Qt.alpha(FilesStyle.accent, 0.18)
        border.width: 1
        border.color: FilesStyle.accent
    }

    MouseArea {
        id: interaction

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        preventStealing: true

        onPositionChanged: (mouse) => {
            root.hoverIndex = root.manager.host.dragOverSidebar ? -1 : root.indexAtPoint(mouse.x, mouse.y)
            if (pressed && root.bandCandidate) {
                const v = root.activeView
                root.bandX1 = Math.max(0, Math.min(interaction.width, mouse.x)) + v.contentX
                root.bandY1 = Math.max(0, Math.min(interaction.height, mouse.y)) + v.contentY
                if (!root.banding && Math.abs(mouse.x - root.pressX) + Math.abs(mouse.y - root.pressY) > 6)
                    root.banding = true
                if (root.banding)
                    root.applyBand()
                return
            }
            if (!pressed || !root.dragCandidate)
                return
            if (!root.dragging) {
                const dx = mouse.x - root.pressX
                const dy = mouse.y - root.pressY
                if (Math.sqrt(dx * dx + dy * dy) > 10) {
                    root.dragging = true
                    root.manager.host.dragTextOnly = root.pressShift
                    root.manager.dragStart()
                }
            }
            if (root.dragging) {
                const p = interaction.mapToItem(root.manager.overlayRoot, mouse.x, mouse.y)
                root.manager.dragMove(p.x, p.y)
            }
        }

        onExited: root.hoverIndex = -1

        onCanceled: {
            root.dragging = false
            root.dragCandidate = false
            root.bandCandidate = false
            root.banding = false
            root.pressIndex = -1
        }

        onPressed: (mouse) => {
            root.manager.activate()
            const idx = root.indexAtPoint(mouse.x, mouse.y)
            if (mouse.button === Qt.MiddleButton) {
                if (idx >= 0)
                    root.manager.openInNewTab(idx)
                return
            }
            if (mouse.button === Qt.RightButton) {
                const p = interaction.mapToItem(root.manager.overlayRoot, mouse.x, mouse.y)
                if (idx >= 0) {
                    if (!root.manager.isSelectedIndex(idx))
                        root.manager.selectOnly(idx)
                    root.manager.openContext(p.x, p.y, "item")
                } else {
                    root.manager.clearSelection()
                    root.manager.openContext(p.x, p.y, "empty")
                }
                return
            }
            root.pressShift = (mouse.modifiers & Qt.ShiftModifier) !== 0
            root.pressIndex = idx
            root.pressX = mouse.x
            root.pressY = mouse.y
            root.dragCandidate = idx >= 0
            if (idx < 0) {
                const additive = mouse.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)
                if (!additive)
                    root.manager.clearSelection()
                if (mouse.button === Qt.LeftButton) {
                    const v = root.activeView
                    root.bandBase = additive ? Object.assign({}, root.manager.selected) : ({})
                    root.bandX0 = mouse.x + v.contentX
                    root.bandY0 = mouse.y + v.contentY
                    root.bandX1 = root.bandX0
                    root.bandY1 = root.bandY0
                    root.bandCandidate = true
                }
                return
            }
            if (mouse.modifiers & Qt.ShiftModifier)
                root.manager.selectRange(idx)
            else if (mouse.modifiers & Qt.ControlModifier)
                root.manager.toggleIndex(idx)
            else if (!root.manager.isSelectedIndex(idx))
                root.manager.selectOnly(idx)
        }

        onReleased: (mouse) => {
            if (root.dragging) {
                root.manager.dragEnd()
            } else if (root.pressIndex >= 0 && mouse.button === Qt.LeftButton
                       && !(mouse.modifiers & (Qt.ShiftModifier | Qt.ControlModifier))
                       && root.manager.selectedCount > 1) {
                root.manager.selectOnly(root.pressIndex)
            }
            root.dragging = false
            root.dragCandidate = false
            root.bandCandidate = false
            root.banding = false
            root.pressIndex = -1
        }

        onDoubleClicked: (mouse) => {
            const idx = root.indexAtPoint(mouse.x, mouse.y)
            if (idx >= 0 && mouse.button === Qt.LeftButton)
                root.manager.openIndex(idx)
        }
    }
}
