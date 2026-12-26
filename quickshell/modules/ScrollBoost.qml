import QtQuick
import "ScrollSettings.qml"

WheelHandler {
    id: handler

    readonly property var view: parent && parent.contentHeight !== undefined ? parent : (parent ? parent.parent : null)
    property NumberAnimation glide: NumberAnimation {
        target: handler.view
        property: "contentY"
        duration: 140
        easing.type: Easing.OutCubic
    }

    enabled: view !== null && view.contentHeight > view.height + 1
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null
    onWheel: (event) => {
        const f = handler.view
        if (!f || f.contentHeight <= f.height + 1 || event.angleDelta.y === 0 && event.pixelDelta.y === 0) {
            event.accepted = false
            return
        }
        const touch = event.phase !== Qt.NoScrollPhase && event.pixelDelta.y !== 0
        const delta = touch ? -event.pixelDelta.y * ScrollSettings.touchGain : -event.angleDelta.y / 120 * ScrollSettings.notch
        const low = f.originY
        const high = Math.max(low, f.originY + f.contentHeight - f.height)
        const base = glide.running ? glide.to : f.contentY
        const next = Math.max(low, Math.min(high, base + delta))
        if (Math.abs(next - f.contentY) < 0.5 && !glide.running) {
            event.accepted = false
            return
        }
        f.cancelFlick()
        glide.stop()
        if (touch) {
            f.contentY = next
        } else {
            glide.from = f.contentY
            glide.to = next
            glide.start()
        }
        event.accepted = true
    }
}
