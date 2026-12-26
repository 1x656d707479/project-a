import QtQuick
import "UiState.qml"

Row {
    id: arrows

    property var calendar

    spacing: 4

    AudioButton {
        objectName: "calendarPrevious"
        width: 28
        height: 28
        filled: true
        glyph: "󰅁"
        name: UiState.tr("Предыдущий месяц", "Previous month")
        onClicked: arrows.calendar.changeMonth(-1)
    }

    AudioButton {
        objectName: "calendarToday"
        width: 28
        height: 28
        filled: true
        glyph: "󰃭"
        name: UiState.tr("Сегодня", "Today")
        onClicked: arrows.calendar.goToday()
    }

    AudioButton {
        objectName: "calendarNext"
        width: 28
        height: 28
        filled: true
        glyph: "󰅂"
        name: UiState.tr("Следующий месяц", "Next month")
        onClicked: arrows.calendar.changeMonth(1)
    }
}
