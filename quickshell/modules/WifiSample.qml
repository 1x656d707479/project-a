import QtQuick

QtObject {
    readonly property bool wifiOn: true
    readonly property string currentSsid: "Home-5G"
    readonly property string linkSpeed: "866 Mbit/s"
    readonly property string passwordDraft: ""
    readonly property var networks: [
        { ssid: "Office", signal: 90, security: "WPA2", inUse: false, known: true },
        { ssid: "Cafe", signal: 70, security: "", inUse: false, known: false },
        { ssid: "Router-24", signal: 55, security: "WPA2", inUse: false, known: false },
        { ssid: "Guest", signal: 30, security: "WPA2", inUse: false, known: false }
    ]

    function wifiIcon(signal) { return signal >= 80 ? "󰤨" : (signal >= 40 ? "󰤢" : "󰤟") }
    function back() {}
    function toggleWifi() {}
    function connectOpen(ssid) {}
    function connectKnown(ssid) {}
    function askPassword(ssid) {}
    function connectSecure(ssid, password) {}
    function disconnectFrom(ssid) {}
    function forget(ssid) {}
}
