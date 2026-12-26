import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: field

    property alias text: input.text
    property string placeholder: ""
    property bool secret: false
    readonly property bool inputFocused: input.activeFocus
    property alias validator: input.validator
    property alias inputMethodHints: input.inputMethodHints
    property alias horizontalAlignment: input.horizontalAlignment
    property alias maximumLength: input.maximumLength

    signal edited(string text)
    signal accepted()
    signal editingFinished()

    function focusInput() {
        input.forceActiveFocus()
    }

    Layout.fillWidth: Layout.preferredWidth < 0
    implicitHeight: 34
    radius: Theme.radius(10)
    color: Theme.surfaceInput
    opacity: field.enabled ? 1 : 0.5
    border.width: 1
    border.color: input.activeFocus ? Theme.accent : Theme.popupBorder

    TextInput {
        id: input

        activeFocusOnTab: true
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        echoMode: field.secret ? TextInput.Password : TextInput.Normal
        color: Theme.fg
        selectionColor: Theme.accent
        selectedTextColor: Theme.bg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        clip: true
        onTextEdited: field.edited(text)
        onAccepted: field.accepted()
        onEditingFinished: field.editingFinished()
    }

    Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text.length === 0 && !input.activeFocus
        text: field.placeholder
        color: Theme.subtle
        font.family: Theme.fontFamily
        font.pixelSize: 12
    }
}
