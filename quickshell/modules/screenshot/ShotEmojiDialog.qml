import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitDialog {
    id: dlg

    readonly property var ed: ShotEditorState
    readonly property int limit: 40
    property string query: ""
    readonly property var found: open ? matches(query) : []

    function matches(text) {
        const needle = String(text).trim().toLowerCase()
        const list = AppData.emoji
        const out = []
        for (let i = 0; i < list.length && out.length < limit; ++i) {
            const e = list[i]
            if (needle.length === 0 || String(e[2] + " " + e[3] + " " + e[4]).toLowerCase().indexOf(needle) >= 0)
                out.push(e[0])
        }
        return out
    }

    function begin() {
        AppData.load()
        query = ""
        search.text = ""
        open = true
        search.focusInput()
    }

    function choose(value) {
        ed.placeEmoji(value)
        open = false
    }

    title: UiState.tr("Эмодзи", "Emoji")
    acceptLabel: UiState.tr("Первый из списка", "First match")
    onAccepted: {
        if (found.length > 0)
            ed.placeEmoji(found[0])
        else
            ed.pendingSpot = null
    }
    onRejected: ed.pendingSpot = null

    KitField {
        id: search

        objectName: "shotEmojiSearch"
        Layout.fillWidth: true
        placeholder: UiState.tr("Поиск", "Search")
        onEdited: (text) => dlg.query = text
        onAccepted: dlg.accept()
    }

    Flow {
        Layout.fillWidth: true
        spacing: 4

        Repeater {
            model: dlg.found

            KitIconButton {
                required property string modelData

                objectName: "shotEmojiCell"
                width: 36
                height: 36
                glyph: modelData
                name: modelData
                onClicked: dlg.choose(modelData)
            }
        }
    }
}
