import QtQuick
import "Theme.qml"
import "UiState.qml"
import "TimeZone.qml"

Item {
    id: root

    property double nowMs: Date.now()

    function currentDate() {
        return TimeZone.shifted(root.nowMs)
    }

    function pad(n) {
        return n < 10 ? "0" + n : "" + n
    }

    readonly property var dateValue: currentDate()
    readonly property int dayOfWeek: dateValue.getUTCDay()
    readonly property bool weekend: dayOfWeek === 0 || dayOfWeek === 6

    readonly property var monthNames: UiState.language === "en"
        ? ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        : ["янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]

    readonly property var weekdays: UiState.language === "en"
        ? ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        : ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]

    implicitWidth: dateLabel.implicitWidth
    implicitHeight: dateLabel.implicitHeight

    Text {
        id: dateLabel
        text: root.dateValue.getUTCDate() + " " +
              root.monthNames[root.dateValue.getUTCMonth()] + " " +
              root.weekdays[root.dayOfWeek]
        color: root.weekend ? Theme.warn : (UiState.calendarPopupOpen ? Theme.accent : Theme.fg)
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.weight: (root.weekend) ? Theme.boldWeight : Font.Normal

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                UiState.closePopups()
                UiState.calendarPopupOpen = true
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.nowMs = Date.now()
    }
}
