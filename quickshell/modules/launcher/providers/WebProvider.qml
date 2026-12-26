pragma Singleton
import Quickshell
import QtQuick
import "../../"

Item {
    id: root

    readonly property string id: "web"

    readonly property var engines: [
        { id: "web-google", ru: "Google", en: "Google", url: "https://www.google.com/search?q=%s" },
        { id: "web-duckduckgo", ru: "DuckDuckGo", en: "DuckDuckGo", url: "https://duckduckgo.com/?q=%s" },
        { id: "web-bing", ru: "Bing", en: "Bing", url: "https://www.bing.com/search?q=%s" },
        { id: "web-wikipedia", ru: "Википедия", en: "Wikipedia", url: "https://wikipedia.org/w/index.php?search=%s" },
        { id: "web-youtube", ru: "YouTube", en: "YouTube", url: "https://www.youtube.com/results?search_query=%s" },
        { id: "web-github", ru: "GitHub", en: "GitHub", url: "https://github.com/search?q=%s" }
    ]

    property var candidates: []
    readonly property var fallbackChoices: engines.map(e => ({ id: e.id, title: UiState.tr(e.ru, e.en) }))

    signal changed()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Component.onCompleted: build()

    function build() {
        candidates = engines.map(e => ({
            id: e.id,
            provider: "web",
            type: "web",
            section: "web",
            title: UiState.tr("Поиск в " + e.ru, "Search " + e.en),
            subtitle: "",
            place: UiState.tr("Поиск в интернете", "Web search"),
            keywords: "search web internet find поиск интернет найти " + e.ru + " " + e.en,
            icon: "internet-web-browser",
            glyph: "󰖟",
            primaryLabel: UiState.tr("Искать", "Search"),
            arguments: [{ name: UiState.tr("запрос", "query"), type: "text", placeholder: UiState.tr("Что искать", "What to search for"), optional: false }],
            url: e.url
        }))
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function fallbackItems(query) {
        const text = String(query).trim()
        if (text.length === 0)
            return []
        return engines.map(e => ({
            id: "fallback:" + e.id,
            commandId: e.id,
            provider: "web",
            type: "web",
            section: "fallback",
            title: UiState.tr("Искать «" + text + "» в " + e.ru, "Search " + e.en + " for “" + text + "”"),
            subtitle: "",
            place: UiState.tr("Запасная команда", "Fallback command"),
            icon: "internet-web-browser",
            primaryLabel: UiState.tr("Искать", "Search"),
            transient: true,
            args: [text],
            url: e.url
        }))
    }

    function actions(item) {
        return []
    }

    function run(item) {
        const text = item.args && item.args.length > 0 ? String(item.args[0]).trim() : ""
        if (text.length === 0)
            return false
        Quickshell.execDetached(["xdg-open", item.url.replace("%s", encodeURIComponent(text))])
        return item.transient !== true
    }
}
