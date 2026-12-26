import Quickshell
import Quickshell.Services.Polkit
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    readonly property bool asking: agent.isActive && agent.flow !== null

    PolkitAgent {
        id: agent
    }

    Connections {
        target: agent

        function onFlowChanged() {
            field.text = ""
            if (agent.isActive)
                focusTimer.restart()
        }
    }

    Connections {
        target: agent.flow

        function onIsResponseRequiredChanged() {
            if (agent.flow && agent.flow.isResponseRequired)
                focusTimer.restart()
        }
    }

    Timer {
        id: focusTimer

        interval: 150
        onTriggered: field.forceActiveFocus()
    }

    FloatingWindow {
        id: window

        visible: root.asking
        title: UiState.tr("Требуется авторизация", "Authentication required")
        color: Theme.popupBg
        implicitWidth: 460
        implicitHeight: column.implicitHeight + 40
        minimumSize: Qt.size(460, column.implicitHeight + 40)
        maximumSize: Qt.size(460, column.implicitHeight + 40)
        onClosed: {
            if (agent.isActive && agent.flow)
                agent.flow.cancelAuthenticationRequest()
        }

        function accept() {
            if (!agent.flow || !agent.flow.isResponseRequired)
                return
            const text = field.text
            field.text = ""
            agent.flow.submit(text)
        }

        function cancel() {
            field.text = ""
            if (agent.flow)
                agent.flow.cancelAuthenticationRequest()
        }

        ColumnLayout {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            spacing: 12

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: UiState.tr("Требуется авторизация", "Authentication required")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Theme.boldWeight
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: agent.flow ? agent.flow.message : ""
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: !!agent.flow && agent.flow.actionId.length > 0
                text: UiState.tr("Действие: ", "Action: ") + (agent.flow ? agent.flow.actionId : "")
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideMiddle
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: !!agent.flow && agent.flow.supplementaryMessage.length > 0
                text: agent.flow ? agent.flow.supplementaryMessage : ""
                color: agent.flow && agent.flow.supplementaryIsError ? Theme.danger : Theme.accent
                font.family: Theme.fontFamily
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: !!agent.flow && agent.flow.isResponseRequired
                text: agent.flow && agent.flow.inputPrompt.length > 0 ? agent.flow.inputPrompt : UiState.tr("Пароль", "Password")
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                visible: !!agent.flow && agent.flow.isResponseRequired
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
                    echoMode: agent.flow && agent.flow.responseVisible ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    clip: true
                    onAccepted: window.accept()
                    Keys.onEscapePressed: window.cancel()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item {
                    Layout.fillWidth: true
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
                        onClicked: window.cancel()
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: okText.implicitWidth + 32
                    visible: !!agent.flow && agent.flow.isResponseRequired
                    radius: Theme.radius(9)
                    color: Theme.accent
                    opacity: okMouse.containsMouse ? 0.9 : 1

                    Text {
                        id: okText

                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: UiState.tr("Подтвердить", "Authenticate")
                        color: Theme.bg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                    }

                    MouseArea {
                        id: okMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: window.accept()
                    }
                }
            }
        }
    }
}
