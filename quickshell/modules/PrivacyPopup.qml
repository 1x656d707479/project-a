import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "Privacy.qml"
import "PopupFrame.qml"
import "kit"
import "BarPlace.qml"
import "screenshot"

PopupWindow {
    id: panel

    property var anchorWindow

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? Math.max(0, Math.min(anchorWindow.width - width, Math.round(Privacy.anchorX - width / 2))) : 0
    anchor.rect.y: BarPlace.below(anchorWindow)
    implicitWidth: 360 + 2 * Theme.fillet
    implicitHeight: content.implicitHeight + 28
    color: "transparent"

    PopupFrame {
        id: frame

        anchors.fill: parent
        centered: true
        reportsHeight: true
        open: UiState.privacyOpen

        ColumnLayout {
            id: content

            x: 14
            y: 12
            width: frame.bodyWidth - 28
            spacing: 8

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: !Privacy.recordingOnly
                text: Privacy.screenActive ? UiState.tr("Микрофон, камера и экран", "Microphone, camera and screen") : UiState.tr("Доступ к микрофону и камере", "Microphone and camera access")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: !Privacy.active
                text: UiState.tr("Сейчас ничего не используется", "Nothing is in use right now")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                wrapMode: Text.WordWrap
            }

            RowLayout {
                objectName: "privacyRecordingRow"
                Layout.fillWidth: true
                visible: Privacy.recordingActive
                spacing: 8

                Text {
                    textFormat: Text.PlainText
                    text: Screenshot.paused ? "󰏤" : "󰑊"
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSize
                }

                Text {
                    objectName: "privacyRecordingText"
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: Screenshot.paused ? UiState.tr("Запись на паузе", "Recording is paused") : UiState.tr("Идёт запись", "Recording")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    elide: Text.ElideRight
                }

                KitButton {
                    objectName: "privacyRecordingPause"
                    implicitHeight: 24
                    label: Screenshot.paused ? UiState.tr("Продолжить", "Resume") : UiState.tr("Пауза", "Pause")
                    onClicked: Screenshot.pauseRecording()
                }

                KitButton {
                    objectName: "privacyRecordingStop"
                    implicitHeight: 24
                    label: UiState.tr("Стоп", "Stop")
                    danger: true
                    onClicked: Screenshot.toggleRecording()
                }
            }

            Repeater {
                model: Privacy.screenEntries

                delegate: RowLayout {
                    id: screenRow

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        textFormat: Text.PlainText
                        text: "󰍹"
                        color: Theme.privacy
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconSize
                    }

                    Column {
                        Layout.fillWidth: true

                        Text {
                            textFormat: Text.PlainText
                            width: parent.width
                            text: screenRow.modelData.name
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            elide: Text.ElideRight
                        }

                        Text {
                            objectName: "privacyScreenWhat" + screenRow.index
                            textFormat: Text.PlainText
                            width: parent.width
                            text: UiState.tr("Видит: ", "Sees: ") + screenRow.modelData.what
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    KitButton {
                        objectName: "privacyScreenStop" + screenRow.index
                        implicitHeight: 24
                        label: UiState.tr("Остановить", "Stop")
                        onClicked: Privacy.stopShare(screenRow.modelData)
                    }
                }
            }

            Repeater {
                model: Privacy.micEntries

                delegate: RowLayout {
                    id: micRow

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        textFormat: Text.PlainText
                        text: Privacy.muted(micRow.modelData) ? "󰍭" : "󰍬"
                        color: Theme.privacy
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconSize
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: micRow.modelData.name
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        elide: Text.ElideRight
                    }

                    KitButton {
                        objectName: "privacyMicMute" + micRow.index
                        implicitHeight: 24
                        label: Privacy.muted(micRow.modelData) ? UiState.tr("Включить", "Unmute") : UiState.tr("Заглушить", "Mute")
                        onClicked: Privacy.toggleMicEntry(micRow.modelData)
                    }
                }
            }

            Repeater {
                model: Privacy.videoEntries

                delegate: RowLayout {
                    id: videoRow

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        textFormat: Text.PlainText
                        text: "󰄀"
                        color: Theme.privacy
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconSize
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: videoRow.modelData.name
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        elide: Text.ElideRight
                    }

                    KitButton {
                        objectName: "privacyCameraStop" + videoRow.index
                        implicitHeight: 24
                        danger: videoRow.modelData.kind === "device" && videoRow.modelData.pids.length > 0 && videoRow.modelData.pids[0] === Privacy.confirmPid
                        label: videoRow.modelData.kind === "stream"
                            ? UiState.tr("Отключить", "Disconnect")
                            : (danger ? UiState.tr("Точно закрыть?", "Close it?") : UiState.tr("Закрыть программу", "Close program"))
                        onClicked: Privacy.stopCamera(videoRow.modelData)
                    }
                }
            }

            KitButton {
                objectName: "privacyShareFrame"
                Layout.fillWidth: true
                visible: Privacy.screenActive
                implicitHeight: 28
                label: Privacy.shareFrame
                    ? UiState.tr("Рамка вокруг показываемого монитора включена", "The frame around the shared monitor is on")
                    : UiState.tr("Рамка вокруг показываемого монитора выключена", "The frame around the shared monitor is off")
                onClicked: Privacy.toggleShareFrame()
            }

            KitButton {
                objectName: "privacySourceMute"
                Layout.fillWidth: true
                implicitHeight: 28
                visible: Privacy.micActive || Privacy.sourceMuted
                primary: Privacy.sourceMuted
                label: Privacy.sourceMuted
                    ? UiState.tr("Микрофон заглушен везде — включить", "The microphone is muted everywhere: turn on")
                    : UiState.tr("Заглушить микрофон везде", "Mute the microphone everywhere")
                onClicked: Privacy.toggleSource()
            }
        }
    }
}
