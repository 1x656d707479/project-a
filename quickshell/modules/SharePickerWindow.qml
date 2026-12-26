import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "SharePicker.qml"
import "SharePickerCard.qml"
import "kit"

Scope {
    id: root

    property var screens: []

    function targetScreens() {
        const list = root.screens || []
        const focused = Hyprland.focusedMonitor ? list.find(s => s.name === Hyprland.focusedMonitor.name) : null
        return focused ? [focused] : list.slice(0, 1)
    }

    function firstWindow() {
        return variants.instances.length > 0 ? variants.instances[0] : null
    }

    Variants {
        id: variants

        model: SharePicker.open ? root.targetScreens() : []

        PanelWindow {
            id: win

            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-share-picker"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: Math.min(760, win.modelData.width - 40)
            implicitHeight: Math.min(560, win.modelData.height - 80)

            Rectangle {
                id: box

                objectName: "shareDialog"
                anchors.fill: parent
                anchors.margins: 4
                radius: Theme.radius(16)
                color: Theme.popupBg
                border.width: 1
                border.color: Theme.popupBorder

                Keys.onPressed: (event) => {
                    const columns = grid.columns
                    const gives = event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.nativeScanCode === 27
                    if (gives && (event.isAutoRepeat || !SharePicker.settled())) {
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Escape)
                        SharePicker.cancel()
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        SharePicker.accept()
                    else if (event.key === Qt.Key_Tab)
                        SharePicker.cycleTab(1)
                    else if (event.key === Qt.Key_Backtab)
                        SharePicker.cycleTab(-1)
                    else if (event.key === Qt.Key_Left)
                        SharePicker.move(-1)
                    else if (event.key === Qt.Key_Right)
                        SharePicker.move(1)
                    else if (event.key === Qt.Key_Up)
                        SharePicker.move(-columns)
                    else if (event.key === Qt.Key_Down)
                        SharePicker.move(columns)
                    else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
                        SharePicker.move(event.key - Qt.Key_1 - SharePicker.index)
                    else if (event.nativeScanCode === 27 && SharePicker.canRemember)
                        SharePicker.remember = !SharePicker.remember
                    else
                        return
                    event.accepted = true
                }

                Component.onCompleted: forceActiveFocus()

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12

                    Text {
                        textFormat: Text.PlainText
                        objectName: "shareTitle"
                        Layout.fillWidth: true
                        text: UiState.tr("Что показывать другим?", "What should others see?")
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Theme.boldWeight
                        elide: Text.ElideRight
                    }

                    Row {
                        spacing: 6

                        Repeater {
                            model: SharePicker.tabs

                            delegate: KitChip {
                                required property string modelData

                                objectName: "shareTab-" + modelData
                                activeFocusOnTab: false
                                label: SharePicker.tabLabel(modelData)
                                picked: SharePicker.tab === modelData
                                onClicked: {
                                    SharePicker.showTab(modelData)
                                    box.forceActiveFocus()
                                }
                            }
                        }
                    }

                    GridView {
                        id: grid

                        readonly property int columns: Math.max(1, Math.floor(width / 230))

                        objectName: "shareGrid"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        cellWidth: Math.floor(width / columns)
                        cellHeight: 170
                        model: SharePicker.items
                        currentIndex: SharePicker.index
                        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

                        delegate: Item {
                            id: cell

                            required property var modelData
                            required property int index

                            width: grid.cellWidth
                            height: grid.cellHeight

                            SharePickerCard {
                                objectName: "shareCard" + cell.index
                                anchors.fill: parent
                                anchors.margins: 4
                                item: cell.modelData
                                current: SharePicker.index === cell.index
                                onHovered: SharePicker.index = cell.index
                                onChosen: {
                                    SharePicker.index = cell.index
                                    SharePicker.accept()
                                }
                            }
                        }

                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            visible: grid.count === 0
                            text: UiState.tr("Здесь нечего показать", "There is nothing to show here")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                    }

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: UiState.tr("Стрелки и 1–9 выбирают, Enter показывает, Tab меняет вкладку, Esc отменяет", "Arrows and 1–9 select, Enter shares, Tab changes the tab, Esc cancels") + (SharePicker.canRemember ? UiState.tr(", R запоминает", ", R remembers") : "")
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        KitChip {
                            objectName: "shareRemember"
                            visible: SharePicker.canRemember
                            activeFocusOnTab: false
                            label: UiState.tr("Не спрашивать эту программу снова", "Do not ask for this program again")
                            picked: SharePicker.remember
                            onClicked: {
                                SharePicker.remember = !SharePicker.remember
                                box.forceActiveFocus()
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        KitButton {
                            objectName: "shareCancel"
                            activeFocusOnTab: false
                            label: UiState.tr("Отмена", "Cancel")
                            onClicked: SharePicker.cancel()
                        }

                        KitButton {
                            objectName: "shareAccept"
                            activeFocusOnTab: false
                            primary: true
                            active: SharePicker.items.length > 0
                            label: UiState.tr("Показать", "Share")
                            onClicked: SharePicker.accept()
                        }
                    }
                }
            }
        }
    }
}
