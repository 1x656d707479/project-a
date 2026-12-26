import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../files"
import "../system"
import "SettingsCatalog.qml"

FloatingWindow {
    id: window

    visible: UiState.settingsAppOpen
    title: UiState.tr("Настройки Project A", "Project A Settings")
    color: "transparent"

    implicitWidth: 1120
    implicitHeight: 720
    minimumSize: Qt.size(920, 600)

    property string page: "general"
    property string searchText: ""
    property var pageHistory: ["general"]
    property int historyIndex: 0
    readonly property bool canGoBack: historyIndex > 0
    readonly property bool canGoForward: historyIndex < pageHistory.length - 1
    property var lastInSection: ({})
    readonly property var currentSection: SettingsCatalog.sectionOf(page)
    readonly property var sectionPages: SettingsCatalog.sectionPages(currentSection)
    readonly property var searchResults: SettingsCatalog.results(searchText)
    property string appearanceTab: ""
    property var pendingLeave: null
    readonly property var pageComponents: ({
        appearance: appearancePage,
        general: homePage,
        about: aboutPage,
        files: filesPage,
        datetime: dateTimePage,
        language: Qt.createComponent("LanguagePage.qml"),
        input: inputPage,
        screen: screenPage,
        sound: soundPage,
        accessibility: accessibilityPage,
        bluetooth: bluetoothPage,
        disks: disksPage,
        printers: printersPage,
        network: networkPage,
        defaults: defaultsPage,
        capture: capturePage,
        notifications: notificationsPage,
        launcher: launcherPage,
        bar: barPage,
        popups: popupsPage,
        windows: windowsPage
    })
    property string statusText: ""

    property string systemKernel: "—"
    property string systemDistro: "—"
    property string systemCompositor: "—"
    property string systemCpu: "—"
    property var systemGpus: []
    property string systemMemory: "—"
    property string systemHostname: "—"
    property string systemUsername: "—"
    property string quickshellVersion: "—"

    onClosed: {
        UiState.settingsAppOpen = false
        pendingLeave = null
        leaveDialog.open = false
    }

    function notify(message) {
        statusText = message
        statusTimer.restart()
    }

    function openAppearance(tab) {
        appearanceTab = tab
        navigateTo("appearance")
    }

    function guarded(action) {
        if (leaveDialog.open)
            return
        if (page === "appearance" && AppearanceDraft.dirty) {
            pendingLeave = action
            leaveDialog.open = true
            return
        }
        action()
    }

    function navigateTo(nextPage) {
        const target = SettingsCatalog.canonical(String(nextPage || ""))
        if (target.length === 0 || target === page)
            return
        guarded(() => window.moveTo(target))
    }

    function moveTo(target) {
        let next = pageHistory.slice(0, historyIndex + 1)
        next.push(target)
        if (next.length > 32)
            next.shift()
        pageHistory = next
        historyIndex = next.length - 1
        page = target
    }

    function openResult(result) {
        navigateTo(result.id)
        if (result.kind === "setting")
            UiState.revealSetting(result.ru, result.en)
    }

    function openSection(id) {
        const section = SettingsCatalog.sections.find(x => x.id === id)
        if (!section)
            return
        const pages = SettingsCatalog.sectionPages(section)
        if (pages.length === 0)
            return
        const wanted = lastInSection[id]
        const target = pages.find(p => p.id === wanted) || pages[0]
        searchText = ""
        navigateTo(target.id)
    }

    function goBack() {
        if (!canGoBack)
            return
        guarded(() => {
            window.historyIndex -= 1
            window.page = window.pageHistory[window.historyIndex]
        })
    }

    function goForward() {
        if (!canGoForward)
            return
        guarded(() => {
            window.historyIndex += 1
            window.page = window.pageHistory[window.historyIndex]
        })
    }

    function finishLeave() {
        const action = pendingLeave
        pendingLeave = null
        if (action)
            action()
    }

    function parseSystemInfoLine(line) {
        const parts = String(line || "").split("|||")
        if (parts.length < 2)
            return
        const key = parts[0]
        const value = parts.slice(1).join("|||").trim()
        switch (key) {
        case "kernel": systemKernel = value || "—"; break
        case "distro": systemDistro = value || "—"; break
        case "compositor": systemCompositor = value || "—"; break
        case "cpu": systemCpu = value || "—"; break
        case "gpu":
            if (value && value !== "—" && systemGpus.indexOf(value) < 0)
                systemGpus = systemGpus.concat([value])
            break
        case "memory": systemMemory = value || "—"; break
        case "hostname": systemHostname = value || "—"; break
        case "username": systemUsername = value || "—"; break
        case "quickshell": quickshellVersion = value || "—"; break
        }
    }

    function refreshSystemInfo() {
        systemGpus = []
        systemInfoProcess.running = true
    }

    function systemInfoText() {
        const lines = [
            "Project A (powered by Quickshell)",
            "Project A version: " + AppInfo.version,
            "Quickshell: " + window.quickshellVersion,
            "Distribution: " + window.systemDistro,
            "Compositor: " + window.systemCompositor,
            "Kernel: " + window.systemKernel,
            "CPU: " + window.systemCpu,
            "GPU: " + (window.systemGpus.length > 0 ? window.systemGpus.join(" | ") : "—"),
            "Memory: " + window.systemMemory,
            "Hostname: " + window.systemHostname,
            "User: " + window.systemUsername
        ]
        return lines.join("\n")
    }

    function copySystemInfo() {
        Quickshell.execDetached([PaBin.path, "copy-text", window.systemInfoText()])
        notify(UiState.tr("Характеристики скопированы", "System specifications copied"))
    }

    onVisibleChanged: {
        if (visible) {
            if (page === "about")
                refreshSystemInfo()
        }
    }

    onPageChanged: {
        if (page === "about")
            refreshSystemInfo()
        const section = SettingsCatalog.sectionOf(page)
        if (section) {
            const next = Object.assign({}, lastInSection)
            next[section.id] = page
            lastInSection = next
        }
    }

    Shortcut {
        sequence: "Ctrl+K"
        context: Qt.WindowShortcut
        enabled: !leaveDialog.open
        onActivated: headSearch.focusSearch()
    }

    Shortcut {
        sequence: "Alt+Left"
        context: Qt.WindowShortcut
        enabled: window.canGoBack && !leaveDialog.open
        onActivated: window.goBack()
    }

    Shortcut {
        sequence: "Alt+Right"
        context: Qt.WindowShortcut
        enabled: window.canGoForward && !leaveDialog.open
        onActivated: window.goForward()
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.BackButton)
                window.goBack()
            else if (mouse.button === Qt.ForwardButton)
                window.goForward()
        }
    }

    Process {
        id: systemInfoProcess
        command: [PaBin.path, "system-info"]
        stdout: SplitParser {
            onRead: (line) => window.parseSystemInfoLine(line)
        }
    }

    Timer {
        id: statusTimer
        interval: 2600
        repeat: false
        onTriggered: window.statusText = ""
    }

    Connections {
        target: UiState

        function onRequestedSettingsPageChanged() {
            if (UiState.requestedSettingsPage.length > 0) {
                const parts = UiState.requestedSettingsPage.split(":")
                UiState.requestedSettingsPage = ""
                if (parts[0] === "appearance" && parts.length > 1)
                    window.openAppearance(parts[1])
                else
                    window.navigateTo(parts[0])
            }
        }
    }

    component Card: Rectangle {
        id: card

        property string title: ""
        property string hint: ""
        default property alias content: cardColumn.data

        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + 24
        radius: Theme.radius(13)
        color: Theme.surfaceRow

        ColumnLayout {
            id: cardColumn

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 9

            RowLayout {
                visible: card.title.length > 0
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: card.title
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Theme.boldWeight
                }

                Text {
                    visible: card.hint.length > 0
                    Layout.fillWidth: true
                    text: card.hint
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Item { Layout.fillWidth: card.hint.length === 0 }
            }
        }
    }

    component Btn: Rectangle {
        id: btn

        property string label: ""
        property bool primary: false

        signal clicked()

        implicitHeight: 34
        implicitWidth: btnLabel.implicitWidth + 28
        radius: Theme.radius(10)
        color: btn.primary
            ? (btnMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent)
            : (btnMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

        Text {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.label
            color: btn.primary ? Theme.bg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component Field: Rectangle {
        id: field

        property alias text: input.text
        property string placeholder: ""
        signal edited(string text)
        signal accepted()

        implicitHeight: 34
        radius: Theme.radius(10)
        color: Theme.surfaceInput
        border.width: input.activeFocus ? 1 : 0
        border.color: Theme.accent

        Text {
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            verticalAlignment: Text.AlignVCenter
            visible: input.text.length === 0 && !input.activeFocus
            text: field.placeholder
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            selectByMouse: true
            clip: true
            onTextEdited: field.edited(text)
            onAccepted: field.accepted()
        }
    }

    Item {
        anchors.fill: parent

        GradientRect {
            anchors.fill: parent
            alpha: SurfaceStyle.windows
        }

        Rectangle {
            id: header

            z: 5
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 48
            color: "transparent"

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.popupBorder
            }

            SettingsSearch {
                id: headSearch

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(420, parent.width * 0.38)
                z: 40
                results: window.searchResults
                searchText: window.searchText
                onSearchEdited: (value) => window.searchText = value
                onResultRequested: (result) => {
                    window.openResult(result)
                    headSearch.finish()
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 14
                spacing: 5

                KitIconButton {
                    objectName: "navBack"
                    name: UiState.tr("Назад", "Back")
                    glyph: "󰁍"
                    available: window.canGoBack
                    onClicked: window.goBack()
                }

                KitIconButton {
                    objectName: "navForward"
                    name: UiState.tr("Вперёд", "Forward")
                    glyph: "󰁔"
                    available: window.canGoForward
                    onClicked: window.goForward()
                }

                ColumnLayout {
                    Layout.leftMargin: 8
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: UiState.tr("Настройки Project A", "Project A Settings")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Theme.boldWeight
                        elide: Text.ElideRight
                    }

                }

                Rectangle {
                    visible: window.statusText.length > 0
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: Math.min(260, statusLabel.implicitWidth + 24)
                    radius: Theme.radius(10)
                    color: Theme.surfaceSelected

                    Text {
                        id: statusLabel
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: Text.AlignVCenter
                        text: window.statusText
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                        elide: Text.ElideRight
                    }
                }
            }
        }

        SettingsSidebar {
            id: sideBar

            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            sections: SettingsCatalog.sections
            currentSection: window.currentSection ? window.currentSection.id : ""
            currentPage: window.page
            onSectionRequested: (id) => window.openSection(id)
            onPageRequested: (id) => window.navigateTo(id)
        }

        Item {
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: sideBar.right
            anchors.right: parent.right

            SettingsTabs {
                id: pageTabs

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                pages: window.sectionPages
                current: window.page
                onPicked: (id) => window.navigateTo(id)
            }

            Loader {
                anchors.top: pageTabs.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                active: window.visible
                sourceComponent: window.pageComponents[window.page]
            }

        }
    }

    KitDialog {
        id: leaveDialog

        objectName: "leaveDialog"
        anchors.fill: parent
        z: 100
        title: UiState.tr("Есть неприменённые изменения оформления", "There are unapplied appearance changes")
        message: UiState.tr("Применить их, отбросить или остаться на странице?", "Apply them, discard them or stay on the page?")
        acceptLabel: UiState.tr("Применить и уйти", "Apply and leave")
        rejectLabel: UiState.tr("Остаться", "Stay")
        onAccepted: {
            AppearanceDraft.apply()
            window.finishLeave()
        }
        onRejected: window.pendingLeave = null

        KitButton {
            objectName: "leaveDiscard"
            Layout.fillWidth: true
            label: UiState.tr("Отбросить и уйти", "Discard and leave")
            danger: true
            onClicked: {
                AppearanceDraft.discard()
                leaveDialog.open = false
                window.finishLeave()
            }
        }
    }

    Component {
        id: aboutPage

        Flickable {
            id: aboutFlick

            ScrollBoost {}
            interactive: false
            clip: true
            contentWidth: width
            contentHeight: aboutColumn.implicitHeight + 36
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: aboutColumn
                x: 20
                y: 18
                width: aboutFlick.width - 40
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: UiState.tr("О системе", "About this System")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.weight: Theme.boldWeight
                    }

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: Theme.radius(10)
                        color: copyMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised

                        Text {
                            anchors.centerIn: parent
                            text: "󰆏"
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                        }

                        MouseArea {
                            id: copyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.copySystemInfo()
                        }
                    }
                }

                Card {
                    title: "Project A"
                    hint: UiState.tr("оболочка рабочего стола", "desktop shell")

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: UiState.tr("Project A (powered by Quickshell)", "Project A (powered by Quickshell)")
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.weight: Theme.boldWeight
                        }

                        Text {
                            text: UiState.tr("Версия ", "Version ") + AppInfo.version
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Theme.boldWeight
                        }
                    }
                }

                Card {
                    title: "Quickshell"
                    hint: UiState.tr("движок интерфейса", "interface engine")

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: UiState.tr("Версия Quickshell", "Quickshell version")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: window.quickshellVersion
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            font.weight: Theme.boldWeight
                        }
                    }
                }

                Card {
                    title: UiState.tr("Программное обеспечение", "Software")

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 12

                        Text {
                            text: UiState.tr("Дистрибутив", "Distribution")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemDistro
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            text: UiState.tr("Композитор", "Compositor")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemCompositor
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            text: UiState.tr("Ядро", "Kernel")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemKernel
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                    }
                }

                Card {
                    title: UiState.tr("Оборудование", "Hardware")

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 12

                        Text {
                            text: UiState.tr("Процессор", "Processor")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemCpu
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            text: UiState.tr("Видеокарта", "Graphics")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Repeater {
                                model: window.systemGpus.length > 0 ? window.systemGpus : ["—"]

                                delegate: Text {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    text: modelData
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                        Text {
                            text: UiState.tr("Память", "Memory")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemMemory
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            text: UiState.tr("Имя компьютера", "Hostname")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemHostname
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                        Text {
                            text: UiState.tr("Пользователь", "User")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                        Text {
                            Layout.fillWidth: true
                            text: window.systemUsername
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }
                    }
                }

                AboutLinks {}
            }
        }
    }

    Component {
        id: homePage

        HomePage {}
    }

    Component {
        id: dateTimePage

        DateTimePage {}
    }

    Component {
        id: inputPage

        InputPage {}
    }

    Component {
        id: screenPage

        ScreenPage {}
    }

    Component {
        id: soundPage

        SoundPage {}
    }

    Component {
        id: accessibilityPage

        AccessibilityPage {}
    }

    Component {
        id: bluetoothPage

        BluetoothPage {}
    }

    Component {
        id: disksPage

        DisksPage {}
    }

    Component {
        id: printersPage

        PrintersPage {}
    }

    Component {
        id: networkPage

        NetworkPage {}
    }

    Component {
        id: capturePage

        ShotSettingsPage {}
    }

    Component {
        id: defaultsPage

        DefaultAppsPage {}
    }

    Component {
        id: launcherPage

        LauncherPage {}
    }

    Component {
        id: barPage

        BarPage {}
    }

    Component {
        id: popupsPage

        PopupsPage {}
    }

    Component {
        id: notificationsPage

        NotificationsPage {}
    }

    Component {
        id: windowsPage

        WindowsPage {}
    }

    Component {
        id: filesPage

        FilesSettingsPage {
            section: "behavior"
        }
    }

    Component {
        id: appearancePage

        AppearancePage {
            function follow() {
                const want = window.appearanceTab
                if (want.length === 0)
                    return
                window.appearanceTab = ""
                if (want === "wallpaper") {
                    sub = "wallpaper"
                } else if (["colors", "shape", "fonts", "mine"].indexOf(want) >= 0) {
                    sub = ""
                    tab = want
                }
            }

            Component.onCompleted: follow()

            Connections {
                target: window

                function onAppearanceTabChanged() {
                    follow()
                }
            }
        }
    }
}
