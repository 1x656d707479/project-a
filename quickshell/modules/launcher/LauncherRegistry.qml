pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property string configPath: Quickshell.statePath("launcher-config.json")

    readonly property var sensitivityChoices: ["low", "medium", "high"]
    readonly property var popDelayChoices: ["0", "30", "90", "300", "-1"]
    readonly property var navigationChoices: ["all", "arrows", "emacs", "vim"]
    readonly property var snippetPasteChoices: ["paste", "copy"]
    readonly property var retentionChoices: ["day", "week", "month", "quarter", "forever"]
    readonly property var windowGapChoices: ["0", "4", "8", "16", "24"]
    readonly property var windowCycleChoices: ["off", "on"]
    readonly property var fileSearchChoices: ["on", "off"]
    readonly property int aliasMaxLength: 24

    property var aliases: ({})
    property var favorites: []
    property var disabled: []
    property string sensitivity: "medium"
    property int popDelay: 90
    property string navigation: "all"
    property string snippetPaste: "paste"
    property string clipboardRetention: "forever"
    property string windowGap: "0"
    property string fileSearch: "on"
    property string windowCycle: "off"
    property var fallbacks: ["web-duckduckgo"]
    property var hotkeys: ({})
    property var scriptDirs: []

    readonly property var favoriteMap: toMap(favorites)
    readonly property var disabledMap: toMap(disabled)

    signal changed()

    function toMap(list) {
        const map = {}
        for (let i = 0; i < list.length; ++i)
            map[list[i]] = true
        return map
    }

    function load() {
        reader.run([PaBin.path, "state-file", "read", configPath])
    }

    function apply(data) {
        if (!data || typeof data !== "object")
            return
        const a = {}
        if (data.aliases && typeof data.aliases === "object") {
            Object.keys(data.aliases).forEach(id => {
                const value = String(data.aliases[id]).trim().toLowerCase()
                if (value.length > 0 && value.length <= aliasMaxLength && /^\S+$/.test(value))
                    a[id] = value
            })
        }
        aliases = a
        const hk = {}
        if (data.hotkeys && typeof data.hotkeys === "object") {
            Object.keys(data.hotkeys).forEach(id => {
                const norm = LauncherHotkeys.normalize(String(data.hotkeys[id]))
                if (norm.length > 0)
                    hk[id] = norm
            })
        }
        hotkeys = hk
        scriptDirs = Array.isArray(data.scriptDirs) ? data.scriptDirs.map(String).filter(d => d.length > 0) : []
        favorites = Array.isArray(data.favorites) ? data.favorites.map(String) : []
        disabled = Array.isArray(data.disabled) ? data.disabled.map(String) : []
        if (sensitivityChoices.indexOf(data.sensitivity) >= 0)
            sensitivity = data.sensitivity
        if (popDelayChoices.indexOf(String(data.popDelay)) >= 0)
            popDelay = Number(data.popDelay)
        if (navigationChoices.indexOf(data.navigation) >= 0)
            navigation = data.navigation
        if (snippetPasteChoices.indexOf(data.snippetPaste) >= 0)
            snippetPaste = data.snippetPaste
        if (retentionChoices.indexOf(data.clipboardRetention) >= 0)
            clipboardRetention = data.clipboardRetention
        if (fileSearchChoices.indexOf(data.fileSearch) >= 0)
            fileSearch = data.fileSearch
        if (windowGapChoices.indexOf(String(data.windowGap)) >= 0)
            windowGap = String(data.windowGap)
        if (windowCycleChoices.indexOf(data.windowCycle) >= 0)
            windowCycle = data.windowCycle
        if (Array.isArray(data.fallbacks))
            fallbacks = data.fallbacks.map(String)
    }

    function save() {
        const text = JSON.stringify({
            version: 1,
            aliases: aliases,
            favorites: favorites,
            disabled: disabled,
            sensitivity: sensitivity,
            popDelay: popDelay,
            navigation: navigation,
            snippetPaste: snippetPaste,
            clipboardRetention: clipboardRetention,
            windowGap: windowGap,
            fileSearch: fileSearch,
            windowCycle: windowCycle,
            fallbacks: fallbacks,
            hotkeys: hotkeys,
            scriptDirs: scriptDirs
        })
        if (writer.running)
            writer.queued = text
        else
            writer.run([PaBin.path, "state-file", "write", configPath], text)
        changed()
    }

    function set(key, value) {
        if (key === "sensitivity" && sensitivityChoices.indexOf(value) >= 0)
            sensitivity = value
        else if (key === "popDelay" && popDelayChoices.indexOf(String(value)) >= 0)
            popDelay = Number(value)
        else if (key === "navigation" && navigationChoices.indexOf(value) >= 0)
            navigation = value
        else if (key === "fileSearch" && fileSearchChoices.indexOf(value) >= 0)
            fileSearch = value
        else if (key === "windowGap" && windowGapChoices.indexOf(String(value)) >= 0)
            windowGap = String(value)
        else if (key === "windowCycle" && windowCycleChoices.indexOf(value) >= 0)
            windowCycle = value
        else if (key === "clipboardRetention" && retentionChoices.indexOf(value) >= 0)
            clipboardRetention = value
        else if (key === "snippetPaste" && snippetPasteChoices.indexOf(value) >= 0)
            snippetPaste = value
        else
            return
        save()
    }

    function aliasProblem(id, text) {
        const value = String(text).trim().toLowerCase()
        if (value.length === 0)
            return ""
        if (/\s/.test(value))
            return "space"
        if (value.length > aliasMaxLength)
            return "long"
        const ids = Object.keys(aliases)
        for (let i = 0; i < ids.length; ++i) {
            if (ids[i] !== id && aliases[ids[i]] === value)
                return "taken"
        }
        return ""
    }

    function setAlias(id, text) {
        const problem = aliasProblem(id, text)
        if (problem.length > 0)
            return problem
        const value = String(text).trim().toLowerCase()
        const next = Object.assign({}, aliases)
        if (value.length === 0)
            delete next[id]
        else
            next[id] = value
        aliases = next
        save()
        return ""
    }

    function setHotkey(id, text) {
        const norm = LauncherHotkeys.normalize(String(text))
        if (String(text).trim().length > 0 && norm.length === 0)
            return false
        const next = Object.assign({}, hotkeys)
        if (norm.length === 0)
            delete next[id]
        else
            next[id] = norm
        hotkeys = next
        save()
        return true
    }

    function addScriptDir(path) {
        const value = String(path).trim()
        if (value.length === 0 || scriptDirs.indexOf(value) >= 0)
            return
        scriptDirs = scriptDirs.concat([value])
        save()
    }

    function removeScriptDir(path) {
        scriptDirs = scriptDirs.filter(d => d !== path)
        save()
    }

    function isFavorite(id) {
        return favoriteMap[id] === true
    }

    function toggleFavorite(id) {
        if (isFavorite(id))
            favorites = favorites.filter(x => x !== id)
        else
            favorites = favorites.concat([id])
        save()
    }

    function setFallback(id, on) {
        const without = fallbacks.filter(x => x !== id)
        fallbacks = on ? without.concat([id]) : without
        save()
    }

    function moveFallback(id, delta) {
        const at = fallbacks.indexOf(id)
        const to = at + delta
        if (at < 0 || to < 0 || to >= fallbacks.length)
            return
        const next = fallbacks.slice()
        next[at] = next[to]
        next[to] = id
        fallbacks = next
        save()
    }

    function isDisabled(id) {
        return disabledMap[id] === true
    }

    function setDisabled(id, value) {
        const without = disabled.filter(x => x !== id)
        disabled = value ? without.concat([id]) : without
        save()
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            try {
                root.apply(JSON.parse(String(output).trim()))
            } catch (e) {
            }
            root.changed()
        }
    }

    ScriptRunner {
        id: writer

        property string queued: ""

        onFinished: {
            if (writer.queued.length > 0) {
                const text = writer.queued
                writer.queued = ""
                writer.run([PaBin.path, "state-file", "write", root.configPath], text)
            }
        }
    }
}
