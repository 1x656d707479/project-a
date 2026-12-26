import QtQuick
import QtQuick.Layouts
import "Theme.qml"

RowLayout {
    id: row

    property var audio
    property bool input: false
    readonly property var devices: input ? audio.sources : audio.sinks
    readonly property var chosen: input ? audio.mic : audio.out

    spacing: 6

    Text {
        Layout.preferredWidth: 18
        horizontalAlignment: Text.AlignHCenter
        text: row.input ? "󰍬" : "󰕾"
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 15
    }

    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        orientation: ListView.Horizontal
        clip: true
        spacing: 4
        model: row.devices

        delegate: PopupChoiceButton {
            id: segment

            required property var modelData
            required property int index

            width: Math.max(110, Math.floor((ListView.view.width - 4 * (ListView.view.count - 1)) / Math.max(1, ListView.view.count)))
            height: 34
            text: row.audio.label(modelData)
            picked: modelData === row.chosen
            onActiveFocusChanged: if (activeFocus) ListView.view.positionViewAtIndex(index, ListView.Contain)
            onClicked: row.audio.setDefault(modelData)
        }
    }
}
