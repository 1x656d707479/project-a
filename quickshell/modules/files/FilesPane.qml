import Quickshell
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import "../"
import "FilesState.qml"
import "FilesPlaces.qml"
import "FilesStyle.qml"

Rectangle {
    id: pane

    required property var host
    property bool primary: true
    property string path: ""
    property var back: []
    property var forward: []
    property var selected: ({})
    property int anchorIndex: -1
    property int cursorIndex: -1
    property string typed: ""
    property string searchText: ""
    property bool reloading: false
    property string arc: ""
    property string inner: ""
    property string archiveState: ""
    property var archiveEntries: []
    property string archiveFor: ""
    property bool archiveEncrypted: false
    property int archiveTruncated: 0
    property bool archiveRecorded: false
    property string searchState: ""
    property var extraFilters: []

    readonly property bool active: host.activePane === pane
    readonly property bool split: host.splitActive
    readonly property bool inArchive: arc.length > 0
    readonly property alias folderModel: folderModel
    readonly property alias archiveModel: archiveModel
    readonly property bool searching: !inArchive && searchText.length > 0
    readonly property alias searchModel: searchModel
    readonly property var viewModel: inArchive ? archiveModel : (searching ? searchModel : folderModel)
    readonly property int count: viewModel.count
    readonly property alias view: view
    readonly property Item overlayRoot: host.overlayRoot
    readonly property bool canBack: back.length > 0
    readonly property bool canForward: forward.length > 0
    readonly property int selectedCount: Object.keys(selected).length
    readonly property bool inTrash: !inArchive && host.trashPath.length > 0 && (path === host.trashPath || path.indexOf(host.trashPath + "/") === 0)
    readonly property var crumbs: inArchive ? FilesPaths.buildArchiveCrumbs(path, arc, inner) : namedCrumbs()
    readonly property string displayPath: inArchive ? arc + (inner.length > 0 ? "/" + inner : "") : path
    readonly property var filters: inArchive ? ["*"] : (extraFilters.length > 0 ? extraFilters : ["*"])
    readonly property string selectionText: describeSelection(selected, count)

    signal navigated(string target)

    color: FilesStyle.area
    radius: FilesStyle.radius(12)
    clip: true
    border.width: split && active ? 2 : 1
    border.color: split && active ? FilesStyle.accent : FilesStyle.border

    function namedCrumbs() {
        const named = FilesPlaces.namedRoot(path)
        if (named === null)
            return FilesPaths.buildCrumbs(path)
        const root = named.path
        const list = [{ label: named.label, path: root }]
        const rest = path.substring(root.length).split("/").filter(p => p.length > 0)
        let acc = root
        for (let i = 0; i < rest.length; ++i) {
            acc += "/" + rest[i]
            list.push({ label: rest[i], path: acc })
        }
        return list
    }

    function activate() {
        host.setActivePane(pane)
    }

    function focusContent() {
        host.focusContent()
    }

    function currentLoc() {
        return inArchive ? FilesPaths.encodeLoc(arc, inner) : path
    }

    function applyLocation(loc, record) {
        const nextPath = loc.arc.length > 0 ? FilesPaths.parentOf(loc.arc) : FilesPaths.normalizePath(loc.path)
        const nextLoc = loc.arc.length > 0 ? FilesPaths.encodeLoc(loc.arc, loc.inner) : nextPath
        const before = currentLoc()
        if (nextLoc === before && nextPath === path)
            return
        if (record !== false) {
            back = back.concat(before.length > 0 ? [before] : []).slice(-100)
            forward = []
        }
        const leaving = arc
        path = nextPath
        arc = loc.arc
        inner = loc.inner
        clearSelection()
        searchText = ""
        if (arc.length > 0) {
            archiveRecorded = record !== false
            beginArchive(false)
        } else {
            archiveState = ""
            archiveEntries = []
            archiveFor = ""
            archiveModel.clear()
            FilesState.recordVisit(nextPath)
            if (primary)
                FilesState.lastPath = nextPath
            if (leaving.length > 0)
                selected = ({ [leaving]: true })
        }
        navigated(nextLoc)
    }

    function navigate(target, record) {
        if (!target || target.length === 0)
            return
        applyLocation(FilesPaths.decodeLoc(target), record)
    }

    function jump(target) {
        navigate(target, false)
    }

    function snapshotLight() {
        return { path: path, arc: arc, inner: inner }
    }

    function snapshot() {
        return { path: path, arc: arc, inner: inner, back: back, forward: forward, selected: selectedPaths() }
    }

    function restore(snap) {
        archiveRecorded = false
        arc = snap.arc || ""
        inner = snap.inner || ""
        back = snap.back || []
        forward = snap.forward || []
        path = snap.path || ""
        searchText = ""
        const map = {}
        const list = snap.selected || []
        for (let i = 0; i < list.length; ++i)
            map[list[i]] = true
        selected = map
        anchorIndex = -1
        if (arc.length > 0) {
            beginArchive(false)
        } else {
            archiveState = ""
            archiveEntries = []
            archiveFor = ""
            archiveModel.clear()
        }
    }

    function goBack() {
        if (!canBack)
            return
        const target = back[back.length - 1]
        const trail = forward.concat([currentLoc()])
        back = back.slice(0, -1)
        forward = trail
        applyLocation(FilesPaths.decodeLoc(target), false)
    }

    function goForward() {
        if (!canForward)
            return
        const target = forward[forward.length - 1]
        const trail = back.concat([currentLoc()])
        forward = forward.slice(0, -1)
        back = trail
        applyLocation(FilesPaths.decodeLoc(target), false)
    }

    function goUp() {
        if (inArchive) {
            if (inner.length > 0) {
                const slash = inner.lastIndexOf("/")
                navigate(FilesPaths.encodeLoc(arc, slash > 0 ? inner.substring(0, slash) : ""))
            } else {
                navigate(path)
            }
            return
        }
        navigate(FilesPaths.parentOf(path))
    }

    function closeArchive() {
        if (inArchive)
            navigate(path)
    }

    function reload() {
        if (inArchive) {
            beginArchive(true)
            return
        }
        reloading = true
        reloadTimer.restart()
    }

    function beginArchive(force) {
        if (!force && archiveFor === arc && archiveState === "ready") {
            rebuildTimer.restart()
            return
        }
        archiveState = "loading"
        archiveEntries = []
        archiveEncrypted = false
        archiveTruncated = 0
        archiveModel.clear()
        archiveFor = arc
        archiveLoader.queued = arc
        if (!archiveLoader.running)
            archiveLoader.runQueued()
    }

    function finishArchive(forArc, code, output) {
        if (forArc !== arc || archiveFor !== arc)
            return
        const result = FilesPaths.parseArchiveListing(output)
        if (!result.ok) {
            const dir = path
            archiveState = ""
            archiveFor = ""
            if (archiveRecorded)
                back = back.slice(0, -1)
            arc = ""
            inner = ""
            archiveModel.clear()
            navigated(dir)
            host.archiveFailed(result.error.length > 0 ? result.error : "failed", forArc)
            return
        }
        archiveEntries = result.entries
        archiveEncrypted = result.encrypted
        archiveTruncated = result.truncated
        if (!FilesPaths.archiveHasDir(result.entries, inner))
            inner = ""
        archiveState = "ready"
        rebuildArchive()
        navigated(currentLoc())
    }

    function sortEntries(kids) {
        const field = FilesState.sortField
        const dot = (name) => { const i = name.indexOf(".", 1); return i > 0 ? name.substring(i + 1) : "" }
        const compare = (a, b) => {
            if (FilesState.dirsFirst && a.dir !== b.dir)
                return a.dir ? -1 : 1
            let r = 0
            if (field === "size")
                r = a.size - b.size
            else if (field === "modified")
                r = a.mtime - b.mtime
            else if (field === "type")
                r = dot(a.name).localeCompare(dot(b.name))
            if (r === 0)
                r = a.name.toLowerCase().localeCompare(b.name.toLowerCase())
            return FilesState.sortReverse ? -r : r
        }
        kids.sort(compare)
    }

    function rebuildArchive() {
        archiveModel.clear()
        if (arc.length === 0 || archiveState !== "ready")
            return
        const q = searchText.toLowerCase()
        const kids = FilesPaths.archiveChildren(archiveEntries, inner).filter(k =>
            (FilesState.showHidden || k.name.charAt(0) !== ".") && (q.length === 0 || k.dir || k.name.toLowerCase().indexOf(q) >= 0))
        sortEntries(kids)
        const dot = (name) => { const i = name.indexOf(".", 1); return i > 0 ? name.substring(i + 1) : "" }
        for (let i = 0; i < kids.length; ++i) {
            const k = kids[i]
            archiveModel.append({
                fileName: k.name,
                filePath: arc + "!/" + k.path,
                fileIsDir: k.dir,
                fileSize: k.size,
                fileModified: k.mtime,
                fileSuffix: k.dir ? "" : dot(k.name),
                fileUrl: "",
                fileLink: k.link
            })
        }
    }

    function startSearch() {
        searchModel.clear()
        if (!searching) {
            searchState = ""
            return
        }
        searchState = "loading"
        searchLoader.queued = [path, searchText]
        if (!searchLoader.running)
            searchLoader.runQueued()
    }

    function finishSearch(forPath, forText, code, output) {
        if (forPath !== path || forText !== searchText || !searching)
            return
        const kids = []
        const lines = output.split("\n")
        for (let i = 0; i < lines.length && kids.length < 5000; ++i) {
            const parts = lines[i].split("\t")
            if (parts.length < 4)
                continue
            const full = parts.slice(3).join("\t")
            const name = full.substring(full.lastIndexOf("/") + 1)
            const dir = parts[0] === "d"
            kids.push({ name: name, path: full, dir: dir, size: dir ? 0 : Number(parts[1]), mtime: Number(parts[2]) * 1000, link: parts[0] === "l" })
        }
        sortEntries(kids)
        searchModel.clear()
        for (let i = 0; i < kids.length; ++i) {
            const k = kids[i]
            const dot = k.name.indexOf(".", 1)
            searchModel.append({
                fileName: k.name,
                filePath: k.path,
                fileIsDir: k.dir,
                fileSize: k.size,
                fileModified: new Date(k.mtime),
                fileSuffix: k.dir || dot <= 0 ? "" : k.name.substring(dot + 1),
                fileUrl: FilesPaths.pathToUrl(k.path),
                fileLink: k.link
            })
        }
        searchState = kids.length >= 5000 ? "cut" : "ready"
    }

    function entryOf(virtualPath) {
        const prefix = arc + "!/"
        return virtualPath.indexOf(prefix) === 0 ? virtualPath.substring(prefix.length) : ""
    }

    function selectedEntries() {
        return selectedPaths().map(p => entryOf(p)).filter(p => p.length > 0)
    }

    function resolveTyped(text) {
        return FilesPaths.cleanTyped(text, host.homePath, path)
    }

    function resolveInArchive(resolved) {
        if (!inArchive)
            return ""
        if (resolved === arc)
            return FilesPaths.encodeLoc(arc, "")
        if (resolved.indexOf(arc + "/") === 0) {
            const rest = resolved.substring(arc.length + 1).replace(/\/+$/, "")
            if (FilesPaths.archiveHasDir(archiveEntries, rest))
                return FilesPaths.encodeLoc(arc, rest)
        }
        return ""
    }

    function roleAt(index, role) {
        if (index < 0 || index >= count)
            return undefined
        return inArchive ? archiveModel.get(index)[role] : (searching ? searchModel.get(index)[role] : folderModel.get(index, role))
    }

    function isDirAtPath(target) {
        const index = indexOfPath(target)
        return index >= 0 && isDirAt(index)
    }

    function pathAt(index) {
        return roleAt(index, "filePath")
    }

    function isDirAt(index) {
        return roleAt(index, "fileIsDir") === true
    }

    function indexOfPath(target) {
        for (let i = 0; i < count; ++i) {
            if (pathAt(i) === target)
                return i
        }
        return -1
    }

    function isSelectedIndex(index) {
        return !!selected[pathAt(index)]
    }

    function selectOnly(index) {
        const map = {}
        map[pathAt(index)] = true
        selected = map
        anchorIndex = index
        cursorIndex = index
    }

    function toggleIndex(index) {
        const map = Object.assign({}, selected)
        const p = pathAt(index)
        if (map[p])
            delete map[p]
        else
            map[p] = true
        selected = map
        anchorIndex = index
        cursorIndex = index
    }

    function selectRange(index) {
        const from = anchorIndex < 0 ? index : anchorIndex
        const map = {}
        for (let i = Math.min(from, index); i <= Math.max(from, index); ++i)
            map[pathAt(i)] = true
        selected = map
        cursorIndex = index
    }

    function clearSelection() {
        selected = ({})
        anchorIndex = -1
        cursorIndex = -1
    }

    function toggleCursor() {
        if (count === 0)
            return
        const index = cursorIndex >= 0 && cursorIndex < count ? cursorIndex : 0
        toggleIndex(index)
        view.ensureVisible(index)
    }

    function invertSelection() {
        const map = {}
        for (let i = 0; i < count; ++i) {
            const p = pathAt(i)
            if (!selected[p])
                map[p] = true
        }
        selected = map
    }

    function moveTo(index, extend) {
        if (count === 0)
            return
        const next = Math.max(0, Math.min(count - 1, index))
        if (extend) {
            if (anchorIndex < 0)
                anchorIndex = cursorIndex >= 0 ? cursorIndex : next
            const keep = anchorIndex
            selectRange(next)
            anchorIndex = keep
        } else {
            selectOnly(next)
        }
        view.ensureVisible(next)
    }

    function pageMove(direction, extend) {
        const current = cursorIndex < 0 ? (direction > 0 ? -1 : count) : cursorIndex
        moveTo(current + direction * view.pageStep, extend)
    }

    function typeahead(text) {
        if (count === 0)
            return
        typed = (typeTimer.running ? typed : "") + text.toLowerCase()
        typeTimer.restart()
        const single = typed.split("").every(c => c === typed.charAt(0))
        const needle = single ? typed.charAt(0) : typed
        const start = cursorIndex < 0 ? 0 : (typed.length === 1 || single ? cursorIndex + 1 : cursorIndex)
        for (let n = 0; n < count; ++n) {
            const i = (start + n) % count
            if (String(roleAt(i, "fileName")).toLowerCase().indexOf(needle) === 0) {
                moveTo(i, false)
                return
            }
        }
    }

    function cursorPoint() {
        const index = cursorIndex >= 0 && cursorIndex < count ? cursorIndex : (anchorIndex >= 0 ? anchorIndex : 0)
        return view.itemPoint(index)
    }

    function selectAll() {
        const map = {}
        for (let i = 0; i < count; ++i)
            map[pathAt(i)] = true
        selected = map
    }

    function selectedPaths() {
        return Object.keys(selected)
    }

    function selectPaths(paths) {
        const map = {}
        for (let i = 0; i < paths.length; ++i)
            map[paths[i]] = true
        selected = map
    }

    function moveSelection(delta, extend) {
        if (count === 0)
            return
        const current = cursorIndex < 0 ? (delta > 0 ? -1 : count) : cursorIndex
        moveTo(current + delta, extend)
    }

    function describeSelection(map, total) {
        const keys = Object.keys(map)
        if (keys.length === 0)
            return ""
        let size = 0
        for (let i = 0; i < total; ++i) {
            if (map[pathAt(i)] && !isDirAt(i))
                size += roleAt(i, "fileSize")
        }
        return UiState.tr("Выбрано: ", "Selected: ") + keys.length + (size > 0 ? " · " + FilesPaths.humanSize(size) : "")
    }

    function openIndex(index) {
        const target = pathAt(index)
        if (inArchive) {
            if (isDirAt(index))
                navigate(FilesPaths.encodeLoc(arc, entryOf(target)))
            else
                host.archiveFileHint()
            return
        }
        if (isDirAt(index))
            navigate(target)
        else if (!host.chooser && host.opensAsArchive(roleAt(index, "fileSuffix")))
            navigate(FilesPaths.encodeLoc(target, ""))
        else
            host.openFile(target)
    }

    function openInNewTab(index) {
        if (!inArchive && isDirAt(index))
            host.addTab(pathAt(index))
    }

    function openSelected() {
        if (selectedCount !== 1)
            return
        const index = indexOfPath(selectedPaths()[0])
        if (index >= 0)
            openIndex(index)
    }

    function isCut(target) {
        return FilesState.clipboardMode === "cut" && FilesState.clipboardPaths.indexOf(target) >= 0
    }

    function dropOn(destination, paths) {
        host.dropOn(destination, paths)
    }

    function setSort(field) {
        host.setSort(field)
    }

    function openContext(x, y, kind) {
        host.openContext(pane, x, y, kind)
    }

    function dragStart() {
        if (inArchive)
            return
        host.dragStart(pane)
    }

    function dragMove(x, y) {
        host.dragMove(x, y)
    }

    function dragEnd() {
        host.dragEnd()
    }

    onSearchTextChanged: {
        clearSelection()
        if (inArchive)
            rebuildTimer.restart()
        else
            searchTimer.restart()
    }

    onPathChanged: {
        if (searching)
            searchTimer.restart()
    }

    onInnerChanged: {
        if (inArchive && archiveState === "ready")
            rebuildTimer.restart()
    }

    Connections {
        target: FilesState

        function onSortFieldChanged() {
            rebuildTimer.restart()
        }

        function onSortReverseChanged() {
            rebuildTimer.restart()
        }

        function onDirsFirstChanged() {
            rebuildTimer.restart()
        }

        function onShowHiddenChanged() {
            rebuildTimer.restart()
        }
    }

    Timer {
        id: typeTimer

        interval: 900
    }

    Timer {
        id: rebuildTimer

        interval: 40
        onTriggered: {
            pane.rebuildArchive()
            if (pane.searching)
                pane.startSearch()
        }
    }

    Timer {
        id: searchTimer

        interval: 250
        onTriggered: pane.startSearch()
    }

    Timer {
        id: reloadTimer

        interval: 40
        onTriggered: pane.reloading = false
    }

    ScriptRunner {
        id: archiveLoader

        property string queued: ""
        property string current: ""

        function runQueued() {
            if (queued.length === 0)
                return
            current = queued
            queued = ""
            run([PaBin.path, "files-archive", "list", current])
        }

        onFinished: (code, output, errors) => {
            const done = archiveLoader.current
            pane.finishArchive(done, code, output)
            if (archiveLoader.queued.length > 0 && archiveLoader.queued !== done)
                archiveLoader.runQueued()
            else
                archiveLoader.queued = ""
        }
    }

    ListModel {
        id: archiveModel
    }

    ListModel {
        id: searchModel
    }

    ScriptRunner {
        id: searchLoader

        property var queued: []
        property var current: []

        function globQuote(text) {
            return String(text).replace(/[\\*?\[]/g, c => "\\" + c)
        }

        function runQueued() {
            if (queued.length === 0)
                return
            current = queued
            queued = []
            const argv = ["find", current[0], "-mindepth", "1"]
            if (!FilesState.showHidden)
                argv.push("(", "-name", ".*", "-prune", ")", "-o")
            argv.push("-iname", "*" + globQuote(current[1]) + "*", "-printf", "%y\\t%s\\t%T@\\t%p\\n")
            run(argv)
        }

        onFinished: (code, output, errors) => {
            const done = searchLoader.current
            pane.finishSearch(done[0], done[1], code, output)
            if (searchLoader.queued.length > 0)
                searchLoader.runQueued()
        }
    }

    FolderListModel {
        id: folderModel

        folder: !pane.host.visible || pane.reloading || pane.inArchive || pane.path.length === 0 ? "" : FilesPaths.pathToUrl(pane.path)
        showDirs: true
        showFiles: true
        showHidden: FilesState.showHidden
        showDotAndDotDot: false
        showDirsFirst: FilesState.dirsFirst
        caseSensitive: false
        sortReversed: FilesState.sortReverse
        sortField: FilesState.sortField === "size" ? FolderListModel.Size
            : (FilesState.sortField === "modified" ? FolderListModel.Time
                : (FilesState.sortField === "type" ? FolderListModel.Type : FolderListModel.Name))
        nameFilters: pane.filters
    }

    DropArea {
        id: paneDrop

        anchors.fill: parent
        enabled: !pane.inArchive && !pane.host.dragOverSidebar
        keys: ["files"]
        onDropped: (event) => {
            pane.host.dropOn(pane.path, event.source.paths)
            event.accept()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: pane.radius
        color: "transparent"
        border.width: paneDrop.containsDrag ? 2 : 0
        border.color: FilesStyle.accent
        z: 5
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: pane.split ? 24 : 0
            visible: pane.split
            color: pane.active ? FilesStyle.selection : "transparent"
            radius: pane.radius

            Text {
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: pane.displayPath
                color: pane.active ? FilesStyle.accent : FilesStyle.textDim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: (pane.active) ? Theme.boldWeight : Font.Normal
                elide: Text.ElideLeft
            }

            MouseArea {
                anchors.fill: parent
                onPressed: (mouse) => {
                    pane.activate()
                    mouse.accepted = false
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: pane.inArchive ? 34 : 0
            Layout.margins: pane.inArchive ? 6 : 0
            Layout.bottomMargin: 0
            visible: pane.inArchive
            radius: FilesStyle.radius(9)
            color: Theme.surfaceRaised

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 6
                spacing: 8

                Text {
                    textFormat: Text.PlainText
                    text: "▤"
                    color: FilesStyle.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                }

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: UiState.tr("Архив ", "Archive ") + FilesPaths.baseName(pane.arc) + " · "
                        + (pane.archiveState === "loading" ? UiState.tr("чтение…", "reading…")
                            : (pane.archiveEncrypted ? UiState.tr("зашифрован: содержимое извлечь нельзя без пароля", "encrypted: contents cannot be extracted without a password")
                                : UiState.tr("только просмотр, файлы не распаковываются", "view only, nothing is extracted")))
                        + (pane.archiveTruncated > 0 ? UiState.tr(" · показаны первые 20000 из ", " · first 20000 of ") + pane.archiveTruncated : "")
                    color: pane.archiveEncrypted ? Theme.warn : FilesStyle.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: extractLabel.implicitWidth + 18
                    visible: pane.archiveState === "ready" && !pane.archiveEncrypted
                    radius: FilesStyle.radius(7)
                    color: extractMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceStrong

                    Text {
                        id: extractLabel

                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: UiState.tr("Извлечь…", "Extract…")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Theme.boldWeight
                    }

                    MouseArea {
                        id: extractMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            pane.activate()
                            pane.host.extractFromArchive(pane.selectedCount === 0)
                        }
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: closeLabel.implicitWidth + 18
                    radius: FilesStyle.radius(7)
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceStrong

                    Text {
                        id: closeLabel

                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: UiState.tr("Закрыть архив", "Close archive")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Theme.boldWeight
                    }

                    MouseArea {
                        id: closeMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pane.closeArchive()
                    }
                }
            }
        }

        FilesView {
            id: view

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 6
            manager: pane
        }
    }
}
