import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../"
import "FilesState.qml"
import "FilesOps.qml"
import "FilesPlaces.qml"
import "../system"
import "FilesApps.qml"
import "FilesChooser.qml"
import "FilesStyle.qml"

FloatingWindow {
    id: window

    readonly property var archiveFormats: ["zip", "tar.gz", "tar.xz", "tar.zst", "tar.bz2", "tar"]
    readonly property var archiveSuffixes: ["zip", "tar", "gz", "xz", "zst", "bz2", "tgz", "txz", "tbz2", "tzst", "7z", "rar", "iso"]
    readonly property int slideMs: 140

    property bool chooser: false
    property bool extra: false
    property string windowId: ""
    property string startPath: ""
    property bool sidebarFocus: false
    property bool peekBefore: false
    property var tabs: [{
        left: { path: "", arc: "", inner: "", back: [], forward: [], selected: [] },
        right: { path: "", arc: "", inner: "", back: [], forward: [], selected: [] },
        split: false,
        ratio: 0.5,
        active: "left"
    }]
    property int tabIndex: 0
    property bool splitActive: false
    property real splitRatio: 0.5
    property var tabTip: null
    property bool dragActive: false
    property bool dragExternal: false
    property bool dragTextOnly: false
    property bool zoneHot: false
    property bool dragOverSidebar: false
    property var tabDrag: null
    property var pendingDest: null
    property var pendingSelect: []
    property var activePane: leftPane
    property var previewInfo: ({ path: "", multiCount: 0 })

    readonly property string homePath: FilesPlaces.home
    readonly property string trashPath: FilesPlaces.trashPath
    readonly property bool sidebarSettled: !FilesState.sidebarAuto || FilesState.sidebarPeek || sidebarWrap.settled
    readonly property bool inTrash: trashPath.length > 0 && !activePane.inArchive && (activePane.path === trashPath || activePane.path.indexOf(trashPath + "/") === 0)
    readonly property alias overlayRoot: overlayRoot
    readonly property alias leftPane: leftPane
    readonly property alias rightPane: rightPane
    readonly property var otherPane: splitActive ? (activePane === leftPane ? rightPane : leftPane) : null
    readonly property string currentPath: activePane.path
    readonly property bool canBack: activePane.canBack
    readonly property bool canForward: activePane.canForward
    readonly property var crumbs: activePane.crumbs
    readonly property int selectedCount: activePane.selectedCount
    readonly property string searchText: activePane.searchText
    readonly property int itemCount: activePane.count
    readonly property string displayPath: activePane.displayPath
    readonly property string selectionText: activePane.selectionText
    readonly property bool ready: FilesState.loaded && FilesPlaces.home.length > 0

    visible: chooser ? FilesChooser.active : (extra ? true : UiState.filesAppOpen)
    title: chooser
        ? UiState.tr("Project A: выбор файла", "Project A: file chooser") + (FilesChooser.request.title ? " — " + FilesChooser.request.title : "")
        : UiState.tr("Файлы Project A", "Project A Files")
    color: Qt.alpha(Theme.popupBg, SurfaceStyle.windows)
    implicitWidth: 1120
    implicitHeight: 720
    minimumSize: Qt.size(900, 480)
    onClosed: {
        if (chooser)
            FilesChooser.cancel()
        else if (extra)
            UiState.closeFilesWindow(windowId)
        else
            UiState.filesAppOpen = false
    }

    function focusContent() {
        toolbar.releaseFocus()
        chooserBar.releaseFocus()
        keyScope.forceActiveFocus()
    }

    function setActivePane(target) {
        if (target && activePane !== target)
            activePane = target
    }

    function emptySnap(path) {
        return { path: path || "", arc: "", inner: "", back: [], forward: [], selected: [] }
    }

    function insideMount(path, mountpoint) {
        return mountpoint.length > 0 && (path === mountpoint || path.indexOf(mountpoint + "/") === 0)
    }

    function leaveLostMount(mountpoint) {
        const target = FilesPlaces.home.length > 0 ? FilesPlaces.home : "/"
        if (insideMount(leftPane.path, mountpoint))
            leftPane.navigate(target)
        if (splitActive && insideMount(rightPane.path, mountpoint))
            rightPane.navigate(target)
        tabs = tabs.map((t, i) => {
            if (i === tabIndex)
                return t
            return Object.assign({}, t, {
                left: insideMount(t.left.path, mountpoint) ? emptySnap(target) : t.left,
                right: insideMount(t.right.path, mountpoint) ? emptySnap(target) : t.right
            })
        })
    }

    function newTab(path) {
        return { left: emptySnap(path), right: emptySnap(""), split: false, ratio: FilesState.splitRatio, active: "left" }
    }

    function saveTab() {
        const list = tabs.slice()
        const old = list[tabIndex]
        list[tabIndex] = {
            left: leftPane.snapshot(),
            right: splitActive ? rightPane.snapshot() : old.right,
            split: splitActive,
            ratio: splitRatio,
            active: activePane === rightPane ? "right" : "left"
        }
        tabs = list
        tabTip = null
    }

    function loadTab(index) {
        const t = tabs[index]
        splitActive = t.split
        splitRatio = t.ratio
        leftPane.restore(t.left)
        rightPane.restore(t.split ? t.right : emptySnap(""))
        activePane = t.split && t.active === "right" ? rightPane : leftPane
        FilesState.lastPath = leftPane.path
    }

    function init() {
        if (chooser && !FilesChooser.active)
            return
        if (leftPane.path.length > 0 || !ready)
            return
        const start = startPath.length > 0 ? startPath : (FilesState.lastPath.length > 0 ? FilesState.lastPath : FilesPlaces.home)
        leftPane.jump(start)
        FilesOps.check(leftPane.path, "init")
    }

    function toggleSplit() {
        if (splitActive) {
            saveTab()
            splitActive = false
            rightPane.restore(emptySnap(""))
            setActivePane(leftPane)
        } else {
            const memory = tabs[tabIndex].right
            splitActive = true
            rightPane.restore(memory.path.length > 0 ? memory : emptySnap(leftPane.path))
        }
        saveTab()
        focusContent()
    }

    function setSplitRatio(value) {
        const clamped = Math.max(0.2, Math.min(0.8, value))
        splitRatio = clamped
        FilesState.splitRatio = clamped
    }

    function paneTitle(snap) {
        if (snap.arc && snap.arc.length > 0)
            return snap.arc + (snap.inner && snap.inner.length > 0 ? " → /" + snap.inner : "")
        return snap.path || "/"
    }

    function paneLabel(snap) {
        if (snap.arc && snap.arc.length > 0)
            return FilesPaths.baseName(snap.arc)
        return FilesPaths.baseName(snap.path || "/")
    }

    function switchPane() {
        if (splitActive)
            setActivePane(otherPane)
    }

    function navigate(target) {
        activePane.navigate(target)
    }

    function goBack() {
        activePane.goBack()
    }

    function goForward() {
        activePane.goForward()
    }

    function goUp() {
        activePane.goUp()
    }

    function reload() {
        activePane.reload()
    }

    function setSearch(text) {
        if (activePane.searchText !== text)
            activePane.searchText = text
    }

    function addTab(target) {
        if (tabs.length >= 12)
            return
        saveTab()
        const list = tabs.concat([newTab(target || leftPane.path)])
        tabs = list
        tabIndex = list.length - 1
        loadTab(tabIndex)
    }

    function closeTab(index) {
        if (tabs.length <= 1) {
            if (extra)
                UiState.closeFilesWindow(windowId)
            else
                UiState.filesAppOpen = false
            return
        }
        saveTab()
        const list = tabs.filter((t, i) => i !== index)
        tabs = list
        if (tabIndex >= list.length)
            tabIndex = list.length - 1
        else if (index < tabIndex)
            tabIndex = tabIndex - 1
        loadTab(tabIndex)
    }

    function tabIsSplit(index) {
        return index === tabIndex ? splitActive : tabs[index].split === true
    }

    function tabLabelAt(index) {
        if (index === tabIndex)
            return paneLabel(leftPane.snapshotLight())
        return tabs[index] ? paneLabel(tabs[index].left) : ""
    }

    function moveTab(from, slot) {
        saveTab()
        const list = tabs.slice()
        const current = list[tabIndex]
        const moved = list.splice(from, 1)[0]
        list.splice(slot > from ? slot - 1 : slot, 0, moved)
        tabs = list
        tabIndex = list.indexOf(current)
    }

    function mergeTabs(from, into) {
        saveTab()
        const source = tabs[from]
        const target = tabs[into]
        if (source.split === true || target.split === true)
            return
        const merged = { left: target.left, right: source.left, split: true, ratio: FilesState.splitRatio, active: "right" }
        const list = tabs.slice()
        list[into] = merged
        list.splice(from, 1)
        tabs = list
        tabIndex = list.indexOf(merged)
        loadTab(tabIndex)
    }

    function bookmarkTab(index) {
        const path = index === tabIndex ? leftPane.path : tabs[index].left.path
        if (!path || path.length === 0 || (index === tabIndex ? leftPane.inArchive : tabs[index].left.arc.length > 0))
            return
        FilesState.addBookmark(path)
        FilesOps.error = ""
        FilesOps.message = UiState.tr("Добавлено в закладки: ", "Added to bookmarks: ") + path
    }

    function bookmarkPaths(paths) {
        if (activePane.inArchive)
            return
        const dirs = paths.filter(p => activePane.isDirAtPath(p))
        dirs.forEach(p => FilesState.addBookmark(p))
        if (dirs.length > 0) {
            FilesOps.error = ""
            FilesOps.message = UiState.tr("Добавлено в закладки: ", "Added to bookmarks: ") + dirs.length
        }
    }

    function tabDragBegin(index) {
        tabTip = null
        tabDrag = { index: index, x: 0, y: 0, mode: "none", slot: -1, target: -1 }
    }

    function dragNearSidebar(x) {
        const edge = sidebarWrap.mapToItem(overlayRoot, flyout.width, 0).x
        dragOverSidebar = x <= edge
        if (!FilesState.sidebarAuto)
            return
        sidebarWrap.hoverOpen = x <= (sidebarWrap.hoverOpen ? FilesState.sidebarWidth + 12 : 40)
    }

    function tabDragMove(x, y) {
        if (!tabDrag)
            return
        dragNearSidebar(x)
        const hit = tabStrip.hitTest(x, y, tabDrag.index)
        let mode = "none"
        if (hit)
            mode = hit.mode
        else if (sidebar.zoneHit(x, y))
            mode = "bookmark"
        tabDrag = { index: tabDrag.index, x: x, y: y, mode: mode, slot: hit ? hit.slot : -1, target: hit ? hit.target : -1 }
    }

    function tabDragEnd() {
        const d = tabDrag
        tabDrag = null
        hideTimerKick()
        if (!d)
            return
        if (d.mode === "move")
            moveTab(d.index, d.slot)
        else if (d.mode === "merge")
            mergeTabs(d.index, d.target)
        else if (d.mode === "bookmark")
            bookmarkTab(d.index)
    }

    function tabDragCancel() {
        tabDrag = null
        hideTimerKick()
    }

    function stepTab(direction) {
        const count = tabs.length
        if (count > 1)
            selectTab((tabIndex + direction + count) % count)
    }

    function enterSidebar() {
        peekBefore = FilesState.sidebarPeek
        FilesState.sidebarPeek = true
        sidebarFocus = true
        const places = FilesPlaces.places
        let start = 0
        for (let i = 0; i < places.length; ++i) {
            if (places[i].path === currentPath)
                start = i
        }
        sidebar.jumpKbd(start)
    }

    function leaveSidebar() {
        sidebarFocus = false
        sidebar.kbdIndex = -1
        FilesState.sidebarPeek = peekBefore
        focusContent()
    }

    function sidebarKey(event) {
        const key = event.key
        const alt = (event.modifiers & Qt.AltModifier) !== 0
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
        if (alt || ctrl)
            return false
        if (key === Qt.Key_Down) {
            sidebar.moveKbd(1)
        } else if (key === Qt.Key_Up) {
            sidebar.moveKbd(-1)
        } else if (key === Qt.Key_Home) {
            sidebar.jumpKbd(0)
        } else if (key === Qt.Key_End) {
            sidebar.jumpKbd(1000000)
        } else if (key === Qt.Key_PageDown) {
            sidebar.moveKbd(6)
        } else if (key === Qt.Key_PageUp) {
            sidebar.moveKbd(-6)
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            sidebar.activateKbd()
            leaveSidebar()
        } else if (key === Qt.Key_Delete) {
            sidebar.removeKbd()
        } else if (key === Qt.Key_Escape || key === Qt.Key_Tab || key === Qt.Key_Backtab || key === Qt.Key_Right) {
            leaveSidebar()
        } else {
            return false
        }
        return true
    }

    function contextByKey() {
        const point = activePane.cursorPoint()
        openContext(activePane, point.x, point.y, activePane.selectedCount > 0 ? "item" : "empty")
        contextMenu.stepKbd(1)
    }

    function viewMenuByKey() {
        openViewMenu(overlayRoot.width - 250, 86)
        contextMenu.stepKbd(1)
    }

    function sortMenuByKey() {
        openSortMenu(overlayRoot.width - 250, 86)
        contextMenu.stepKbd(1)
    }

    function openFilterMenuByKey() {
        if (FilesChooser.filters.length > 1) {
            openFilterMenu(overlayRoot.width - 300, overlayRoot.height - 60, 0)
            contextMenu.stepKbd(1)
        }
    }

    function openSelectedInTab() {
        if (selectedCount === 1 && !activePane.inArchive) {
            const target = activePane.selectedPaths()[0]
            if (activePane.isDirAtPath(target))
                addTab(target)
        }
    }

    function selectTab(index) {
        if (index === tabIndex)
            return
        saveTab()
        tabIndex = index
        loadTab(index)
    }

    function openFile(target) {
        if (!chooser) {
            FilesApps.open(target)
            return
        }
        if (FilesChooser.mode === "save") {
            FilesChooser.saveName = FilesPaths.baseName(target)
        } else if (FilesChooser.mode === "open" && !FilesChooser.request.directory) {
            FilesChooser.finish([target])
        }
    }

    function openFilterMenu(x, y, width) {
        const items = FilesChooser.filters.map((f, i) => ({
            label: f.name,
            hint: i === FilesChooser.filterIndex ? "✓" : "",
            action: () => { FilesChooser.filterIndex = i }
        }))
        const height = items.length * 30 + 12
        contextMenu.openAt(x + width - contextMenu.menuWidth, y - height - 4, items)
    }

    function chooserFail(text) {
        FilesChooser.notice = text
    }

    function chooserAccept() {
        const req = FilesChooser.request
        FilesChooser.notice = ""
        if (FilesChooser.mode === "open") {
            const picked = activePane.inArchive ? [] : activePane.selectedPaths()
            const dirs = picked.filter(p => activePane.isDirAtPath(p))
            const files = picked.filter(p => !activePane.isDirAtPath(p))
            let result = req.directory ? dirs : files
            if (req.directory && result.length === 0 && !activePane.inArchive)
                result = [currentPath]
            if (result.length === 0) {
                chooserFail(req.directory ? UiState.tr("Выберите папку", "Select a folder") : UiState.tr("Выберите файл", "Select a file"))
                return
            }
            if (!req.multiple && result.length > 1) {
                chooserFail(UiState.tr("Выберите один объект", "Select a single item"))
                return
            }
            FilesChooser.finish(result)
            return
        }
        if (activePane.inArchive) {
            chooserFail(UiState.tr("В архив сохранять нельзя", "Saving into an archive is not possible"))
            return
        }
        if (FilesChooser.mode === "saveFiles") {
            FilesChooser.finish(req.names.map(n => currentPath + "/" + n))
            return
        }
        const name = FilesChooser.saveName.trim()
        if (name.length === 0 || name.indexOf("/") >= 0 || name === "." || name === "..") {
            chooserFail(UiState.tr("Введите допустимое имя файла", "Enter a valid file name"))
            return
        }
        const target = currentPath + "/" + name
        if (activePane.indexOfPath(target) >= 0) {
            dialog.ask({
                title: UiState.tr("Заменить файл?", "Replace the file?"),
                text: UiState.tr("Файл «", "The file “") + name + UiState.tr("» уже существует. Приложение заменит его при сохранении.", "” already exists. The application will replace it when saving."),
                confirm: UiState.tr("Заменить", "Replace"),
                danger: true,
                enterConfirms: false,
                onAccept: () => FilesChooser.finish([target])
            })
            return
        }
        FilesChooser.finish([target])
    }

    function chooserBegin() {
        const req = FilesChooser.request
        const where = req.folder && req.folder.length > 0 ? req.folder : (FilesState.lastPath.length > 0 ? FilesState.lastPath : homePath)
        if (leftPane.path.length === 0)
            leftPane.jump(where)
        else
            leftPane.navigate(where)
        leftPane.clearSelection()
        if (FilesChooser.mode === "save")
            chooserBar.focusName()
        else
            focusContent()
        Hyprland.dispatch('hl.dsp.focus({ window = "title:^(Project A: выбор файла.*|Project A: file chooser.*)$" })')
    }

    function withWrite(callback) {
        callback()
    }

    function focusSelf() {
        Hyprland.dispatch('hl.dsp.focus({ window = "title:^(Файлы Project A.*|Project A Files.*)$" })')
    }

    function toggleQueue() {
        statusBar.expanded = !statusBar.expanded
    }

    function describePaths(paths) {
        if (paths.length === 1)
            return paths[0]
        const names = paths.slice(0, 5).map(p => "• " + FilesPaths.baseName(p))
        const more = paths.length > 5 ? "\n" + UiState.tr("…и ещё ", "…and ") + (paths.length - 5) : ""
        return UiState.tr("Объектов: ", "Items: ") + paths.length + "\n" + names.join("\n") + more
    }

    function copySelection() {
        if (activePane.inArchive) {
            archiveFileHint()
            return
        }
        const paths = activePane.selectedPaths()
        if (paths.length > 0)
            FilesState.setClipboard(paths, "copy")
    }

    function cutSelection() {
        if (blocked(activePane))
            return
        const paths = activePane.selectedPaths()
        if (paths.length > 0)
            FilesState.setClipboard(paths, "cut")
    }

    function paste(destination) {
        if (blocked(activePane))
            return
        if (FilesState.clipboardPaths.length === 0)
            return
        const dest = destination || currentPath
        const paths = FilesState.clipboardPaths
        const mode = FilesState.clipboardMode
        withWrite(() => {
            if (mode === "cut")
                FilesOps.move(dest, paths)
            else
                FilesOps.copy(dest, paths)
        })
    }

    function transferToOther(mode) {
        if (!splitActive)
            return
        if (blocked(otherPane))
            return
        const paths = activePane.selectedPaths()
        const dest = otherPane.path
        if (paths.length === 0 || dest.length === 0)
            return
        if (activePane.inArchive) {
            if (mode === "move") {
                blocked(activePane)
                return
            }
            if (activePane.archiveEncrypted) {
                FilesOps.error = UiState.tr("Архив зашифрован: извлечь содержимое без пароля нельзя", "The archive is encrypted: its contents cannot be extracted without a password")
                return
            }
            const archive = activePane.arc
            const entries = activePane.selectedEntries().map(e => FilesPaths.escapePattern(e))
            withWrite(() => FilesOps.extract(archive, dest, "here", entries))
            return
        }
        withWrite(() => {
            if (mode === "move")
                FilesOps.move(dest, paths)
            else
                FilesOps.copy(dest, paths)
        })
    }

    function trashSelection() {
        if (blocked(activePane))
            return
        if (inTrash) {
            deleteSelection()
            return
        }
        const paths = activePane.selectedPaths()
        if (paths.length === 0)
            return
        dialog.ask({
            title: UiState.tr("Переместить в корзину?", "Move to trash?"),
            text: describePaths(paths),
            confirm: UiState.tr("В корзину", "Move to trash"),
            danger: true,
            onAccept: () => withWrite(() => FilesOps.trash(paths))
        })
    }

    function deleteSelection() {
        if (blocked(activePane))
            return
        const paths = activePane.selectedPaths()
        if (paths.length === 0)
            return
        dialog.ask({
            title: UiState.tr("Удалить навсегда?", "Delete permanently?"),
            text: describePaths(paths),
            notice: UiState.tr("Это окончательное удаление без корзины. Восстановить файлы будет невозможно.",
                               "This is permanent deletion without the trash. The files cannot be restored."),
            confirm: UiState.tr("Удалить навсегда", "Delete permanently"),
            danger: true,
            onAccept: () => withWrite(() => FilesOps.deletePermanently(paths))
        })
    }

    function renameSelected() {
        if (selectedCount !== 1 || blocked(activePane))
            return
        const path = activePane.selectedPaths()[0]
        dialog.ask({
            title: UiState.tr("Переименовать", "Rename"),
            input: true,
            value: FilesPaths.baseName(path),
            confirm: UiState.tr("Переименовать", "Rename"),
            onAccept: (name) => withWrite(() => FilesOps.rename(path, name))
        })
    }

    function newFolder() {
        if (blocked(activePane))
            return
        const parent = currentPath
        dialog.ask({
            title: UiState.tr("Новая директория", "New directory"),
            input: true,
            value: UiState.tr("Новая директория", "New directory"),
            confirm: UiState.tr("Создать", "Create"),
            onAccept: (name) => withWrite(() => FilesOps.mkdir(parent, name))
        })
    }

    function newFile() {
        if (blocked(activePane))
            return
        const parent = currentPath
        dialog.ask({
            title: UiState.tr("Новый файл", "New file"),
            input: true,
            value: UiState.tr("Новый файл.txt", "New file.txt"),
            confirm: UiState.tr("Создать", "Create"),
            onAccept: (name) => withWrite(() => FilesOps.mkfile(parent, name))
        })
    }

    function stripSuffix(name) {
        const dot = name.lastIndexOf(".")
        return dot > 0 ? name.substring(0, dot) : name
    }

    function checkDestination(text, action) {
        const resolved = activePane.resolveTyped(text)
        if (resolved.length === 0) {
            FilesOps.error = UiState.tr("Укажите папку назначения", "Enter a destination folder")
            return
        }
        pendingDest = action
        FilesOps.check(resolved, "dest")
    }

    function archiveSelection() {
        if (blocked(activePane))
            return
        const paths = activePane.selectedPaths()
        if (paths.length === 0)
            return
        const base = paths.length === 1 ? (activePane.isDirAtPath(paths[0]) ? FilesPaths.baseName(paths[0]) : stripSuffix(FilesPaths.baseName(paths[0]))) : FilesPaths.baseName(currentPath)
        dialog.ask({
            title: UiState.tr("Создать архив", "Create archive"),
            text: describePaths(paths),
            input: true,
            label: UiState.tr("Имя архива (расширение добавится само)", "Archive name (the extension is added)"),
            value: base === "/" ? "archive" : base,
            second: true,
            label2: UiState.tr("Папка назначения", "Destination folder"),
            value2: currentPath,
            choices: archiveFormats,
            choice: 0,
            confirm: UiState.tr("Создать", "Create"),
            onAccept: (name, dest, picked) => checkDestination(dest, (resolved) => withWrite(() => FilesOps.compress(resolved, name.trim(), archiveFormats[picked], paths)))
        })
    }

    function extractSelection() {
        if (selectedCount !== 1)
            return
        const archive = activePane.selectedPaths()[0]
        dialog.ask({
            title: UiState.tr("Распаковать архив", "Extract archive"),
            text: archive,
            second: true,
            label2: UiState.tr("Папка назначения", "Destination folder"),
            value2: currentPath,
            choices: [UiState.tr("В новую папку", "Into a new folder"), UiState.tr("Сюда (имеющиеся файлы не заменяются)", "Here (existing files are kept)")],
            choice: 0,
            confirm: UiState.tr("Распаковать", "Extract"),
            onAccept: (unused, dest, picked) => checkDestination(dest, (resolved) => withWrite(() => FilesOps.extract(archive, resolved, picked === 0 ? "new" : "here")))
        })
    }

    function isArchiveSelected() {
        if (selectedCount !== 1)
            return false
        const path = activePane.selectedPaths()[0]
        const index = activePane.indexOfPath(path)
        if (index < 0 || activePane.isDirAt(index))
            return false
        return opensAsArchive(activePane.roleAt(index, "fileSuffix"), true)
    }

    function opensAsArchive(suffix, force) {
        if (!force && !FilesState.openArchives)
            return false
        return archiveSuffixes.indexOf(String(suffix).toLowerCase().split(".").pop()) >= 0
    }

    function blocked(pane) {
        if (pane && pane.inArchive) {
            FilesOps.error = UiState.tr("Архив открыт только для просмотра: менять его содержимое нельзя", "The archive is open for viewing only: its contents cannot be changed")
            return true
        }
        return false
    }

    function archiveFileHint() {
        FilesOps.error = ""
        FilesOps.message = UiState.tr("Файл внутри архива не открывается: извлеките его через контекстное меню", "A file inside an archive cannot be opened: extract it from the context menu")
    }

    function archiveFailed(reason, archivePath) {
        const name = FilesPaths.baseName(archivePath)
        if (reason === "unsupported") {
            openFile(archivePath)
            FilesOps.error = ""
            FilesOps.message = name + ": " + UiState.tr("не архив или формат не поддерживается, открыт во внешнем приложении", "not an archive or an unsupported format, opened in an external application")
            return
        }
        let text = ""
        switch (reason) {
        case "corrupt": text = UiState.tr("архив повреждён или оборван", "the archive is damaged or truncated"); break
        case "encrypted": text = UiState.tr("архив зашифрован", "the archive is encrypted"); break
        case "empty": text = UiState.tr("архив пуст", "the archive is empty"); break
        case "missing": text = UiState.tr("файл не найден", "file not found"); break
        case "denied": text = UiState.tr("нет прав на чтение", "no permission to read"); break
        case "no-archiver": text = UiState.tr("не найден bsdtar (libarchive)", "bsdtar (libarchive) not found"); break
        case "timeout": text = UiState.tr("чтение заняло слишком много времени", "reading took too long"); break
        default: text = UiState.tr("не удалось прочитать архив", "could not read the archive")
        }
        FilesOps.message = ""
        FilesOps.error = name + ": " + text
    }

    function extractFromArchive(all) {
        const pane = activePane
        if (!pane.inArchive)
            return
        if (pane.archiveEncrypted) {
            FilesOps.error = UiState.tr("Архив зашифрован: извлечь содержимое без пароля нельзя", "The archive is encrypted: its contents cannot be extracted without a password")
            return
        }
        const archive = pane.arc
        const entries = all ? [] : pane.selectedEntries()
        const everything = all || entries.length === 0
        const preview = entries.slice(0, 5).map(e => "• " + FilesPaths.baseName(e)).join("\n") + (entries.length > 5 ? "\n" + UiState.tr("…и ещё ", "…and ") + (entries.length - 5) : "")
        dialog.ask({
            title: everything ? UiState.tr("Извлечь весь архив", "Extract the whole archive") : UiState.tr("Извлечь выбранное", "Extract the selection"),
            text: everything ? archive : preview,
            second: true,
            label2: UiState.tr("Папка назначения", "Destination folder"),
            value2: pane.path,
            choices: [UiState.tr("В новую папку", "Into a new folder"), UiState.tr("Сюда (имеющиеся файлы не заменяются)", "Here (existing files are kept)")],
            choice: 0,
            confirm: UiState.tr("Извлечь", "Extract"),
            onAccept: (unused, dest, picked) => checkDestination(dest, (resolved) => withWrite(() => FilesOps.extract(archive, resolved, picked === 0 ? "new" : "here", everything ? [] : entries.map(e => FilesPaths.escapePattern(e)))))
        })
    }

    function showProperties() {
        if (activePane.inArchive) {
            properties.show(activePane.arc)
            return
        }
        properties.show(selectedCount === 1 ? activePane.selectedPaths()[0] : currentPath)
    }

    function copyPath() {
        const paths = selectedCount > 0 ? activePane.selectedPaths().map(p => activePane.inArchive ? p.replace(activePane.arc + "!/", activePane.arc + "/") : p) : [displayPath]
        Quickshell.execDetached(["wl-copy", paths.join("\n")])
    }

    function dropOn(destination, paths) {
        if (!paths || paths.length === 0 || FilesPaths.isLoc(destination) || String(destination).indexOf("!/") >= 0 || activePane.inArchive)
            return
        const filtered = paths.filter(p => p !== destination && FilesPaths.parentOf(p) !== FilesPaths.normalizePath(destination))
        if (filtered.length === 0)
            return
        dialog.ask({
            title: UiState.tr("Переместить сюда?", "Move here?"),
            text: describePaths(filtered) + "\n→ " + destination,
            confirm: UiState.tr("Переместить", "Move"),
            onAccept: () => withWrite(() => FilesOps.move(destination, filtered))
        })
    }

    function setSort(field) {
        if (FilesState.sortField === field)
            FilesState.sortReverse = !FilesState.sortReverse
        else {
            FilesState.sortField = field
            FilesState.sortReverse = false
        }
    }

    function submitPath(text) {
        const resolved = activePane.resolveTyped(text)
        if (resolved.length === 0) {
            toolbar.showPathError(UiState.tr("Введите путь", "Enter a path"))
            return
        }
        const inside = activePane.resolveInArchive(resolved)
        if (inside.length > 0) {
            activePane.navigate(inside)
            toolbar.endPathEdit()
            focusContent()
            return
        }
        FilesOps.check(resolved, "typed")
    }

    function openPath(text) {
        const resolved = activePane.resolveTyped(text)
        if (resolved.length > 0)
            FilesOps.check(resolved, "ipc")
    }

    function problemText(kind) {
        if (kind === "denied")
            return UiState.tr("Нет доступа к каталогу", "No access to this folder")
        if (kind === "missing")
            return UiState.tr("Каталог не найден", "Folder not found")
        return UiState.tr("Путь недоступен", "Path is unavailable")
    }

    function handleChecked(path, kind, purpose) {
        const good = kind === "dir" || kind === "file"
        if (purpose === "typed" || purpose === "ipc") {
            if (good) {
                if (kind === "dir") {
                    activePane.navigate(path)
                } else if (opensAsArchive(FilesPaths.baseName(path).split(".").slice(1).join("."))) {
                    activePane.navigate(FilesPaths.encodeLoc(path, ""))
                } else {
                    pendingSelect = [path]
                    activePane.navigate(FilesPaths.parentOf(path))
                    selectTimer.restart()
                }
                toolbar.endPathEdit()
                focusContent()
            } else if (purpose === "typed") {
                toolbar.showPathError(problemText(kind))
            } else {
                FilesOps.error = problemText(kind) + ": " + path
            }
        } else if (purpose === "history") {
            if (kind === "dir") {
                activePane.navigate(path)
            } else {
                if (kind === "missing")
                    FilesState.forgetVisit(path)
                FilesOps.error = problemText(kind) + ": " + path
            }
        } else if (purpose === "dest") {
            const action = pendingDest
            pendingDest = null
            if (kind === "dir" && action) {
                action(path)
            } else {
                FilesOps.error = problemText(kind) + ": " + path
            }
        } else if (purpose === "init") {
            if (kind !== "dir") {
                FilesState.forgetVisit(path)
                leftPane.jump(FilesPlaces.home)
                FilesOps.error = problemText(kind) + ": " + path
            }
        }
    }

    function openTerminalHere(directory) {
        FilesApps.openTerminal(directory, (text) => { FilesOps.message = ""; FilesOps.error = text })
    }

    function openCreateMenu(x, y) {
        contextMenu.openAt(x, y, [
            { label: UiState.tr("Новая директория", "New directory"), hint: "F7", enabled: !activePane.inArchive, action: () => newFolder() },
            { label: UiState.tr("Новый файл", "New file"), hint: "Shift+F7", enabled: !activePane.inArchive, action: () => newFile() }
        ])
    }

    function openSortMenu(x, y) {
        const mark = (value) => FilesState.sortField === value ? "✓" : ""
        contextMenu.openAt(x, y, [
            { label: UiState.tr("По имени", "By name"), hint: mark("name"), action: () => { FilesState.sortField = "name" } },
            { label: UiState.tr("По размеру", "By size"), hint: mark("size"), action: () => { FilesState.sortField = "size" } },
            { label: UiState.tr("По дате", "By date"), hint: mark("modified"), action: () => { FilesState.sortField = "modified" } },
            { label: UiState.tr("По типу", "By type"), hint: mark("type"), action: () => { FilesState.sortField = "type" } },
            { separator: true },
            { label: UiState.tr("Обратный порядок", "Reverse order"), hint: FilesState.sortReverse ? "✓" : "", action: () => { FilesState.sortReverse = !FilesState.sortReverse } },
            { label: UiState.tr("Папки сначала", "Folders first"), hint: FilesState.dirsFirst ? "✓" : "", action: () => { FilesState.dirsFirst = !FilesState.dirsFirst } }
        ])
    }

    function openViewMenu(x, y) {
        const mark = (value) => FilesState.viewMode === value ? "✓" : ""
        contextMenu.openAt(x, y, [
            { label: UiState.tr("Список", "List"), hint: mark("list"), action: () => { FilesState.viewMode = "list" } },
            { label: UiState.tr("Подробный список", "Detailed list"), hint: mark("details"), action: () => { FilesState.viewMode = "details" } },
            { label: UiState.tr("Компактный список", "Compact list"), hint: mark("compact"), action: () => { FilesState.viewMode = "compact" } },
            { label: UiState.tr("Плитки", "Tiles"), hint: mark("grid"), action: () => { FilesState.viewMode = "grid" } },
            { separator: true },
            { label: UiState.tr("Миниатюры изображений", "Image thumbnails"), hint: FilesState.thumbnails ? "✓" : "", action: () => { FilesState.thumbnails = !FilesState.thumbnails } },
            { label: UiState.tr("Предпросмотр", "Preview"), hint: FilesState.previewOpen ? "✓" : "", action: () => { FilesState.previewOpen = !FilesState.previewOpen } },
            { label: UiState.tr("Две панели", "Split view"), hint: splitActive ? "✓  F3" : "F3", action: () => toggleSplit() },
        ])
    }

    function shortPath(path) {
        const home = FilesPlaces.home
        return home.length > 1 && (path === home || path.indexOf(home + "/") === 0) ? "~" + path.substring(home.length) : path
    }

    function openWithMenu(x, y) {
        if (selectedCount !== 1)
            return
        const path = activePane.selectedPaths()[0]
        FilesApps.lookup(path, (mime, apps) => {
            const items = apps.map(a => ({ label: a.name, action: () => FilesApps.launch(a.id, path) }))
            if (items.length === 0)
                items.push({ label: UiState.tr("Подходящих приложений нет", "No matching applications"), enabled: false })
            items.push({ separator: true })
            items.push({ label: UiState.tr("Другое приложение…", "Other application…"), action: () => appPicker.ask(path) })
            if (mime.length > 0) {
                items.push({ label: UiState.tr("Приложения по умолчанию…", "Default applications…"), action: () => openFilesSettings(mime) })
            }
            contextMenu.openAt(x, y, items, true)
        })
    }

    function openFilesSettings(mime) {
        if (mime && mime.length > 0)
            DefaultApps.search(mime)
        UiState.requestedSettingsPage = "files"
        UiState.settingsAppOpen = true
    }

    function openContext(source, x, y, kind) {
        setActivePane(source)
        const hasClipboard = FilesState.clipboardPaths.length > 0
        if (source.inArchive) {
            const ready = source.archiveState === "ready" && !source.archiveEncrypted
            if (kind === "empty") {
                contextMenu.openAt(x, y, [
                    { label: UiState.tr("Извлечь весь архив…", "Extract the whole archive…"), enabled: ready, action: () => extractFromArchive(true) },
                    { separator: true },
                    { label: UiState.tr("Обновить", "Refresh"), hint: "F5", action: () => reload() },
                    { label: UiState.tr("Закрыть архив", "Close archive"), action: () => source.closeArchive() }
                ])
                return
            }
            const one = selectedCount === 1
            const dirEntry = one && source.isDirAtPath(source.selectedPaths()[0])
            const archiveItems = [
                { label: UiState.tr("Открыть", "Open"), enabled: dirEntry, hint: "Enter", action: () => source.openSelected() },
                { separator: true },
                { label: UiState.tr("Извлечь выбранное…", "Extract the selection…"), enabled: ready, action: () => extractFromArchive(false) }
            ]
            if (splitActive)
                archiveItems.push({ label: UiState.tr("Извлечь в другую панель", "Extract to the other pane"), enabled: ready, hint: "Shift+F5", action: () => transferToOther("copy") })
            archiveItems.push({ separator: true })
            archiveItems.push({ label: UiState.tr("Копировать путь", "Copy path"), action: () => copyPath() })
            archiveItems.push({ label: UiState.tr("Закрыть архив", "Close archive"), action: () => source.closeArchive() })
            contextMenu.openAt(x, y, archiveItems)
            return
        }
        if (kind === "empty") {
            contextMenu.openAt(x, y, [
                { label: UiState.tr("Новая директория", "New directory"), hint: "F7", action: () => newFolder() },
                { label: UiState.tr("Новый файл", "New file"), hint: "Shift+F7", action: () => newFile() },
                { separator: true },
                { label: UiState.tr("Вставить", "Paste"), enabled: hasClipboard, hint: "Ctrl+V", action: () => paste() },
                { separator: true },
                { label: UiState.tr("Открыть в терминале", "Open in terminal"), action: () => openTerminalHere(currentPath) },
                { label: UiState.tr("Показывать скрытые", "Show hidden"), hint: FilesState.showHidden ? "✓" : "", action: () => { FilesState.showHidden = !FilesState.showHidden } },
                { label: UiState.tr("Обновить", "Refresh"), hint: "F5", action: () => reload() },
                { label: UiState.tr("Свойства папки", "Folder properties"), action: () => showProperties() }
            ])
            return
        }
        const single = selectedCount === 1
        const onlyPath = single ? activePane.selectedPaths()[0] : ""
        const onlyDir = single && activePane.isDirAtPath(onlyPath)
        const items = [
            { label: UiState.tr("Открыть", "Open"), enabled: single, hint: "Enter", action: () => activePane.openSelected() }
        ]
        if (onlyDir)
            items.push({ label: UiState.tr("Открыть в новой вкладке", "Open in new tab"), action: () => addTab(onlyPath) })
        if (single && !onlyDir && isArchiveSelected())
            items.push({ label: UiState.tr("Просмотреть архив", "Browse archive"), action: () => activePane.navigate(FilesPaths.encodeLoc(onlyPath, "")) })
        if (single && !onlyDir)
            items.push({ label: UiState.tr("Открыть с помощью…", "Open with…"), action: () => openWithMenu(x, y) })
        items.push({ separator: true })
        items.push({ label: UiState.tr("Копировать", "Copy"), hint: "Ctrl+C", action: () => copySelection() })
        items.push({ label: UiState.tr("Вырезать", "Cut"), hint: "Ctrl+X", action: () => cutSelection() })
        items.push({ label: UiState.tr("Вставить", "Paste"), enabled: hasClipboard && (onlyDir || !single), hint: "Ctrl+V", action: () => paste(onlyDir ? onlyPath : currentPath) })
        if (splitActive) {
            items.push({ label: UiState.tr("Копировать в другую панель", "Copy to other pane"), hint: "Shift+F5", action: () => transferToOther("copy") })
            items.push({ label: UiState.tr("Переместить в другую панель", "Move to other pane"), hint: "Shift+F6", action: () => transferToOther("move") })
        }
        items.push({ separator: true })
        items.push({ label: UiState.tr("Переименовать", "Rename"), enabled: single, hint: "F2", action: () => renameSelected() })
        if (!inTrash)
            items.push({ label: UiState.tr("В корзину", "Move to trash"), danger: true, hint: "Del", action: () => trashSelection() })
        items.push({ label: UiState.tr("Удалить навсегда", "Delete permanently"), danger: true, hint: inTrash ? "Del" : "Shift+Del", action: () => deleteSelection() })
        items.push({ separator: true })
        items.push({ label: UiState.tr("Открыть в терминале", "Open in terminal"), action: () => openTerminalHere(onlyDir ? onlyPath : currentPath) })
        items.push({ label: UiState.tr("Новая директория", "New directory"), hint: "F7", action: () => newFolder() })
        items.push({ label: UiState.tr("Новый файл", "New file"), hint: "Shift+F7", action: () => newFile() })
        items.push({ separator: true })
        items.push({ label: UiState.tr("Архивировать…", "Archive…"), action: () => archiveSelection() })
        if (isArchiveSelected())
            items.push({ label: UiState.tr("Распаковать…", "Extract…"), action: () => extractSelection() })
        items.push({ label: UiState.tr("Копировать путь", "Copy path"), action: () => copyPath() })
        if (onlyDir)
            items.push({ label: FilesState.isBookmarked(onlyPath) ? UiState.tr("Убрать из закладок", "Remove bookmark") : UiState.tr("Добавить в закладки", "Add bookmark"), action: () => FilesState.toggleBookmark(onlyPath) })
        items.push({ label: UiState.tr("Свойства", "Properties"), enabled: single, action: () => showProperties() })
        contextMenu.openAt(x, y, items)
    }

    function dragStart(source) {
        setActivePane(source)
        dragProxy.paths = source.selectedPaths()
        dragActive = true
        dragBegin()
    }

    function dragMove(x, y) {
        dragNearSidebar(x)
        dragProxy.x = x + 14
        dragProxy.y = y + 14
    }

    function dragEnd() {
        dragProxy.Drag.drop()
        dragActive = false
        hideTimerKick()
    }

    function dragCancel() {
        dragActive = false
        hideTimerKick()
    }

    function dragUris(paths) {
        return paths.map(p => "file://" + String(p).split("/").map(part => encodeURIComponent(part)).join("/")).join("\r\n") + "\r\n"
    }

    function dragBegin() {
        const paths = dragProxy.paths
        if (!dragActive || dragExternal || paths.length === 0)
            return
        outProxy.paths = paths
        outProxy.textOnly = dragTextOnly
        const begin = () => {
            if (!dragActive || dragExternal)
                return
            dragExternal = true
        }
        if (!dragProxy.grabToImage(r => { outProxy.Drag.imageSource = r.url; begin() }))
            begin()
    }

    function dragExternalDone() {
        dragExternal = false
        if (dragActive)
            dragCancel()
    }

    function hideTimerKick() {
        zoneHot = false
        dragOverSidebar = false
        sidebarWrap.hoverOpen = sidebarHover.hovered && FilesState.sidebarAuto
    }

    function updatePreview() {
        if (!FilesState.previewOpen)
            return
        const pane = activePane
        const keys = pane.selectedPaths()
        if (keys.length === 0) {
            previewInfo = { path: "", multiCount: 0 }
            return
        }
        if (pane.inArchive) {
            previewInfo = { path: "", multiCount: keys.length, multiText: UiState.tr("Предпросмотр внутри архива недоступен: извлеките файл", "Preview inside an archive is unavailable: extract the file") }
            return
        }
        if (keys.length > 1) {
            previewInfo = { path: "", multiCount: keys.length, multiText: pane.selectionText }
            return
        }
        const index = pane.indexOfPath(keys[0])
        if (index < 0) {
            previewInfo = { path: "", multiCount: 0 }
            return
        }
        const isDir = pane.roleAt(index, "fileIsDir") === true
        const suffix = String(pane.roleAt(index, "fileSuffix"))
        previewInfo = {
            path: keys[0],
            multiCount: 0,
            name: pane.roleAt(index, "fileName"),
            isDir: isDir,
            suffix: suffix,
            typeText: pane.view.typeLabel(isDir, suffix),
            sizeText: isDir ? "" : FilesPaths.humanSize(pane.roleAt(index, "fileSize")),
            dateText: pane.roleAt(index, "fileModified") ? Qt.formatDateTime(new Date(pane.roleAt(index, "fileModified")), "yyyy-MM-dd HH:mm") : ""
        }
    }

    onReadyChanged: init()
    onActivePaneChanged: previewTimer.restart()
    onVisibleChanged: {
        if (!visible)
            return
        if (chooser && FilesChooser.mode === "save")
            Qt.callLater(chooserBar.focusName)
        else
            Qt.callLater(focusContent)
    }

    Component.onCompleted: init()

    Binding {
        target: FilesPlaces
        property: "active"
        when: !window.extra && (window.visible || (!window.chooser && UiState.filesExtra.length > 0))
        value: true
    }

    Connections {
        target: FilesPlaces

        function onMountLost(mountpoint) {
            window.leaveLostMount(mountpoint)
        }
    }

    Connections {
        target: FilesState

        function onPreviewOpenChanged() {
            previewTimer.restart()
        }
    }

    Connections {
        target: window.activePane

        function onSelectedChanged() {
            previewTimer.restart()
        }
    }

    Connections {
        target: dialog

        function onVisibleChanged() {
            if (!dialog.visible)
                Qt.callLater(window.focusContent)
        }
    }

    Connections {
        target: properties

        function onVisibleChanged() {
            if (!properties.visible)
                Qt.callLater(window.focusContent)
        }
    }

    Connections {
        target: FilesChooser
        enabled: window.chooser

        function onStarted() {
            window.chooserBegin()
        }
    }

    Binding {
        target: leftPane
        property: "extraFilters"
        value: FilesChooser.patterns
        when: window.chooser
    }

    Binding {
        target: rightPane
        property: "extraFilters"
        value: FilesChooser.patterns
        when: window.chooser
    }

    Connections {
        target: window.activePane
        enabled: window.chooser && FilesChooser.mode === "save"

        function onSelectedChanged() {
            const picked = window.activePane.selectedPaths()
            if (picked.length === 1 && !window.activePane.isDirAtPath(picked[0]))
                FilesChooser.saveName = FilesPaths.baseName(picked[0])
        }
    }

    IpcHandler {
        enabled: !window.chooser && !window.extra
        target: "files"

        function chooser(request: string): void {
            FilesChooser.begin(request)
        }

        function chooserCancel(id: string): void {
            FilesChooser.abort(id)
        }

        function launch(path: string): void {
            if (UiState.filesAppOpen) {
                UiState.openFilesWindow(path)
                return
            }
            UiState.filesAppOpen = true
            if (path.length > 0)
                window.openPath(path)
        }

        function newWindow(path: string): void {
            UiState.openFilesWindow(path)
        }

        function toggle(): void {
            UiState.filesAppOpen = !UiState.filesAppOpen
        }

        function open(path: string): void {
            const wasOpen = UiState.filesAppOpen
            UiState.filesAppOpen = true
            if (path.length > 0)
                window.openPath(path)
            if (wasOpen)
                window.focusSelf()
        }
    }

    Connections {
        target: FilesOps

        function onChecked(path, kind, purpose) {
            window.handleChecked(path, kind, purpose)
        }

        function onFinished(action, ok, created) {
            if (!ok)
                return
            if (action === "move" && FilesState.clipboardMode === "cut")
                FilesState.clearClipboard()
            window.pendingSelect = created
            selectTimer.restart()
        }
    }

    Timer {
        id: previewTimer

        interval: 160
        onTriggered: window.updatePreview()
    }

    Timer {
        id: selectTimer

        interval: 260
        onTriggered: {
            const created = window.pendingSelect
            const where = created.length > 0 ? FilesPaths.parentOf(created[0]) : ""
            const target = [leftPane, rightPane].find(p => p.path === where)
            if (target) {
                const visible = created.filter(p => target.indexOfPath(p) >= 0)
                if (visible.length > 0)
                    target.selectPaths(visible)
                else
                    target.clearSelection()
            } else {
                window.activePane.clearSelection()
            }
        }
    }

    FocusScope {
        id: keyScope

        anchors.fill: parent
        focus: true

        MouseArea {
            id: pathAway

            anchors.fill: parent
            z: 60
            visible: toolbar.editingPath
            acceptedButtons: Qt.AllButtons
            onPressed: (mouse) => {
                const inside = pathAway.mapToItem(toolbar.pathBox, mouse.x, mouse.y)
                const inList = pathAway.mapToItem(toolbar.suggestBox, mouse.x, mouse.y)
                const onBox = inside.x >= 0 && inside.y >= 0 && inside.x <= toolbar.pathBox.width && inside.y <= toolbar.pathBox.height
                const onList = toolbar.suggestBox.visible && inList.x >= 0 && inList.y >= 0 && inList.x <= toolbar.suggestBox.width && inList.y <= toolbar.suggestBox.height
                if (onBox || onList) {
                    mouse.accepted = false
                    return
                }
                toolbar.endPathEdit()
                window.focusContent()
            }
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.BackButton | Qt.ForwardButton
            onClicked: (mouse) => {
                if (dialog.visible || properties.visible)
                    return
                if (mouse.button === Qt.BackButton)
                    window.goBack()
                else
                    window.goForward()
                window.focusContent()
            }
        }

        Keys.onPressed: (event) => {
            if (dialog.visible || properties.visible)
                return
            if (contextMenu.visible) {
                contextMenu.handleKey(event.key)
                event.accepted = true
                return
            }
            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
            const alt = (event.modifiers & Qt.AltModifier) !== 0
            const shift = (event.modifiers & Qt.ShiftModifier) !== 0
            const key = event.key
            const typing = toolbar.editingPath || toolbar.searchField.activeFocus || chooserBar.nameFocused
            if (typing) {
                const plain = !ctrl && !alt
                const editing = ctrl && !alt && (key === Qt.Key_A || key === Qt.Key_C || key === Qt.Key_V || key === Qt.Key_X || key === Qt.Key_Z || key === Qt.Key_Y)
                const navigation = key === Qt.Key_Up || key === Qt.Key_Down || key === Qt.Key_Home || key === Qt.Key_End || key === Qt.Key_PageUp || key === Qt.Key_PageDown || key === Qt.Key_Space
                if (editing || (plain && (navigation || (key !== Qt.Key_Tab && key < Qt.Key_F1 && key >= Qt.Key_Space))))
                    return
            }
            if (window.sidebarFocus && window.sidebarKey(event)) {
                event.accepted = true
                return
            }
            const pane = window.activePane
            const view = pane.view
            let handled = true
            switch (key) {
            case Qt.Key_A:
                if (ctrl) pane.selectAll(); else handled = false
                break
            case Qt.Key_I:
                if (ctrl) pane.invertSelection(); else handled = false
                break
            case Qt.Key_C:
                if (ctrl && shift) window.copyPath(); else if (ctrl) window.copySelection(); else handled = false
                break
            case Qt.Key_X:
                if (ctrl) window.cutSelection(); else handled = false
                break
            case Qt.Key_V:
                if (ctrl) window.paste(); else handled = false
                break
            case Qt.Key_H:
                if (ctrl) FilesState.showHidden = !FilesState.showHidden; else handled = false
                break
            case Qt.Key_L:
                if (ctrl) toolbar.beginPathEdit(); else handled = false
                break
            case Qt.Key_F:
                if (ctrl && shift && window.chooser) window.openFilterMenuByKey()
                else if (ctrl) toolbar.searchField.forceActiveFocus()
                else handled = false
                break
            case Qt.Key_T:
                if (ctrl) window.addTab(window.leftPane.path); else handled = false
                break
            case Qt.Key_W:
                if (ctrl) window.closeTab(window.tabIndex); else handled = false
                break
            case Qt.Key_B:
                if (ctrl && shift) window.enterSidebar()
                else if (ctrl) FilesState.sidebarPeek = !FilesState.sidebarPeek
                else handled = false
                break
            case Qt.Key_D:
                if (ctrl) FilesState.toggleBookmark(window.currentPath); else handled = false
                break
            case Qt.Key_J:
                if (ctrl) window.toggleQueue(); else handled = false
                break
            case Qt.Key_Space:
                pane.toggleCursor()
                break
            case Qt.Key_Tab:
                if (ctrl) window.stepTab(1); else window.switchPane()
                break
            case Qt.Key_Backtab:
                if (ctrl) window.stepTab(-1); else window.switchPane()
                break
            case Qt.Key_PageDown:
                if (ctrl) window.stepTab(1); else pane.pageMove(1, shift)
                break
            case Qt.Key_PageUp:
                if (ctrl) window.stepTab(-1); else pane.pageMove(-1, shift)
                break
            case Qt.Key_Home:
                pane.moveTo(0, shift)
                break
            case Qt.Key_End:
                pane.moveTo(pane.count - 1, shift)
                break
            case Qt.Key_Menu:
            case Qt.Key_MenuKB:
                window.contextByKey()
                break
            case Qt.Key_F10:
                if (shift) window.contextByKey(); else window.viewMenuByKey()
                break
            case Qt.Key_F9:
                window.sortMenuByKey()
                break
            case Qt.Key_F4:
                window.openTerminalHere(window.currentPath)
                break
            case Qt.Key_F3:
                window.toggleSplit()
                break
            case Qt.Key_Delete:
                if (shift) window.deleteSelection(); else window.trashSelection()
                break
            case Qt.Key_F2:
                window.renameSelected()
                break
            case Qt.Key_F7:
                if (shift) window.newFile(); else window.newFolder()
                break
            case Qt.Key_N:
                if (ctrl && shift) window.newFolder(); else handled = false
                break
            case Qt.Key_F5:
                if (shift) window.transferToOther("copy"); else window.reload()
                break
            case Qt.Key_F6:
                if (shift) window.transferToOther("move"); else handled = false
                break
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (window.chooser && ctrl) window.chooserAccept()
                else if (alt) window.showProperties()
                else if (ctrl || shift) window.openSelectedInTab()
                else pane.openSelected()
                break
            case Qt.Key_Backspace:
                window.goUp()
                break
            case Qt.Key_Left:
                if (alt) window.goBack(); else pane.moveSelection(-view.stepLeft, shift)
                break
            case Qt.Key_Right:
                if (alt) window.goForward(); else pane.moveSelection(view.stepLeft, shift)
                break
            case Qt.Key_Up:
                if (alt) window.goUp(); else pane.moveSelection(-view.stepUp, shift)
                break
            case Qt.Key_Down:
                pane.moveSelection(view.stepUp, shift)
                break
            case Qt.Key_Escape:
                if (window.chooser && pane.selectedCount === 0) FilesChooser.cancel(); else pane.clearSelection()
                break
            case Qt.Key_1:
            case Qt.Key_2:
            case Qt.Key_3:
            case Qt.Key_4:
            case Qt.Key_5:
            case Qt.Key_6:
            case Qt.Key_7:
            case Qt.Key_8:
            case Qt.Key_9:
                if (ctrl) window.selectTab(Math.min(window.tabs.length - 1, key - Qt.Key_1)); else handled = false
                break
            default:
                handled = false
            }
            if (!handled && !ctrl && !alt && event.text.length === 1 && event.text >= " ") {
                pane.typeahead(event.text)
                handled = true
            }
            event.accepted = handled
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            FilesToolbar {
                id: toolbar

                Layout.fillWidth: true
                z: 6
                manager: window
            }

            Item {
                id: tabStrip

                readonly property real addWidth: 36
                readonly property var naturals: window.tabs.map(t => naturalWidth(t))
                readonly property real naturalTotal: naturals.reduce((sum, n) => sum + n, 0) + Math.max(0, naturals.length - 1) * 6
                readonly property real scale: naturalTotal > 0 ? Math.min(1, Math.max(0, width - addWidth) / naturalTotal) : 1

                function textWidth(text) {
                    return tabMeasure.advanceWidth(text)
                }

                function naturalWidth(tab) {
                    const left = textWidth(window.paneLabel(tab.left))
                    if (tab.split !== true)
                        return Math.ceil(left) + 44
                    return Math.ceil(left + textWidth(window.paneLabel(tab.right))) + 78
                }

                function chipWidth(index) {
                    const natural = naturals[index] !== undefined ? naturals[index] : 120
                    return Math.max(Math.min(natural, 72), Math.min(natural, natural * scale))
                }

                function chipX(index) {
                    let x = 0
                    for (let i = 0; i < index; ++i)
                        x += chipWidth(i) + tabRow.spacing
                    return x
                }

                function hitTest(ox, oy, from) {
                    const p = tabStrip.mapFromItem(overlayRoot, ox, oy)
                    if (p.y < -12 || p.y > height + 12 || p.x < 0 || p.x > tabStrip.width)
                        return null
                    const cx = p.x + tabFlick.contentX
                    const count = window.tabs.length
                    let slot = count
                    for (let i = 0; i < count; ++i) {
                        const x0 = chipX(i)
                        const w = chipWidth(i)
                        if (cx > x0 + w + tabRow.spacing / 2)
                            continue
                        const f = (cx - x0) / w
                        if (i !== from && f >= 0.28 && f <= 0.72 && !window.tabIsSplit(from) && !window.tabIsSplit(i))
                            return { mode: "merge", slot: -1, target: i }
                        slot = f < 0.5 ? i : i + 1
                        break
                    }
                    if (slot === from || slot === from + 1)
                        return { mode: "none", slot: -1, target: -1 }
                    return { mode: "move", slot: slot, target: -1 }
                }

                function slotX(slot) {
                    const count = window.tabs.length
                    if (slot >= count)
                        return chipX(count - 1) + chipWidth(count - 1) + tabRow.spacing / 2
                    return chipX(slot) - tabRow.spacing / 2
                }

                function reveal() {
                    let x = 0
                    for (let i = 0; i < window.tabIndex; ++i)
                        x += chipWidth(i) + tabRow.spacing
                    const w = chipWidth(window.tabIndex)
                    if (x < tabFlick.contentX)
                        tabFlick.contentX = x
                    else if (x + w > tabFlick.contentX + tabFlick.width)
                        tabFlick.contentX = x + w - tabFlick.width
                }

                Layout.fillWidth: true
                Layout.preferredHeight: 32

                FontMetrics {
                    id: tabMeasure

                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                }

                Connections {
                    target: window

                    function onTabIndexChanged() {
                        Qt.callLater(tabStrip.reveal)
                    }
                }

                Flickable {
                    id: tabFlick

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.min(parent.width - tabStrip.addWidth, tabRow.width)
                    contentWidth: tabRow.width
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Row {
                        id: tabRow

                        spacing: 6

                        Repeater {
                            model: window.tabs

                            delegate: Rectangle {
                                id: tabChip

                                required property var modelData
                                required property int index

                                property real pressX: 0
                                property real pressY: 0
                                property bool dragging: false
                                property bool justDragged: false
                                readonly property bool active: index === window.tabIndex
                                readonly property bool isSplit: active ? window.splitActive : modelData.split === true
                                readonly property var leftSnap: active ? leftPane.snapshotLight() : modelData.left
                                readonly property var rightSnap: active ? rightPane.snapshotLight() : modelData.right

                                height: 30
                                width: tabStrip.chipWidth(index)
                                radius: FilesStyle.radius(9)
                                color: active ? FilesStyle.selection : (tabMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRow)
                                border.width: active ? 1 : 0
                                border.color: Theme.accent

                                RowLayout {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: closeButton.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5

                                    Text {
                                        textFormat: Text.PlainText
                                        visible: tabChip.isSplit
                                        text: "◫"
                                        color: Theme.accent
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        textFormat: Text.PlainText
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: tabStrip.textWidth(text)
                                        text: window.paneLabel(tabChip.leftSnap)
                                        color: tabChip.active ? Theme.accent : Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: (tabChip.isSplit && tabChip.active && window.activePane === leftPane) ? Theme.boldWeight : Font.Normal
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        textFormat: Text.PlainText
                                        visible: tabChip.isSplit
                                        text: "│"
                                        color: Theme.subtle
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        textFormat: Text.PlainText
                                        visible: tabChip.isSplit
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: tabStrip.textWidth(text)
                                        text: window.paneLabel(tabChip.rightSnap)
                                        color: tabChip.active ? Theme.accent : Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: (tabChip.active && window.activePane === rightPane) ? Theme.boldWeight : Font.Normal
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    id: closeButton

                                    textFormat: Text.PlainText
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "×"
                                    color: Theme.dim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 15

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -5
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.closeTab(tabChip.index)
                                    }
                                }

                                Timer {
                                    id: tipDelay

                                    interval: 500
                                    onTriggered: {
                                        if (window.tabDrag !== null)
                                            return
                                        const origin = tabChip.mapToItem(overlayRoot, 0, tabChip.height + 4)
                                        const lines = tabChip.isSplit
                                            ? [UiState.tr("Две панели", "Split view"), "◧ " + window.paneTitle(tabChip.leftSnap), "◨ " + window.paneTitle(tabChip.rightSnap)]
                                            : [window.paneTitle(tabChip.leftSnap)]
                                        window.tabTip = { text: lines.join("\n"), x: origin.x, y: origin.y }
                                    }
                                }

                                MouseArea {
                                    id: tabMouse

                                    anchors.fill: parent
                                    z: -1
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    preventStealing: true
                                    onPressed: (mouse) => {
                                        tabChip.pressX = mouse.x
                                        tabChip.pressY = mouse.y
                                        tabChip.dragging = false
                                    }
                                    onPositionChanged: (mouse) => {
                                        if (!pressed)
                                            return
                                        if (!tabChip.dragging) {
                                            if (Math.abs(mouse.x - tabChip.pressX) + Math.abs(mouse.y - tabChip.pressY) < 10)
                                                return
                                            tabChip.dragging = true
                                            window.tabDragBegin(tabChip.index)
                                        }
                                        const p = tabMouse.mapToItem(overlayRoot, mouse.x, mouse.y)
                                        window.tabDragMove(p.x, p.y)
                                    }
                                    onReleased: {
                                        if (tabChip.dragging) {
                                            tabChip.dragging = false
                                            tabChip.justDragged = true
                                            window.tabDragEnd()
                                        }
                                    }
                                    onCanceled: {
                                        if (tabChip.dragging) {
                                            tabChip.dragging = false
                                            window.tabDragCancel()
                                        }
                                    }
                                    onClicked: {
                                        if (tabChip.justDragged) {
                                            tabChip.justDragged = false
                                            return
                                        }
                                        window.selectTab(tabChip.index)
                                    }
                                    onContainsMouseChanged: {
                                        if (containsMouse) {
                                            tipDelay.restart()
                                        } else {
                                            tipDelay.stop()
                                            window.tabTip = null
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    readonly property bool shown: window.tabDrag !== null && window.tabDrag.mode === "move"

                    visible: shown
                    x: shown ? Math.max(0, Math.min(tabFlick.width - width, tabStrip.slotX(window.tabDrag.slot) - tabFlick.contentX - width / 2)) : 0
                    y: 0
                    width: 3
                    height: 30
                    radius: width / 2
                    color: Theme.accent
                    z: 20
                }

                Rectangle {
                    readonly property bool shown: window.tabDrag !== null && window.tabDrag.mode === "merge"

                    visible: shown
                    x: shown ? tabStrip.chipX(window.tabDrag.target) - tabFlick.contentX : 0
                    y: 0
                    width: shown ? tabStrip.chipWidth(window.tabDrag.target) : 0
                    height: 30
                    radius: FilesStyle.radius(9)
                    color: Theme.popupBg
                    border.width: 2
                    border.color: Theme.accent
                    z: 19
                }

                Text {
                    textFormat: Text.PlainText
                    visible: window.tabDrag !== null && window.tabDrag.mode === "merge"
                    x: visible ? tabStrip.chipX(window.tabDrag.target) - tabFlick.contentX + (tabStrip.chipWidth(window.tabDrag.target) - width) / 2 : 0
                    y: 7
                    text: "◫ " + UiState.tr("Две панели", "Split view")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                    z: 21
                }

                Rectangle {
                    anchors.left: tabFlick.right
                    anchors.leftMargin: 6
                    anchors.top: parent.top
                    height: 30
                    width: 30
                    radius: FilesStyle.radius(9)
                    color: addTabMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRow

                    Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: "+"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                    }

                    MouseArea {
                        id: addTabMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.addTab(leftPane.path)
                    }
                }
            }

            RowLayout {
                id: contentRow

                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Item {
                    id: sidebarWrap

                    property bool hoverOpen: false
                    property bool holdClosed: false
                    property bool settled: false
                    readonly property bool shown: !FilesState.sidebarAuto || FilesState.sidebarPeek || hoverOpen

                    Layout.fillHeight: true
                    Layout.preferredWidth: FilesState.sidebarAuto && !FilesState.sidebarPeek ? 26 : FilesState.sidebarWidth
                    z: 30

                    onShownChanged: {
                        settled = false
                        if (shown)
                            settleTimer.restart()
                    }

                    Timer {
                        id: settleTimer

                        interval: 350
                        onTriggered: sidebarWrap.settled = sidebarWrap.shown
                    }

                    Behavior on Layout.preferredWidth {
                        enabled: !sidebarResize.pressed
                        NumberAnimation { duration: window.slideMs; easing.type: Easing.OutCubic }
                    }

                    Item {
                        id: flyout

                        implicitWidth: sidebarWrap.shown ? FilesState.sidebarWidth : 26
                        width: implicitWidth
                        height: parent.height
                        clip: true

                        Behavior on implicitWidth {
                            enabled: !sidebarResize.pressed
                            NumberAnimation { duration: window.slideMs; easing.type: Easing.OutCubic }
                        }

                        FilesSidebar {
                            id: sidebar

                            width: FilesState.sidebarWidth
                            height: parent.height
                            opacity: sidebarWrap.shown ? 1 : 0
                            manager: window

                            Behavior on opacity {
                                NumberAnimation { duration: window.slideMs }
                            }
                        }

                        MouseArea {
                            id: sidebarResize

                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: 8
                            z: 4
                            visible: sidebarWrap.shown
                            hoverEnabled: true
                            cursorShape: Qt.SizeHorCursor
                            preventStealing: true
                            onPositionChanged: (mouse) => {
                                if (pressed)
                                    FilesState.setSidebarWidth(sidebarResize.mapToItem(contentRow, mouse.x, 0).x)
                            }
                            onDoubleClicked: FilesState.setSidebarWidth(220)
                        }

                        Rectangle {
                            id: sidebarToggle

                            readonly property bool pinned: !FilesState.sidebarAuto

                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.top: parent.top
                            anchors.topMargin: 6
                            width: 20
                            height: 22
                            radius: FilesStyle.radius(7)
                            z: 5
                            color: toggleMouse.containsMouse ? Theme.surfaceHover : (sidebarWrap.shown ? "transparent" : Theme.surfaceRaised)
                            border.width: sidebarWrap.shown ? 0 : 1
                            border.color: FilesStyle.border

                            Text {
                                textFormat: Text.PlainText
                                anchors.centerIn: parent
                                text: sidebarToggle.pinned ? "«" : "»"
                                color: toggleMouse.containsMouse ? FilesStyle.accent : Theme.dim
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Theme.boldWeight
                            }

                            MouseArea {
                                id: toggleMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const collapsing = !FilesState.sidebarAuto
                                    FilesState.sidebarAuto = collapsing
                                    FilesState.sidebarPeek = false
                                    if (collapsing) {
                                        sidebarWrap.hoverOpen = false
                                        sidebarWrap.holdClosed = true
                                    } else {
                                        sidebarWrap.holdClosed = false
                                    }
                                    window.focusContent()
                                }
                            }
                        }

                        HoverHandler {
                            id: sidebarHover

                            onHoveredChanged: {
                                if (hovered) {
                                    hideTimer.stop()
                                    if (!sidebarWrap.holdClosed)
                                        sidebarWrap.hoverOpen = true
                                } else {
                                    sidebarWrap.holdClosed = false
                                    hideTimer.restart()
                                }
                            }
                        }

                        Timer {
                            id: hideTimer

                            interval: 450
                            onTriggered: sidebarWrap.hoverOpen = false
                        }
                    }
                }

                Item {
                    id: panesArea

                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    FilesPane {
                        id: leftPane

                        host: window
                        primary: true
                        x: 0
                        y: 0
                        height: parent.height
                        width: window.splitActive ? Math.round((parent.width - splitter.width) * window.splitRatio) : parent.width
                        onNavigated: window.saveTab()
                    }

                    Item {
                        id: splitter

                        x: leftPane.width
                        width: window.splitActive ? 10 : 0
                        height: parent.height
                        visible: window.splitActive

                        Rectangle {
                            anchors.centerIn: parent
                            width: 3
                            height: 48
                            radius: width / 2
                            color: splitMouse.containsMouse || splitMouse.pressed ? FilesStyle.accent : FilesStyle.border
                        }

                        MouseArea {
                            id: splitMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.SizeHorCursor
                            onPositionChanged: (mouse) => {
                                if (!pressed)
                                    return
                                const px = splitMouse.mapToItem(panesArea, mouse.x, 0).x
                                window.setSplitRatio((px - splitter.width / 2) / Math.max(1, panesArea.width - splitter.width))
                            }
                        }
                    }

                    FilesPane {
                        id: rightPane

                        host: window
                        primary: false
                        visible: window.splitActive
                        x: leftPane.width + splitter.width
                        y: 0
                        height: parent.height
                        width: Math.max(0, parent.width - x)
                        onNavigated: window.saveTab()
                    }
                }

                Item {
                    id: previewWrap

                    Layout.fillHeight: true
                    Layout.preferredWidth: FilesState.previewOpen ? FilesState.previewWidth : 0
                    visible: FilesState.previewOpen
                    z: 3

                    FilesPreview {
                        id: preview

                        anchors.fill: parent
                        manager: window
                        info: window.previewInfo
                    }

                    MouseArea {
                        id: previewResize

                        anchors.left: parent.left
                        anchors.leftMargin: -8
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 10
                        z: 4
                        hoverEnabled: true
                        cursorShape: Qt.SizeHorCursor
                        preventStealing: true
                        onPositionChanged: (mouse) => {
                            if (pressed)
                                FilesState.setPreviewWidth(contentRow.width - previewResize.mapToItem(contentRow, mouse.x, 0).x)
                        }
                        onDoubleClicked: FilesState.setPreviewWidth(290)
                    }
                }
            }

            FilesChooserBar {
                id: chooserBar

                visible: window.chooser
                Layout.fillWidth: true
                Layout.preferredHeight: window.chooser ? 52 : 0
                manager: window
            }

            FilesStatusBar {
                id: statusBar

                Layout.fillWidth: true
                Layout.preferredHeight: 24
                manager: window
            }
        }

        Item {
            id: overlayRoot

            anchors.fill: parent
            z: 10

            Item {
                id: dragProxy

                property var paths: []

                width: 150
                height: 32
                visible: window.dragActive
                opacity: window.dragExternal ? 0 : 1
                z: 100
                Drag.active: window.dragActive
                Drag.keys: ["files"]
                Drag.source: dragProxy
                Drag.hotSpot.x: -14
                Drag.hotSpot.y: -14

                Rectangle {
                    anchors.fill: parent
                    radius: FilesStyle.radius(9)
                    color: Theme.accent
                    opacity: 0.92

                    Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: (window.dragTextOnly ? UiState.tr("Пути: ", "Paths: ") : UiState.tr("Объектов: ", "Items: ")) + dragProxy.paths.length
                        color: Theme.bg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                    }
                }
            }

            DropArea {
                id: dragCatch

                anchors.fill: parent
                keys: ["text/plain"]
                onEntered: (drag) => {
                    if (!window.dragExternal)
                        drag.accepted = false
                    else
                        window.dragMove(drag.x, drag.y)
                }
                onPositionChanged: (drag) => window.dragMove(drag.x, drag.y)
                onDropped: (drop) => {
                    drop.accept(Qt.CopyAction)
                    window.dragMove(drop.x, drop.y)
                    window.dragEnd()
                }
            }

            Item {
                id: outProxy

                property var paths: []
                property bool textOnly: false
                readonly property string plain: paths.join("\n")

                width: 1
                height: 1
                Drag.active: window.dragExternal
                Drag.dragType: Drag.Automatic
                Drag.supportedActions: Qt.CopyAction
                Drag.proposedAction: Qt.CopyAction
                Drag.mimeData: outProxy.textOnly
                    ? ({ "text/plain": outProxy.plain, "text/plain;charset=utf-8": outProxy.plain, "UTF8_STRING": outProxy.plain })
                    : ({ "text/uri-list": window.dragUris(outProxy.paths), "text/plain": outProxy.plain, "text/plain;charset=utf-8": outProxy.plain, "UTF8_STRING": outProxy.plain })
                Drag.onDragFinished: window.dragExternalDone()
            }

            Rectangle {
                id: ghost

                readonly property var drag: window.tabDrag
                readonly property string hint: drag === null ? "" : (drag.mode === "move" ? UiState.tr("переместить", "move")
                    : (drag.mode === "merge" ? UiState.tr("две панели", "split view") : (drag.mode === "bookmark" ? UiState.tr("в закладки", "to bookmarks") : "")))

                visible: drag !== null && (drag.x !== 0 || drag.y !== 0)
                x: drag ? Math.min(drag.x + 14, overlayRoot.width - width - 8) : 0
                y: drag ? drag.y + 14 : 0
                width: ghostText.implicitWidth + 20
                height: 26
                radius: FilesStyle.radius(9)
                color: Theme.accent
                opacity: 0.94
                z: 100

                Text {
                    id: ghostText

                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: (ghost.drag ? window.tabLabelAt(ghost.drag.index) : "") + (ghost.hint.length > 0 ? " → " + ghost.hint : "")
                    color: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                }
            }

            Rectangle {
                visible: window.tabTip !== null
                x: window.tabTip ? Math.min(window.tabTip.x, overlayRoot.width - width - 8) : 0
                y: window.tabTip ? window.tabTip.y : 0
                width: Math.min(overlayRoot.width - 16, tipText.implicitWidth + 20)
                height: tipText.implicitHeight + 14
                radius: FilesStyle.radius(8)
                color: Theme.popupBg
                border.width: 1
                border.color: Theme.popupBorder
                z: 50

                Text {
                    id: tipText

                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    width: parent.width - 20
                    text: window.tabTip ? window.tabTip.text : ""
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideMiddle
                }
            }

            FilesContextMenu {
                id: contextMenu

                anchors.fill: parent
            }

            FilesDialog {
                id: dialog

                anchors.fill: parent
            }

            FilesAppPicker {
                id: appPicker

                anchors.fill: parent
                onClosed: window.focusContent()
            }

            FilesProperties {
                id: properties

                anchors.fill: parent
            }
        }
    }
}
