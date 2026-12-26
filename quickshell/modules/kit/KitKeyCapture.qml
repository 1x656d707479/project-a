import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: capture

    property string text: ""
    property string placeholder: ""
    property bool capturing: false
    property var down: []
    property var seen: []
    property string preview: ""
    property bool clearable: true

    signal captured(var codes, string label)
    signal cleared()
    signal cancelled()

    function start() {
        down = []
        seen = []
        preview = ""
        capturing = true
        forceActiveFocus()
    }

    function stop() {
        capturing = false
        down = []
        seen = []
        preview = ""
    }

    function finish() {
        const codes = seen.slice()
        const label = KeyNames.describe(codes)
        stop()
        if (codes.length > 0)
            captured(codes, label)
    }

    Layout.fillWidth: true
    implicitHeight: 34
    radius: Theme.radius(10)
    color: capturing ? Theme.surfaceSelected : (hover.containsMouse ? Theme.surfaceHover : Theme.surfaceInput)
    border.width: activeFocus || capturing ? 2 : 1
    border.color: activeFocus || capturing ? Theme.accent : Theme.popupBorder
    activeFocusOnTab: true

    onActiveFocusChanged: {
        if (!activeFocus && capturing)
            stop()
    }

    Keys.onPressed: (event) => {
        if (!capturing) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                start()
                event.accepted = true
            } else if (clearable && (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace)) {
                cleared()
                event.accepted = true
            }
            return
        }
        event.accepted = true
        if (event.isAutoRepeat)
            return
        const code = event.nativeScanCode
        if (event.key === Qt.Key_Escape && down.length === 0) {
            stop()
            cancelled()
            return
        }
        if (code <= 0)
            return
        if (down.indexOf(code) < 0)
            down = down.concat([code])
        if (seen.indexOf(code) < 0)
            seen = seen.concat([code])
        preview = KeyNames.describe(seen)
    }

    Keys.onReleased: (event) => {
        if (!capturing || event.isAutoRepeat)
            return
        event.accepted = true
        const code = event.nativeScanCode
        down = down.filter(c => c !== code)
        const hasPlain = seen.some(c => !KeyNames.isModifierKey(c))
        if (hasPlain || down.length === 0)
            finish()
    }

    Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        text: capture.capturing ? (capture.preview.length > 0 ? capture.preview : capture.placeholder) : (capture.text.length > 0 ? capture.text : "—")
        color: capture.capturing && capture.preview.length === 0 ? Theme.dim : Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        font.weight: (!capture.capturing && capture.text.length > 0) ? Theme.boldWeight : Font.Normal
        elide: Text.ElideRight
    }

    MouseArea {
        id: hover

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: capture.start()
    }
}
