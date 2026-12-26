import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "./modules" as Modules
import "./modules/launcher" as LauncherModule
import "./modules/settings" as SettingsModule
import "./modules/files" as FilesModule
import "./modules/screenshot" as ShotModule
import "./modules/system" as SystemModule

ShellRoot {
    id: shellRoot

    readonly property string onlyScreen: Quickshell.env("PROJECT_A_SCREEN")
    readonly property var allowedScreens: Quickshell.screens.filter(s => onlyScreen.length === 0 || s.name === onlyScreen)

    function collectGeometry(item, out, ox, oy) {
        if (item.visible && item.objectName && item.objectName.length > 0 && item.width > 0 && item.height > 0) {
            const p = item.mapToItem(null, 0, 0)
            out[item.objectName] = { x: Math.round(p.x + ox), y: Math.round(p.y + oy), w: Math.round(item.width), h: Math.round(item.height) }
        }
        const kids = item.children || []
        for (let i = 0; i < kids.length; ++i)
            collectGeometry(kids[i], out, ox, oy)
    }

    function openByName(name) {
        const U = Modules.UiState
        const flags = {
            time: "timePopupOpen",
            calendar: "calendarPopupOpen",
            clipboard: "clipboardPopupOpen",
            settings: "settingsOpen",
            notifications: "notificationsOpen",
            privacy: "privacyOpen",
            media: "mediaPopupOpen",
            screenshot: "screenshotMenuOpen",
            volume: "volumePanelOpen",
            microphone: "microphonePopupOpen",
            brightness: "brightnessPanelOpen",
            bluetooth: "bluetoothPopupOpen",
            wifi: "wifiPopupOpen",
            power: "powerProfileOpen",
            layout: "layoutPopupOpen"
        }
        const flag = flags[name]
        if (!flag)
            return false
        const wasOpen = U[flag]
        U.closePopups()
        U[flag] = !wasOpen
        return true
    }

    IpcHandler {
        target: "ui"

        function state(): string {
            const U = Modules.UiState
            return JSON.stringify({
                time: U.timePopupOpen, calendar: U.calendarPopupOpen, clipboard: U.clipboardPopupOpen, settings: U.settingsOpen,
                notifications: U.notificationsOpen, privacy: U.privacyOpen, tray: U.trayMenuOpen, media: U.mediaPopupOpen, volume: U.volumePanelOpen, microphone: U.microphonePopupOpen,
                brightness: U.brightnessPanelOpen, bluetooth: U.bluetoothPopupOpen, wifi: U.wifiPopupOpen, power: U.powerProfileOpen,
                launcher: U.launcherOpen, settingsApp: U.settingsAppOpen, filesApp: U.filesAppOpen, language: U.language,
                clipboardCount: Modules.ClipboardState.count, clipboardFirst: Modules.ClipboardState.displayEntries.length > 0 ? Modules.ClipboardState.displayEntries[0].text || "" : ""
            })
        }

        function geometry(): string {
            const out = {}
            shellRoot.collectGeometry(barWindow.contentItem, out, 0, 0)
            if (settingsPopup.visible)
                shellRoot.collectGeometry(settingsPopup.contentItem, out, barWindow.width + Modules.BarPlace.bleed(barWindow) - settingsPopup.width, Modules.BarPlace.below(barWindow))
            if (wifiPopup.visible)
                shellRoot.collectGeometry(wifiPopup.contentItem, out, barWindow.width + Modules.BarPlace.bleed(barWindow) - wifiPopup.width, Modules.BarPlace.below(barWindow))
            if (privacyPopup.visible)
                shellRoot.collectGeometry(privacyPopup.contentItem, out, privacyPopup.anchor.rect.x, privacyPopup.anchor.rect.y)
            if (trayMenu.visible)
                shellRoot.collectGeometry(trayMenu.contentItem, out, trayMenu.anchor.rect.x, trayMenu.anchor.rect.y)
            const confirmWindow = displayConfirm.firstWindow()
            if (confirmWindow) {
                shellRoot.collectGeometry(confirmWindow.contentItem, out, 0, 0)
                out.displayWindow = { x: 0, y: 0, w: Math.round(confirmWindow.width), h: Math.round(confirmWindow.height) }
            }
            if (powerMenu.visible)
                shellRoot.collectGeometry(powerMenu.contentItem, out, powerMenu.anchor.rect.x, powerMenu.anchor.rect.y)
            const powerWindow = powerConfirm.firstWindow()
            if (powerWindow) {
                shellRoot.collectGeometry(powerWindow.contentItem, out, 0, 0)
                out.powerWindow = { x: 0, y: 0, w: Math.round(powerWindow.width), h: Math.round(powerWindow.height) }
            }
            if (shotMenu.visible)
                shellRoot.collectGeometry(shotMenu.contentItem, out, shotMenu.anchor.rect.x, shotMenu.anchor.rect.y)
            return JSON.stringify(out)
        }

        function wifiInfo(): string {
            return JSON.stringify({ nets: wifiPopup.networks.map(n => ({ ssid: n.ssid, known: n.known, signal: n.signal })), draftLength: String(wifiPopup.passwordDraft).length, selected: Modules.UiState.selectedWifiSsid })
        }

        function privacyInfo(): string {
            return JSON.stringify(Modules.Privacy.info())
        }

        function toggle(name: string): void {
            shellRoot.openByName(name)
        }

        function trayMatch(index: int, clientsJson: string): string {
            const items = SystemTray.items.values
            if (index < 0 || index >= items.length)
                return ""
            const win = Modules.TrayState.pickWindow(JSON.parse(decodeURIComponent(clientsJson)), items[index])
            return win ? String(win.address) + "|" + Modules.TrayState.workspaceOf(win) : ""
        }

        function trayFocus(index: int): void {
            const items = SystemTray.items.values
            if (index >= 0 && index < items.length)
                Modules.TrayState.focusApp(items[index])
        }

        function trayInfo(): string {
            return JSON.stringify(SystemTray.items.values.map(i => ({ id: String(i.id), title: String(i.title) })))
        }

        function trayMenu(index: int): void {
            const items = SystemTray.items.values
            if (index >= 0 && index < items.length)
                Modules.TrayState.openFor(items[index], 0)
        }

        function closeAll(): void {
            Modules.UiState.closePopups()
        }

        function settingsPage(page: string): void {
            Modules.UiState.requestedSettingsPage = page
            Modules.UiState.settingsAppOpen = true
        }

        function language(value: string): void {
            Modules.UiState.language = value
        }
    }

    IpcHandler {
        target: "bar"

        function info(): string {
            const B = Modules.BarSettings
            const P = Modules.PowerState
            return JSON.stringify({
                height: B.barHeight, windowHeight: barWindow.height, rightStyle: B.rightStyle, powerPosition: B.powerPosition,
                menuOpen: Modules.UiState.powerMenuOpen, asking: P.asking, pending: P.pending, countdown: P.countdown
            })
        }

        function setHeight(value: int): void {
            Modules.BarSettings.setBarHeight(value)
        }

        function setRightStyle(value: string): void {
            Modules.BarSettings.setRightStyle(value)
        }

        function setPowerPosition(value: string): void {
            Modules.BarSettings.setPowerPosition(value)
        }

        function powerMenu(): void {
            const wasOpen = Modules.UiState.powerMenuOpen
            Modules.UiState.closePopups()
            Modules.UiState.powerMenuOpen = !wasOpen
        }

        function powerRequest(id: string): void {
            Modules.PowerState.request(id)
        }

        function powerConfirm(): void {
            Modules.PowerState.confirm()
        }

        function powerCancel(): void {
            Modules.PowerState.cancel()
        }
    }

    IpcHandler {
        target: "system"

        function displayInfo(): string {
            const D = SystemModule.DisplaySettings
            return JSON.stringify({ trial: D.trial !== null, countdown: D.countdown, selected: D.selected, monitors: D.monitors.map(m => ({ name: m.name, scale: m.scale, mode: m.width + "x" + m.height, disabled: m.disabled })), saved: D.saved, summary: D.trialSummary() })
        }

        function displayScale(name: string, scale: real): bool {
            return SystemModule.DisplaySettings.setScale(name, scale)
        }

        function displayKeep(): bool {
            return SystemModule.DisplaySettings.confirm()
        }

        function displayRevert(): bool {
            return SystemModule.DisplaySettings.revert()
        }

        function inputInfo(): string {
            const I = SystemModule.InputSettings
            return JSON.stringify({ values: I.values, overrides: I.overrides, layouts: I.layouts, switchKind: I.switchKind, switchLabel: I.switchLabel, switchBind: I.switchBind, boundCombo: I.boundCombo, bindError: I.bindError, externalMice: I.externalMice, touchpads: I.touchpads, autoDisabled: I.autoDisabled, legacy: I.legacyWatcher })
        }

        function inputReset(): void {
            SystemModule.InputSettings.resetToSystem()
        }

        function notifInfo(): string {
            const N = SystemModule.NotificationSettings
            return JSON.stringify({ popupsEnabled: N.popupsEnabled, duration: N.duration, position: N.position, dnd: N.dnd, dndActive: N.dndActive, suppressed: N.suppressed, soundEnabled: N.soundEnabled, soundVolume: N.soundVolume, rules: N.rules, seenApps: N.seenApps, live: N.liveToasts, tracked: N.trackedCount, cardHeight: N.cardHeight, played: N.played, tested: N.tested, loaded: N.loaded })
        }

        function notifSet(key: string, value: string): bool {
            const v = value === "true" ? true : (value === "false" ? false : (isNaN(Number(value)) || value === "" ? value : Number(value)))
            return SystemModule.NotificationSettings.set(key, v)
        }

        function notifRule(app: string, mode: string, hide: bool): bool {
            return SystemModule.NotificationSettings.setRule(decodeURIComponent(app), mode, hide)
        }

        function notifPlay(): void {
            SystemModule.NotificationSettings.playSound()
        }

        function inputClear(): bool {
            return SystemModule.InputSettings.clearSwitch()
        }

        function inputSwitch(codes: string, label: string): bool {
            return SystemModule.InputSettings.setSwitchFromKeys(codes.split(",").map(c => parseInt(c)), decodeURIComponent(label))
        }
    }

    IpcHandler {
        target: "sharepicker"

        function open(path: string): string {
            return Modules.SharePicker.begin(path)
        }

        function pending(path: string): string {
            return Modules.SharePicker.pending(path)
        }

        function close(path: string): void {
            Modules.SharePicker.drop(path)
        }

        function info(): string {
            return JSON.stringify(Modules.SharePicker.info())
        }
    }

    IpcHandler {
        target: "screenshot"

        function screen(): void {
            ShotModule.Screenshot.captureScreen()
        }

        function window(): void {
            ShotModule.Screenshot.capture("region", "save")
        }

        function record(): void {
            ShotModule.Screenshot.toggleRecording()
        }

        function pause(): void {
            ShotModule.Screenshot.pauseRecording()
        }

        function menu(): void {
            const wasOpen = Modules.UiState.screenshotMenuOpen
            Modules.UiState.closePopups()
            Modules.UiState.screenshotMenuOpen = !wasOpen
        }

        function capture(kind: string, after: string): bool {
            return ShotModule.Screenshot.capture(kind, after)
        }

        function select(x: int, y: int, w: int, h: int): void {
            const S = ShotModule.Screenshot
            if (S.overlayOpen)
                S.select(S.focusedScreen(), x, y, w, h)
        }

        function edit(action: string): bool {
            const E = ShotModule.ShotEditorState
            if (!ShotModule.Screenshot.editorOpen)
                return false
            if (action.startsWith("tool:"))
                return E.setTool(action.substring(5))
            if (action === "insert") {
                E.insertDefault()
                return true
            }
            if (action === "undo")
                return E.undo()
            if (action === "redo")
                return E.redo()
            if (action === "save" || action === "copy") {
                E.requestSave(action === "copy")
                return true
            }
            return false
        }

        function cancel(): void {
            ShotModule.Screenshot.cancel()
            ShotModule.Screenshot.closeEditor()
        }

        function open(path: string): bool {
            return ShotModule.Screenshot.openFile(decodeURIComponent(path))
        }

        function info(): string {
            const S = ShotModule.Screenshot
            const E = ShotModule.ShotEditorState
            return JSON.stringify({
                busy: S.busy, recording: S.recording, paused: S.paused, recordAudio: E.recordAudio, overlay: S.overlayOpen, mode: S.mode, editor: S.editorOpen, screen: E.screen,
                saveDir: S.saveDir, lastSaved: S.lastSaved, lastText: S.lastText, lastError: S.lastError, log: S.log,
                windows: S.windows, monitors: S.monitors.map(m => m.name), tool: E.tool, items: E.items.map(i => i.tool),
                selected: E.selected, view: [E.view.x, E.view.y, E.view.width, E.view.height], color: E.penColor, stroke: E.stroke,
                fill: E.fillColor, magnifier: [E.magnifierSize, E.magnifierCount, E.magnifierHidden],
                shape: E.selected >= 0 && E.selected < E.items.length ? [E.items[E.selected].x1, E.items[E.selected].y1, E.items[E.selected].x2, E.items[E.selected].y2] : null,
                undo: E.undoStack.length, editingText: E.editingText, recent: S.recent.length,
                area: S.editorOpen ? E.areaGeometry() : null, texts: E.items.filter(i => i.tool === "text").map(i => i.text)
            })
        }
    }

    Component.onCompleted: {
        Modules.WallpaperManager.loaded
        Modules.SystemTheme.loaded
        Modules.ScrollSettings.loaded
        ShotModule.Screenshot.saveDir
        SystemModule.InputSettings.loaded
        SystemModule.DisplaySettings.loaded
        SystemModule.AccessibilitySettings.loaded
        SystemModule.NotificationSettings.loaded
        SystemModule.WindowSettings.loaded
    }

    Variants {
        model: shellRoot.allowedScreens

        PanelWindow {
            property var modelData
            property var hyprlandMonitor: Hyprland.monitorFor(modelData)
            screen: modelData

            visible: Modules.Theme.screenBorderEnabled &&
                (!hyprlandMonitor || !hyprlandMonitor.activeWorkspace ||
                 !hyprlandMonitor.activeWorkspace.hasFullscreen) &&
                !Modules.FrameState.fullscreenOn(modelData.name)

            anchors {
                top: true
                left: true
                right: true
                bottom: true
            }

            exclusionMode: ExclusionMode.Ignore
            focusable: false
            aboveWindows: true
            color: "transparent"
            mask: Region { width: 0; height: 0 }

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Item {
                id: frameRoot
                anchors.fill: parent

                readonly property real panelHeight: Math.max(barWindow.height, Modules.BarPlace.reservedTop(modelData.name))
                readonly property real borderWidth: Modules.Theme.screenBorderWidth
                readonly property real cornerCurve: Modules.Theme.screenCornerRadius
                readonly property real railHeight: Math.max(0, height - panelHeight)

                Shape {
                    id: frameShape

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.topMargin: frameRoot.panelHeight
                    width: parent.width
                    height: frameRoot.railHeight
                    antialiasing: true
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real t: frameRoot.borderWidth
                    readonly property real rr: Math.max(0, Math.min(
                        frameRoot.cornerCurve,
                        (width - 2 * t) / 2,
                        (height - t) / 2
                    ))

                    ShapePath {
                        fillColor: Qt.alpha(Modules.Theme.screenBorder, Modules.SurfaceStyle.bar)
                        strokeColor: "transparent"
                        strokeWidth: -1

                        startX: 0
                        startY: 0

                        PathLine { x: 0; y: frameShape.height }
                        PathLine { x: frameShape.width; y: frameShape.height }
                        PathLine { x: frameShape.width; y: 0 }

                        PathLine { x: frameShape.width - frameShape.t - frameShape.rr; y: 0 }
                        PathArc {
                            x: frameShape.width - frameShape.t; y: frameShape.rr
                            radiusX: frameShape.rr; radiusY: frameShape.rr
                            direction: PathArc.Clockwise
                        }

                        PathLine { x: frameShape.width - frameShape.t; y: frameShape.height - frameShape.t - frameShape.rr }
                        PathArc {
                            x: frameShape.width - frameShape.t - frameShape.rr; y: frameShape.height - frameShape.t
                            radiusX: frameShape.rr; radiusY: frameShape.rr
                            direction: PathArc.Clockwise
                        }

                        PathLine { x: frameShape.t + frameShape.rr; y: frameShape.height - frameShape.t }
                        PathArc {
                            x: frameShape.t; y: frameShape.height - frameShape.t - frameShape.rr
                            radiusX: frameShape.rr; radiusY: frameShape.rr
                            direction: PathArc.Clockwise
                        }

                        PathLine { x: frameShape.t; y: frameShape.rr }
                        PathArc {
                            x: frameShape.t + frameShape.rr; y: 0
                            radiusX: frameShape.rr; radiusY: frameShape.rr
                            direction: PathArc.Clockwise
                        }
                    }
                }

                Modules.FrameFillets {
                    anchors.fill: parent
                    monitorName: modelData.name
                    frameBorder: frameRoot.borderWidth
                    frameTop: frameRoot.panelHeight
                }
            }
        }
    }

    Variants {
        model: shellRoot.allowedScreens

        Modules.FrameReserve {
            required property var modelData
            screen: modelData
        }
    }

    PanelWindow {
        id: barWindow
        screen: shellRoot.onlyScreen.length > 0 ? (Quickshell.screens.find(s => s.name === shellRoot.onlyScreen) || null) : null
        anchors { top: true; left: true; right: true }
        implicitHeight: Modules.BarSettings.barHeight
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "transparent"

            Modules.GradientRect {
                anchors.fill: parent
                base: Modules.Theme.barBg
                alpha: Modules.SurfaceStyle.bar
            }

            Item {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14

                RowLayout {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Modules.PowerButton {
                        visible: Modules.BarSettings.powerPosition === "left"
                        Layout.preferredWidth: visible ? implicitWidth : 0
                        onVisibleChanged: if (!visible && Modules.UiState.powerMenuOpen) Modules.UiState.powerMenuOpen = false
                    }

                    Modules.Workspaces { }
                    Modules.FocusTitle { }
                }

                RowLayout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Modules.Media { id: mediaControl; objectName: "media"; popup: mediaPopup }
                }

                RowLayout {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Modules.BarGroup {
                        objectName: "rightGroup"
                        framed: Modules.BarSettings.rightStyle === "one"
                        gap: Modules.BarSettings.rightStyle === "groups" ? 8 : 10

                        Modules.BarGroup {
                            objectName: "privacyGroup"
                            framed: Modules.BarSettings.rightStyle === "groups"
                            visible: Modules.Privacy.active

                            Modules.PrivacyIndicator { id: privacyIndicator; objectName: "privacy" }
                        }

                        Modules.BarGroup {
                            objectName: "layoutGroup"
                            inset: Modules.BarSettings.groupPadding
                            framed: Modules.BarSettings.rightStyle === "groups"
                            visible: SystemModule.KeyboardLayout.ready

                            Modules.LayoutIndicator { id: layoutIndicator }
                        }

                        Modules.BarGroup {
                            objectName: "infoGroup"
                            framed: Modules.BarSettings.rightStyle === "groups"

                            Modules.CalendarButton { id: calendarButton; objectName: "calendar" }
                            Modules.TimeIndicator { id: timeIndicator; objectName: "timeIndicator" }

                            Modules.Clock {
                                id: clockButton
                                objectName: "clock"
                                onClicked: {
                                    const wasOpen = Modules.UiState.timePopupOpen
                                    Modules.UiState.closePopups()
                                    Modules.UiState.timePopupOpen = !wasOpen
                                }
                            }
                        }

                        Modules.BarGroup {
                            objectName: "actionGroup"
                            framed: Modules.BarSettings.rightStyle === "groups"

                            Modules.ClipboardButton { id: clipboardButton; objectName: "clipboard" }

                            Item {
                                objectName: "settings"
                                Layout.preferredWidth: settingsIcon.implicitWidth
                                Layout.preferredHeight: settingsIcon.implicitHeight

                                Text {
                                    id: settingsIcon
                                    text: "󰒓"
                                    font.family: Modules.Theme.fontFamily
                                    font.pixelSize: Modules.Theme.iconSize
                                    color: Modules.UiState.settingsOpen ? Modules.Theme.accent : Modules.Theme.fg
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        const wasOpen = Modules.UiState.settingsOpen
                                        Modules.UiState.closePopups()
                                        Modules.UiState.settingsOpen = !wasOpen
                                    }
                                }
                            }

                            Modules.Notifications {
                                id: notificationsButton
                                objectName: "notifications"
                                anchorWindow: barWindow
                            }
                        }
                    }

                    Modules.PowerButton {
                        visible: Modules.BarSettings.powerPosition === "right"
                        Layout.preferredWidth: visible ? implicitWidth : 0
                        onVisibleChanged: if (!visible && Modules.UiState.powerMenuOpen) Modules.UiState.powerMenuOpen = false
                    }
                }
            }
        }
    }

    SettingsModule.Settings { id: settingsPopup; anchorWindow: barWindow }
    SettingsModule.SettingsApp { id: settingsApp }
    Modules.AudioPopup { id: outputAudioPopup; anchorWindow: barWindow; inputMode: false }
    Modules.AudioPopup { id: inputAudioPopup; anchorWindow: barWindow; inputMode: true }
    Modules.BrightnessPopup { id: brightnessPopup; anchorWindow: barWindow }
    Modules.OsdMonitor { id: osdMonitor }
    Modules.OsdPopup { id: osdPopup; anchorWindow: barWindow }
    Modules.PowerProfilePopup { id: powerProfilePopup; anchorWindow: barWindow }
    Modules.BluetoothPopup { id: bluetoothPopup; anchorWindow: barWindow }
    Modules.WifiPopup { id: wifiPopup; anchorWindow: barWindow }
    Modules.MediaPopup { id: mediaPopup; anchorWindow: barWindow }
    Modules.TimePopup { id: timePopup; anchorWindow: barWindow }
    Modules.CalendarPopup { id: calendarPopup; anchorWindow: barWindow }
    Modules.ClipboardPopup { id: clipboardPopup; anchorWindow: barWindow }
    Modules.FocusAlertPopup { id: focusAlertPopup; anchorWindow: barWindow }
    Modules.PrivacyPopup { id: privacyPopup; anchorWindow: barWindow }
    Modules.LayoutPopup { id: layoutPopup; anchorWindow: barWindow }
    Modules.PrivacyNotice { id: privacyNotice; anchorWindow: barWindow }
    Modules.TrayMenu { id: trayMenu; anchorWindow: barWindow }
    Modules.PowerMenu { id: powerMenu; anchorWindow: barWindow }
    Modules.PowerConfirm { id: powerConfirm; screens: shellRoot.allowedScreens }
    Modules.SharePickerWindow { id: sharePickerWindow; screens: shellRoot.allowedScreens }
    Modules.ShareFrame { screens: shellRoot.allowedScreens; suppressed: ShotModule.Screenshot.busy || ShotModule.Screenshot.preparing }
    ShotModule.ShotMenu { id: shotMenu; anchorWindow: barWindow }
    ShotModule.CaptureOverlay { screens: shellRoot.allowedScreens }
    ShotModule.ShotEditor { screens: shellRoot.allowedScreens }
    SystemModule.DisplayConfirm { id: displayConfirm; screens: shellRoot.allowedScreens }
    Modules.PolkitDialog {}

    LauncherModule.Launcher {}

    FilesModule.FileManager {}

    FilesModule.FilesWindows {}

    FilesModule.FileManager {
        chooser: true
    }

    HyprlandFocusGrab {
        id: popupFocus
        windows: [
            settingsPopup,
            outputAudioPopup,
            inputAudioPopup,
            brightnessPopup,
            powerProfilePopup,
            bluetoothPopup,
            wifiPopup,
            mediaPopup,
            timePopup,
            calendarPopup,
            clipboardPopup,
            focusAlertPopup,
            privacyPopup,
            layoutPopup,
            trayMenu,
            powerMenu,
            shotMenu,
            notificationsButton.popupWindow
        ]
        active: Modules.UiState.anyPopupOpen
        onCleared: Modules.UiState.closePopups()
    }
}
