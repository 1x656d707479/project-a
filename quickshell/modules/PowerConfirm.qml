import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PowerState.qml"
import "kit"

Scope {
    id: root

    property var screens: []

    function targetScreens() {
        const list = root.screens || []
        return list.length > 0 ? [list[0]] : []
    }

    function firstWindow() {
        return variants.instances.length > 0 ? variants.instances[0] : null
    }

    Variants {
        id: variants

        model: PowerState.asking ? root.targetScreens() : []

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-power-confirm"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 420
            implicitHeight: box.implicitHeight + 8

            Rectangle {
                id: box

                objectName: "powerDialog"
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
                        PowerState.confirm()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        PowerState.cancel()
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
                        objectName: "powerDialogTitle"
                        Layout.fillWidth: true
                        text: PowerState.title(PowerState.pending) + "?"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Theme.boldWeight
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        objectName: "powerDialogCountdown"
                        Layout.fillWidth: true
                        text: UiState.tr("Если ничего не нажать, действие отменится через ", "If you press nothing, the action is canceled in ") + PowerState.countdown + UiState.tr(" с. Enter — подтвердить, Esc — отменить.", " s. Enter confirms, Esc cancels.")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }

                    Item {
                        id: countdownBar

                        property real remaining: 1

                        Layout.fillWidth: true
                        implicitHeight: 4

                        NumberAnimation on remaining {
                            from: 1
                            to: 0
                            duration: PowerState.confirmSeconds * 1000
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: Theme.popupBorder
                        }

                        Rectangle {
                            anchors.right: parent.right
                            width: parent.width * countdownBar.remaining
                            height: parent.height
                            radius: height / 2
                            color: PowerState.countdown <= 5 ? Theme.danger : Theme.accent
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item {
                            Layout.fillWidth: true
                        }

                        KitButton {
                            objectName: "powerCancel"
                            label: UiState.tr("Отмена", "Cancel")
                            onClicked: PowerState.cancel()
                        }

                        KitButton {
                            objectName: "powerConfirm"
                            label: PowerState.title(PowerState.pending)
                            primary: true
                            onClicked: PowerState.confirm()
                        }
                    }
                }
            }
        }
    }
}
