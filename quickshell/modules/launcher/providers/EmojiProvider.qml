pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"

Item {
    id: root

    readonly property string id: "emoji"
    readonly property string recentPath: Quickshell.statePath("emoji-recent.json")
    readonly property int recentLimit: 24
    readonly property int pageLimit: 120
    readonly property var groupNames: ({
        smileys: ["Смайлы и эмоции", "Smileys & Emotion"],
        people: ["Люди и тело", "People & Body"],
        animals: ["Животные и природа", "Animals & Nature"],
        food: ["Еда и напитки", "Food & Drink"],
        travel: ["Путешествия и места", "Travel & Places"],
        activities: ["Занятия", "Activities"],
        objects: ["Предметы", "Objects"],
        symbols: ["Символы", "Symbols"],
        flags: ["Флаги", "Flags"]
    })

    property var recent: []
    property var candidates: []

    signal changed()

    Component.onCompleted: {
        AppData.load()
        reader.run([PaBin.path, "state-file", "read", recentPath])
        build()
    }

    Connections {
        target: AppData

        function onEmojiChanged() {
            root.changed()
        }
    }

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    function build() {
        candidates = [{
            id: "emoji-page",
            provider: "emoji",
            type: "page",
            section: "emoji",
            title: UiState.tr("Эмодзи и символы", "Emoji & Symbols"),
            subtitle: "",
            place: UiState.tr("Команда", "Command"),
            keywords: "emoji emoticon symbol smile эмодзи смайлик символ смайл",
            icon: "face-smile",
            glyph: "󰞅",
            primaryLabel: UiState.tr("Открыть эмодзи", "Open Emoji")
        }]
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function russian() {
        return String(UiState.language).indexOf("ru") === 0
    }

    function rowFor(entry, group) {
        const ru = russian()
        const own = ru ? (entry[3] || entry[2]) : entry[2]
        const other = ru ? entry[2] : entry[3]
        const names = groupNames[entry[1]]
        return {
            id: "emoji:" + entry[0],
            provider: "emoji",
            type: "emoji",
            section: "emoji",
            char: entry[0],
            emoji: entry[0],
            title: own,
            subtitle: "",
            place: (other && other !== own ? other + " · " : "") + (names ? UiState.tr(names[0], names[1]) : ""),
            group: group,
            transient: true,
            primaryLabel: LauncherRegistry.snippetPaste === "paste" ? UiState.tr("Вставить", "Paste") : UiState.tr("Скопировать", "Copy")
        }
    }

    function pageItems(page, query) {
        const needle = String(query).trim().toLowerCase()
        const data = AppData.emoji
        if (needle.length === 0) {
            const byChar = {}
            data.forEach(e => { byChar[e[0]] = e })
            const first = recent.filter(c => byChar[c] !== undefined).map(c => rowFor(byChar[c], "recent"))
            const rest = data.slice(0, pageLimit).filter(e => recent.indexOf(e[0]) < 0).map(e => rowFor(e, "all"))
            return first.concat(rest)
        }
        const words = needle.split(/\s+/)
        const hits = []
        for (let i = 0; i < data.length && hits.length < pageLimit; ++i) {
            const e = data[i]
            const text = (e[2] + " " + e[3] + " " + e[4]).toLowerCase()
            if (words.every(w => text.indexOf(w) >= 0) || e[0] === needle)
                hits.push(e)
        }
        const title = e => (russian() ? e[3] : e[2]).toLowerCase()
        hits.sort((a, b) => {
            const sa = title(a).indexOf(words[0]) === 0 ? 0 : 1
            const sb = title(b).indexOf(words[0]) === 0 ? 0 : 1
            return sa - sb
        })
        return hits.map(e => rowFor(e, ""))
    }

    function actions(item) {
        if (item.type !== "emoji")
            return []
        const pasting = LauncherRegistry.snippetPaste === "paste"
        return [{
            id: "emoji-alt",
            title: pasting ? UiState.tr("Скопировать в буфер", "Copy to Clipboard") : UiState.tr("Вставить в окно", "Paste to Active Window"),
            glyph: pasting ? "󰆏" : "󰆒",
            run: () => {
                root.put(item.char, !pasting)
                return false
            }
        }]
    }

    function put(char, paste) {
        Quickshell.execDetached(["wl-copy", "--", char])
        if (paste)
            Quickshell.execDetached([PaBin.path, "paste-active", "0"])
        const next = [char].concat(recent.filter(c => c !== char)).slice(0, recentLimit)
        recent = next
        writer.run([PaBin.path, "state-file", "write", recentPath, JSON.stringify(next)])
    }

    function run(item) {
        if (item.type === "emoji")
            put(item.char, LauncherRegistry.snippetPaste === "paste")
        return false
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            try {
                const list = JSON.parse(String(output).trim())
                root.recent = Array.isArray(list) ? list.filter(c => typeof c === "string").slice(0, root.recentLimit) : []
            } catch (e) {
                root.recent = []
            }
        }
    }

    ScriptRunner {
        id: writer
    }
}
