import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

RowLayout {
    spacing: 4

    property real rawPct: UPower.displayDevice.percentage
    property real pct: rawPct <= 1 ? rawPct * 100 : rawPct

    Text {
        text: {
            if (UiState.powerProfile === "performance") return "󰓅"
            if (UiState.powerProfile === "power-saver") return "󰌪"
            if (pct > 80) return "󰁹"
            if (pct > 50) return "󰂀"
            if (pct > 20) return "󰁾"
            return "󰁻"
        }
        font.family: Theme.fontFamily
        font.pixelSize: Theme.iconSize
        color: pct < 20 ? Theme.danger : Theme.fg
    }
    Text {
        text: pct.toFixed(0) + "%"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: Theme.fg
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            UiState.powerProfileOpen = !UiState.powerProfileOpen
            UiState.settingsOpen = false
            UiState.volumePanelOpen = false
            UiState.brightnessPanelOpen = false
            UiState.wifiPopupOpen = false
            UiState.bluetoothPopupOpen = false
        }
    }
}
