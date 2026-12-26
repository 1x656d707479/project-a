pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"

Item {
    id: root

    readonly property string id: "snippets"
    readonly property string filePath: Quickshell.statePath("snippets.json")
    readonly property string home: Quickshell.env("HOME") || ""

    property var snippets: []
    property var candidates: []
    property var specs: ({})
    property string specsKey: ""
    property bool specsAsked: false
    property bool loaded: false

    signal changed()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Component.onCompleted: {
        reader.run([PaBin.path, "state-file", "read", filePath])
        build()
    }

    function newId() {
        return "s" + Date.now().toString(36) + Math.floor(Math.random() * 1679616).toString(36)
    }

    function normalize(list) {
        const out = []
        if (!Array.isArray(list))
            return out
        list.forEach(e => {
            if (!e || typeof e.name !== "string" || typeof e.text !== "string")
                return
            const name = e.name.trim()
            if (name.length === 0 || e.text.length === 0)
                return
            const entry = { id: typeof e.id === "string" && e.id.length > 0 ? e.id : newId(), name: name, text: e.text }
            if (typeof e.keyword === "string" && e.keyword.trim().length > 0)
                entry.keyword = e.keyword.trim()
            if (e.pinned === true)
                entry.pinned = true
            out.push(entry)
        })
        return out
    }

    function save() {
        const text = JSON.stringify(snippets, null, 2)
        if (writer.running)
            writer.queued = text
        else
            writer.run([PaBin.path, "state-file", "write", filePath], text)
        build()
    }

    function exportable() {
        return snippets.map(s => {
            const e = { name: s.name, text: s.text }
            if (s.keyword)
                e.keyword = s.keyword
            return e
        })
    }

    function textMap() {
        const map = {}
        snippets.forEach(s => { map[s.name.toLowerCase()] = s.text })
        return map
    }

    function formArguments() {
        return [
            { name: UiState.tr("Название", "Name"), type: "text", placeholder: UiState.tr("Название сниппета", "Snippet name"), optional: false },
            { name: UiState.tr("Текст", "Text"), type: "text", placeholder: UiState.tr("Текст; {cursor}, {date}, {clipboard}, {argument}", "Text; {cursor}, {date}, {clipboard}, {argument}"), optional: false },
            { name: UiState.tr("Ключевое слово", "Keyword"), type: "text", placeholder: UiState.tr("Необязательно: находит сниппет сразу", "Optional: finds the snippet at once"), optional: true }
        ]
    }

    function createItem() {
        return {
            id: "snippets-create",
            provider: "snippets",
            type: "form",
            kind: "create",
            section: "snippets",
            title: UiState.tr("Создать сниппет", "Create Snippet"),
            subtitle: "",
            place: UiState.tr("Сниппеты", "Snippets"),
            keywords: "snippet text template new add сниппет шаблон текст создать добавить",
            icon: "list-add",
            glyph: "󰐕",
            primaryLabel: UiState.tr("Создать", "Create"),
            arguments: formArguments()
        }
    }

    function ioItem(kind) {
        const exporting = kind === "export"
        return {
            id: "snippets-" + kind,
            provider: "snippets",
            type: "form",
            kind: kind,
            section: "snippets",
            title: exporting ? UiState.tr("Экспортировать сниппеты", "Export Snippets") : UiState.tr("Импортировать сниппеты", "Import Snippets"),
            subtitle: "",
            place: UiState.tr("Сниппеты, файл JSON", "Snippets, JSON file"),
            keywords: "snippet json import export сниппеты импорт экспорт",
            icon: exporting ? "document-save" : "document-open",
            glyph: exporting ? "󰈝" : "󰈖",
            primaryLabel: exporting ? UiState.tr("Экспортировать", "Export") : UiState.tr("Импортировать", "Import"),
            arguments: [{ name: UiState.tr("Файл", "File"), type: "text", placeholder: UiState.tr("Путь к файлу JSON (Tab — дополнить)", "Path to a JSON file (Tab completes)"), optional: false, completion: "path" }],
            defaults: exporting ? [home + "/snippets.json"] : [home + "/"]
        }
    }

    function preview(text) {
        const flat = String(text).replace(/\s+/g, " ").trim()
        return flat.length > 90 ? flat.slice(0, 90) + "…" : flat
    }

    function askSpecs(map, key) {
        if (specsAsked)
            return
        const missing = snippets.map(s => s.text).filter((t, i, all) => specs[t] === undefined && all.indexOf(t) === i)
        if (missing.length === 0)
            return
        specsAsked = true
        PaWorker.call("placeholders-arguments", [missing, map], reply => {
            root.specsAsked = false
            if (root.specsKey !== key)
                return
            const next = Object.assign({}, root.specs)
            missing.forEach((t, i) => { next[t] = reply && reply[i] ? reply[i] : [] })
            root.specs = next
            root.build()
        })
    }

    function snippetItem(s, map) {
        const spec = specs[s.text] || []
        const paste = LauncherRegistry.snippetPaste === "paste"
        const item = {
            id: "snippet:" + s.id,
            provider: "snippets",
            type: "snippet",
            section: "snippets",
            snippetId: s.id,
            title: s.name,
            subtitle: "",
            place: preview(s.text),
            keywords: (s.keyword ? s.keyword + " " : "") + s.text.slice(0, 300) + " snippet сниппет",
            icon: "edit-paste",
            glyph: "󰆒",
            boost: s.pinned ? 40 : 0,
            primaryLabel: paste ? UiState.tr("Вставить сниппет", "Paste Snippet") : UiState.tr("Скопировать сниппет", "Copy Snippet"),
            template: s.text,
            defaults: spec.map(a => a.defaultValue)
        }
        if (spec.length > 0) {
            item.argSpec = spec
            item.arguments = spec.map(a => ({
                key: a.key,
                name: a.name,
                type: a.type,
                options: a.options,
                placeholder: a.placeholder,
                optional: a.optional,
                completion: a.completion
            }))
        }
        return item
    }

    function build() {
        const map = textMap()
        const key = JSON.stringify(map)
        if (key !== specsKey) {
            specsKey = key
            specs = ({})
        }
        const list = [createItem(), ioItem("import"), ioItem("export")]
        snippets.forEach(s => list.push(snippetItem(s, map)))
        candidates = list
        askSpecs(map, key)
        changed()
    }

    Connections {
        target: LauncherRegistry

        function onChanged() {
            root.build()
        }
    }

    function dynamicItems(query) {
        return []
    }

    function findSnippet(id) {
        return snippets.find(s => s.id === id) || null
    }

    function editForm(s) {
        return {
            id: "snippets-edit:" + s.id,
            provider: "snippets",
            type: "form",
            kind: "edit",
            snippetId: s.id,
            title: UiState.tr("Изменить сниппет", "Edit Snippet"),
            arguments: formArguments()
        }
    }

    function rendered(item, args, done) {
        const values = {}
        ;(item.argSpec || []).forEach((a, i) => { values[a.key] = args[i] !== undefined ? args[i] : "" })
        const context = {
            args: values,
            clipboard: ClipboardState.entries.filter(e => e.type === "text").map(e => e.text),
            now: Date.now(),
            lang: UiState.language,
            snippets: textMap()
        }
        PaWorker.call("placeholders-snippet", [item.template, context], reply => done(reply && typeof reply.text === "string" ? reply : { text: "", back: 0 }))
    }

    function defaultArgs(item) {
        return (item.defaults || []).map(d => d === undefined ? "" : d)
    }

    function putOnClipboard(text, paste, back) {
        if (paste)
            Quickshell.execDetached([PaBin.path, "paste-text", text, String(back)])
        else
            Quickshell.execDetached([PaBin.path, "copy-text", text])
    }

    function actions(item) {
        if (item.type !== "snippet")
            return []
        const s = findSnippet(item.snippetId)
        if (!s)
            return []
        const paste = LauncherRegistry.snippetPaste === "paste"
        const list = []
        const copyAction = {
            id: "sn-copy",
            title: UiState.tr("Скопировать в буфер", "Copy to Clipboard"),
            glyph: "󰆏",
            run: () => {
                root.rendered(item, root.defaultArgs(item), r => root.putOnClipboard(r.text, false, 0))
                return true
            },
            record: true
        }
        const pasteAction = {
            id: "sn-paste",
            title: UiState.tr("Вставить в окно", "Paste to Active Window"),
            glyph: "󰆒",
            run: () => {
                root.rendered(item, root.defaultArgs(item), r => root.putOnClipboard(r.text, true, r.back))
                return true
            },
            record: true
        }
        list.push(paste ? copyAction : pasteAction)
        list.push({ id: "sn-edit", title: UiState.tr("Изменить сниппет", "Edit Snippet"), glyph: "󰏫", form: editForm(s), presets: [s.name, s.text, s.keyword || ""] })
        list.push({
            id: "sn-pin",
            title: s.pinned ? UiState.tr("Открепить", "Unpin Snippet") : UiState.tr("Закрепить", "Pin Snippet"),
            glyph: "󰐃",
            keepOpen: true,
            run: () => {
                root.snippets = root.snippets.map(x => x.id === s.id ? Object.assign({}, x, { pinned: x.pinned ? undefined : true }) : x)
                root.save()
                return false
            }
        })
        list.push({
            id: "sn-duplicate",
            title: UiState.tr("Дублировать", "Duplicate"),
            glyph: "󰆏",
            keepOpen: true,
            run: () => {
                const copy = Object.assign({}, s, { id: root.newId(), name: s.name + UiState.tr(" (копия)", " (copy)"), pinned: undefined })
                root.snippets = root.snippets.concat([copy])
                root.save()
                return false
            }
        })
        list.push({
            id: "sn-delete",
            title: UiState.tr("Удалить сниппет", "Delete Snippet"),
            glyph: "󰆴",
            confirm: true,
            keepOpen: true,
            run: () => {
                root.snippets = root.snippets.filter(x => x.id !== s.id)
                root.save()
                return false
            }
        })
        return list
    }

    function expandPath(path) {
        const p = String(path).trim()
        if (p === "~")
            return home
        if (p.indexOf("~/") === 0)
            return home + p.slice(1)
        return p
    }

    function validate(item, args) {
        if (item.kind === "create" || item.kind === "edit") {
            const name = String(args[0]).trim()
            const keyword = String(args[2]).trim()
            if (name.length === 0)
                return UiState.tr("Укажите название", "Enter a name")
            if (String(args[1]).length === 0)
                return UiState.tr("Укажите текст", "Enter the text")
            if (snippets.some(s => s.id !== item.snippetId && s.name.toLowerCase() === name.toLowerCase()))
                return UiState.tr("Сниппет с таким названием уже есть", "A snippet with this name already exists")
            if (/\s/.test(keyword))
                return UiState.tr("Ключевое слово без пробелов", "The keyword has no spaces")
            if (keyword.length > 0 && snippets.some(s => s.id !== item.snippetId && s.keyword && s.keyword.toLowerCase() === keyword.toLowerCase()))
                return UiState.tr("Такое ключевое слово уже занято", "This keyword is already taken")
            return ""
        }
        if (String(args[0]).trim().length === 0)
            return UiState.tr("Укажите путь к файлу", "Enter the path of a file")
        return ""
    }

    function say(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Project A", title, body])
    }

    function run(item) {
        if (item.type === "snippet") {
            const paste = LauncherRegistry.snippetPaste === "paste"
            rendered(item, item.args || [], r => putOnClipboard(r.text, paste, r.back))
            return true
        }
        const args = item.args || []
        if (item.kind === "create" || item.kind === "edit") {
            const entry = { name: String(args[0]).trim(), text: String(args[1]) }
            const keyword = String(args[2]).trim()
            if (keyword.length > 0)
                entry.keyword = keyword
            if (item.kind === "edit") {
                root.snippets = root.snippets.map(s => {
                    if (s.id !== item.snippetId)
                        return s
                    const merged = Object.assign({}, s, entry)
                    if (keyword.length === 0)
                        delete merged.keyword
                    return merged
                })
            } else {
                entry.id = newId()
                root.snippets = root.snippets.concat([entry])
            }
            save()
            return false
        }
        const path = expandPath(args[0])
        if (item.kind === "export") {
            exporter.pendingPath = path
            exporter.run([PaBin.path, "state-file", "write-new", path], JSON.stringify(exportable(), null, 2))
        } else {
            importer.pendingPath = path
            importer.run([PaBin.path, "state-file", "read", path])
        }
        return false
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            try {
                root.snippets = root.normalize(JSON.parse(String(output).trim()))
            } catch (e) {
                root.snippets = []
            }
            root.loaded = true
            root.build()
        }
    }

    ScriptRunner {
        id: writer

        property string queued: ""

        onFinished: {
            if (writer.queued.length > 0) {
                const text = writer.queued
                writer.queued = ""
                writer.run([PaBin.path, "state-file", "write", root.filePath], text)
            }
        }
    }

    ScriptRunner {
        id: exporter

        property string pendingPath: ""

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.say(UiState.tr("Сниппеты экспортированы", "Snippets exported"), exporter.pendingPath)
            else if (code === 3)
                root.say(UiState.tr("Экспорт не выполнен", "Export failed"), UiState.tr("Файл уже существует: ", "The file already exists: ") + exporter.pendingPath)
            else
                root.say(UiState.tr("Экспорт не выполнен", "Export failed"), exporter.pendingPath)
        }
    }

    ScriptRunner {
        id: importer

        property string pendingPath: ""

        onFinished: (code, output, errors) => {
            let incoming = null
            try {
                incoming = root.normalize(JSON.parse(String(output).trim()))
            } catch (e) {
                incoming = null
            }
            if (incoming === null) {
                root.say(UiState.tr("Импорт не выполнен", "Import failed"), UiState.tr("Не удалось прочитать JSON: ", "Cannot read JSON: ") + importer.pendingPath)
                return
            }
            const fresh = incoming.filter(n => !root.snippets.some(s => s.name.toLowerCase() === n.name.toLowerCase() && s.text === n.text))
            root.snippets = root.snippets.concat(fresh)
            root.save()
            root.say(UiState.tr("Сниппеты импортированы", "Snippets imported"), UiState.tr("Добавлено: ", "Added: ") + fresh.length + UiState.tr(", пропущено: ", ", skipped: ") + (incoming.length - fresh.length))
        }
    }
}
