pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"

Item {
    id: root

    readonly property string id: "files"
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string recentFile: home + "/.local/share/recently-used.xbel"
    readonly property int indexLimit: 100000
    readonly property int rootLimit: 6
    readonly property int pageLimit: 150
    readonly property double maxAge: 1800000

    property var index: []
    property var recents: []
    property double indexedAt: 0
    property double recentAt: 0
    property var candidates: []

    signal changed()

    Component.onCompleted: build()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    function build() {
        candidates = [{
            id: "files-recent",
            provider: "files",
            type: "page",
            section: "files",
            title: UiState.tr("Недавние файлы", "Recent Files"),
            subtitle: "",
            place: UiState.tr("Команда", "Command"),
            keywords: "recent files documents history недавние файлы документы последние",
            icon: "document-open-recent",
            glyph: "󰋚",
            primaryLabel: UiState.tr("Открыть список", "Open the List")
        }]
        changed()
    }

    function ensureIndex() {
        if (LauncherRegistry.fileSearch !== "on" || indexer.running)
            return
        if (Date.now() - indexedAt < maxAge)
            return
        indexedAt = Date.now()
        indexer.run([PaBin.path, "file-index", home, String(indexLimit)])
    }

    function ensureRecent() {
        if (recentReader.running || Date.now() - recentAt < 1500)
            return
        recentAt = Date.now()
        recentReader.run(["cat", recentFile])
    }

    function pretty(path) {
        return home.length > 0 && path.indexOf(home) === 0 ? "~" + path.slice(home.length) : path
    }

    function baseName(path) {
        const at = path.lastIndexOf("/")
        return at >= 0 ? path.slice(at + 1) : path
    }

    function dirName(path) {
        const at = path.lastIndexOf("/")
        return at > 0 ? path.slice(0, at) : "/"
    }

    function fileItem(path, isDir) {
        return {
            id: "file:" + path,
            provider: "files",
            type: "file",
            section: "files",
            path: path,
            isDir: isDir,
            title: baseName(path),
            subtitle: "",
            place: pretty(dirName(path)),
            icon: isDir ? "folder" : "text-x-generic",
            glyph: isDir ? "󰉋" : "󰈔",
            group: "files",
            transient: true,
            primaryLabel: isDir ? UiState.tr("Открыть папку", "Open Folder") : UiState.tr("Открыть файл", "Open File")
        }
    }

    function dynamicItems(query) {
        return []
    }

    function tailItems(query) {
        const text = String(query).trim().toLowerCase()
        if (LauncherRegistry.fileSearch !== "on" || text.length < 3 || text.indexOf("/") >= 0)
            return []
        ensureIndex()
        const words = text.split(/\s+/)
        const scored = []
        for (let i = 0; i < index.length; ++i) {
            const entry = index[i]
            const name = baseName(entry.path).toLowerCase()
            if (!words.every(w => name.indexOf(w) >= 0))
                continue
            const start = name.indexOf(words[0]) === 0 ? 0 : 1
            scored.push({ entry: entry, rank: start * 1000 + name.length + entry.path.length / 100 })
        }
        scored.sort((a, b) => a.rank - b.rank)
        return scored.slice(0, rootLimit).map(s => fileItem(s.entry.path, s.entry.dir))
    }

    function parseRecent(xml) {
        const out = []
        const re = /<bookmark\s+href="file:\/\/([^"]+)"[^>]*?modified="([^"]*)"/g
        let m
        while ((m = re.exec(xml)) !== null) {
            let path = m[1]
            try {
                path = decodeURIComponent(path)
            } catch (e) {
                continue
            }
            out.push({ path: path, modified: Date.parse(m[2]) || 0 })
        }
        out.sort((a, b) => b.modified - a.modified)
        return out
    }

    function pageItems(page, query) {
        ensureRecent()
        const needle = String(query).trim().toLowerCase()
        return recents
            .filter(r => needle.length === 0 || r.path.toLowerCase().indexOf(needle) >= 0)
            .slice(0, pageLimit)
            .map(r => fileItem(r.path, false))
    }

    function actions(item) {
        if (item.type !== "file")
            return []
        return [
            {
                id: "file-show",
                title: UiState.tr("Показать в файловом менеджере", "Show in File Manager"),
                glyph: "󰉋",
                run: () => {
                    UiState.openPath(item.isDir ? item.path : dirName(item.path))
                    return false
                }
            },
            {
                id: "file-copy-path",
                title: UiState.tr("Скопировать путь", "Copy Path"),
                glyph: "󰆏",
                run: () => {
                    Quickshell.execDetached(["wl-copy", "--", item.path])
                    return false
                }
            },
            {
                id: "file-copy-name",
                title: UiState.tr("Скопировать имя", "Copy Name"),
                glyph: "󰆏",
                run: () => {
                    Quickshell.execDetached(["wl-copy", "--", item.title])
                    return false
                }
            }
        ]
    }

    function run(item) {
        if (item.type === "file") {
            Quickshell.execDetached(["xdg-open", item.path])
            return false
        }
        return false
    }

    ScriptRunner {
        id: indexer

        onFinished: (code, output, errors) => {
            const list = []
            String(output).split("\n").forEach(line => {
                if (line.length < 3)
                    return
                const kind = line[0]
                if (kind !== "f" && kind !== "d")
                    return
                list.push({ path: line.slice(1), dir: kind === "d" })
            })
            root.index = list
            root.changed()
        }
    }

    ScriptRunner {
        id: recentReader

        onFinished: (code, output, errors) => {
            root.recents = root.parseRecent(String(output))
            root.changed()
        }
    }
}
