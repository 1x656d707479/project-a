import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import "../"
import "SettingsItem.qml"

PopupWindow {
    id: settings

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
    implicitWidth: Theme.popupWidth + Theme.fillet
    implicitHeight: frame.windowHeight
    color: "transparent"

    property bool wifiOn: false
    property bool btOn: false
    property int volume: 0
    property int brightness: 0
    property int micVolume: 0
    property string powerProfile: "balanced"
    property bool hasWifi: false
    property bool hasBacklight: false
    property bool hasProfiles: false
    readonly property bool hasBluetooth: Bluetooth.defaultAdapter !== null
    readonly property int tileCount: (hasWifi ? 1 : 0) + (hasBluetooth ? 1 : 0) + 1 + (hasBacklight ? 1 : 0) + (hasProfiles ? 1 : 0) + 1
    readonly property bool oddTiles: tileCount % 2 === 1

    readonly property real batteryPct: {
        const raw = UPower.displayDevice.percentage
        return raw <= 1 ? raw * 100 : raw
    }

    function closeChildren() {
        UiState.wifiPopupOpen = false
        UiState.bluetoothPopupOpen = false
        UiState.volumePanelOpen = false
        UiState.microphonePopupOpen = false
        UiState.brightnessPanelOpen = false
        UiState.powerProfileOpen = false
        UiState.timePopupOpen = false
        UiState.calendarPopupOpen = false
    }

    function openPage(page) {
        closeChildren()
        UiState.settingsOpen = false
        if (page === "wifi") UiState.wifiPopupOpen = true
        else if (page === "bluetooth") UiState.bluetoothPopupOpen = true
        else if (page === "volume") UiState.volumePanelOpen = true
        else if (page === "microphone") UiState.microphonePopupOpen = true
        else if (page === "brightness") UiState.brightnessPanelOpen = true
        else if (page === "power") UiState.powerProfileOpen = true
    }

    function takeScreenshot() {
        UiState.closePopups()
        UiState.screenshotMenuOpen = true
    }

    onVisibleChanged: {
        if (visible)
            refreshAll()
    }

    function refreshAll() {
        getWifiHardware.running = true
        getWifi.running = true
        getBluetooth.running = true
        getBrightness.running = true
        getPowerProfile.running = true

        const sink = Pipewire.defaultAudioSink
        const source = Pipewire.defaultAudioSource

        if (sink && sink.audio)
            volume = Math.round(sink.audio.volume * 100)

        if (source && source.audio)
            micVolume = Math.round(source.audio.volume * 100)
    }

    Component.onCompleted: refreshAll()

    Process {
        id: getWifiHardware
        command: ["nmcli", "-t", "-f", "TYPE", "device"]
        stdout: StdioCollector {
            onStreamFinished: settings.hasWifi = text.split("\n").some(line => line.trim() === "wifi")
        }
    }

    Process {
        id: getWifi
        command: ["nmcli", "radio", "wifi"]
        stdout: SplitParser {
            onRead: (line) => settings.wifiOn = line.trim() === "enabled"
        }
    }

    Process {
        id: getBluetooth
        command: [PaBin.path, "bluetooth", "powered"]
        stdout: SplitParser {
            onRead: (line) => settings.btOn = line.trim() === "on"
        }
    }

    Process {
        id: getBrightness
        command: ["brightnessctl", "-m"]
        stdout: SplitParser {
            onRead: (line) => {
                const parts = line.split(",")
                if (parts.length > 3) {
                    settings.brightness = parseInt(parts[3]) || 0
                    settings.hasBacklight = true
                }
            }
        }
    }

    Process {
        id: getPowerProfile
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: (line) => {
                const p = line.trim()
                if (p === "performance" || p === "balanced" || p === "power-saver") {
                    settings.powerProfile = p
                    settings.hasProfiles = true
                    UiState.powerProfile = p
                }
            }
        }
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.settingsOpen
        wantedHeight: body.implicitHeight + 28 + Theme.fillet

        ColumnLayout {
            id: body

            x: 14
            y: 14
            width: frame.bodyWidth - 28
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 30

                Text {
                    Layout.fillWidth: true
                    text: UiState.tr("Настройки", "Settings")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Theme.boldWeight
                }

                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: Theme.radius(6)
                    color: settingsGearArea.containsMouse ? Theme.surfaceHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        color: UiState.settingsAppOpen ? Theme.accent : Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: settingsGearArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            UiState.settingsOpen = false
                            UiState.settingsAppOpen = true
                        }
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 6
                columnSpacing: 6

                SettingsItem {
                    objectName: "settingsWifi"
                    visible: settings.hasWifi
                    iconText: "󰤨"
                    title: "Wi-Fi"
                    subtitle: settings.wifiOn ? UiState.tr("Включён", "On") : UiState.tr("Выключен", "Off")
                    highlighted: settings.wifiOn
                    onClicked: settings.openPage("wifi")
                }

                SettingsItem {
                    objectName: "settingsBluetooth"
                    visible: settings.hasBluetooth
                    iconText: "󰂯"
                    title: "Bluetooth"
                    subtitle: settings.btOn ? UiState.tr("Включён", "On") : UiState.tr("Выключен", "Off")
                    highlighted: settings.btOn
                    onClicked: settings.openPage("bluetooth")
                }

                SettingsItem {
                    objectName: "settingsSound"
                    iconText: "󰕾"
                    title: UiState.tr("Звук", "Sound")
                    subtitle: settings.volume + "% · 󰍬 " + settings.micVolume + "%"
                    onClicked: settings.openPage("volume")
                }

                SettingsItem {
                    objectName: "settingsBrightness"
                    visible: settings.hasBacklight
                    iconText: "󰃟"
                    title: UiState.tr("Яркость", "Brightness")
                    subtitle: settings.brightness + "%"
                    onClicked: settings.openPage("brightness")
                }

                SettingsItem {
                    objectName: "settingsPower"
                    visible: settings.hasProfiles
                    iconText: settings.powerProfile === "performance"
                        ? "󰓅"
                        : (settings.powerProfile === "power-saver" ? "󰌪" : "󰘗")
                    title: UiState.tr("Заряд", "Power")
                    subtitle: settings.batteryPct.toFixed(0) + "% · " +
                        (settings.powerProfile === "performance"
                            ? UiState.tr("Производительный", "Performance")
                            : (settings.powerProfile === "power-saver" ? UiState.tr("Экономия", "Power saver") : UiState.tr("Баланс", "Balanced")))
                    onClicked: settings.openPage("power")
                }

                SettingsItem {
                    objectName: "settingsScreenshot"
                    Layout.columnSpan: settings.oddTiles ? 2 : 1
                    iconText: "󰹑"
                    title: UiState.tr("Скриншот", "Screenshot")
                    subtitle: UiState.tr("Меню снимков экрана", "Screenshot menu")
                    onClicked: settings.takeScreenshot()
                }
            }

            TrayStrip {
                id: trayStrip

                windowX: settings.anchorWindow ? settings.anchorWindow.width + BarPlace.bleed(settings.anchorWindow) - settings.width : 0
            }

            TrayMenuPanel {
                objectName: "trayMenuInline"
                Layout.fillWidth: true
                visible: UiState.trayMenuOpen && UiState.settingsOpen
                active: visible
                embedded: true
            }
        }
    }
}
