pragma Singleton
import Quickshell
import QtQuick
import "LocaleStore.qml"
import "AppSettings.qml"

Item {
    PersistentProperties {
        id: persist
        reloadableId: "quickshellUiSettings"
        property string savedLanguage: ""
        property bool diskLoaded: false
    }

    readonly property var languagePattern: /^[A-Za-z]{2,3}([_-][A-Za-z0-9]{1,8})?$/

    readonly property string systemLanguage: String(Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || "").toLowerCase().indexOf("ru") === 0 ? "ru" : "en"

    property string language: systemLanguage
    property int languageRevision: 0

    onLanguageChanged: {
        if (!languagePattern.test(language)) {
            language = systemLanguage
            return
        }
        persist.savedLanguage = language
        languageRevision++
        if (AppSettings.loaded)
            AppSettings.set("language", language)
    }

    function restoreFromDisk() {
        if (!AppSettings.loaded || persist.diskLoaded)
            return
        persist.diskLoaded = true
        const code = AppSettings.get("language", "")
        if (typeof code === "string" && languagePattern.test(code))
            language = code
        else
            AppSettings.set("language", language)
    }

    Component.onCompleted: {
        if (languagePattern.test(persist.savedLanguage))
            language = persist.savedLanguage
        restoreFromDisk()
    }

    Connections {
        target: AppSettings

        function onLoadedChanged() {
            restoreFromDisk()
        }
    }

    function tr(ru, en) {
        const revision = languageRevision
        const table = LocaleStore.revision
        if (language === "ru")
            return ru
        if (language === "en")
            return en
        return LocaleStore.lookup(language, en)
    }

    Connections {
        target: LocaleStore

        function onRevisionChanged() {
            if (LocaleStore.loaded && language !== "ru" && language !== "en" && LocaleStore.tables[language] === undefined)
                language = "en"
        }
    }

    property bool volumePanelOpen: false
    property bool microphonePopupOpen: false
    property bool brightnessPanelOpen: false
    property bool bluetoothPopupOpen: false
    property bool wifiPopupOpen: false
    property bool launcherOpen: false
    property bool settingsOpen: false
    property bool settingsAppOpen: false
    property var settingsRevealTarget: null
    property int settingsRevealSerial: 0

    function revealSetting(ru, en) {
        settingsRevealTarget = { ru: ru, en: en }
        settingsRevealSerial += 1
    }

    property bool filesAppOpen: false
    property var filesExtra: []
    property int filesExtraSeq: 0
    property string requestedSettingsPage: ""
    property bool powerProfileOpen: false
    property bool layoutPopupOpen: false
    property bool timePopupOpen: false
    property bool calendarPopupOpen: false
    property bool mediaPopupOpen: false
    property bool clipboardPopupOpen: false
    property bool notificationsOpen: false
    property bool privacyOpen: false
    property bool trayMenuOpen: false
    property bool screenshotMenuOpen: false
    property bool powerMenuOpen: false
    property string powerProfile: "balanced"
    property string selectedWifiSsid: ""

    property var popupHeights: ({})
    property int rightPopupHeight: 0

    function reportPopupHeight(key, height) {
        const next = Object.assign({}, popupHeights)
        if (height > 0)
            next[String(key)] = height
        else
            delete next[String(key)]
        popupHeights = next
        rightPopupHeight = Object.values(next).reduce((top, h) => Math.max(top, h), 0)
    }

    readonly property bool anyPopupOpen:
        settingsOpen || volumePanelOpen || microphonePopupOpen ||
        brightnessPanelOpen || bluetoothPopupOpen || wifiPopupOpen ||
        powerProfileOpen || timePopupOpen || calendarPopupOpen || mediaPopupOpen ||
        clipboardPopupOpen || notificationsOpen || privacyOpen || layoutPopupOpen || trayMenuOpen || screenshotMenuOpen || powerMenuOpen

    function openFilesWindow(path) {
        filesExtraSeq += 1
        filesExtra = filesExtra.concat([{ id: "files-" + filesExtraSeq, path: String(path || "") }])
    }

    function openPath(path) {
        const target = String(path || "")
        if (target.length > 0 && target.charAt(0) !== "-")
            Quickshell.execDetached(["xdg-open", target])
    }

    function closeFilesWindow(id) {
        filesExtra = filesExtra.filter(w => w.id !== id)
    }

    function closePopups() {
        settingsOpen = false
        volumePanelOpen = false
        microphonePopupOpen = false
        brightnessPanelOpen = false
        bluetoothPopupOpen = false
        wifiPopupOpen = false
        powerProfileOpen = false
        timePopupOpen = false
        calendarPopupOpen = false
        mediaPopupOpen = false
        clipboardPopupOpen = false
        notificationsOpen = false
        privacyOpen = false
        layoutPopupOpen = false
        trayMenuOpen = false
        screenshotMenuOpen = false
        powerMenuOpen = false
        selectedWifiSsid = ""
    }
}
