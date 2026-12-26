pragma Singleton
import Quickshell
import QtQuick
import "../"
import "providers"

Item {
    id: root

    readonly property string usagePath: Quickshell.statePath("launcher-usage.json")

    property var providerList: [AppsProvider, QuicklinksProvider, SnippetsProvider, ClipboardProvider, WindowsProvider, FilesProvider, EmojiProvider, SystemProvider, ScriptsProvider, NotesProvider, FocusProvider, SteamProvider, HotkeysProvider, SettingsProvider, WebProvider, InputProvider, CalcProvider]
    property string query: ""
    property var entries: []
    readonly property bool denseRows: PopupStyle.view("launcher") !== "current"
    readonly property int rowHeight: denseRows ? 34 : 44
    readonly property int groupHeaderHeight: 20
    readonly property int rowSpacing: 4
    readonly property int listHeight: {
        const list = root.entries || []
        let total = 0
        for (let i = 0; i < list.length; ++i) {
            const group = list[i].group || ""
            const headed = group.length > 0 && (i === 0 || list[i - 1].group !== group)
            total += root.rowHeight + (headed ? root.groupHeaderHeight : 0)
        }
        return total + Math.max(0, list.length - 1) * root.rowSpacing
    }
    property int selected: -1
    property var usage: ({})
    property int rankSerial: 0
    property bool touched: false
    property var aliases: LauncherRegistry.aliases
    property string sensitivity: LauncherRegistry.sensitivity
    property real closedAt: 0
    property bool actionsOpen: false
    property var actionList: []
    property int actionSelected: 0
    property var aliasTarget: null
    property string aliasDraft: ""
    property string aliasProblem: ""
    property var argTarget: null
    property var argValues: []
    property int argIndex: 0
    property string argError: ""
    property string argHint: ""
    property string argGhost: ""
    property string confirming: ""
    property string itemConfirm: ""
    readonly property var argField: argTarget ? argTarget.arguments[argIndex] : null
    readonly property var fallbackChoices: providerList.reduce((all, p) => all.concat(p.fallbackChoices || []), [])
    property var stack: []
    readonly property var page: stack.length > 0 ? stack[stack.length - 1] : null
    readonly property string inputText: aliasTarget ? aliasDraft : (argTarget ? String(argValues[argIndex] || "") : query)
    readonly property var current: selected >= 0 && selected < entries.length ? entries[selected] : null

    signal closeRequested()

    function load() {
        LauncherRegistry.load()
        usageReader.run([PaBin.path, "state-file", "read", usagePath])
    }

    function context() {
        return { usage: usage, aliases: aliases, sensitivity: sensitivity, favorites: LauncherRegistry.favoriteMap, now: Date.now() }
    }

    function everything() {
        let items = []
        for (let i = 0; i < providerList.length; ++i)
            items = items.concat(providerList[i].candidates || [])
        return items
    }

    function collect() {
        const off = LauncherRegistry.disabledMap
        return everything().filter(item => off[item.id] !== true)
    }

    function titleOf(id) {
        const list = everything()
        for (let i = 0; i < list.length; ++i) {
            if (list[i].id === id)
                return list[i].title
        }
        return id
    }

    function dynamic() {
        let items = []
        if (query.trim().length === 0)
            return items
        for (let i = 0; i < providerList.length; ++i)
            items = items.concat(providerList[i].dynamicItems(query) || [])
        items.sort((a, b) => (b.score || 0) - (a.score || 0))
        return items
    }

    function refresh(keepSelection) {
        const previous = keepSelection && current ? current.id : ""
        const ctx = context()
        if (page !== null) {
            ++rankSerial
            const owner = providerOf(page)
            const rows = owner && owner.pageItems ? owner.pageItems(page, query) : []
            entries = rows
            let at = rows.length > 0 ? 0 : -1
            if (previous.length > 0) {
                const same = rows.findIndex(r => r.id === previous)
                if (same >= 0)
                    at = same
            }
            selected = at
            return
        }
        const items = collect()
        const serial = ++rankSerial
        const keep = previous
        const text = value => value === undefined || value === null ? "" : String(value)
        const slim = items.map(item => ({ id: text(item.id), title: text(item.title), subtitle: text(item.subtitle), keywords: text(item.keywords), detail: text(item.detail), boost: Number(item.boost) || 0 }))
        PaWorker.call("launcher-search", [slim, query, ctx], reply => {
            if (serial !== rankSerial || page !== null)
                return
            const order = reply && reply.order ? reply.order : items.map((item, i) => i)
            const flags = reply && reply.used ? reply.used : []
            const found = order.map(i => items[i])
            const usedIds = {}
            order.forEach((at, n) => { usedIds[items[at].id] = flags[n] === true })
            applyEntries(found, usedIds, keep)
        })
    }

    function applyEntries(found, usedIds, previous) {
        const list = dynamic().concat(query.trim().length === 0 ? grouped(found, usedIds) : found).concat(tails()).concat(fallbacks())
        entries = list
        let index = list.length > 0 ? 0 : -1
        if (previous.length > 0) {
            for (let i = 0; i < list.length; ++i) {
                if (list[i].id === previous) {
                    index = i
                    break
                }
            }
        }
        selected = index
    }

    function grouped(found, usedIds) {
        const favorite = LauncherRegistry.favoriteMap
        const byId = {}
        found.forEach(item => { byId[item.id] = item })
        const first = LauncherRegistry.favorites.filter(id => byId[id] !== undefined)
        const out = first.map(id => Object.assign({}, byId[id], { group: "favorites" }))
        const games = []
        found.forEach(item => {
            if (favorite[item.id] === true)
                return
            const used = usedIds[item.id] === true
            const group = used ? "suggestions" : (item.type === "game" ? "games" : "all")
            const entry = Object.assign({}, item, { group: group })
            if (group === "games")
                games.push(entry)
            else
                out.push(entry)
        })
        return out.concat(games)
    }

    function tails() {
        if (query.trim().length === 0)
            return []
        const off = LauncherRegistry.disabledMap
        let out = []
        for (let i = 0; i < providerList.length; ++i) {
            if (providerList[i].tailItems)
                out = out.concat(providerList[i].tailItems(query))
        }
        return out.filter(item => off[item.id] !== true)
    }

    function fallbacks() {
        if (query.trim().length === 0)
            return []
        const off = LauncherRegistry.disabledMap
        let all = []
        for (let i = 0; i < providerList.length; ++i) {
            if (providerList[i].fallbackItems)
                all = all.concat(providerList[i].fallbackItems(query))
        }
        const out = []
        LauncherRegistry.fallbacks.forEach(id => {
            const hit = all.find(item => item.commandId === id)
            if (hit && off[id] !== true)
                out.push(Object.assign({}, hit, { group: "fallback" }))
        })
        return out
    }

    function noteClosed() {
        closedAt = Date.now()
    }

    function open() {
        const delay = LauncherRegistry.popDelay
        const fresh = closedAt <= 0 || delay === 0 || (delay > 0 && Date.now() - closedAt >= delay * 1000)
        closeActions()
        if (fresh) {
            stack = []
            query = ""
            touched = false
        }
        providerList.forEach(p => {
            if (p.opened)
                p.opened()
        })
        refresh(false)
    }

    function navDelta(key, modifiers, scan) {
        const nav = LauncherRegistry.navigation
        const emacs = nav === "all" || nav === "emacs"
        const vim = nav === "all" || nav === "vim"
        const ctrl = (modifiers & Qt.ControlModifier) !== 0
        const alt = (modifiers & Qt.AltModifier) !== 0
        if (ctrl && !alt) {
            if (emacs && LauncherKeys.is(key, scan, "N"))
                return 1
            if (emacs && LauncherKeys.is(key, scan, "P"))
                return -1
            if (vim && LauncherKeys.is(key, scan, "J"))
                return 1
        }
        if (alt && !ctrl && vim) {
            if (LauncherKeys.is(key, scan, "J"))
                return 1
            if (LauncherKeys.is(key, scan, "K"))
                return -1
        }
        return 0
    }

    function typed(text) {
        if (aliasTarget) {
            aliasDraft = String(text)
            aliasProblem = ""
        } else if (argTarget) {
            if (argField.type !== "dropdown")
                setArgument(String(text))
        } else if (String(text) !== query) {
            const m = /^(\S+)\s(.*)$/.exec(String(text))
            const hit = m ? withAlias(m[1].toLowerCase()) : null
            if (hit)
                startArguments(hit, [m[2]])
            else
                setQuery(text, false)
        }
    }

    function withAlias(alias) {
        const ids = Object.keys(aliases)
        for (let i = 0; i < ids.length; ++i) {
            if (aliases[ids[i]] !== alias)
                continue
            const item = collect().find(c => c.id === ids[i])
            if (item && item.arguments && item.arguments.length > 0)
                return item
        }
        return null
    }

    function startArguments(item, given) {
        const presets = given || item.defaults || null
        closeActions()
        argValues = item.arguments.map((a, i) => {
            if (presets && presets[i] !== undefined)
                return String(presets[i])
            return a.type === "dropdown" && a.options && a.options.length > 0 ? String(a.options[0]) : ""
        })
        argIndex = 0
        argError = ""
        argTarget = item
    }

    function setArgument(text) {
        argError = ""
        argHint = ""
        const next = argValues.slice()
        next[argIndex] = text
        argValues = next
    }

    function cancelArguments() {
        argError = ""
        argHint = ""
        argTarget = null
        argValues = []
        argIndex = 0
    }

    function stepArgument(delta) {
        if (!argTarget)
            return
        argIndex = (argIndex + delta + argValues.length) % argValues.length
    }

    function stepOption(delta) {
        const field = argField
        if (!field || field.type !== "dropdown" || !field.options || field.options.length === 0)
            return
        const at = Math.max(0, field.options.indexOf(argValues[argIndex]))
        setArgument(String(field.options[(at + delta + field.options.length) % field.options.length]))
    }

    function argumentSummary() {
        if (!argTarget)
            return ""
        const head = argTarget.type === "form" ? argTarget.title + ":   " : ""
        return head + argTarget.arguments.map((a, i) => {
            const raw = String(argValues[i] || "")
            const shown = a.type === "password" ? "•".repeat(raw.length) : raw
            const text = a.name + ": " + shown
            return i === argIndex ? "[" + text + "]" : text
        }).join("   ")
    }

    function submitArguments() {
        const missing = argTarget.arguments.findIndex((a, i) => a.optional !== true && String(argValues[i] || "").trim().length === 0)
        if (missing >= 0) {
            argIndex = missing
            return
        }
        const item = Object.assign({}, argTarget, { args: argValues.slice() })
        const provider = providerOf(item)
        const problem = provider && provider.validate ? provider.validate(item, item.args) : ""
        if (problem.length > 0) {
            argError = problem
            return
        }
        cancelArguments()
        runItem(item)
    }

    function refreshGhost() {
        argGhost = ""
        if (argTarget && argField !== null && argField.completion === "path" && String(argValues[argIndex] || "").length > 0)
            PathCompleter.request(String(argValues[argIndex]), false)
    }

    function tabHint() {
        if (!argTarget || argField === null)
            return ""
        if (argField.completion === "path")
            return UiState.tr("Tab — дополнить, ", "Tab — complete, ")
        if (argValues.length > 1)
            return UiState.tr("Tab — поле, ", "Tab — field, ")
        if (argField.type === "dropdown")
            return UiState.tr("Tab — вариант, ", "Tab — option, ")
        return ""
    }

    function tabStep(delta) {
        if (argTarget && delta > 0 && argField !== null && argField.completion === "path") {
            if (argGhost.length > 0) {
                const typedText = String(argValues[argIndex])
                setArgument(typedText + argGhost)
                return
            }
            PathCompleter.request(String(argValues[argIndex]), true)
            argHint = ""
            return
        }
        if (argTarget && argValues.length === 1 && argField !== null && argField.type === "dropdown")
            stepOption(delta)
        else if (argTarget && argValues.length > 1)
            stepArgument(delta)
        else if (!argTarget)
            navigate(delta)
    }

    function setQuery(text, keepSelection) {
        query = String(text)
        if (keepSelection !== true)
            touched = false
        refresh(keepSelection === true)
    }

    function move(delta) {
        if (entries.length === 0)
            return
        let next = selected + delta
        if (next < 0)
            next = entries.length - 1
        if (next >= entries.length)
            next = 0
        touched = true
        selected = next
    }

    function push(entry) {
        stack = stack.concat([entry])
        query = ""
        touched = false
        refresh(false)
    }

    function pop() {
        if (stack.length === 0)
            return false
        stack = stack.slice(0, stack.length - 1)
        query = ""
        touched = false
        refresh(false)
        return true
    }

    function dismiss() {
        if (itemConfirm.length > 0) {
            itemConfirm = ""
            return false
        }
        if (argTarget) {
            cancelArguments()
            return false
        }
        if (aliasTarget) {
            cancelAlias()
            return false
        }
        if (actionsOpen) {
            closeActions()
            return false
        }
        if (query.length > 0) {
            setQuery("", false)
            return false
        }
        if (pop())
            return false
        closeRequested()
        return true
    }

    function backspaceOnEmpty() {
        return !aliasTarget && !argTarget && !actionsOpen && query.length === 0 && pop()
    }

    function navigate(delta) {
        if (argTarget)
            stepOption(delta)
        else if (actionsOpen && !aliasTarget && actionList.length > 0)
            actionSelected = (actionSelected + delta + actionList.length) % actionList.length
        else if (!actionsOpen)
            move(delta)
    }

    function pageMove(delta) {
        if (actionsOpen || aliasTarget || argTarget || entries.length === 0) {
            navigate(delta)
            return
        }
        selected = Math.max(0, Math.min(entries.length - 1, selected + delta))
    }

    function confirm() {
        if (argTarget)
            submitArguments()
        else if (aliasTarget)
            commitAlias()
        else if (actionsOpen)
            runAction(actionList[actionSelected])
        else
            activate(current)
    }

    function buildActions(item) {
        const list = []
        const provider = providerOf(item)
        list.push({ id: "open", title: item.primaryLabel || UiState.tr("Открыть", "Open"), glyph: "󰁔", icon: "" })
        if (provider && provider.actions)
            provider.actions(item).forEach(a => list.push(a))
        if (item.transient === true)
            return list
        const fav = LauncherRegistry.isFavorite(item.id)
        list.push({
            id: "favorite",
            title: fav ? UiState.tr("Убрать из избранного", "Remove from Favorites") : UiState.tr("Добавить в избранное", "Add to Favorites"),
            glyph: fav ? "󰓒" : "󰓎",
            keepOpen: true,
            run: () => { LauncherRegistry.toggleFavorite(item.id); return false }
        })
        list.push({
            id: "alias",
            title: aliases[item.id] ? UiState.tr("Изменить псевдоним", "Edit Alias") : UiState.tr("Задать псевдоним", "Set Alias"),
            glyph: "󰏫",
            keepOpen: true
        })
        HotkeysProvider.actions(item).forEach(a => list.push(a))
        if (usage[item.id]) {
            list.push({
                id: "reset-rank",
                title: UiState.tr("Сбросить рейтинг", "Reset Ranking"),
                glyph: "󰑓",
                keepOpen: true,
                run: () => { resetRank(item.id); return false }
            })
        }
        list.push({
            id: "disable",
            title: UiState.tr("Отключить команду", "Disable Command"),
            glyph: "󰈉",
            keepOpen: true,
            run: () => { LauncherRegistry.setDisabled(item.id, true); return false }
        })
        return list
    }

    function openActions() {
        const item = current
        if (!item || actionsOpen || argTarget)
            return
        actionList = buildActions(item)
        actionSelected = 0
        actionsOpen = true
    }

    function toggleActions() {
        if (actionsOpen && !aliasTarget)
            closeActions()
        else
            openActions()
    }

    function closeActions() {
        confirming = ""
        actionsOpen = false
        actionList = []
        actionSelected = 0
        aliasTarget = null
        aliasDraft = ""
        aliasProblem = ""
    }

    function runAction(action) {
        const item = current
        if (!action || !item)
            return
        if (action.id === "open") {
            closeActions()
            activate(item)
            return
        }
        if (action.id === "alias") {
            aliasDraft = aliases[item.id] || ""
            aliasProblem = ""
            aliasTarget = item
            return
        }
        if (action.confirm === true && confirming !== action.id) {
            confirming = action.id
            return
        }
        if (action.form) {
            closeActions()
            startArguments(action.form, action.presets || null)
            return
        }
        const ran = action.run ? action.run() : false
        if (ran === true && action.record === true)
            recordLaunch(item.id)
        closeActions()
        if (action.keepOpen !== true)
            closeRequested()
    }

    function commitAlias() {
        const problem = LauncherRegistry.setAlias(aliasTarget.id, aliasDraft)
        if (problem.length > 0) {
            aliasProblem = problem
            return
        }
        closeActions()
    }

    function cancelAlias() {
        aliasTarget = null
        aliasDraft = ""
        aliasProblem = ""
    }

    function aliasProblemText() {
        if (aliasProblem === "space")
            return UiState.tr("Псевдоним без пробелов", "An alias cannot contain spaces")
        if (aliasProblem === "long")
            return UiState.tr("Не длиннее 24 символов", "At most 24 characters")
        if (aliasProblem === "taken")
            return UiState.tr("Этот псевдоним уже занят", "This alias is already taken")
        return ""
    }

    function resetRank(id) {
        const next = Object.assign({}, usage)
        delete next[id]
        usage = next
        persistUsage()
    }

    function providerOf(item) {
        for (let i = 0; i < providerList.length; ++i) {
            if (providerList[i].id === item.provider)
                return providerList[i]
        }
        return null
    }

    function persistUsage() {
        const text = JSON.stringify({ version: 2, items: usage })
        if (usageWriter.running)
            usageWriter.queued = text
        else
            usageWriter.run([PaBin.path, "state-file", "write", usagePath], text)
        refresh(true)
    }

    function recordLaunch(id) {
        PaWorker.call("launcher-bump", [usage[id] || null, Date.now()], bumped => {
            if (!bumped)
                return
            const next = Object.assign({}, usage)
            next[id] = bumped
            usage = next
            persistUsage()
        })
    }

    function runItem(item) {
        const provider = providerOf(item)
        if (provider && provider.run(item) === true)
            recordLaunch(item.id)
        closeRequested()
    }

    function findItem(id) {
        return everything().find(e => e.id === id) || null
    }

    function deeplink(id, given) {
        const item = findItem(id)
        if (!item)
            return "missing"
        if (LauncherRegistry.isDisabled(id))
            return "disabled"
        const wants = item.arguments && item.arguments.length > 0
        if (item.type === "page" || item.confirm === true || (wants && !Array.isArray(given)))
            return "ui"
        if (wants) {
            const args = given.map(String)
            const provider = providerOf(item)
            const problem = provider && provider.validate ? provider.validate(item, args) : ""
            if (problem.length > 0)
                return "invalid: " + problem
            runItem(Object.assign({}, item, { args: args }))
            return "ok"
        }
        runItem(item)
        return "ok"
    }

    function activate(item) {
        if (!item)
            return
        if (item.type === "page") {
            push(item)
            return
        }
        if (item.confirm === true && itemConfirm !== item.id) {
            itemConfirm = item.id
            return
        }
        itemConfirm = ""
        if (item.arguments && item.arguments.length > 0 && item.args === undefined) {
            startArguments(item, null)
            return
        }
        runItem(item)
    }

    property var watched: []

    function watchProviders() {
        for (let i = 0; i < providerList.length; ++i) {
            if (watched.indexOf(providerList[i]) >= 0)
                continue
            watched = watched.concat([providerList[i]])
            if (providerList[i].changed)
                providerList[i].changed.connect(() => root.refresh(root.touched))
        }
    }

    Connections {
        target: PathCompleter

        function onCompleted(source, text, hint, changed, apply) {
            if (!root.argTarget || root.argField === null || root.argField.completion !== "path" || String(root.argValues[root.argIndex]) !== source)
                return
            if (!apply) {
                root.argGhost = changed && text.indexOf(source) === 0 ? text.slice(source.length) : ""
                return
            }
            if (changed)
                root.setArgument(text)
            root.argHint = hint
            if (!changed && hint.length === 0 && root.argValues.length > 1)
                root.stepArgument(1)
        }
    }

    Connections {
        target: LauncherRegistry

        function onChanged() {
            root.refresh(true)
            if (root.actionsOpen && !root.aliasTarget && root.current)
                root.actionList = root.buildActions(root.current)
        }
    }

    onSelectedChanged: itemConfirm = ""
    onArgValuesChanged: refreshGhost()
    onArgIndexChanged: refreshGhost()

    onProviderListChanged: watchProviders()
    Component.onCompleted: watchProviders()

    ScriptRunner {
        id: usageReader

        onFinished: (code, output, errors) => {
            let data = null
            try {
                data = JSON.parse(String(output).trim())
            } catch (e) {
                data = null
            }
            if (!data || typeof data.items !== "object" || data.items === null) {
                root.usage = ({})
                root.refresh(true)
                return
            }
            PaWorker.call("launcher-migrate", [data.items], migrated => {
                root.usage = migrated || ({})
                root.refresh(true)
            })
        }
    }

    ScriptRunner {
        id: usageWriter

        property string queued: ""

        onFinished: {
            if (usageWriter.queued.length > 0) {
                const text = usageWriter.queued
                usageWriter.queued = ""
                usageWriter.run([PaBin.path, "state-file", "write", root.usagePath], text)
            }
        }
    }
}
