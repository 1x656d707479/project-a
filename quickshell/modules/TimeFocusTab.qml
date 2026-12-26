import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "TimeState.qml"
import "kit"

Rectangle {
    id: panel

    property string focusMinutesText: Math.round(TimeState.focusDurationSec / 60).toString()
    property string breakMinutesText: Math.round(TimeState.breakDurationSec / 60).toString()
    property string cyclesText: TimeState.totalCycles.toString()
    property string focusDescriptionText: TimeState.focusDescription
    readonly property bool locked: TimeState.focusRunning || TimeState.focusStarting

    Layout.fillWidth: true
    implicitHeight: focusContent.implicitHeight + 18
    Layout.preferredHeight: implicitHeight
    radius: Theme.radius(12)
    color: Theme.surface

    function startFocus() {
        let focus = parseInt(focusMinutesText, 10)
        let pause = parseInt(breakMinutesText, 10)
        let cycles = parseInt(cyclesText, 10)

        if (!isFinite(focus) || focus <= 0) focus = 25
        if (!isFinite(pause) || pause <= 0) pause = 5
        if (!isFinite(cycles) || cycles <= 0) cycles = 4

        focusMinutesText = focus.toString()
        breakMinutesText = pause.toString()
        cyclesText = cycles.toString()

        TimeState.startFocus(focus, pause, cycles, focusDescriptionText)
    }

    ColumnLayout {
        id: focusContent

        anchors.fill: parent
        anchors.margins: 9
        spacing: 7

        Text {
            text: UiState.tr("Концентрация", "Focus")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Theme.boldWeight
        }

        Text {
            Layout.fillWidth: true
            text: TimeState.focusRunning
                  ? (TimeState.focusPhase === "focus"
                     ? UiState.tr("Уведомления подавлены", "Notifications are suppressed")
                     : UiState.tr("Сейчас можно отдохнуть", "You can take a break now"))
                  : UiState.tr("Фокус → пауза → следующий цикл", "Focus → break → next cycle")
            color: TimeState.focusRunning && TimeState.focusPhase === "focus" ? Theme.warn : Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                KitField {
                    objectName: "focusMinutes"
                    Layout.fillWidth: true
                    enabled: !panel.locked
                    text: panel.focusMinutesText
                    horizontalAlignment: TextInput.AlignRight
                    maximumLength: 3
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]*/ }
                    onEdited: value => panel.focusMinutesText = value
                    onAccepted: panel.startFocus()
                }

                Text {
                    text: UiState.tr("фокус, мин", "focus, min")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                KitField {
                    objectName: "focusBreak"
                    Layout.fillWidth: true
                    enabled: !panel.locked
                    text: panel.breakMinutesText
                    horizontalAlignment: TextInput.AlignRight
                    maximumLength: 3
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]*/ }
                    onEdited: value => panel.breakMinutesText = value
                    onAccepted: panel.startFocus()
                }

                Text {
                    text: UiState.tr("пауза, мин", "break, min")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                KitField {
                    objectName: "focusCycles"
                    Layout.fillWidth: true
                    enabled: !panel.locked
                    text: panel.cyclesText
                    horizontalAlignment: TextInput.AlignRight
                    maximumLength: 2
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]*/ }
                    onEdited: value => panel.cyclesText = value
                    onAccepted: panel.startFocus()
                }

                Text {
                    text: UiState.tr("циклы", "cycles")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }
        }

        KitField {
            objectName: "focusDescription"
            Layout.fillWidth: true
            enabled: !panel.locked
            text: panel.focusDescriptionText
            placeholder: UiState.tr("Задача, необязательно", "Task, optional")
            maximumLength: 60
            onEdited: value => panel.focusDescriptionText = value
            onAccepted: panel.startFocus()
        }

        KitButton {
            objectName: "focusToggle"
            Layout.fillWidth: true
            primary: !TimeState.focusRunning
            danger: TimeState.focusRunning
            active: !TimeState.focusStarting
            label: TimeState.focusRunning ? UiState.tr("Стоп", "Stop") : UiState.tr("Старт", "Start")
            onClicked: TimeState.focusRunning ? TimeState.stopFocus() : panel.startFocus()
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: Theme.radius(9)
            color: Theme.surfaceRow
            visible: TimeState.focusRunning

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: Theme.radius(8)
                    color: TimeState.focusPhase === "focus" ? Theme.warn : Theme.ok

                    Text {
                        anchors.centerIn: parent
                        text: TimeState.focusPhase === "focus" ? "󰒲" : "󰒓"
                        color: Theme.bg
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: TimeState.focusPhase === "focus"
                              ? UiState.tr("Работа", "Work")
                              : UiState.tr("Время отдохнуть", "Break time")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: TimeState.focusPhase === "focus"
                              ? UiState.tr("Уведомления отключены на время фокуса", "Notifications are muted while focusing")
                              : UiState.tr("Уведомления снова доступны", "Notifications available again")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                Text {
                    text: TimeState.formatMs(TimeState.focusRemainingMs)
                    color: TimeState.focusPhase === "focus" ? Theme.warn : Theme.ok
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Theme.boldWeight
                }
            }
        }
    }
}

