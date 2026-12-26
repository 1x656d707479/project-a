import Quickshell
import QtQuick
import "Theme.qml"
import "UiState.qml"
import "TrayState.qml"
import "PopupFrame.qml"
import "BarPlace.qml"

PopupWindow {
    id: popup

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
    implicitWidth: 220 + Theme.fillet
    implicitHeight: content.implicitHeight + 20 + Theme.fillet
    color: "transparent"

    PopupFrame {
        id: frame

        anchors.fill: parent
        rightSide: true
        open: UiState.trayMenuOpen && !UiState.settingsOpen

        TrayMenuPanel {
            id: content

            x: 10
            y: 10
            width: frame.bodyWidth - 20
            active: popup.visible
        }
    }
}
