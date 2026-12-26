import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "TimeZone.qml"
import "WorldClock.qml"
import "kit"

ColumnLayout {
    id: tab

    property double nowMs: Date.now()
    property string query: ""
    readonly property var results: WorldClock.search(query, 6)

    Layout.fillWidth: true
    spacing: 8

    function dayLabel(delta) {
        if (delta > 0)
            return UiState.tr("завтра", "tomorrow")
        if (delta < 0)
            return UiState.tr("вчера", "yesterday")
        return UiState.tr("сегодня", "today")
    }

    function diffLabel(zone) {
        const minutes = WorldClock.diffMinutes(zone)
        if (!WorldClock.hasOffset(zone))
            return ""
        if (minutes === 0)
            return UiState.tr("как у вас", "same as you")
        const hours = Math.abs(minutes) / 60
        const text = Number.isInteger(hours) ? hours.toString() : hours.toFixed(1).replace(".0", "")
        return (minutes > 0 ? "+" : "−") + text + UiState.tr(" ч", " h")
    }

    function add(zone) {
        if (WorldClock.addCity(zone)) {
            searchField.text = ""
            query = ""
        }
        searchField.focusInput()
    }

    function remove(zone) {
        WorldClock.removeCity(zone)
        searchField.focusInput()
    }

    onVisibleChanged: {
        if (visible) {
            nowMs = Date.now()
            TimeZone.loadZones()
            WorldClock.refreshOffsets()
        }
    }

    Timer {
        interval: 1000
        running: tab.visible
        repeat: true
        onTriggered: tab.nowMs = Date.now()
    }

    Timer {
        interval: 60000
        running: tab.visible
        repeat: true
        onTriggered: WorldClock.refreshOffsets()
    }

    KitField {
        id: searchField

        objectName: "worldSearch"
        Layout.fillWidth: true
        placeholder: UiState.tr("Добавить город или страну (латиницей)", "Add a city or region (Latin letters)")
        maximumLength: 40
        onEdited: text => tab.query = text
        onAccepted: if (tab.results.length > 0) tab.add(tab.results[0])
        Keys.onDownPressed: if (resultsRepeater.count > 0) resultsRepeater.itemAt(0).forceActiveFocus()
    }

    ColumnLayout {
        id: resultsColumn

        Layout.fillWidth: true
        spacing: 4
        visible: tab.query.trim().length > 0

        Repeater {
            id: resultsRepeater

            model: tab.results

            Rectangle {
                id: hit

                required property string modelData
                required property int index

                objectName: "worldResult_" + index
                Layout.fillWidth: true
                implicitHeight: 38
                radius: Theme.radius(10)
                color: hitMouse.containsMouse || activeFocus ? Theme.surfaceHover : Theme.surfaceRow
                border.width: activeFocus ? 2 : 0
                border.color: Theme.accent
                activeFocusOnTab: true

                Keys.onReturnPressed: tab.add(hit.modelData)
                Keys.onEnterPressed: tab.add(hit.modelData)
                Keys.onSpacePressed: tab.add(hit.modelData)
                Keys.onDownPressed: if (index + 1 < resultsRepeater.count) resultsRepeater.itemAt(index + 1).forceActiveFocus()
                Keys.onUpPressed: index > 0 ? resultsRepeater.itemAt(index - 1).forceActiveFocus() : searchField.focusInput()

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10

                    Text {
                        Layout.fillWidth: true
                        text: WorldClock.cityName(hit.modelData)
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }

                    Text {
                        text: WorldClock.regionName(hit.modelData)
                        textFormat: Text.PlainText
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }

                MouseArea {
                    id: hitMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tab.add(hit.modelData)
                }
            }
        }

        Text {
            objectName: "worldNoResults"
            visible: tab.results.length === 0
            Layout.fillWidth: true
            text: TimeZone.zones.length === 0
                  ? UiState.tr("Список часовых поясов загружается или недоступен", "The time zone list is loading or unavailable")
                  : UiState.tr("Ничего не найдено. Названия берутся из часовых поясов системы, например Berlin, Tokyo, America.", "Nothing found. Names come from the system time zones, for example Berlin, Tokyo, America.")
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }

    Text {
        text: WorldClock.cities.length > 0
              ? UiState.tr("Города · ", "Cities · ") + WorldClock.cities.length
              : UiState.tr("Города", "Cities")
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 13
        font.weight: Theme.boldWeight
    }

    Text {
        objectName: "worldEmpty"
        visible: WorldClock.cities.length === 0
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: UiState.tr("Городов пока нет. Найдите город выше: здесь появится его время и разница с вашим.", "No cities yet. Search above to add a city and see its time and the difference from yours.")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: WorldClock.cities

        Rectangle {
            id: row

            required property string modelData
            required property int index

            objectName: "worldRow_" + index
            Layout.fillWidth: true
            implicitHeight: 48
            radius: Theme.radius(10)
            color: Theme.surfaceRow
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true

            Keys.onDeletePressed: tab.remove(row.modelData)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 6
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 10
                    Layout.preferredHeight: 10
                    radius: width / 2
                    color: WorldClock.isDay(row.modelData, tab.nowMs) ? Theme.warn : Theme.subtle
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: WorldClock.cityName(row.modelData)
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Theme.boldWeight
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: WorldClock.hasOffset(row.modelData)
                              ? WorldClock.regionName(row.modelData) + " · " + tab.dayLabel(WorldClock.dayDelta(row.modelData, tab.nowMs)) + " · " + tab.diffLabel(row.modelData)
                              : UiState.tr("пояс не найден", "zone not found")
                        textFormat: Text.PlainText
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: WorldClock.timeText(row.modelData, tab.nowMs)
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    font.weight: Theme.boldWeight
                }

                KitIconButton {
                    objectName: "worldRemove_" + row.index
                    glyph: "×"
                    name: UiState.tr("Убрать город", "Remove city")
                    onClicked: tab.remove(row.modelData)
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        text: UiState.tr("Города хранятся в файле состояния оболочки, не в настройках.", "Cities are kept in the shell state file, not in settings.")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }
}
