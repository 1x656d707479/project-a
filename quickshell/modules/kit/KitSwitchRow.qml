import QtQuick
import QtQuick.Layouts
import "../"

RowLayout {
    id: switchRow

    property string label: ""
    property string hint: ""
    property bool checked: false
    property bool active: true

    signal toggled(bool value)

    Layout.fillWidth: true
    spacing: 12
    opacity: active ? 1 : 0.5

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 1

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: switchRow.label
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Text {
            textFormat: Text.PlainText
            visible: switchRow.hint.length > 0
            Layout.fillWidth: true
            text: switchRow.hint
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }
    }

    Rectangle {
        id: track

        Layout.preferredWidth: 40
        Layout.preferredHeight: 22
        radius: height / 2
        activeFocusOnTab: switchRow.active
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        color: switchRow.checked ? Theme.accent : Theme.surfaceStrong

        Keys.onReturnPressed: switchRow.flip()
        Keys.onEnterPressed: switchRow.flip()
        Keys.onSpacePressed: switchRow.flip()

        Rectangle {
            width: 16
            height: 16
            radius: width / 2
            y: 3
            x: switchRow.checked ? parent.width - width - 3 : 3
            color: switchRow.checked ? Theme.bg : Theme.fg
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: switchRow.flip()
        }
    }

    function flip() {
        if (active)
            toggled(!checked)
    }
}
