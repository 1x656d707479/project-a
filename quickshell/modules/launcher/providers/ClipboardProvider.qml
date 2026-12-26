pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"

Item {
    id: root

    readonly property string id: "clipboard"
    readonly property int pageLimit: 200
    readonly property var kinds: ["all", "text", "link", "email", "color", "image"]
    readonly property var periodMinutes: [5, 15, 30, 60, 1440, 0]
    readonly property var retentionMs: ({ day: 86400000, week: 604800000, month: 2592000000, quarter: 7776000000 })

    property string filter: "all"
    property var queue: []
    property var candidates: []
    property var classes: ({})
    property bool classifying: false

    signal changed()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Connections {
        target: ClipboardState

        function onEntriesChanged() {
            root.classify()
            root.changed()
        }

        function onReadyChanged() {
            root.classify()
            root.applyRetention()
        }
    }

    Connections {
        target: LauncherRegistry

        function onChanged() {
            root.applyRetention()
            root.build()
        }
    }

    Timer {
        interval: 3600000
        running: true
        repeat: true
        onTriggered: root.applyRetention()
    }

    Component.onCompleted: {
        build()
        classify()
        applyRetention()
    }

    function applyRetention() {
        const span = retentionMs[LauncherRegistry.clipboardRetention]
        if (span === undefined || !ClipboardState.ready)
            return
        const cutoff = Date.now() - span
        ClipboardState.entries.filter(e => !e.pinned && e.createdAt < cutoff).forEach(e => ClipboardState.removeEntry(e.id))
    }

    function kindOf(entry) {
        if (entry.type === "image")
            return "image"
        const known = classes[entry.id]
        return known ? known.kind : "text"
    }

    function classify() {
        if (classifying)
            return
        const fresh = ClipboardState.entries.filter(e => e && e.type !== "image" && classes[e.id] === undefined)
        if (fresh.length === 0)
            return
        classifying = true
        PaWorker.call("input-classify", [fresh.map(e => String(e.text).slice(0, 4000))], reply => {
            const next = Object.assign({}, root.classes)
            fresh.forEach((e, i) => { next[e.id] = reply && reply[i] ? reply[i] : { kind: "text" } })
            root.classes = next
            root.classifying = false
            root.changed()
            root.classify()
        })
    }

    function kindLabel(kind) {
        switch (kind) {
        case "text": return UiState.tr("Текст", "Text")
        case "link": return UiState.tr("Ссылки", "Links")
        case "email": return UiState.tr("Почта", "Emails")
        case "color": return UiState.tr("Цвета", "Colors")
        case "image": return UiState.tr("Изображения", "Images")
        default: return UiState.tr("Всё", "All")
        }
    }

    function age(ms) {
        const minutes = Math.floor((Date.now() - ms) / 60000)
        if (minutes < 1)
            return UiState.tr("сейчас", "now")
        if (minutes < 60)
            return minutes + UiState.tr(" мин", " min")
        if (minutes < 1440)
            return Math.floor(minutes / 60) + UiState.tr(" ч", " h")
        return Math.floor(minutes / 1440) + UiState.tr(" д", " d")
    }

    function firstLine(text) {
        const line = String(text).split("\n").map(l => l.trim()).find(l => l.length > 0) || ""
        return line.length > 90 ? line.slice(0, 90) + "…" : line
    }

    function entryItem(e) {
        const kind = kindOf(e)
        const isImage = kind === "image"
        const lines = isImage ? 1 : String(e.text).split("\n").length
        const glyphs = { text: "󰦨", link: "󰌷", email: "󰇮", color: "󰏘", image: "󰋩" }
        const item = {
            id: "clip:" + e.id,
            provider: "clipboard",
            type: "clip",
            section: "clipboard",
            clipId: e.id,
            kind: kind,
            title: isImage ? UiState.tr("Изображение", "Image") + (e.size > 0 ? " · " + ClipboardState.formatSize(e.size) : "") : firstLine(e.text),
            subtitle: "",
            place: age(e.createdAt) + " · " + kindLabel(kind) + (lines > 1 ? " · " + lines + UiState.tr(" строк", " lines") : ""),
            icon: isImage ? "image-x-generic" : "edit-paste",
            glyph: glyphs[kind],
            group: e.pinned ? "pinned" : "history",
            transient: true,
            pinned: !!e.pinned,
            primaryLabel: LauncherRegistry.snippetPaste === "paste" ? UiState.tr("Вставить", "Paste") : UiState.tr("Скопировать", "Copy")
        }
        if (kind === "color" && classes[e.id] && classes[e.id].hex)
            item.color = classes[e.id].hex
        return item
    }

    function present(kind) {
        return kind === "all" || ClipboardState.entries.some(e => e && kindOf(e) === kind)
    }

    function nextFilter() {
        for (let step = 1; step <= kinds.length; ++step) {
            const kind = kinds[(kinds.indexOf(filter) + step) % kinds.length]
            if (present(kind))
                return kind
        }
        return "all"
    }

    function pageItems(page, query) {
        const needle = String(query).trim().toLowerCase()
        if (!present(filter))
            filter = "all"
        const matches = ClipboardState.entries.filter(e => {
            if (!e)
                return false
            if (filter !== "all" && kindOf(e) !== filter)
                return false
            return needle.length === 0 || (e.type !== "image" && e.text.toLowerCase().indexOf(needle) >= 0)
        })
        const pinned = matches.filter(e => e.pinned)
        const rest = matches.filter(e => !e.pinned)
        return pinned.concat(rest).slice(0, pageLimit).map(entryItem)
    }

    function pageItem() {
        const label = filter === "all" ? "" : " · " + kindLabel(filter)
        return {
            id: "clipboard-history",
            provider: "clipboard",
            type: "page",
            section: "clipboard",
            title: UiState.tr("История буфера обмена", "Clipboard History") + label,
            subtitle: "",
            place: UiState.tr("Команда", "Command"),
            keywords: "clipboard history paste copy buffer буфер обмена история вставить копировать",
            icon: "edit-paste",
            glyph: "󰅌",
            primaryLabel: UiState.tr("Открыть историю", "Open History")
        }
    }

    function nextItem() {
        return {
            id: "clipboard-next",
            provider: "clipboard",
            type: "command",
            section: "clipboard",
            title: UiState.tr("Вставить следующее из очереди", "Paste Next in Sequence") + " (" + queue.length + ")",
            subtitle: "",
            place: UiState.tr("Последовательная вставка", "Paste Sequentially"),
            keywords: "clipboard sequence paste next очередь последовательная вставка следующее",
            icon: "edit-paste",
            glyph: "󰆒",
            boost: 200,
            primaryLabel: UiState.tr("Вставить", "Paste")
        }
    }

    function build() {
        const list = [pageItem()]
        if (queue.length > 0)
            list.push(nextItem())
        candidates = list
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function findEntry(id) {
        return ClipboardState.entries.find(e => e.id === id) || null
    }

    function copyEntry(entry) {
        if (entry.type === "image")
            ClipboardState.copyEntry(entry)
        else
            Quickshell.execDetached([PaBin.path, "copy-text", String(entry.text)])
    }

    function paste(entry) {
        copyEntry(entry)
        if (LauncherRegistry.snippetPaste === "paste")
            Quickshell.execDetached([PaBin.path, "paste-active", "0"])
    }

    function say(title, body) {
        Quickshell.execDetached(["notify-send", "-a", "Project A", title, body])
    }

    function periodLabels() {
        return [
            UiState.tr("Последние 5 минут", "Last 5 minutes"),
            UiState.tr("Последние 15 минут", "Last 15 minutes"),
            UiState.tr("Последние 30 минут", "Last 30 minutes"),
            UiState.tr("Последний час", "Last hour"),
            UiState.tr("Последние 24 часа", "Last 24 hours"),
            UiState.tr("Всё, кроме закреплённого", "Everything except pinned")
        ]
    }

    function deleteForm() {
        return {
            id: "clipboard-delete-recent",
            provider: "clipboard",
            type: "form",
            kind: "delete-recent",
            title: UiState.tr("Удалить недавнее из истории", "Delete Recent History"),
            primaryLabel: UiState.tr("Удалить", "Delete"),
            arguments: [{ name: UiState.tr("Период", "Period"), type: "dropdown", options: periodLabels(), placeholder: UiState.tr("Период", "Period"), optional: false }]
        }
    }

    function cycleFilter() {
        filter = nextFilter()
        build()
    }

    function actions(item) {
        if (item.type !== "clip")
            return []
        const e = findEntry(item.clipId)
        if (!e)
            return []
        const list = []
        const pasting = LauncherRegistry.snippetPaste === "paste"
        list.push({
            id: "cb-alt",
            title: pasting ? UiState.tr("Скопировать в буфер", "Copy to Clipboard") : UiState.tr("Вставить в окно", "Paste to Active Window"),
            glyph: pasting ? "󰆏" : "󰆒",
            run: () => {
                if (pasting)
                    root.copyEntry(e)
                else
                    root.paste(e)
                return false
            }
        })
        list.push({
            id: "cb-pin",
            title: e.pinned ? UiState.tr("Открепить", "Unpin") : UiState.tr("Закрепить", "Pin"),
            glyph: "󰐃",
            keepOpen: true,
            run: () => { ClipboardState.togglePinned(e.id); return false }
        })
        if (e.type === "image") {
            list.push({ id: "cb-ocr", title: UiState.tr("Скопировать текст с изображения", "Copy Text from Image"), glyph: "󰊄", run: () => { ocr.start([PaBin.path, "clipboard", "ocr", e.image], UiState.tr("Текст с изображения", "Text from the image")); return false } })
            list.push({ id: "cb-qr", title: UiState.tr("Скопировать текст из QR-кода", "Copy Text from QR Code"), glyph: "󰐲", run: () => { ocr.start(["zbarimg", "--quiet", "--raw", e.image], UiState.tr("Текст из QR-кода", "Text from the QR code")); return false } })
        } else {
            list.push({ id: "cb-snippet", title: UiState.tr("Сохранить как сниппет", "Save as Snippet"), glyph: "󰆒", form: SnippetsProvider.createItem(), presets: ["", e.text, ""] })
        }
        list.push({
            id: "cb-sequence",
            title: UiState.tr("Вставлять по очереди отсюда", "Paste Sequentially from Here"),
            glyph: "󰒺",
            run: () => {
                const index = ClipboardState.entries.findIndex(x => x.id === e.id)
                const snapshot = ClipboardState.entries.slice(0, index + 1).reverse().map(x => ({ type: x.type, text: x.text, image: x.image }))
                root.queue = snapshot.slice(1)
                root.paste(snapshot[0])
                root.build()
                return false
            }
        })
        list.push({
            id: "cb-filter",
            title: UiState.tr("Тип: ", "Type: ") + kindLabel(filter) + " → " + kindLabel(nextFilter()),
            glyph: "󰈲",
            keepOpen: true,
            run: () => { root.cycleFilter(); return false }
        })
        list.push({
            id: "cb-delete",
            title: UiState.tr("Удалить запись", "Delete Entry"),
            glyph: "󰆴",
            confirm: true,
            keepOpen: true,
            run: () => { ClipboardState.removeEntry(e.id); return false }
        })
        list.push({ id: "cb-recent", title: UiState.tr("Удалить недавнее…", "Delete Recent…"), glyph: "󰃢", form: deleteForm() })
        return list
    }

    function run(item) {
        if (item.type === "clip") {
            const e = findEntry(item.clipId)
            if (e)
                paste(e)
            return false
        }
        if (item.type === "command") {
            if (queue.length > 0) {
                const next = queue[0]
                queue = queue.slice(1)
                paste(next)
                build()
            }
            return false
        }
        if (item.kind === "delete-recent") {
            const at = periodLabels().indexOf(String((item.args || [])[0]))
            const minutes = at >= 0 ? periodMinutes[at] : 5
            const cutoff = Date.now() - minutes * 60000
            ClipboardState.entries.filter(e => !e.pinned && (minutes === 0 || e.createdAt >= cutoff)).forEach(e => ClipboardState.removeEntry(e.id))
        }
        return false
    }

    ScriptRunner {
        id: ocr

        property string label: ""

        function start(argv, name) {
            ocr.label = name
            ocr.run(argv)
        }

        onFinished: (code, output, errors) => {
            const text = String(output).trim()
            if (code === 0 && text.length > 0) {
                Quickshell.execDetached([PaBin.path, "copy-text", text])
                root.say(ocr.label, UiState.tr("Скопировано", "Copied"))
            } else {
                root.say(ocr.label, UiState.tr("Текст не найден", "No text found"))
            }
        }
    }
}
