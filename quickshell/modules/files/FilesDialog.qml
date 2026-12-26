import QtQuick
import QtQuick.Layouts
import "../"
import "FilesStyle.qml"

Item {
    id: root

    property string title: ""
    property string text: ""
    property string notice: ""
    property bool withInput: false
    property string inputLabel: ""
    property string inputValue: ""
    property bool withSecond: false
    property string secondLabel: ""
    property string secondValue: ""
    property var choices: []
    property int choiceIndex: 0
    property string confirmLabel: ""
    property bool danger: false
    property bool enterConfirms: true
    property var onAccept: null

    visible: false

    function ask(config) {
        title = config.title || ""
        text = config.text || ""
        notice = config.notice || ""
        withInput = config.input === true
        inputLabel = config.label || ""
        inputValue = config.value || ""
        withSecond = config.second === true
        secondLabel = config.label2 || ""
        secondValue = config.value2 || ""
        choices = config.choices || []
        choiceIndex = config.choice || 0
        confirmLabel = config.confirm || UiState.tr("Подтвердить", "Confirm")
        danger = config.danger === true
        enterConfirms = config.enterConfirms !== false
        onAccept = config.onAccept || null
        visible = true
        second.text = secondValue
        if (withInput) {
            field.text = inputValue
            field.forceActiveFocus()
            field.selectAll()
        } else if (withSecond) {
            second.forceActiveFocus()
            second.selectAll()
        } else {
            card.forceActiveFocus()
        }
    }

    function releaseFocus() {
        card.focus = false
        field.focus = false
        second.focus = false
    }

    function close() {
        releaseFocus()
        visible = false
        onAccept = null
    }

    function accept() {
        const callback = onAccept
        const value = withInput ? field.text : ""
        const value2 = withSecond ? second.text : ""
        const picked = choiceIndex
        close()
        if (callback)
            callback(value, value2, picked)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, 0.65)
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(root.width - 40, 480)
        height: column.implicitHeight + 36
        radius: Theme.radius(14)
        color: Theme.popupBg
        border.width: 1
        border.color: root.danger ? Theme.danger : Theme.popupBorder

        Keys.onEscapePressed: root.close()
        Keys.onReturnPressed: (event) => {
            if (root.enterConfirms || (event.modifiers & Qt.ControlModifier))
                root.accept()
        }
        Keys.onEnterPressed: (event) => {
            if (root.enterConfirms || (event.modifiers & Qt.ControlModifier))
                root.accept()
        }
        Keys.onUpPressed: (event) => {
            if (root.choices.length > 0)
                root.choiceIndex = (root.choiceIndex + root.choices.length - 1) % root.choices.length
            event.accepted = root.choices.length > 0
        }
        Keys.onDownPressed: (event) => {
            if (root.choices.length > 0)
                root.choiceIndex = (root.choiceIndex + 1) % root.choices.length
            event.accepted = root.choices.length > 0
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 12

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: root.title
                color: root.danger ? Theme.danger : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Theme.boldWeight
                wrapMode: Text.WordWrap
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: root.text.length > 0
                text: root.text
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 8
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                visible: root.notice.length > 0
                implicitHeight: noticeText.implicitHeight + 16
                radius: Theme.radius(9)
                color: Theme.surfaceDanger

                Text {
                    id: noticeText

                    textFormat: Text.PlainText
                    anchors.fill: parent
                    anchors.margins: 8
                    text: root.notice
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                    wrapMode: Text.WordWrap
                }
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: root.withInput && root.inputLabel.length > 0
                text: root.inputLabel
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                visible: root.withInput
                radius: Theme.radius(9)
                color: Theme.surfaceInput
                border.width: 1
                border.color: field.activeFocus ? Theme.accent : Theme.popupBorder

                TextInput {
                    id: field

                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    clip: true
                    onAccepted: root.accept()
                    Keys.onEscapePressed: root.close()
                }
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: root.withSecond && root.secondLabel.length > 0
                text: root.secondLabel
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                visible: root.withSecond
                radius: Theme.radius(9)
                color: Theme.surfaceInput
                border.width: 1
                border.color: second.activeFocus ? Theme.accent : Theme.popupBorder

                TextInput {
                    id: second

                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    clip: true
                    onAccepted: root.accept()
                    Keys.onEscapePressed: root.close()
                }
            }

            Flow {
                Layout.fillWidth: true
                visible: root.choices.length > 0
                spacing: 6

                Repeater {
                    model: root.choices

                    delegate: Rectangle {
                        id: choice

                        required property string modelData
                        required property int index

                        readonly property bool picked: root.choiceIndex === index

                        height: 28
                        width: choiceText.implicitWidth + 24
                        radius: FilesStyle.radius(8)
                        color: picked ? Theme.accent : (choiceMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

                        Text {
                            id: choiceText

                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: choice.modelData
                            color: choice.picked ? Theme.bg : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: (choice.picked) ? Theme.boldWeight : Font.Normal
                        }

                        MouseArea {
                            id: choiceMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.choiceIndex = choice.index
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: root.enterConfirms ? "" : UiState.tr("Ctrl+Enter — подтвердить · Esc — отмена", "Ctrl+Enter confirms · Esc cancels")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Rectangle {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: cancelText.implicitWidth + 32
                    radius: Theme.radius(9)
                    color: cancelMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised

                    Text {
                        id: cancelText

                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: UiState.tr("Отмена", "Cancel")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                    }

                    MouseArea {
                        id: cancelMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: confirmText.implicitWidth + 32
                    radius: Theme.radius(9)
                    color: root.danger ? Theme.danger : Theme.accent
                    opacity: confirmMouse.containsMouse ? 0.9 : 1

                    Text {
                        id: confirmText

                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: root.confirmLabel
                        color: Theme.bg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                    }

                    MouseArea {
                        id: confirmMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.accept()
                    }
                }
            }
        }
    }
}
