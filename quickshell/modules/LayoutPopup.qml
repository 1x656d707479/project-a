import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "system"
import "BarPlace.qml"

PopupWindow {
    id: panel

    property var anchorWindow

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? Math.max(0, Math.min(anchorWindow.width - width, Math.round(KeyboardLayout.anchorX - width / 2))) : 0
    anchor.rect.y: BarPlace.below(anchorWindow)
    implicitWidth: 230 + 2 * Theme.fillet
    implicitHeight: content.implicitHeight + 28
    color: "transparent"

    PopupFrame {
        id: frame

        anchors.fill: parent
        centered: true
        open: UiState.layoutPopupOpen

        ColumnLayout {
            id: content

            x: 10
            y: 10
            width: frame.bodyWidth - 20
            spacing: 2

            ListView {
                id: codes

                ScrollBoost {}

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(5, count) * 36 - 2
                clip: true
                spacing: 2
                model: KeyboardLayout.codes

                delegate: PopupChoiceButton {
                    id: choice

                    required property string modelData
                    required property int index

                    objectName: "layoutChoice" + choice.index
                    width: ListView.view.width
                    text: choice.modelData.toUpperCase() + "  " + KeyboardLayout.nameOfCode(choice.modelData)
                    picked: KeyboardLayout.currentIndex() === choice.index
                    onActiveFocusChanged: if (activeFocus) codes.positionViewAtIndex(index, ListView.Contain)
                    onClicked: {
                        KeyboardLayout.select(choice.index)
                        UiState.layoutPopupOpen = false
                    }
                }
            }

            PopupChoiceButton {
                objectName: "layoutAdd"
                Layout.fillWidth: true
                glyph: "󰐕"
                text: UiState.tr("Добавить язык…", "Add a language…")
                onClicked: {
                    UiState.closePopups()
                    UiState.requestedSettingsPage = "input"
                    UiState.settingsAppOpen = true
                    UiState.revealSetting("Добавить раскладку", "Add a layout")
                }
            }
        }
    }
}
