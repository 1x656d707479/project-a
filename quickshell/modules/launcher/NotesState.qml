pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property string filePath: Quickshell.statePath("notes.json")
    readonly property int maxLength: 200000

    property var notes: []
    property bool loaded: false
    property bool windowOpen: false
    property string currentId: ""
    property string deleteAsk: ""

    signal changed()

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", filePath])

    function newId() {
        return "n" + Date.now().toString(36) + Math.floor(Math.random() * 1679616).toString(36)
    }

    function normalize(list) {
        const out = []
        if (!Array.isArray(list))
            return out
        list.forEach(n => {
            if (!n || typeof n.text !== "string")
                return
            out.push({
                id: typeof n.id === "string" && n.id.length > 0 ? n.id : newId(),
                text: n.text.slice(0, maxLength),
                updated: typeof n.updated === "number" ? n.updated : 0
            })
        })
        return out
    }

    function titleOf(text) {
        const lines = String(text).split("\n")
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].replace(/^[#>\-*\s]+/, "").trim()
            if (line.length > 0)
                return line.length > 80 ? line.slice(0, 80) + "…" : line
        }
        return UiState.tr("Пустая заметка", "Empty note")
    }

    function find(id) {
        return notes.find(n => n.id === id) || null
    }

    function save() {
        const text = JSON.stringify({ version: 1, notes: notes })
        if (writer.running)
            writer.queued = text
        else
            writer.run([PaBin.path, "state-file", "write", filePath], text)
        changed()
    }

    function create(text) {
        const note = { id: newId(), text: String(text || "").slice(0, maxLength), updated: Date.now() }
        notes = [note].concat(notes)
        save()
        return note.id
    }

    function update(id, text) {
        const at = notes.findIndex(n => n.id === id)
        if (at < 0 || notes[at].text === text)
            return
        const next = notes.slice()
        next[at] = { id: id, text: String(text).slice(0, maxLength), updated: Date.now() }
        notes = next
        save()
    }

    function remove(id) {
        notes = notes.filter(n => n.id !== id)
        if (currentId === id)
            currentId = notes.length > 0 ? notes[0].id : ""
        deleteAsk = ""
        save()
    }

    function show(id) {
        currentId = id
        deleteAsk = ""
        windowOpen = true
    }

    function showNew() {
        const empty = notes.find(n => n.text.trim().length === 0)
        show(empty ? empty.id : create(""))
    }

    function hide() {
        const note = find(currentId)
        if (note && note.text.trim().length === 0 && notes.length > 0)
            remove(currentId)
        windowOpen = false
        deleteAsk = ""
    }

    function step(delta) {
        if (notes.length === 0)
            return
        const at = notes.findIndex(n => n.id === currentId)
        currentId = notes[(Math.max(0, at) + delta + notes.length) % notes.length].id
        deleteAsk = ""
    }

    function askDelete() {
        if (currentId.length === 0)
            return
        if (deleteAsk === currentId)
            remove(currentId)
        else
            deleteAsk = currentId
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            let data = null
            try {
                data = JSON.parse(String(output).trim())
            } catch (e) {
                data = null
            }
            const fromDisk = data ? normalize(data.notes) : []
            const early = root.notes
            root.notes = early.concat(fromDisk.filter(n => !early.some(e => e.id === n.id)))
            if (root.currentId.length === 0 && root.notes.length > 0)
                root.currentId = root.notes[0].id
            root.loaded = true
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
                writer.run([PaBin.path, "state-file", "write", root.filePath], text)
            }
        }
    }
}
