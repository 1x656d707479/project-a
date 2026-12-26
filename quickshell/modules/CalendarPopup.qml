import Quickshell
import QtQuick
import "Theme.qml"
import "UiState.qml"
import "PopupStyle.qml"
import "PopupFrame.qml"
import "BarPlace.qml"

PopupWindow {
    id: panel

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
    implicitWidth: (PopupStyle.view("calendar") === "wide" ? 440 : 320) + Theme.fillet
    implicitHeight: body.implicitHeight + 24 + Theme.fillet
    color: "transparent"

    onVisibleChanged: {
        if (visible) {
            calendar.updateToday()
            calendar.goToday()
        }
    }

    CalendarModel {
        id: calendar

        live: panel.visible
    }

    PopupFrame {
        id: frame

        anchors.fill: parent
        rightSide: true
        open: UiState.calendarPopupOpen

        PopupView {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            values: ({ calendar: calendar })
            view: PopupStyle.view("calendar") === "wide" ? "CalendarViewWide.qml" : "CalendarViewMonth.qml"
        }
    }
}
