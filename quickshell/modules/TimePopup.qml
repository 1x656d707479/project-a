import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "TimeState.qml"
import "TimeZone.qml"
import "WorldClock.qml"
import "kit"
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
    implicitWidth: Theme.popupWidth + Theme.fillet
    implicitHeight: bodyHeight + Theme.fillet
    color: "transparent"

    readonly property int bodyHeight: 440
    property double nowMs: Date.now()
    readonly property var shifted: TimeZone.shifted(nowMs)
    readonly property var monthNames: UiState.language === "en"
        ? ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        : ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]
    readonly property var weekdayNames: UiState.language === "en"
        ? ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        : ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"]
    readonly property string timeText: {
        let h = shifted.getUTCHours()
        const m = shifted.getUTCMinutes()
        const mm = m < 10 ? "0" + m : "" + m
        if (TimeZone.use24h)
            return (h < 10 ? "0" + h : "" + h) + ":" + mm
        const suffix = h >= 12 ? " PM" : " AM"
        h = h % 12 || 12
        return h + ":" + mm + suffix
    }
    readonly property string dateText: UiState.language === "en"
        ? weekdayNames[shifted.getUTCDay()] + ", " + monthNames[shifted.getUTCMonth()] + " " + shifted.getUTCDate()
        : weekdayNames[shifted.getUTCDay()] + ", " + shifted.getUTCDate() + " " + monthNames[shifted.getUTCMonth()]
    readonly property string currentTab: WorldClock.lastTab
    readonly property var tabDefs: [
        { id: "timers", label: UiState.tr("Таймеры", "Timers") },
        { id: "focus", label: UiState.tr("Фокус", "Focus") },
        { id: "world", label: UiState.tr("Мировое время", "World time") }
    ]

    function selectTab(id) {
        WorldClock.setTab(id)
    }

    function stepTab(delta, from) {
        const i = tabDefs.findIndex(t => t.id === from)
        const next = tabDefs[(i + delta + tabDefs.length) % tabDefs.length].id
        selectTab(next)
        const item = tabRepeater.itemAt(tabDefs.findIndex(t => t.id === next))
        if (item)
            item.forceActiveFocus()
    }

    function ensureVisible(item) {
        if (!item)
            return
        let node = item
        while (node && node !== contentColumn)
            node = node.parent
        if (!node)
            return
        const top = item.mapToItem(scroller.contentItem, 0, 0).y
        const bottom = top + item.height
        if (top < scroller.contentY)
            scroller.contentY = Math.max(0, top - 9)
        else if (bottom > scroller.contentY + scroller.height)
            scroller.contentY = Math.min(Math.max(0, scroller.contentHeight - scroller.height), bottom - scroller.height + 9)
    }

    onVisibleChanged: if (visible) nowMs = Date.now()

    Timer {
        interval: 1000
        running: panel.visible
        repeat: true
        onTriggered: panel.nowMs = Date.now()
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        rightSide: true
        open: UiState.timePopupOpen

        Connections {
            target: contentColumn.Window.window
            ignoreUnknownSignals: true

            function onActiveFocusItemChanged() {
                panel.ensureVisible(contentColumn.Window.window.activeFocusItem)
            }
        }

        Flickable {
            id: scroller

            ScrollBoost {}
            anchors.fill: parent
            contentWidth: width
            contentHeight: contentColumn.implicitHeight + 18
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: contentColumn
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 9
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        objectName: "timeHeaderClock"
                        text: panel.timeText
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.weight: Theme.boldWeight
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: panel.dateText
                            textFormat: Text.PlainText
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: TimeZone.zone
                            textFormat: Text.PlainText
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }
                }

                RowLayout {
                    objectName: "timeTabs"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    spacing: 6

                    Repeater {
                        id: tabRepeater

                        model: panel.tabDefs

                        KitTab {
                            required property var modelData

                            objectName: "timeTab_" + modelData.id
                            Layout.fillWidth: true
                            label: modelData.label
                            picked: panel.currentTab === modelData.id
                            onClicked: panel.selectTab(modelData.id)
                            Keys.onLeftPressed: panel.stepTab(-1, modelData.id)
                            Keys.onRightPressed: panel.stepTab(1, modelData.id)
                        }
                    }
                }

                TimeTimersTab {
                    objectName: "timeTimersTab"
                    visible: panel.currentTab === "timers"
                }

                TimeFocusTab {
                    objectName: "timeFocusTab"
                    visible: panel.currentTab === "focus"
                }

                TimeWorldTab {
                    objectName: "timeWorldTab"
                    visible: panel.currentTab === "world"
                }
            }
        }

        Rectangle {
            objectName: "timeScrollBar"
            visible: scroller.contentHeight > scroller.height + 1
            anchors.right: parent.right
            anchors.rightMargin: frame.rightInset + 2
            width: 3
            radius: width / 2
            color: Theme.dim
            opacity: 0.7
            y: scroller.contentHeight > 0 ? 4 + (scroller.height - 8) * scroller.contentY / scroller.contentHeight : 0
            height: scroller.contentHeight > 0 ? Math.max(24, (scroller.height - 8) * scroller.height / scroller.contentHeight) : 0
        }
    }
}
