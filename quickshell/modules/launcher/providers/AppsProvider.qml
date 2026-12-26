pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../../"

Item {
    id: root

    readonly property string id: "apps"
    readonly property var desktopEntries: DesktopEntries.applications.values

    property var candidates: []
    property string terminalName: ""
    property bool nvidiaOffload: false

    signal changed()

    onDesktopEntriesChanged: build()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Component.onCompleted: {
        terminalDetector.run([PaBin.path, "detect-terminal"])
        offloadDetector.run([PaBin.path, "nvidia-offload"])
        build()
    }

    ScriptRunner {
        id: offloadDetector

        onFinished: (code) => root.nvidiaOffload = code === 0
    }

    ScriptRunner {
        id: terminalDetector

        onFinished: (code, output, errors) => {
            const value = String(output).trim()
            root.terminalName = code === 0 && value.indexOf("error") !== 0 ? value : ""
        }
    }

    function internalApps() {
        return [
            {
                id: "project-a-settings",
                title: UiState.tr("Настройки Project A", "Project A Settings"),
                subtitle: UiState.tr("Настройки", "Settings"),
                detail: UiState.tr("Оформление, цвета, обои, файловый менеджер", "Appearance, colors, wallpapers, file manager"),
                keywords: "настройки параметры оформление тема цвета палитра обои язык settings preferences control center appearance theme colors palette wallpaper project a",
                icon: "preferences-system",
                command: "",
                runInTerminal: false,
                primaryLabel: UiState.tr("Открыть приложение", "Open Application"),
                boost: 120,
                entry: { execute: () => root.openInternal("settings") }
            },
            {
                id: "project-a-files",
                title: UiState.tr("Файлы Project A", "Project A Files"),
                subtitle: UiState.tr("Файловый менеджер", "File manager"),
                detail: UiState.tr("Папки, диски, архивы, две панели", "Folders, drives, archives, two panes"),
                keywords: "файлы файловый менеджер проводник папки каталоги диски архивы files file manager explorer folders directories drives archives project a",
                icon: "system-file-manager",
                command: "",
                runInTerminal: false,
                primaryLabel: UiState.tr("Открыть приложение", "Open Application"),
                boost: 120,
                entry: { execute: () => root.openInternal("files") }
            }
        ]
    }

    function openInternal(kind) {
        if (kind === "settings") {
            if (UiState.settingsAppOpen)
                Hyprland.dispatch('hl.dsp.focus({ window = "title:^(Настройки Project A|Project A Settings)$" })')
            else
                UiState.settingsAppOpen = true
        } else if (kind === "files") {
            if (UiState.filesAppOpen)
                UiState.openFilesWindow("")
            else
                UiState.filesAppOpen = true
        }
    }

    function build() {
        const values = root.desktopEntries || []
        const list = []
        for (let i = 0; i < values.length; ++i) {
            const e = values[i]
            if (!e || e.noDisplay || !e.name)
                continue
            list.push({
                id: String(e.id || e.name),
                provider: "apps",
                type: "app",
                section: "apps",
                title: String(e.name),
                subtitle: String(e.genericName || ""),
                detail: String(e.comment || ""),
                keywords: (e.keywords || []).join(" "),
                icon: String(e.icon || ""),
                command: String(e.execString || "").replace(/%%/g, "\u0001").replace(/\s*%[a-zA-Z]/g, "").replace(/\u0001/g, "%").trim(),
                runInTerminal: !!e.runInTerminal,
                primaryLabel: UiState.tr("Открыть приложение", "Open Application"),
                entry: e
            })
        }
        const known = {}
        for (let i = 0; i < list.length; ++i)
            known[list[i].id.replace(/\.desktop$/, "")] = true
        const extra = root.internalApps().filter(a => !known[a.id]).map(a => Object.assign({ provider: "apps", type: "app", section: "apps" }, a))
        root.candidates = list.concat(extra)
        root.changed()
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        const app = item.entry
        const list = app && app.actions ? app.actions : []
        const out = []
        if (root.nvidiaOffload && root.nvidiaLaunch(item) !== null)
            out.push({
                id: "prime-run",
                title: UiState.tr("Запустить на NVIDIA (prime-run)", "Run on NVIDIA (prime-run)"),
                icon: "",
                glyph: "󰢮",
                record: true,
                run: () => root.runOnNvidia(item)
            })
        for (let i = 0; i < list.length; ++i) {
            const a = list[i]
            if (!a || !a.name)
                continue
            out.push({
                id: "desktop-action:" + String(a.id || i),
                title: String(a.name),
                icon: String(a.icon || item.icon || ""),
                glyph: "󰁔",
                record: true,
                run: () => {
                    a.execute()
                    return true
                }
            })
        }
        return out
    }

    function terminalArguments(command) {
        const t = root.terminalName
        if (t.length === 0)
            return []
        const direct = ["kitty", "kitten", "xdg-terminal-exec"]
        const dashE = ["alacritty", "foot", "footclient", "ghostty", "konsole", "xterm", "urxvt", "st", "rxvt", "termite", "lxterminal"]
        const doubleDash = ["tilix"]
        const dashX = ["xfce4-terminal", "terminator", "mate-terminal"]
        if (direct.indexOf(t) >= 0)
            return [t].concat(command)
        if (t === "wezterm")
            return [t, "start", "--"].concat(command)
        if (doubleDash.indexOf(t) >= 0)
            return [t, "--"].concat(command)
        if (dashX.indexOf(t) >= 0)
            return [t, "-x"].concat(command)
        if (dashE.indexOf(t) >= 0)
            return [t, "-e"].concat(command)
        return [t, "-e"].concat(command)
    }

    function nvidiaLaunch(item) {
        const app = item.entry
        const command = app && app.command ? Array.from(app.command) : []
        if (command.length === 0)
            return null
        let argv = ["prime-run"].concat(command)
        if (item.runInTerminal)
            argv = root.terminalArguments(argv)
        if (argv.length === 0)
            return null
        const launch = { command: argv, environment: { MESA_LOADER_DRIVER_OVERRIDE: null } }
        const dir = String(app.workingDirectory || "")
        if (dir.length > 0)
            launch.workingDirectory = dir
        return launch
    }

    function runOnNvidia(item) {
        const launch = root.nvidiaLaunch(item)
        if (launch === null)
            return false
        Quickshell.execDetached(launch)
        return true
    }

    function run(item) {
        const app = item.entry
        if (!app)
            return false
        const command = app.command || []
        if (item.runInTerminal && command.length > 0) {
            const argv = root.terminalArguments(command)
            if (argv.length > 0) {
                const dir = String(app.workingDirectory || "")
                if (dir.length > 0)
                    Quickshell.execDetached({ command: argv, workingDirectory: dir })
                else
                    Quickshell.execDetached(argv)
                return true
            }
        }
        app.execute()
        return true
    }
}
