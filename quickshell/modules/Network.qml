import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "Theme.qml"

RowLayout {
    spacing: 4
    property real rxSpeed: 0
    property real txSpeed: 0
    property var lastRx: 0
    property var lastTx: 0
    property string iface: ""

    Process {
        id: findIface
        command: [PaBin.path, "wifi-iface"]
        running: true
        stdout: SplitParser {
            onRead: (line) => iface = line.trim()
        }
    }

    Process {
        id: readRx
        command: ["cat", "/sys/class/net/" + iface + "/statistics/rx_bytes"]
        stdout: SplitParser {
            onRead: (line) => {
                let rx = parseInt(line)
                if (lastRx > 0) rxSpeed = (rx - lastRx) / 1024
                lastRx = rx
            }
        }
    }
    Process {
        id: readTx
        command: ["cat", "/sys/class/net/" + iface + "/statistics/tx_bytes"]
        stdout: SplitParser {
            onRead: (line) => {
                let tx = parseInt(line)
                if (lastTx > 0) txSpeed = (tx - lastTx) / 1024
                lastTx = tx
            }
        }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: { if (iface.length > 0) { readRx.running = true; readTx.running = true } } }

    Text { text: "󰇚"; font.family: Theme.fontFamily; font.pixelSize: Theme.iconSize; color: Theme.fg }
    Text { text: rxSpeed.toFixed(0) + " KB/s"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; color: Theme.fg }
    Text { text: "󰕒"; font.family: Theme.fontFamily; font.pixelSize: Theme.iconSize; color: Theme.fg }
    Text { text: txSpeed.toFixed(0) + " KB/s"; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; color: Theme.fg }
}
