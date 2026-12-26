import QtQuick
import "UiState.qml"
import "TimeZone.qml"

Item {
    id: calendar

    property bool live: false
    property int viewYear: 0
    property int viewMonth: 0
    property var currentMoment: new Date()
    property int todayYear: 0
    property int todayMonth: 0
    property int todayDate: 0

    readonly property var monthNames: UiState.language === "en"
        ? ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        : ["Январь", "Февраль", "Март", "Апрель", "Май", "Июнь", "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"]

    readonly property var weekdays: UiState.language === "en"
        ? ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        : ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    function updateToday() {
        const shifted = TimeZone.shifted(Date.now())
        todayYear = shifted.getUTCFullYear()
        todayMonth = shifted.getUTCMonth()
        todayDate = shifted.getUTCDate()

        if (!calendar.live) {
            viewYear = todayYear
            viewMonth = todayMonth
        }
        currentMoment = shifted
    }

    function monthDays(year, month) {
        return new Date(Date.UTC(year, month + 1, 0)).getUTCDate()
    }

    function firstDayMonday(year, month) {
        const sundayBased = new Date(Date.UTC(year, month, 1)).getUTCDay()
        return (sundayBased + 6) % 7
    }

    function gridDay(index) {
        const day = index - firstDayMonday(viewYear, viewMonth) + 1
        return day >= 1 && day <= monthDays(viewYear, viewMonth) ? day : 0
    }

    function changeMonth(delta) {
        let d = new Date(Date.UTC(viewYear, viewMonth + delta, 1))
        viewYear = d.getUTCFullYear()
        viewMonth = d.getUTCMonth()
    }

    function goToday() {
        viewYear = todayYear
        viewMonth = todayMonth
    }

    function isWeekend(gridIndex) {
        const weekday = gridIndex % 7
        return weekday >= 5
    }

    function isToday(day) {
        return day === todayDate && viewYear === todayYear && viewMonth === todayMonth
    }

    readonly property int weekNumber: {
        const date = new Date(Date.UTC(todayYear, todayMonth, todayDate))
        const day = (date.getUTCDay() + 6) % 7
        date.setUTCDate(date.getUTCDate() - day + 3)
        const first = new Date(Date.UTC(date.getUTCFullYear(), 0, 4))
        return 1 + Math.round(((date - first) / 86400000 - 3 + (first.getUTCDay() + 6) % 7) / 7)
    }
    readonly property string weekdayName: {
        const names = UiState.language === "en"
            ? ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
            : ["воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"]
        return names[new Date(Date.UTC(todayYear, todayMonth, todayDate)).getUTCDay()]
    }

    Component.onCompleted: {
        updateToday()
        goToday()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: calendar.updateToday()
    }
}
