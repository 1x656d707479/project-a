import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

GridLayout {
    id: grid

    property var calendar

    columns: 7
    columnSpacing: 2
    rowSpacing: 2
    uniformCellWidths: true

    Repeater {
        model: grid.calendar.weekdays

        Text {
            required property string modelData
            required property int index

            Layout.fillWidth: true
            Layout.preferredHeight: 20
            textFormat: Text.PlainText
            text: modelData
            color: index >= 5 ? Theme.warn : Theme.subtle
            font.family: Theme.fontFamily
            font.pixelSize: 10
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Repeater {
        model: 42

        Rectangle {
            id: cell

            required property int index
            readonly property int day: grid.calendar.gridDay(index)
            readonly property bool today: grid.calendar.isToday(day)

            Layout.fillWidth: true
            Layout.preferredHeight: 27
            visible: index < 35 || grid.calendar.gridDay(35) > 0
            radius: Theme.radius(8)
            color: today ? Theme.accent : "transparent"

            Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: cell.day > 0 ? cell.day : ""
                color: cell.today ? Theme.bg : (grid.calendar.isWeekend(cell.index) ? Theme.warn : Theme.fg)
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: cell.today ? Theme.boldWeight : Font.Normal
            }
        }
    }
}
