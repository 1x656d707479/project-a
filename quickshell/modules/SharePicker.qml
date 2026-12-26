pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "UiState.qml"
import "PaBin.qml"
import "ScriptRunner.qml"

Singleton {
    id: root

    property string dir: ""
    property var request: null
    property string tab: "screens"
    property int index: 0
    property bool remember: false
    property bool selecting: false
    property string lastAnswer: ""
    readonly property bool open: root.request !== null && !root.selecting
    readonly property bool canRemember: root.request !== null && root.request.allowToken === true
    readonly property var tabs: root.tabsFor(root.request)
    readonly property var items: root.itemsFor(root.request, root.tab)

    function tabsFor(data) {
        if (!data)
            return []
        const list = ["screens", "windows"]
        if ((data.workspaces || []).length > 0)
            list.push("workspaces")
        list.push("area")
        return list
    }

    function itemsFor(data, name) {
        if (!data)
            return []
        if (name !== "area")
            return data[name] || []
        const list = [{ part: "draw" }]
        const screens = data.screens || []
        const focused = Hyprland.focusedMonitor ? screens.find(s => s.name === Hyprland.focusedMonitor.name) : null
        const target = focused || screens[0]
        if (target)
            ["left", "right", "top", "bottom"].forEach(part => list.push({ part: part, name: target.name, width: target.width, height: target.height }))
        return list
    }

    function partLabel(part) {
        if (part === "left")
            return UiState.tr("Левая половина", "Left half")
        if (part === "right")
            return UiState.tr("Правая половина", "Right half")
        if (part === "top")
            return UiState.tr("Верхняя половина", "Top half")
        if (part === "bottom")
            return UiState.tr("Нижняя половина", "Bottom half")
        return UiState.tr("Выделить мышью", "Draw with the mouse")
    }

    function half(item) {
        const w = Math.floor(item.width / 2)
        const h = Math.floor(item.height / 2)
        if (item.part === "left")
            return [0, 0, w, item.height]
        if (item.part === "right")
            return [item.width - w, 0, w, item.height]
        if (item.part === "top")
            return [0, 0, item.width, h]
        return [0, item.height - h, item.width, h]
    }

    function tabLabel(name) {
        if (name === "screens")
            return UiState.tr("Экраны", "Screens")
        if (name === "windows")
            return UiState.tr("Окна", "Windows")
        if (name === "workspaces")
            return UiState.tr("Рабочие столы", "Workspaces")
        return UiState.tr("Область", "Area")
    }

    function title(item) {
        if (!item)
            return ""
        if (root.tab === "area")
            return root.partLabel(item.part)
        if (root.tab === "windows")
            return item.title || item["class"] || UiState.tr("Окно", "Window")
        if (root.tab === "workspaces")
            return UiState.tr("Рабочий стол ", "Workspace ") + item.name
        return item.name
    }

    function detail(item) {
        if (!item)
            return ""
        if (root.tab === "area")
            return item.part === "draw" ? UiState.tr("Esc отменяет выделение", "Esc cancels the drawing") : item.name + ", " + root.half(item)[2] + " × " + root.half(item)[3]
        if (root.tab === "windows")
            return item["class"]
        if (root.tab === "workspaces")
            return (item.outputs || []).join(", ")
        return item.width + " × " + item.height
    }

    function selection(name, item) {
        if (!item)
            return ""
        if (name === "screens")
            return "screen:" + item.name
        if (name === "windows")
            return "window:" + item.id
        if (name === "workspaces")
            return "workspace-id:" + item.id
        if (name !== "area" || item.part === "draw")
            return ""
        const area = root.half(item)
        return "region:" + item.name + "@" + area.join(",")
    }

    function line(chosen, keep) {
        return chosen.length > 0 ? "[SELECTION]" + (keep ? "r/" : "/") + chosen : ""
    }

    function begin(path) {
        if (root.dir.length > 0)
            return "busy"
        if (!requestRunner.run([PaBin.path, "share-picker", "request", String(path)]))
            return "busy"
        root.dir = String(path)
        watchdog.restart()
        return "ok"
    }

    function pending(path) {
        if (String(path) === root.dir)
            watchdog.restart()
        return String(path) === root.dir && root.dir.length > 0 ? "yes" : "no"
    }

    function drop(path) {
        if (String(path) === root.dir)
            root.reset()
    }

    function load(text) {
        let data = null
        try {
            data = JSON.parse(text)
        } catch (error) {
            data = null
        }
        if (!data || !Array.isArray(data.screens) || !Array.isArray(data.windows)) {
            root.cancel()
            return
        }
        Hyprland.refreshToplevels()
        UiState.closePopups()
        root.tab = "screens"
        root.index = 0
        root.remember = false
        root.selecting = false
        root.shownAt = Date.now()
        root.request = data
    }

    property double shownAt: 0
    readonly property int guard: 500

    function settled() {
        return Date.now() - root.shownAt >= root.guard
    }

    function showTab(name) {
        if (root.tabs.indexOf(name) < 0)
            return
        root.tab = name
        root.index = 0
    }

    function cycleTab(step) {
        const count = root.tabs.length
        if (count > 0)
            root.showTab(root.tabs[(root.tabs.indexOf(root.tab) + step + count) % count])
    }

    function move(step) {
        const count = root.items.length
        if (count > 0)
            root.index = Math.max(0, Math.min(count - 1, root.index + step))
    }

    function accept() {
        const item = root.items[root.index]
        if (item && item.part === "draw") {
            root.pickArea()
            return
        }
        const chosen = root.selection(root.tab, root.items[root.index])
        if (chosen.length > 0)
            root.send(chosen)
    }

    function pickArea() {
        if (areaRunner.run([PaBin.path, "share-picker", "region"]))
            root.selecting = true
    }

    function cancel() {
        root.send("")
    }

    function send(chosen) {
        if (root.dir.length === 0)
            return
        root.lastAnswer = root.line(chosen, root.remember && root.canRemember)
        answerRunner.run([PaBin.path, "share-picker", "answer", root.dir, root.lastAnswer])
        root.reset()
    }

    function reset() {
        root.request = null
        root.selecting = false
        root.dir = ""
    }

    function info() {
        return {
            open: root.open,
            tab: root.tab,
            tabs: root.tabs,
            index: root.index,
            titles: root.items.map(i => root.title(i)),
            remember: root.remember,
            answer: root.lastAnswer
        }
    }

    Timer {
        id: watchdog

        interval: 15000
        running: false
        onTriggered: root.reset()
    }

    ScriptRunner {
        id: requestRunner

        onFinished: (code, output) => {
            if (root.dir.length === 0)
                return
            if (code === 0)
                root.load(output)
            else
                root.reset()
        }
    }

    ScriptRunner {
        id: areaRunner

        onFinished: (code, output) => {
            if (!root.selecting)
                return
            root.selecting = false
            if (code === 0 && output.trim().length > 0)
                root.send(output.trim())
        }
    }

    ScriptRunner { id: answerRunner }
}
