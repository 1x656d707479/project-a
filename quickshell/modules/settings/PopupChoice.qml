import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: card

    property string title: ""
    property string hint: ""
    property string source: ""
    property var values: ({})
    property int viewWidth: 370
    property int previewHeight: 310
    property bool picked: false
    readonly property real zoom: Math.min(1, (width - 40) / viewWidth)

    signal chosen()

    width: 316
    height: previewHeight + 74
    radius: Theme.radius(12)
    color: picked ? Theme.surfaceSelected : (pointer.containsMouse ? Theme.surfaceHover : Theme.surface)
    border.width: picked || activeFocus ? 2 : 0
    border.color: activeFocus ? Theme.fg : Theme.accent
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: title
    Accessible.checked: picked

    Keys.onReturnPressed: card.chosen()
    Keys.onEnterPressed: card.chosen()
    Keys.onSpacePressed: card.chosen()

    Rectangle {
        id: preview

        x: 10
        y: 10
        width: parent.width - 20
        height: card.previewHeight
        radius: Theme.radius(10)
        color: Theme.popupBg
        clip: true

        Loader {
            id: view

            x: Math.round((preview.width - card.viewWidth * card.zoom) / 2)
            y: 10
            width: card.viewWidth
            scale: card.zoom
            transformOrigin: Item.TopLeft
            enabled: false
            Component.onCompleted: setSource(card.source, card.values)
        }
    }

    Column {
        x: 12
        anchors.top: preview.bottom
        anchors.topMargin: 8
        width: parent.width - 24

        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: card.title
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            textFormat: Text.PlainText
            text: card.hint
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: pointer

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: card.chosen()
    }
}
