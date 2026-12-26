import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "TimeState.qml"
import "kit"

ColumnLayout {
    id: tab

    readonly property int maxSeconds: 24 * 60 * 60
    readonly property var presetMinutes: [1, 5, 10, 15, 25, 45]
    readonly property int customSeconds: totalSeconds(hoursField.text, minutesField.text, secondsField.text)

    Layout.fillWidth: true
    spacing: 6

    function toCount(text) {
        const n = parseInt(text, 10)
        return isFinite(n) && n > 0 ? n : 0
    }

    function totalSeconds(hoursText, minutesText, secondsText) {
        return toCount(hoursText) * 3600 + toCount(minutesText) * 60 + toCount(secondsText)
    }

    function durationText(total) {
        const h = Math.floor(total / 3600)
        const m = Math.floor((total % 3600) / 60)
        const s = total % 60
        const parts = []
        if (h > 0)
            parts.push(h + UiState.tr(" ч", " h"))
        if (m > 0)
            parts.push(m + UiState.tr(" мин", " min"))
        if (s > 0 || parts.length === 0)
            parts.push(s + UiState.tr(" сек", " sec"))
        return parts.join(" ")
    }

    function normalize() {
        const total = Math.min(customSeconds, maxSeconds)
        hoursField.text = Math.floor(total / 3600).toString()
        minutesField.text = Math.floor((total % 3600) / 60).toString()
        secondsField.text = (total % 60).toString()
    }

    function startCustom() {
        const total = customSeconds
        if (total <= 0)
            return
        TimeState.addTimer(Math.min(total, maxSeconds), descriptionField.text)
        descriptionField.text = ""
        normalize()
    }

    Text {
        Layout.fillWidth: true
        text: UiState.tr("Запустить, мин", "Start, min")
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 13
        font.weight: Theme.boldWeight
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: tab.presetMinutes

            KitChip {
                required property int modelData

                objectName: "timerPreset_" + modelData
                label: modelData.toString()
                onClicked: TimeState.addTimer(modelData * 60, "")
            }
        }
    }

    Rectangle {
        objectName: "timerCustomCard"
        Layout.fillWidth: true
        implicitHeight: customColumn.implicitHeight + 18
        radius: Theme.radius(12)
        color: Theme.surface

        ColumnLayout {
            id: customColumn

            anchors.fill: parent
            anchors.margins: 9
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: UiState.tr("Своё время", "Custom time")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                }

                Text {
                    objectName: "timerCustomHint"
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: tab.customSeconds > tab.maxSeconds
                          ? UiState.tr("Максимум 24 ч", "Maximum 24 h")
                          : (tab.customSeconds > 0 ? "= " + tab.durationText(tab.customSeconds) : UiState.tr("Введите время", "Enter a time"))
                    color: tab.customSeconds > tab.maxSeconds ? Theme.warn : Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    KitField {
                        id: hoursField

                        objectName: "timerHours"
                        Layout.fillWidth: true
                        text: "0"
                        horizontalAlignment: TextInput.AlignRight
                        maximumLength: 2
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: RegularExpressionValidator { regularExpression: /[0-9]*/ }
                        onAccepted: tab.startCustom()
                        onEditingFinished: tab.normalize()
                    }

                    Text {
                        text: UiState.tr("часы", "hours")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    KitField {
                        id: minutesField

                        objectName: "timerMinutes"
                        Layout.fillWidth: true
                        text: "25"
                        horizontalAlignment: TextInput.AlignRight
                        maximumLength: 4
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: RegularExpressionValidator { regularExpression: /[0-9]*/ }
                        onAccepted: tab.startCustom()
                        onEditingFinished: tab.normalize()
                    }

                    Text {
                        text: UiState.tr("минуты", "minutes")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    KitField {
                        id: secondsField

                        objectName: "timerSeconds"
                        Layout.fillWidth: true
                        text: "0"
                        horizontalAlignment: TextInput.AlignRight
                        maximumLength: 5
                        inputMethodHints: Qt.ImhDigitsOnly
                        validator: RegularExpressionValidator { regularExpression: /[0-9]*/ }
                        onAccepted: tab.startCustom()
                        onEditingFinished: tab.normalize()
                    }

                    Text {
                        text: UiState.tr("секунды", "seconds")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }
            }

            KitField {
                id: descriptionField

                objectName: "timerDescription"
                Layout.fillWidth: true
                placeholder: UiState.tr("Задача, необязательно", "Task, optional")
                maximumLength: 60
                onAccepted: tab.startCustom()
            }

            KitButton {
                objectName: "timerStart"
                Layout.fillWidth: true
                primary: true
                active: tab.customSeconds > 0
                label: UiState.tr("Запустить таймер", "Start timer")
                onClicked: tab.startCustom()
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Text {
            Layout.fillWidth: true
            text: TimeState.timerCount > 0
                  ? UiState.tr("Идут · ", "Running · ") + TimeState.timerCount
                  : UiState.tr("Идут", "Running")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Theme.boldWeight
        }

        KitButton {
            objectName: "timerClearAll"
            visible: TimeState.timerCount > 0
            danger: true
            label: UiState.tr("Очистить всё", "Clear all")
            onClicked: TimeState.stopTimer()
        }
    }

    Text {
        objectName: "timerEmpty"
        visible: TimeState.timerCount === 0
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: UiState.tr("Таймеров нет. Выберите длительность выше.", "No timers. Pick a duration above.")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: TimeState.timers

        Rectangle {
            id: row

            required property var modelData

            objectName: "timerRow_" + modelData.id
            Layout.fillWidth: true
            implicitHeight: 48
            radius: Theme.radius(10)
            color: Theme.surfaceRow

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 6
                spacing: 6

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.description.length ? row.modelData.description : UiState.tr("Таймер", "Timer")
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Theme.boldWeight
                        elide: Text.ElideRight
                    }

                    Text {
                        text: row.modelData.paused
                              ? UiState.tr("Пауза · ", "Paused · ") + TimeState.formatMs(row.modelData.remainingMs)
                              : TimeState.formatMs(row.modelData.remainingMs)
                        color: row.modelData.running ? Theme.accent : Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Theme.boldWeight
                    }
                }

                KitButton {
                    objectName: "timerPause_" + row.modelData.id
                    label: row.modelData.running ? UiState.tr("Пауза", "Pause") : UiState.tr("Продолжить", "Resume")
                    primary: !row.modelData.running
                    onClicked: row.modelData.running ? TimeState.pauseTimer(row.modelData.id) : TimeState.resumeTimer(row.modelData.id)
                }

                KitIconButton {
                    objectName: "timerRemove_" + row.modelData.id
                    glyph: "×"
                    name: UiState.tr("Удалить таймер", "Remove timer")
                    onClicked: TimeState.removeTimer(row.modelData.id)
                }
            }
        }
    }
}
