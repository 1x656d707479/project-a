pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"
import ".."

Item {
    id: root

    readonly property string id: "scripts"
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (home + "/.local/share")
    readonly property string defaultDir: dataHome + "/project-a/scripts"
    readonly property var directories: [defaultDir].concat(LauncherRegistry.scriptDirs.map(d => LauncherScripts.expandHome(d, home)))
    readonly property double maxAge: 3000

    property var found: []
    property var queue: []
    property var current: null
    property double scannedAt: 0
    property string scannedKey: ""
    property var candidates: []

    signal changed()

    Component.onCompleted: {
        scan(true)
        build()
    }

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Connections {
        target: LauncherRegistry

        function onChanged() {
            if (root.directories.join("\n") !== root.scannedKey)
                root.scan(true)
        }
    }

    function opened() {
        scan(false)
    }

    function scan(force) {
        if (scanner.running)
            return
        if (!force && Date.now() - scannedAt < maxAge)
            return
        scannedAt = Date.now()
        scannedKey = directories.join("\n")
        scanner.run([PaBin.path, "script-scan"].concat(directories))
    }

    function commandItem(id, title, keywords, glyph, icon) {
        return {
            id: id,
            provider: "scripts",
            type: "command",
            command: id,
            section: "scripts",
            title: title,
            subtitle: "",
            place: UiState.tr("Скрипт-команды", "Script Commands"),
            keywords: keywords,
            icon: icon,
            glyph: glyph,
            primaryLabel: title
        }
    }

    function addDirItem() {
        const item = commandItem("scripts-add-dir", UiState.tr("Добавить папку скриптов", "Add Script Directory"), "script commands directory folder add скрипты папка добавить каталог", "󰐕", "folder-new")
        item.type = "form"
        item.kind = "add-dir"
        item.primaryLabel = UiState.tr("Добавить", "Add")
        item.arguments = [{ name: UiState.tr("Папка", "Directory"), type: "text", placeholder: UiState.tr("Абсолютный путь или ~/… (Tab — дополнить)", "Absolute path or ~/… (Tab completes)"), optional: false, completion: "path" }]
        return item
    }

    function scriptItem(s) {
        const emoji = LauncherScripts.isEmoji(s.icon)
        const item = {
            id: "script:" + s.path,
            provider: "scripts",
            type: "script-command",
            section: "scripts",
            path: s.path,
            script: s,
            title: s.title,
            subtitle: s.description,
            place: s.packageName.length > 0 ? s.packageName : UiState.tr("Скрипт-команда", "Script Command"),
            keywords: "script command скрипт команда " + s.packageName + " " + s.file,
            icon: "utilities-terminal",
            glyph: "󰆍",
            primaryLabel: UiState.tr("Запустить скрипт", "Run Script"),
            confirm: s.needsConfirmation
        }
        if (emoji)
            item.emoji = s.icon
        if (s.arguments.length > 0)
            item.arguments = s.arguments.map(a => ({ name: a.name, type: a.type, options: a.options, placeholder: a.placeholder, optional: a.optional }))
        return item
    }

    function build() {
        const list = [
            commandItem("scripts-reload", UiState.tr("Перезагрузить скрипт-команды", "Reload Script Commands"), "script commands reload refresh скрипты перезагрузить обновить", "󰑓", "view-refresh"),
            commandItem("scripts-open-dir", UiState.tr("Открыть папку скриптов", "Open Script Directory"), "script commands directory folder open скрипты папка открыть каталог", "󰉋", "folder"),
            addDirItem()
        ]
        found.forEach(s => list.push(scriptItem(s)))
        candidates = list
        changed()
    }

    function parseScan(output) {
        const list = []
        const seen = {}
        LauncherScripts.splitRecords(output).forEach(r => {
            const s = LauncherScripts.parse(r.head, r.path)
            if (s !== null && seen[r.path] !== true) {
                seen[r.path] = true
                list.push(s)
            }
        })
        return list
    }

    function actions(item) {
        if (item.type !== "script-command")
            return []
        return [
            { id: "script-show", title: UiState.tr("Показать в папке", "Show in Folder"), glyph: "󰉋", run: () => { UiState.openPath(item.path.replace(/\/[^\/]*$/, "") || "/"); return false } },
            { id: "script-copy-path", title: UiState.tr("Скопировать путь", "Copy Path"), glyph: "󰆏", run: () => { Quickshell.execDetached(["wl-copy", "--", item.path]); return false } }
        ]
    }

    function dynamicItems(query) {
        return []
    }

    function validate(item, args) {
        if (item.type !== "form" || item.kind !== "add-dir")
            return ""
        const text = String(args[0] || "").trim()
        if (text.indexOf("/") !== 0 && text.indexOf("~/") !== 0)
            return UiState.tr("Нужен абсолютный путь или путь с ~/", "An absolute path or a path with ~/ is needed")
        return ""
    }

    function say(title, text) {
        Quickshell.execDetached(["notify-send", "-a", "Project A", title, text])
    }

    function pump() {
        if (runner.running || queue.length === 0)
            return
        const next = queue[0]
        queue = queue.slice(1)
        current = next
        runner.run(next.argv)
    }

    function run(item) {
        if (item.type === "form" && item.kind === "add-dir") {
            LauncherRegistry.addScriptDir(String((item.args || [""])[0]))
            return false
        }
        if (item.type === "script-command") {
            const s = item.script
            const values = LauncherScripts.argumentValues(s, item.args || [])
            const dir = LauncherScripts.expandHome(s.currentDirectoryPath, home)
            queue = queue.concat([{
                title: s.title,
                mode: s.mode,
                argv: ["timeout", "120", PaBin.path, "script-run", dir, s.path].concat(values)
            }])
            pump()
            return true
        }
        switch (item.command) {
        case "scripts-reload": scan(true); break
        case "scripts-open-dir":
            Quickshell.execDetached([PaBin.path, "open-dir", defaultDir])
            break
        default: return false
        }
        return false
    }

    ScriptRunner {
        id: scanner

        onFinished: (code, output, errors) => {
            const list = root.parseScan(output)
            if (JSON.stringify(list) !== JSON.stringify(root.found)) {
                root.found = list
                root.build()
            }
        }
    }

    ScriptRunner {
        id: runner

        onFinished: (code, output, errors) => {
            const job = root.current
            root.current = null
            if (job) {
                if (code === 0) {
                    const text = LauncherScripts.summarize(output, job.mode)
                    if (text.length > 0)
                        root.say(job.title, text)
                } else {
                    const err = LauncherScripts.summarize(errors.length > 0 ? errors : output, "compact")
                    root.say(job.title, UiState.tr("Ошибка (код ", "Failed (exit ") + code + "): " + err)
                }
            }
            root.pump()
        }
    }
}
