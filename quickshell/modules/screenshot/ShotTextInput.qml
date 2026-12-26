import QtQuick
import "../"

TextInput {
    id: input

    readonly property var ed: ShotEditorState
    property Item returnTo: null

    objectName: "shotTextInput"
    visible: ed.editingText
    focus: ed.editingText
    x: ed.textX
    y: ed.textY
    width: Math.max(80, contentWidth + 20)
    color: ed.color
    font.family: Theme.fontFamily
    font.pixelSize: 14 + ed.stroke * 4
    font.weight: Theme.boldWeight
    cursorVisible: true

    onVisibleChanged: {
        if (visible) {
            text = ""
            forceActiveFocus()
        }
    }

    onActiveFocusChanged: {
        if (!activeFocus && visible && ed.editingText)
            ed.commitText(text)
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            input.ed.commitText(text)
        else if (event.key === Qt.Key_Escape)
            input.ed.cancelText()
        else
            return
        if (input.returnTo)
            input.returnTo.forceActiveFocus()
        event.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -4
        color: "transparent"
        border.width: 1
        border.color: Theme.accent
        radius: Theme.radius(4)
    }
}
