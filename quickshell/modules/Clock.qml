import QtQuick
import "Theme.qml"
import "UiState.qml"
import "TimeZone.qml"

Text {
    id: clock

    property double nowMs: Date.now()
    signal clicked()

    function pad(n) { return n < 10 ? "0" + n : "" + n }

    function format(ms) {
        const d = TimeZone.shifted(ms)
        let hours = d.getUTCHours()
        let suffix = ""
        if (!TimeZone.use24h) {
            suffix = hours >= 12 ? " PM" : " AM"
            hours = hours % 12
            if (hours === 0)
                hours = 12
        }
        return pad(hours) + ":" + pad(d.getUTCMinutes()) + (TimeZone.showSeconds ? ":" + pad(d.getUTCSeconds()) : "") + suffix
    }

    text: format(nowMs)
    color: UiState.timePopupOpen ? Theme.accent : Theme.fg
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: clock.clicked()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: clock.nowMs = Date.now()
    }
}
