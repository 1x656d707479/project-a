import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

RowLayout {
    id: view

    property var calendar

    spacing: 10

    Rectangle {
        Layout.preferredWidth: 108
        Layout.fillHeight: true
        radius: Theme.radius(10)
        color: Theme.surface

        Column {
            anchors.centerIn: parent
            width: parent.width - 8

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: view.calendar.weekdayName
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: view.calendar.todayDate
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 42
                font.weight: Theme.boldWeight
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: UiState.tr("неделя ", "week ") + view.calendar.weekNumber
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6

        RowLayout {
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: view.calendar.monthNames[view.calendar.viewMonth] + " " + view.calendar.viewYear
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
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
}
