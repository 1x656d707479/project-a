pragma Singleton
import Quickshell
import QtQuick
import "../../"

Item {
    id: root

    readonly property string id: "quicklinks"
    readonly property string filePath: Quickshell.statePath("quicklinks.json")
    readonly property string home: Quickshell.env("HOME") || ""

    property var links: []
    property var candidates: []
    property var specs: ({})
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
        return "q" + Date.now().toString(36) + Math.floor(Math.random() * 1679616).toString(36)
    }

    function normalize(list) {
        const out = []
        if (!Array.isArray(list))
            return out
        list.forEach(e => {
            if (!e || typeof e.name !== "string" || typeof e.link !== "string")
                return
            const name = e.name.trim()
            const link = e.link.trim()
            if (name.length === 0 || link.length === 0)
                return
            const entry = { id: typeof e.id === "string" && e.id.length > 0 ? e.id : newId(), name: name, link: link }
            if (typeof e.iconName === "string" && e.iconName.length > 0)
                entry.iconName = e.iconName
            if (typeof e.openWith === "string" && e.openWith.length > 0)
                entry.openWith = e.openWith
            out.push(entry)
        })
        return out
    }

    function save() {
        const text = JSON.stringify(links, null, 2)
        if (writer.running)
            writer.queued = text
        else
            writer.run([PaBin.path, "state-file", "write", filePath], text)
        build()
    }

    function exportable() {
        return links.map(l => {
            const e = { name: l.name, link: l.link }
            if (l.iconName)
                e.iconName = l.iconName
            if (l.openWith)
                e.openWith = l.openWith
            return e
        })
    }

    function formArguments(presets) {
        return [
            { name: UiState.tr("Название", "Name"), type: "text", placeholder: UiState.tr("Название ссылки", "Quicklink name"), optional: false },
            { name: UiState.tr("Ссылка", "Link"), type: "text", placeholder: UiState.tr("Адрес, путь или команда; {argument} подставляет текст", "Address or path; {argument} inserts text"), optional: false },
            { name: UiState.tr("Открыть в", "Open with"), type: "text", placeholder: UiState.tr("Приложение (пусто — по умолчанию)", "Application (empty for the default)"), optional: true }
        ]
    }

    function createItem() {
        return {
            id: "quicklinks-create",
            provider: "quicklinks",
            type: "form",
            kind: "create",
            section: "quicklinks",
            title: UiState.tr("Создать быструю ссылку", "Create Quicklink"),
            subtitle: "",
            place: UiState.tr("Быстрые ссылки", "Quicklinks"),
            keywords: "quicklink bookmark link new add быстрая ссылка закладка создать добавить",
            icon: "list-add",
            glyph: "󰐕",
            primaryLabel: UiState.tr("Создать", "Create"),
            arguments: formArguments()
        }
    }

    function ioItem(kind) {
        const exporting = kind === "export"
        return {
            id: "quicklinks-" + kind,
            provider: "quicklinks",
            type: "form",
            kind: kind,
            section: "quicklinks",
            title: exporting ? UiState.tr("Экспортировать быстрые ссылки", "Export Quicklinks") : UiState.tr("Импортировать быстрые ссылки", "Import Quicklinks"),
            subtitle: "",
            place: UiState.tr("Быстрые ссылки, файл JSON", "Quicklinks, JSON file"),
            keywords: "quicklink json import export быстрые ссылки импорт экспорт",
            icon: exporting ? "document-save" : "document-open",
            glyph: exporting ? "󰈝" : "󰈖",
            primaryLabel: exporting ? UiState.tr("Экспортировать", "Export") : UiState.tr("Импортировать", "Import"),
            arguments: [{ name: UiState.tr("Файл", "File"), type: "text", placeholder: UiState.tr("Путь к файлу JSON (Tab — дополнить)", "Path to a JSON file (Tab completes)"), optional: false, completion: "path" }],
            defaults: exporting ? [home + "/quicklinks.json"] : [home + "/"]
        }
    }

    function specFor(template) {
        return specs[template] || []
    }

    function askSpecs() {
        if (specsAsked)
            return
        const missing = links.map(l => l.link).filter((t, i, all) => specs[t] === undefined && all.indexOf(t) === i)
        if (missing.length === 0)
            return
        specsAsked = true
        PaWorker.call("placeholders-arguments", [missing], reply => {
            const next = Object.assign({}, root.specs)
            missing.forEach((t, i) => { next[t] = reply && reply[i] ? reply[i] : [] })
            root.specs = next
            root.specsAsked = false
            root.build()
        })
    }

    function linkItem(l) {
        const spec = specFor(l.link)
        const isPath = l.link.indexOf("/") === 0 || l.link.indexOf("~/") === 0
        const item = {
            id: "quicklink:" + l.id,
            provider: "quicklinks",
            type: "quicklink",
            section: "quicklinks",
            linkId: l.id,
            title: l.name,
            subtitle: "",
            place: l.link,
            keywords: l.link + " quicklink быстрая ссылка",
            icon: l.iconName || (isPath ? "folder" : "internet-web-browser"),
            glyph: "󰌷",
            primaryLabel: spec.length > 0 ? UiState.tr("Открыть с аргументами", "Open with Arguments") : UiState.tr("Открыть ссылку", "Open Quicklink"),
            template: l.link,
            openWith: l.openWith || "",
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
        const list = [createItem(), ioItem("import"), ioItem("export")]
        links.forEach(l => list.push(linkItem(l)))
        candidates = list
        askSpecs()
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function findLink(id) {
        return links.find(l => l.id === id) || null
    }

    function openWithForm(l) {
        const spec = specFor(l.link)
        return {
            id: "quicklinks-open-with:" + l.id,
            provider: "quicklinks",
            type: "form",
            kind: "open-with",
            linkId: l.id,
            template: l.link,
            argSpec: spec,
            title: UiState.tr("Открыть в…", "Open With…"),
            primaryLabel: UiState.tr("Открыть", "Open"),
            arguments: [{ name: UiState.tr("Приложение", "Application"), type: "text", placeholder: UiState.tr("Название приложения", "Application name"), optional: false }].concat(spec.map(a => ({
                key: a.key,
                name: a.name,
                type: a.type,
                options: a.options,
                placeholder: a.placeholder,
                optional: a.optional
            })))
        }
    }

    function editForm(l) {
        return {
            id: "quicklinks-edit:" + l.id,
            provider: "quicklinks",
            type: "form",
            kind: "edit",
            linkId: l.id,
            title: UiState.tr("Изменить быструю ссылку", "Edit Quicklink"),
            arguments: formArguments()
        }
    }

    function actions(item) {
        if (item.type !== "quicklink")
            return []
        const l = findLink(item.linkId)
        if (!l)
            return []
        return [
            { id: "ql-open-with", title: UiState.tr("Открыть в…", "Open With…"), glyph: "󰏌", form: openWithForm(l), presets: [""].concat(specFor(l.link).map(a => a.defaultValue)) },
            { id: "ql-edit", title: UiState.tr("Изменить быструю ссылку", "Edit Quicklink"), glyph: "󰏫", form: editForm(l), presets: [l.name, l.link, l.openWith || ""] },
            {
                id: "ql-duplicate",
                title: UiState.tr("Дублировать", "Duplicate"),
                glyph: "󰆏",
                keepOpen: true,
                run: () => {
                    const copy = Object.assign({}, l, { id: root.newId(), name: l.name + UiState.tr(" (копия)", " (copy)") })
                    root.links = root.links.concat([copy])
                    root.save()
                    return false
                }
            },
            {
                id: "ql-delete",
                title: UiState.tr("Удалить быструю ссылку", "Delete Quicklink"),
                glyph: "󰆴",
                confirm: true,
                keepOpen: true,
                run: () => {
                    root.links = root.links.filter(x => x.id !== l.id)
                    root.save()
                    return false
                }
            }
        ]
    }

    function resolveApp(name) {
        const wanted = String(name).trim().toLowerCase()
        if (wanted.length === 0)
            return null
        const apps = AppsProvider.candidates
        return apps.find(a => a.title.toLowerCase() === wanted || a.id.toLowerCase() === wanted || a.id.replace(/\.desktop$/, "").toLowerCase() === wanted) || null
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
        if (item.kind === "open-with")
            return resolveApp(args[0]) === null ? UiState.tr("Приложение не найдено", "Application not found") : ""
        if (item.kind === "create" || item.kind === "edit") {
            const name = String(args[0]).trim()
            const link = String(args[1]).trim()
            if (name.length === 0)
                return UiState.tr("Укажите название", "Enter a name")
            if (link.length === 0)
                return UiState.tr("Укажите ссылку", "Enter a link")
            if (links.some(l => l.id !== item.linkId && l.name.toLowerCase() === name.toLowerCase()))
                return UiState.tr("Быстрая ссылка с таким названием уже есть", "A quicklink with this name already exists")
            if (String(args[2]).trim().length > 0 && resolveApp(args[2]) === null)
                return UiState.tr("Приложение не найдено", "Application not found")
            return ""
        }
        if (String(args[0]).trim().length === 0)
            return UiState.tr("Укажите путь к файлу", "Enter the path of a file")
        return ""
    }

    function say(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Project A", title, body])
    }

    function openTarget(item, args) {
        const values = {}
        ;(item.argSpec || []).forEach((a, i) => { values[a.key] = args[i] !== undefined ? args[i] : "" })
        const context = { args: values, clipboard: ClipboardState.entries.filter(e => e.type === "text").map(e => e.text), now: Date.now(), encode: true }
        PaWorker.call("placeholders-render", [item.template, context], rendered => {
            if (typeof rendered !== "string")
                return
            let target = root.expandPath(rendered)
            if (!/^[a-z][a-z0-9+.-]*:/i.test(target) && target.indexOf("/") !== 0)
                target = "https://" + target
            const app = root.resolveApp(item.openWith)
            if (app && app.id.length > 0)
                Quickshell.execDetached(["gtk-launch", app.id.replace(/\.desktop$/, ""), target])
            else
                Quickshell.execDetached(["xdg-open", target])
        })
    }

    function run(item) {
        if (item.type === "quicklink") {
            openTarget(item, item.args || [])
            return true
        }
        const args = item.args || []
        if (item.kind === "open-with") {
            const app = resolveApp(args[0])
            openTarget({ template: item.template, argSpec: item.argSpec, openWith: app ? app.title : "" }, args.slice(1))
            return true
        }
        if (item.kind === "create" || item.kind === "edit") {
            const entry = { name: String(args[0]).trim(), link: String(args[1]).trim() }
            const app = resolveApp(args[2])
            if (app)
                entry.openWith = app.title
            if (item.kind === "edit") {
                root.links = root.links.map(l => {
                    if (l.id !== item.linkId)
                        return l
                    const merged = Object.assign({}, l, entry)
                    if (!app)
                        delete merged.openWith
                    return merged
                })
            } else {
                entry.id = newId()
                root.links = root.links.concat([entry])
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
                root.links = root.normalize(JSON.parse(String(output).trim()))
            } catch (e) {
                root.links = []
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
                root.say(UiState.tr("Быстрые ссылки экспортированы", "Quicklinks exported"), exporter.pendingPath)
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
            const fresh = incoming.filter(n => !root.links.some(l => l.name.toLowerCase() === n.name.toLowerCase() && l.link === n.link))
            root.links = root.links.concat(fresh)
            root.save()
            root.say(UiState.tr("Быстрые ссылки импортированы", "Quicklinks imported"), UiState.tr("Добавлено: ", "Added: ") + fresh.length + UiState.tr(", пропущено: ", ", skipped: ") + (incoming.length - fresh.length))
        }
    }
}
