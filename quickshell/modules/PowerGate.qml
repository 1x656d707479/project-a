pragma Singleton
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import QtQuick
import "."
import "system"

Scope {
    id: root

    readonly property real batteryLimit: 20
    readonly property int idleSeconds: 120

    readonly property real percent: UPower.displayDevice.percentage <= 1 ? UPower.displayDevice.percentage * 100 : UPower.displayDevice.percentage
    readonly property bool lowBattery: UPower.onBattery && UPower.displayDevice.isPresent && percent < batteryLimit
    readonly property bool saverProfile: UiState.powerProfile === "power-saver"
    readonly property bool lowPower: lowBattery || saverProfile
    readonly property bool idle: monitor.isIdle
    readonly property bool reducedMotion: AccessibilitySettings.values.reduceMotion === true

    readonly property bool batteryPause: SurfaceStyle.autoBattery && lowPower
    readonly property bool idlePause: SurfaceStyle.autoIdle && idle
    readonly property bool motionOffPause: SurfaceStyle.autoMotion && reducedMotion

    readonly property bool motionPaused: batteryPause || idlePause || motionOffPause
    readonly property bool samplingPaused: batteryPause || idlePause

    IdleMonitor {
        id: monitor

        enabled: SurfaceStyle.autoIdle
        timeout: root.idleSeconds
        respectInhibitors: true
    }
}
