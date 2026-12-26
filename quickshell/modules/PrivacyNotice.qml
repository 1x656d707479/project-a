import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "Privacy.qml"
import "PopupFrame.qml"
import "BarPlace.qml"

PopupWindow {
    id: panel

    property var anchorWindow
    property real remaining: 1
    readonly property bool counting: countdown.running

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? Math.max(0, Math.min(anchorWindow.width - width, Math.round(Privacy.anchorX - width / 2))) : 0
    anchor.rect.y: BarPlace.below(anchorWindow)
    implicitWidth: 340 + 2 * Theme.fillet
    implicitHeight: content.implicitHeight + 28
    color: "transparent"

    readonly property bool anyMic: Privacy.noticeEntries.some(e => e.mic)
    readonly property bool anyCam: Privacy.noticeEntries.some(e => e.cam)

    readonly property bool anyScreen: Privacy.noticeEntries.some(e => e.screen)
    readonly property bool anyRec: Privacy.noticeEntries.some(e => e.rec)

    function describe(entry) {
        const lines = []
        if (entry.rec)
            return UiState.tr("Идёт запись экрана", "The screen is being recorded")
        if (entry.screen)
            lines.push(UiState.tr(entry.name + " видит ", entry.name + " sees ") + (entry.what || UiState.tr("экран", "the screen")))
        if (entry.mic || entry.cam)
            lines.push(panel.devices(entry))
        return lines.join("\n")
    }

    function devices(entry) {
        if (entry.mic && entry.cam)
            return UiState.tr(entry.name + " использует микрофон и камеру", entry.name + " is using the microphone and camera")
        return entry.mic
            ? UiState.tr(entry.name + " использует микрофон", entry.name + " is using the microphone")
            : UiState.tr(entry.name + " использует камеру", entry.name + " is using the camera")
    }

    function heading() {
        if (panel.anyRec && !panel.anyScreen && !panel.anyMic && !panel.anyCam)
            return UiState.tr("Запись экрана", "Screen recording")
        if (panel.anyScreen)
            return UiState.tr("Демонстрация экрана", "Screen sharing")
        if (panel.anyMic && panel.anyCam)
            return UiState.tr("Доступ к микрофону и камере", "Microphone and camera access")
        return panel.anyCam
            ? UiState.tr("Доступ к камере", "Camera access")
            : UiState.tr("Доступ к микрофону", "Microphone access")
    }

    PopupFrame {
        id: frame

        anchors.fill: parent
        centered: true
        escapeCloses: false
        reportsHeight: true
        open: Privacy.noticeOpen && !UiState.privacyOpen

        ColumnLayout {
            id: content

            x: 14
            y: 12
            width: frame.bodyWidth - 28
            spacing: 6

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: panel.heading()
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Repeater {
                model: Privacy.noticeEntries

                delegate: RowLayout {
                    id: noticeRow

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        textFormat: Text.PlainText
                        Layout.minimumWidth: 18
                        horizontalAlignment: Text.AlignHCenter
                        text: (noticeRow.modelData.rec ? "󰑊" : "") + (noticeRow.modelData.screen ? "󰍹" : "") + (noticeRow.modelData.mic ? "󰍬" : "") + (noticeRow.modelData.cam ? "󰄀" : "")
                        color: Theme.privacy
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconSize
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: panel.describe(noticeRow.modelData)
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 2

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Theme.surface
                }

                Rectangle {
                    anchors.right: parent.right
                    height: parent.height
                    radius: height / 2
                    color: Theme.privacy
                    width: parent.width * panel.remaining
                }
            }
        }
    }

    NumberAnimation {
        id: countdown

        target: panel
        property: "remaining"
        from: 1
        to: 0
        duration: Privacy.noticeHold
    }

    Connections {
        target: Privacy

        function onNoticeOpenChanged() {
            if (Privacy.noticeOpen)
                countdown.restart()
            else
                countdown.stop()
        }

        function onNoticeEntriesChanged() {
            if (Privacy.noticeOpen)
                countdown.restart()
        }
    }
}
