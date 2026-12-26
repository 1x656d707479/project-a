import QtQuick
import "../"

Item {
    id: pair

    readonly property var ed: ShotEditorState
    readonly property bool hovered: main.hovered || second.hovered || swap.containsMouse
    readonly property string hint: swap.containsMouse ? UiState.tr("Поменять цвета местами · Z", "Swap the colors · Z")
        : (main.hovered ? UiState.tr("Основной цвет · ,", "Main color · ,") : UiState.tr("Второй цвет: заливка и обводка · .", "Second color: fill and outline · ."))

    signal used()

    width: 44
    height: 34

    ShotSwatch {
        id: second

        objectName: "shotSecondColor"
        x: 14
        y: -2
        width: 26
        height: 26
        value: pair.ed.fillColor
        off: !pair.ed.filled
        onClicked: pair.ed.colorRequested(true)
    }

    Rectangle {
        x: 2
        y: 10
        width: 22
        height: 22
        radius: Theme.radius(8)
        color: Theme.popupBg
    }

    ShotSwatch {
        id: main

        objectName: "shotColor"
        x: 0
        y: 8
        width: 26
        height: 26
        value: pair.ed.color
        onClicked: pair.ed.colorRequested(false)
    }

    Text {
        x: 29
        y: 20
        text: "󰓡"
        textFormat: Text.PlainText
        color: swap.containsMouse ? Theme.accent : Theme.fg
        font.family: Theme.monoFamily
        font.pixelSize: 13

        MouseArea {
            id: swap

            objectName: "shotSwap"
            anchors.fill: parent
            anchors.margins: -3
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                pair.ed.swapColors()
                pair.used()
            }
        }
    }
}
