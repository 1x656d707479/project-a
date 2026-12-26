pragma Singleton
import Quickshell
import QtQuick
import "../../"

Item {
    id: root

    readonly property string id: "calc"
    readonly property var candidates: []

    property string asked: ""
    property string answeredFor: ""
    property var answer: null

    signal changed()

    function dynamicItems(query) {
        const text = String(query)
        const key = UiState.language + "\u0001" + text
        if (key !== asked) {
            asked = key
            answer = null
            answeredFor = ""
            PaWorker.call("calc", [text, { now: Date.now(), lang: UiState.language, decimal: UiState.language === "ru" ? "," : "." }], reply => {
                if (root.asked !== key)
                    return
                root.answer = reply
                root.answeredFor = key
                if (reply)
                    root.changed()
            })
        }
        const result = answeredFor === key ? answer : null
        if (!result)
            return []
        return [{
            id: "calc",
            provider: "calc",
            type: "calc",
            section: "calc",
            title: "= " + result.value,
            subtitle: String(query).trim(),
            value: result.value,
            plain: result.plain,
            question: result.question,
            calcKind: result.kind,
            transient: true,
            primaryLabel: UiState.tr("Копировать результат", "Copy Result"),
            icon: "accessories-calculator",
            score: 1000000
        }]
    }

    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", text])
        return false
    }

    function actions(item) {
        return [
            { id: "copy-plain", title: UiState.tr("Копировать без форматирования", "Copy Without Formatting"), glyph: "󰆏", run: () => root.copy(item.plain) },
            { id: "copy-qa", title: UiState.tr("Копировать вопрос и ответ", "Copy Question and Answer"), glyph: "󰆏", run: () => root.copy(item.question + " = " + item.value) }
        ]
    }

    function run(item) {
        return root.copy(item.value)
    }
}
