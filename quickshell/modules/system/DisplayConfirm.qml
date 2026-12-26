import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Scope {
    id: root

    property var screens: []
    readonly property var trial: DisplaySettings.trial
    readonly property bool shown: trial !== null

    function targetScreens() {
        const list = root.screens || []
        const named = list.filter(s => trial && s.name === trial.next.name && trial.next.disabled !== true)
        return named.length > 0 ? named : list
    }

    function firstWindow() {
        return variants.instances.length > 0 ? variants.instances[0] : null
    }

    Variants {
        id: variants

        model: root.shown ? root.targetScreens() : []

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-display-confirm"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 460
            implicitHeight: box.implicitHeight + 8

            Rectangle {
                id: box

                objectName: "displayDialog"
                anchors.fill: parent
                anchors.margins: 4
                implicitHeight: content.implicitHeight + 36
                radius: Theme.radius(16)
                color: Theme.popupBg
                border.width: 1
                border.color: Theme.popupBorder
                focus: true

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        DisplaySettings.confirm()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        DisplaySettings.revert()
                        event.accepted = true
                    }
                }

                Component.onCompleted: forceActiveFocus()

                ColumnLayout {
                    id: content

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 18
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: UiState.tr("Сохранить эти настройки экрана?", "Keep these display settings?")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Theme.boldWeight
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        objectName: "displayDialogText"
                        Layout.fillWidth: true
                        text: DisplaySettings.trialSummary()
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        objectName: "displayDialogCountdown"
                        Layout.fillWidth: true
                        text: UiState.tr("Если ничего не нажать, прежние настройки вернутся через ", "If you press nothing, the previous settings come back in ") + DisplaySettings.countdown + UiState.tr(" с. Enter — оставить, Esc — вернуть.", " s. Enter keeps, Esc restores.")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: height / 2
                        color: Theme.popupBorder

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, DisplaySettings.countdown / DisplaySettings.confirmSeconds))
                            height: parent.height
                            radius: height / 2
                            color: DisplaySettings.countdown <= 5 ? Theme.danger : Theme.accent
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item {
                            Layout.fillWidth: true
                        }

                        KitButton {
                            objectName: "displayRevert"
                            label: UiState.tr("Вернуть", "Revert")
                            onClicked: DisplaySettings.revert()
                        }

                        KitButton {
                            objectName: "displayKeep"
                            label: UiState.tr("Оставить", "Keep")
                            primary: true
                            onClicked: DisplaySettings.confirm()
                        }
                    }
                }
            }
        }
    }
}
