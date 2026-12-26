import QtQuick

QtObject {
    readonly property bool btOn: true
    readonly property var pairedDevices: [
        { mac: "1", name: "Headphones", connected: true, paired: true },
        { mac: "2", name: "Mouse", connected: true, paired: true },
        { mac: "3", name: "Keyboard", connected: false, paired: true }
    ]
    readonly property var availableDevices: [{ mac: "4", name: "Speaker", connected: false, paired: false }]

    function batteryOf(mac) { return mac === "1" ? 80 : (mac === "2" ? 45 : -1) }
    function iconOf(mac) { return mac === "1" ? "󰋋" : (mac === "2" ? "󰍽" : (mac === "3" ? "󰌌" : "󰓃")) }
    function back() {}
    function toggleBluetooth() {}
    function toggleDevice(device) {}
    function forget(mac) {}
    function pair(mac) {}
}
