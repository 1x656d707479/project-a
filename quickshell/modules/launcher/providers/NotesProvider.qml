pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"

Item {
    id: root

    readonly property string id: "notes"
    readonly property int pageLimit: 100

    property var candidates: []

    signal changed()

    Component.onCompleted: build()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    function command(id, title, keywords, glyph, icon) {
        return {
            id: id,
            provider: "notes",
            type: "command",
            command: id,
            section: "notes",
            title: title,
            subtitle: "",
            place: UiState.tr("Заметки", "Notes"),
            keywords: keywords,
            icon: icon,
            glyph: glyph,
            primaryLabel: title
        }
    }

    function build() {
        const quick = command("notes-quick", UiState.tr("Быстрая заметка", "Quick Note"), "quick note capture new jot быстрая заметка записать", "󰎚", "document-new")
        quick.type = "form"
        quick.kind = "quick"
        quick.primaryLabel = UiState.tr("Сохранить", "Save")
        quick.arguments = [{ name: UiState.tr("Текст", "Text"), type: "text", placeholder: UiState.tr("Текст заметки", "Note text"), optional: false }]
        const page = command("notes-page", UiState.tr("Найти заметку", "Search Notes"), "search notes find list поиск заметок найти список", "󰈙", "accessories-text-editor")
        page.type = "page"
        page.primaryLabel = UiState.tr("Открыть список", "Open the List")
        candidates = [
            command("notes-new", UiState.tr("Новая заметка", "New Note"), "new note create window заметка новая создать", "󰐕", "document-new"),
            command("notes-open", UiState.tr("Открыть заметки", "Open Notes"), "notes open window markdown заметки открыть окно", "󰎞", "accessories-text-editor"),
            quick,
            page
        ]
        changed()
    }

    function stamp(ms) {
        if (!ms)
            return ""
        return Qt.formatDateTime(new Date(ms), "yyyy-MM-dd HH:mm")
    }

    function noteItem(n) {
        const lines = String(n.text).split("\n").filter(l => l.trim().length > 0)
        return {
            id: "note:" + n.id,
            provider: "notes",
            type: "note",
            section: "notes",
            noteId: n.id,
            title: NotesState.titleOf(n.text),
            subtitle: lines.length > 1 ? lines[1].trim().slice(0, 100) : "",
            place: stamp(n.updated),
            icon: "text-x-generic",
            glyph: "󰎚",
            transient: true,
            primaryLabel: UiState.tr("Открыть заметку", "Open Note")
        }
    }

    function pageItems(page, query) {
        const words = String(query).trim().toLowerCase().split(/\s+/).filter(w => w.length > 0)
        return NotesState.notes
            .filter(n => words.every(w => n.text.toLowerCase().indexOf(w) >= 0))
            .slice(0, pageLimit)
            .map(noteItem)
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        if (item.type !== "note")
            return []
        const note = NotesState.find(item.noteId)
        return [{
            id: "note-copy",
            title: UiState.tr("Скопировать текст", "Copy Text"),
            glyph: "󰆏",
            run: () => { Quickshell.execDetached(["wl-copy", "--", note ? note.text : ""]); return false }
        }, {
            id: "note-delete",
            title: UiState.tr("Удалить заметку", "Delete Note"),
            glyph: "󰆴",
            confirm: true,
            run: () => { NotesState.remove(item.noteId); return false }
        }]
    }

    function validate(item, args) {
        if (item.type === "form" && item.kind === "quick" && String(args[0] || "").trim().length === 0)
            return UiState.tr("Заметка пуста", "The note is empty")
        return ""
    }

    function run(item) {
        if (item.type === "note") {
            NotesState.show(item.noteId)
            return false
        }
        if (item.type === "form" && item.kind === "quick") {
            NotesState.create(String((item.args || [""])[0]))
            return false
        }
        switch (item.command) {
        case "notes-new": NotesState.showNew(); break
        case "notes-open": NotesState.show(NotesState.currentId.length > 0 ? NotesState.currentId : NotesState.create("")); break
        default: return false
        }
        return false
    }
}
