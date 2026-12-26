import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "BarPlace.qml"
import "PopupStyle.qml"

PopupWindow {
    id: panel
    property var anchorWindow

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? anchorWindow.width - 1 + BarPlace.bleed(anchorWindow) : 0
    anchor.rect.y: BarPlace.below(anchorWindow) - 1
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.adjustment: PopupAdjustment.None
    implicitWidth: (PopupStyle.view("power") === "list" ? 260 : 330) + Theme.fillet
    implicitHeight: body.implicitHeight + 24 + Theme.fillet
    color: "transparent"

    property string currentProfile: "balanced"
    property bool available: true

    function profileIcon(profile) {
        if (profile === "performance") return "󱐋"
        if (profile === "power-saver") return "󰌪"
        return "󰓅"
    }

    function profileName(profile) {
        if (profile === "performance") return UiState.tr("Производительный", "Performance")
        if (profile === "power-saver") return UiState.tr("Экономия энергии", "Power saver")
        return UiState.tr("Баланс", "Balanced")
    }

    function shortName(profile) {
        if (profile === "performance") return UiState.tr("Мощность", "Power")
        if (profile === "power-saver") return UiState.tr("Экономия", "Saver")
        return UiState.tr("Баланс", "Balanced")
    }

    readonly property real batteryPct: {
        const raw = UPower.displayDevice.percentage
        return raw <= 1 ? raw * 100 : raw
    }
    readonly property bool hasBattery: UPower.displayDevice.isLaptopBattery
    readonly property string batteryShort: hasBattery ? batteryPct.toFixed(0) + "%" : ""
    readonly property string batteryText: !hasBattery ? ""
        : batteryShort + " · " + (UPower.onBattery ? UiState.tr("от батареи", "on battery") : UiState.tr("от сети", "plugged in"))

    function selectProfile(profile) {
        if (!available) return
        currentProfile = profile
        UiState.powerProfile = profile
        Quickshell.execDetached(["powerprofilesctl", "set", profile])
    }

    function back() {
        UiState.powerProfileOpen = false
        UiState.settingsOpen = true
    }

    Process {
        id: getProfile
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: (line) => {
                const p = line.trim()
                if (p === "performance" || p === "balanced" || p === "power-saver") { currentProfile = p; UiState.powerProfile = p }
            }
        }
        onExited: (code) => available = code === 0
    }

    Timer {
        interval: 1500
        running: panel.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: getProfile.running = true
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.powerProfileOpen

        PopupView {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            values: ({ power: panel })
            view: PopupStyle.view("power") === "list" ? "PowerViewList.qml" : "PowerViewButtons.qml"
        }
    }
}
