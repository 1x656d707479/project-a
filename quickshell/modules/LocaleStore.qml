pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"

Item {
    id: root

    property var languages: []
    property var tables: ({})
    property int revision: 0
    property bool loaded: false
    property string folder: ""
    property string templatePath: ""
    property string templateCopied: ""
    property string error: ""
    property string notice: ""
    property bool busy: false
    property string systemLocale: ""
    property var systemLocales: []
    property var availableLocales: []
    property string enableCommandCopied: ""
    property string systemError: ""
    property bool systemBusy: false

    readonly property string shellRoot: Quickshell.shellPath("shell.qml").replace(/\/shell\.qml$/, "")
    readonly property var codePattern: /^[A-Za-z]{2,3}([_-][A-Za-z0-9]{1,8})?$/
    property string pendingPath: ""

    function lookup(code, english) {
        const table = tables[code]
        if (table) {
            const value = table[english]
            if (typeof value === "string" && value.length > 0)
                return value
        }
        return english
    }

    function parse(text) {
        let data = null
        try {
            data = JSON.parse(String(text).trim())
        } catch (e) {
            return null
        }
        if (!data || typeof data !== "object" || Array.isArray(data))
            return null
        const code = String(data.code || "")
        if (!codePattern.test(code) || code === "ru" || code === "en")
            return null
        if (typeof data.name !== "string" || data.name.trim().length === 0)
            return null
        if (!data.strings || typeof data.strings !== "object" || Array.isArray(data.strings))
            return null
        const strings = {}
        let count = 0
        Object.keys(data.strings).forEach(key => {
            const value = data.strings[key]
            if (typeof value === "string" && value.length > 0 && !/<[A-Za-z\/!]/.test(value)) {
                strings[key] = value
                count++
            }
        })
        return { code: code, name: data.name.trim(), strings: strings, count: count }
    }

    function applyDump(text) {
        const list = []
        const map = {}
        String(text).split("\n").forEach(line => {
            if (line.trim().length === 0)
                return
            const item = parse(line)
            if (item === null || map[item.code] !== undefined)
                return
            map[item.code] = item.strings
            list.push({ code: item.code, name: item.name, count: item.count })
        })
        list.sort((a, b) => a.name.localeCompare(b.name))
        tables = map
        languages = list
        loaded = true
        revision++
    }

    function reload() {
        if (!dumpRunner.running)
            dumpRunner.run([PaBin.path, "locales", "dump"])
        if (!dirRunner.running)
            dirRunner.run([PaBin.path, "locales", "dir"])
    }

    function nameOf(code) {
        if (code === "ru")
            return "Русский"
        if (code === "en")
            return "English"
        const found = languages.find(l => l.code === code)
        return found ? found.name : code
    }

    function addFile(path) {
        const clean = String(path || "").trim()
        error = ""
        notice = ""
        if (clean.length === 0 || busy)
            return
        busy = true
        pendingPath = clean
        readRunner.run([PaBin.path, "locales", "read", clean])
    }

    function pickFile() {
        if (busy || pickRunner.running)
            return
        error = ""
        notice = ""
        pickRunner.run([PaBin.path, "theme-pick", "open", "", "Language"])
    }

    function removeLanguage(code) {
        if (busy)
            return
        busy = true
        error = ""
        notice = ""
        removeRunner.run([PaBin.path, "locales", "remove", code])
    }

    function makeTemplate() {
        if (busy)
            return
        busy = true
        error = ""
        notice = ""
        templateRunner.run([PaBin.path, "locales", "template", shellRoot])
    }

    function openFolder() {
        if (folder.length > 0)
            openRunner.run(["xdg-open", folder])
    }

    function describe(name) {
        const text = String(name)
        const base = text.split(".")[0].split("@")[0]
        const encoding = text.indexOf(".") >= 0 ? text.split(".")[1].split("@")[0] : ""
        const loc = Qt.locale(base)
        let language = String(loc.nativeLanguageName || "")
        if (language.length === 0 || loc.name === "C")
            return text
        language = language.charAt(0).toUpperCase() + language.slice(1)
        const territory = String(loc.nativeTerritoryName || loc.nativeCountryName || "")
        const extra = /^utf-?8$/i.test(encoding) ? "" : " " + encoding
        return language + (territory.length > 0 ? " (" + territory + ")" : "") + " · " + base + extra
    }

    function refreshSystem() {
        if (!showRunner.running)
            showRunner.run([PaBin.path, "locales", "system-show"])
    }

    function loadSystemLocales() {
        if (systemLocales.length === 0 && !listRunner.running)
            listRunner.run([PaBin.path, "locales", "system-list"])
    }

    function loadAvailableLocales() {
        if (availableLocales.length === 0 && !availableRunner.running)
            availableRunner.run([PaBin.path, "locales", "system-available"])
    }

    function reloadSystemLocales() {
        if (!listRunner.running)
            listRunner.run([PaBin.path, "locales", "system-list"])
    }

    function enableCommand(name) {
        const text = String(name)
        if (!/^[A-Za-z0-9_.@-]+$/.test(text))
            return ""
        const escaped = text.replace(/\./g, "\\.")
        return "sudo sed -i 's/^#\\(" + escaped + " UTF-8\\)/\\1/' /etc/locale.gen && sudo locale-gen"
    }

    function copyEnableCommand(name) {
        const command = enableCommand(name)
        if (command.length === 0)
            return
        enableCommandCopied = ""
        enableRunner.run(["wl-copy", command])
        pendingEnable = command
    }

    property string pendingEnable: ""

    function setSystem(name) {
        if (systemBusy)
            return
        systemBusy = true
        systemError = ""
        setRunner.run([PaBin.path, "locales", "system-set", name])
    }

    Component.onCompleted: reload()

    ScriptRunner {
        id: dumpRunner

        onFinished: (code, output, errors) => root.applyDump(code === 0 ? output : "")
    }

    ScriptRunner {
        id: dirRunner

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.folder = String(output).trim()
        }
    }

    ScriptRunner {
        id: pickRunner

        onFinished: (code, output, errors) => {
            const chosen = String(output).trim().split("\n").pop().trim()
            if (code === 2)
                root.error = "dialog"
            else if (code === 0 && chosen.length > 0)
                root.addFile(chosen)
        }
    }

    ScriptRunner {
        id: readRunner

        onFinished: (code, output, errors) => {
            const item = code === 0 ? root.parse(output) : null
            if (item === null) {
                root.busy = false
                root.error = code === 0
                    ? "bad"
                    : "file"
                return
            }
            root.pendingCode = item.code
            installRunner.run([PaBin.path, "locales", "install", root.pendingPath, item.code])
        }
    }

    property string pendingCode: ""

    ScriptRunner {
        id: installRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            if (code === 0 && String(output).indexOf("ok install") === 0) {
                root.notice = root.pendingCode
                root.reload()
            } else {
                root.error = "copy"
            }
        }
    }

    ScriptRunner {
        id: removeRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            root.reload()
        }
    }

    ScriptRunner {
        id: templateRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            const line = String(output).split("\n").find(s => s.indexOf("ok template ") === 0)
            if (code === 0 && line) {
                root.templatePath = line.substring(12).trim()
                root.templateCopied = ""
                root.notice = "template"
                copyRunner.run(["wl-copy", root.templatePath])
            } else {
                root.error = "template"
            }
        }
    }

    ScriptRunner {
        id: openRunner
    }

    ScriptRunner {
        id: copyRunner

        onFinished: (code, output, errors) => root.templateCopied = code === 0 ? "yes" : "no"
    }

    ScriptRunner {
        id: showRunner

        onFinished: (code, output, errors) => {
            const line = String(output).split("\n").find(s => s.indexOf("locale ") === 0)
            if (line)
                root.systemLocale = line.substring(7).trim()
        }
    }

    ScriptRunner {
        id: listRunner

        onFinished: (code, output, errors) => {
            root.systemLocales = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }

    ScriptRunner {
        id: availableRunner

        onFinished: (code, output, errors) => {
            root.availableLocales = code === 0 ? output.split("\n").map(s => s.trim()).filter(s => s.length > 0) : []
        }
    }

    ScriptRunner {
        id: enableRunner

        onFinished: (code, output, errors) => root.enableCommandCopied = code === 0 ? root.pendingEnable : "failed"
    }

    ScriptRunner {
        id: setRunner

        onFinished: (code, output, errors) => {
            root.systemBusy = false
            root.systemError = String(output).indexOf("ok locale") === 0 ? "" : (String(output).indexOf("error unknown") === 0 || String(output).indexOf("error name") === 0 ? "unknown" : "set")
            root.refreshSystem()
        }
    }
}
