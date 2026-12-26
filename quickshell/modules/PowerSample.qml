import QtQuick

QtObject {
    readonly property bool available: true
    readonly property string currentProfile: "balanced"
    readonly property string batteryText: "78%"
    readonly property string batteryShort: "78%"

    function profileIcon(profile) { return profile === "performance" ? "󱐋" : (profile === "power-saver" ? "󰌪" : "󰓅") }
    function shortName(profile) { return profile === "performance" ? "Max" : (profile === "power-saver" ? "Eco" : "Auto") }
    function profileName(profile) { return shortName(profile) }
    function selectProfile(profile) {}
    function back() {}
}
