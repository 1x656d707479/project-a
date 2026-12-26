import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "PopupStyle.qml"
import "BarPlace.qml"

PopupWindow {
    id: root

    property var anchorWindow
    property bool inputMode: false

    visible: frame.open || frame.progress > 0.001
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? anchorWindow.width - 1 + BarPlace.bleed(anchorWindow) : 0
    anchor.rect.y: BarPlace.below(anchorWindow) - 1
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Right
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.adjustment: PopupAdjustment.None
    implicitWidth: 390 + Theme.fillet
    implicitHeight: body.implicitHeight + 28 + Theme.fillet
    color: "transparent"
    grabFocus: false

    readonly property bool shown: inputMode ? UiState.microphonePopupOpen : UiState.volumePanelOpen

    function closePopup() {
        if (inputMode)
            UiState.microphonePopupOpen = false
        else
            UiState.volumePanelOpen = false
    }

    function back() {
        closePopup()
        UiState.settingsOpen = true
    }

    function openSettings() {
        UiState.closePopups()
        UiState.requestedSettingsPage = "sound"
        UiState.settingsAppOpen = true
    }

    AudioModel {
        id: audio

        active: root.visible
    }

    PopupFrame {
        id: frame

        anchors.fill: parent
        rightSide: true
        open: root.shown

        ColumnLayout {
            id: body

            x: 14
            y: 14
            width: frame.bodyWidth - 28
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                PopupHeader {
                    title: root.inputMode ? UiState.tr("Микрофон", "Microphone") : UiState.tr("Звук", "Sound")
                    subtitle: audio.label(root.inputMode ? audio.mic : audio.out)
                    onBackRequested: root.back()
                }

                AudioButton {
                    filled: true
                    glyph: "󰒓"
                    name: UiState.tr("Настройки звука", "Sound settings")
                    onClicked: root.openSettings()
                }
            }

            PopupView {
                objectName: "audioView"
                Layout.fillWidth: true
                values: ({ audio: audio, input: root.inputMode })
                view: !root.visible || !audio.ready ? ""
                    : (PopupStyle.view("audio") === "mixer" ? "AudioViewMixer.qml"
                        : (PopupStyle.view("audio") === "tabs" ? "AudioViewTabs.qml" : "AudioViewRows.qml"))
            }

            Text {
                Layout.fillWidth: true
                visible: !audio.ready
                textFormat: Text.PlainText
                text: UiState.tr("PipeWire ещё инициализируется…", "PipeWire is still initializing…")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
