import Quickshell
import QtQuick
import "Theme.qml"
import "UiState.qml"
import "PowerState.qml"
import "PopupFrame.qml"
import "BarPlace.qml"
import "PopupStyle.qml"

PopupWindow {
    id: panel

    property var anchorWindow
    property int current: 0
    readonly property var letters: ({ "l": "lock", "д": "lock", "s": "sleep", "ы": "sleep", "e": "logout", "у": "logout", "r": "reboot", "к": "reboot", "p": "shutdown", "з": "shutdown" })

    function handle(key, text) {
        const count = PowerState.actions.length
        if (key === Qt.Key_Down || key === Qt.Key_Right) {
            current = Math.min(count - 1, current + 1)
        } else if (key === Qt.Key_Up || key === Qt.Key_Left) {
            current = Math.max(0, current - 1)
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            PowerState.request(PowerState.actions[current].id)
        } else if (letters[String(text).toLowerCase()] !== undefined) {
            PowerState.request(letters[String(text).toLowerCase()])
        } else {
            return false
        }
        return true
    }

    readonly property real fullWidth: 230 + 2 * Theme.fillet
    readonly property real wantedX: Math.round(PowerState.anchorX - fullWidth / 2)
    readonly property bool flatLeft: wantedX < 2 * Theme.fillet

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? (flatLeft ? -BarPlace.bleed(anchorWindow) : Math.min(anchorWindow.width - width, wantedX)) : 0
    anchor.rect.y: BarPlace.below(anchorWindow)
    anchor.adjustment: PopupAdjustment.None
    implicitWidth: flatLeft ? 230 + Theme.fillet : fullWidth
    implicitHeight: body.implicitHeight + 20 + (flatLeft ? Theme.fillet : 0)
    color: "transparent"
    onVisibleChanged: if (visible) current = 0

    PopupFrame {
        id: frame

        anchors.fill: parent
        centered: true
        flatLeft: panel.flatLeft
        open: UiState.powerMenuOpen

        Item {
            objectName: "powerMenuList"
            x: 10
            y: 10
            width: frame.bodyWidth - 20
            height: body.implicitHeight
            focus: panel.visible
            Keys.onPressed: (event) => event.accepted = panel.handle(event.key, event.text)

            PopupView {
                id: body

                width: parent.width
                view: PopupStyle.view("session") === "tiles" ? "SessionViewTiles.qml" : "SessionViewList.qml"

                Binding {
                    target: body.item
                    property: "current"
                    value: panel.current
                    when: body.item !== null
                }
            }
        }
    }
}
