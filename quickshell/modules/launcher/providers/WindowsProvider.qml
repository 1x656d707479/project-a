pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"
import ".."

Item {
    id: root

    readonly property string id: "windows"

    property var candidates: []
    property var windows: []
    property var saved: ({})
    property var applied: ({})
    property var pending: null
    property double listedAt: 0

    signal changed()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Component.onCompleted: build()

    function layoutItem(l) {
        return {
            id: "window:" + l.id,
            provider: "windows",
            type: "window-command",
            section: "windows",
            command: l.id,
            title: UiState.tr(l.ru, l.en),
            subtitle: "",
            place: UiState.tr("Управление окнами", "Window Management"),
            keywords: "window окно " + l.words,
            icon: "view-restore",
            glyph: "󰖲",
            primaryLabel: UiState.tr("Применить к активному окну", "Apply to the Active Window")
        }
    }

    function commandItem(id, ru, en, words, glyph) {
        return {
            id: "window:" + id,
            provider: "windows",
            type: "window-command",
            section: "windows",
            command: id,
            title: UiState.tr(ru, en),
            subtitle: "",
            place: UiState.tr("Управление окнами", "Window Management"),
            keywords: "window окно " + words,
            icon: "view-restore",
            glyph: glyph,
            primaryLabel: UiState.tr("Применить к активному окну", "Apply to the Active Window")
        }
    }

    function workspaceItem() {
        const item = commandItem("workspace", "Переместить окно на рабочий стол", "Move Window to Workspace", "workspace desktop рабочий стол пространство переместить", "󰍹")
        item.arguments = [{
            name: UiState.tr("Рабочий стол", "Workspace"),
            type: "dropdown",
            options: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"],
            placeholder: UiState.tr("Номер рабочего стола", "Workspace number"),
            optional: false
        }]
        return item
    }

    function switchItem() {
        return {
            id: "windows-switch",
            provider: "windows",
            type: "page",
            section: "windows",
            title: UiState.tr("Переключить окно", "Switch Windows"),
            subtitle: "",
            place: UiState.tr("Управление окнами", "Window Management"),
            keywords: "switch windows alt tab переключить окно окна",
            icon: "preferences-system-windows",
            glyph: "󰖳",
            primaryLabel: UiState.tr("Открыть список окон", "Open the Window List")
        }
    }

    function build() {
        const list = WindowLayout.libLayouts.map(layoutItem)
        list.push(commandItem("fullscreen", "Полноэкранный режим", "Toggle Fullscreen", "fullscreen full screen полноэкранный на весь экран", "󰊓"))
        list.push(commandItem("restore", "Восстановить размер окна", "Restore Window", "restore previous undo восстановить вернуть размер", "󰁯"))
        list.push(commandItem("next-monitor", "На следующий монитор", "Move to Next Display", "next display monitor screen следующий монитор экран", "󰍹"))
        list.push(commandItem("previous-monitor", "На предыдущий монитор", "Move to Previous Display", "previous display monitor screen предыдущий монитор экран", "󰍹"))
        list.push(commandItem("next-workspace", "На следующий рабочий стол", "Move to Next Workspace", "next workspace desktop следующий рабочий стол", "󰍹"))
        list.push(commandItem("previous-workspace", "На предыдущий рабочий стол", "Move to Previous Workspace", "previous workspace desktop предыдущий рабочий стол", "󰍹"))
        list.push(workspaceItem())
        list.push(switchItem())
        candidates = list
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        return []
    }

    function say(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Project A", title, body])
    }

    function workspaceNumber(workspace) {
        const id = Number(workspace ? workspace.id : 0)
        return id > 0 ? id : 0
    }

    function baseWorkspace(win, monitor) {
        return workspaceNumber(win.workspace) || workspaceNumber(monitor ? monitor.activeWorkspace : null) || 1
    }

    function switchPlan(item) {
        const lines = WindowLayout.workspacePlan({ address: item.address }, item.workspaceId > 0 ? item.workspaceId : 1)
        return lines.slice(item.workspaceId > 0 ? 1 : 2)
    }

    function windowItem(w) {
        const klass = String(w.class || "")
        const ws = w.workspace && w.workspace.name !== undefined ? String(w.workspace.name) : ""
        return {
            id: "window-address:" + w.address,
            provider: "windows",
            type: "window",
            section: "windows",
            address: w.address,
            workspaceId: root.workspaceNumber(w.workspace),
            title: String(w.title || klass),
            subtitle: "",
            place: klass + (ws.length > 0 ? " · " + UiState.tr("рабочий стол ", "workspace ") + ws : ""),
            icon: klass.toLowerCase(),
            glyph: "󰖯",
            transient: true,
            primaryLabel: UiState.tr("Перейти к окну", "Switch to Window")
        }
    }

    function pageItems(page, query) {
        if (Date.now() - listedAt > 1500 && !lister.running) {
            listedAt = Date.now()
            lister.run(["hyprctl", "-j", "clients"])
        }
        const needle = String(query).trim().toLowerCase()
        return windows
            .filter(w => w.mapped !== false && w.hidden !== true && String(w.title || w.class || "").length > 0)
            .filter(w => needle.length === 0 || String(w.title).toLowerCase().indexOf(needle) >= 0 || String(w.class).toLowerCase().indexOf(needle) >= 0)
            .sort((a, b) => (a.focusHistoryID || 0) - (b.focusHistoryID || 0))
            .map(windowItem)
    }

    function dispatchAll(lines) {
        if (lines.length === 0)
            return
        Quickshell.execDetached(["hyprctl", "--batch", lines.map(l => "dispatch " + l).join(" ; ")])
    }

    function gap() {
        return Number(LauncherRegistry.windowGap) || 0
    }

    function execute(info) {
        const raw = info.window
        if (!raw || !raw.address || !raw.size || !raw.at) {
            say(UiState.tr("Нет активного окна", "No active window"), UiState.tr("Сначала выберите окно, потом откройте лаунчер.", "Focus a window first, then open the launcher."))
            return
        }
        const win = Object.assign({}, raw, WindowLayout.windowRect(raw), { floating: raw.floating === true, fullscreen: Number(raw.fullscreen) || 0 })
        const monitors = info.monitors || []
        const monitor = monitors.find(m => m.id === win.monitor)
        if (!monitor)
            return
        const work = WindowLayout.workArea(monitor)
        const command = pending.command
        const key = String(win.address)
        if (command === "fullscreen") {
            dispatchAll(WindowLayout.fullscreenPlan(win))
            return
        }
        if (command === "restore") {
            const back = saved[key]
            if (!back) {
                say(UiState.tr("Нечего восстанавливать", "Nothing to restore"), UiState.tr("Для этого окна ещё не применялась раскладка.", "No layout was applied to this window yet."))
                return
            }
            dispatchAll(WindowLayout.restorePlan(win, back))
            const nextSaved = Object.assign({}, saved)
            delete nextSaved[key]
            saved = nextSaved
            const nextApplied = Object.assign({}, applied)
            delete nextApplied[key]
            applied = nextApplied
            return
        }
        if (command === "next-monitor" || command === "previous-monitor") {
            const lines = WindowLayout.monitorPlan(win, monitors, command === "next-monitor" ? 1 : -1)
            if (lines === null)
                say(UiState.tr("Один монитор", "Only one display"), UiState.tr("Переносить окно некуда.", "There is nowhere to move the window."))
            else
                dispatchAll(lines)
            return
        }
        if (command === "next-workspace" || command === "previous-workspace" || command === "workspace") {
            const current = baseWorkspace(win, monitor)
            const wanted = command === "workspace" ? Number(pending.args[0]) : (command === "next-workspace" ? current + 1 : current - 1)
            dispatchAll(WindowLayout.workspacePlan(win, wanted))
            return
        }
        const result = WindowLayout.resolve(command, work, gap(), win, LauncherRegistry.windowCycle === "on")
        if (result.rect === null)
            return
        const before = applied[key]
        if (!before || !WindowLayout.sameRect(win, before)) {
            const nextSaved = Object.assign({}, saved)
            nextSaved[key] = { floating: win.floating, x: win.x, y: win.y, w: win.w, h: win.h }
            saved = nextSaved
        }
        const nextApplied = Object.assign({}, applied)
        nextApplied[key] = result.rect
        applied = nextApplied
        dispatchAll(WindowLayout.plan(win, result.rect))
    }

    function run(item) {
        if (item.type === "window") {
            dispatchAll(switchPlan(item))
            return false
        }
        pending = { command: item.command, args: item.args || [] }
        probe.run([PaBin.path, "window-probe"])
        return true
    }

    ScriptRunner {
        id: probe

        onFinished: (code, output, errors) => {
            let info = null
            try {
                info = JSON.parse(String(output))
            } catch (e) {
                info = null
            }
            if (info === null) {
                root.say(UiState.tr("Окна недоступны", "Windows are not available"), UiState.tr("hyprctl не ответил.", "hyprctl did not answer."))
                return
            }
            root.execute(info)
        }
    }

    ScriptRunner {
        id: lister

        onFinished: (code, output, errors) => {
            try {
                root.windows = JSON.parse(String(output))
            } catch (e) {
                root.windows = []
            }
            root.changed()
        }
    }
}
