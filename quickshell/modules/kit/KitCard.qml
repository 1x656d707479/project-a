import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: card

    property string title: ""
    property string hint: ""
    default property alias content: cardColumn.data

    Layout.fillWidth: true
    implicitHeight: cardColumn.implicitHeight + 24
    radius: Theme.radius(13)
    color: Theme.surfaceRow

    ColumnLayout {
        id: cardColumn

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 9

        RowLayout {
            visible: card.title.length > 0
            Layout.fillWidth: true
            spacing: 8

            Text {
                textFormat: Text.PlainText
                text: card.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
            }

            Text {
                textFormat: Text.PlainText
                visible: card.hint.length > 0
                Layout.fillWidth: true
                text: card.hint
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Item { Layout.fillWidth: card.hint.length === 0 }
        }
    }
}
