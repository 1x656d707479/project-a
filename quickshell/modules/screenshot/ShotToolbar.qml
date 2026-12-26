import QtQuick
import "../"
import "../kit"

Rectangle {
    id: bar

    readonly property var ed: ShotEditorState

    property real limit: 4096

    property Item hinted: null
    property string hint: ""

    signal used()

    function describe(item, over, text) {
        if (over) {
            hinted = item
            hint = text
        } else if (hinted === item) {
            hinted = null
        }
    }

    implicitWidth: row.childrenRect.width + 12
    implicitHeight: row.implicitHeight + 12
    width: implicitWidth
    height: implicitHeight
    radius: Theme.radius(12)
    color: Theme.popupBg
    border.width: 1
    border.color: Theme.popupBorder

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    Flow {
        id: row

        x: 6
        y: 6
        width: Math.max(60, bar.limit - 12)
        spacing: 4

        Repeater {
            model: bar.ed.tools

            KitChip {
                required property string modelData

                objectName: "shotTool_" + modelData
                label: bar.ed.icons[modelData] + " " + bar.ed.keys[modelData]
                family: Theme.monoFamily
                picked: bar.ed.tool === modelData
                activeFocusOnTab: false
                onHoveredChanged: bar.describe(this, hovered, bar.ed.name(modelData) + " · " + bar.ed.keys[modelData])
                onClicked: {
                    bar.ed.setTool(modelData)
                    bar.used()
                }
            }
        }

        ShotSwatches {
            onHoveredChanged: bar.describe(this, hovered, hint)
            onHintChanged: if (hovered) bar.describe(this, true, hint)
            onUsed: bar.used()
        }

        KitChip {
            objectName: "shotFill"
            onHoveredChanged: bar.describe(this, hovered, UiState.tr("Заливка и обводка вторым цветом · X", "Fill and outline with the second color · X"))
            label: "󰝤 X"
            family: Theme.monoFamily
            picked: bar.ed.filled
            activeFocusOnTab: false
            onClicked: {
                bar.ed.toggleFilled()
                bar.used()
            }
        }

        KitChip {
            objectName: "shotThinner"
            onHoveredChanged: bar.describe(this, hovered, UiState.tr("Тоньше · -", "Thinner · -"))
            enabled: bar.ed.stroke > 1
            opacity: enabled ? 1 : 0.45
            label: "-"
            family: Theme.monoFamily
            activeFocusOnTab: false
            onClicked: {
                bar.ed.setStroke(bar.ed.stroke - 1)
                bar.used()
            }
        }

        Text {
            width: 22
            height: 30
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: bar.ed.stroke
            color: Theme.fg
            font.family: Theme.monoFamily
            font.pixelSize: 12
        }

        KitChip {
            objectName: "shotThicker"
            onHoveredChanged: bar.describe(this, hovered, UiState.tr("Толще · +", "Thicker · +"))
            enabled: bar.ed.stroke < bar.ed.strokeLimit(bar.ed.settingsTool())
            opacity: enabled ? 1 : 0.45
            label: "+"
            family: Theme.monoFamily
            activeFocusOnTab: false
            onClicked: {
                bar.ed.setStroke(bar.ed.stroke + 1)
                bar.used()
            }
        }

        KitChip {
            objectName: "shotUndo"
            onHoveredChanged: bar.describe(this, hovered, UiState.tr("Отменить · Ctrl+Z", "Undo · Ctrl+Z"))
            enabled: bar.ed.undoStack.length > 0
            opacity: enabled ? 1 : 0.45
            label: "󰕌"
            activeFocusOnTab: false
            onClicked: {
                bar.ed.undo()
                bar.used()
            }
        }

        KitChip {
            objectName: "shotRedo"
            onHoveredChanged: bar.describe(this, hovered, UiState.tr("Вернуть · Ctrl+Y", "Redo · Ctrl+Y"))
            enabled: bar.ed.redoStack.length > 0
            opacity: enabled ? 1 : 0.45
            label: "󰑎"
            activeFocusOnTab: false
            onClicked: {
                bar.ed.redo()
                bar.used()
            }
        }
    }

    Rectangle {
        objectName: "shotHint"
        visible: bar.hinted !== null
        x: bar.hinted ? Math.max(0, Math.min(bar.width - width, row.x + bar.hinted.x + bar.hinted.width / 2 - width / 2)) : 0
        y: bar.height + 6
        width: tip.implicitWidth + 20
        height: tip.implicitHeight + 10
        radius: Theme.radius(8)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        Text {
            id: tip

            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: bar.hint
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }
    }
}
