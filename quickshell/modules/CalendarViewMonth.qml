import QtQuick
import QtQuick.Layouts
import "Theme.qml"

ColumnLayout {
    id: view

    property var calendar

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Text {
            textFormat: Text.PlainText
            text: view.calendar.todayDate
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 30
            font.weight: Theme.boldWeight
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: view.calendar.weekdayName
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: view.calendar.monthNames[view.calendar.viewMonth] + " " + view.calendar.viewYear
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        CalendarArrows {
            calendar: view.calendar
        }
    }

    CalendarGrid {
        Layout.fillWidth: true
        calendar: view.calendar
    }
}
