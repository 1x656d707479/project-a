pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../../settings"
import "../../system"

Item {
    id: root

    readonly property string id: "settings"

    property var candidates: []

    signal changed()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Connections {
        target: PrinterSettings

        function onCupsMissingChanged() {
            root.build()
        }
    }

    Connections {
        target: AppData

        function onSettingsIndexChanged() {
            root.build()
        }
    }

    Component.onCompleted: {
        AppData.load()
        build()
    }

    function pageTitle(page) {
        return UiState.tr(page.ru, page.en)
    }

    function build() {
        const list = []
        const pages = SettingsCatalog.allPages()
        const product = UiState.tr("Настройки Project A", "Project A Settings")
        const label = UiState.tr("Открыть настройки", "Open Settings")
        for (let i = 0; i < pages.length; ++i) {
            const p = pages[i]
            if (p.id === "printers" && PrinterSettings.cupsMissing)
                continue
            const sec = SettingsCatalog.sectionOf(p.id)
            list.push({
                id: "settings-page:" + p.id,
                provider: "settings",
                type: "setting",
                section: "settings",
                title: pageTitle(p),
                subtitle: "",
                place: product + (sec ? " › " + UiState.tr(sec.ru, sec.en) : ""),
                keywords: p.ru + " " + p.en + " " + (p.keywords || []).join(" "),
                icon: "preferences-system",
                glyph: p.icon,
                page: p.id,
                primaryLabel: label,
                boost: 20
            })
        }
        const all = AppData.settingsIndex
        const entries = all.filter(e => e.k === "r").concat(all.filter(e => e.k !== "r"))
        const seen = {}
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i]
            const key = "setting:" + e.p + ":" + e.en
            if (seen[key])
                continue
            seen[key] = true
            const page = SettingsCatalog.find(e.p)
            if (!page || (e.p === "printers" && PrinterSettings.cupsMissing))
                continue
            const where = pageTitle(page) + (e.sr ? " › " + UiState.tr(e.sr, e.se) : "")
            list.push({
                id: key,
                provider: "settings",
                type: "setting",
                section: "settings",
                title: UiState.tr(e.ru, e.en),
                subtitle: "",
                place: product + " › " + where,
                keywords: e.ru + " " + e.en + " " + page.ru + " " + page.en,
                icon: "preferences-system",
                glyph: page.icon,
                page: e.p,
                reveal: { ru: e.ru, en: e.en },
                primaryLabel: label,
                boost: -20
            })
        }
        candidates = list
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        return []
    }

    function run(item) {
        UiState.requestedSettingsPage = item.page
        UiState.settingsAppOpen = true
        if (item.reveal)
            UiState.revealSetting(item.reveal.ru, item.reveal.en)
        return true
    }
}
