import QtQuick
import "Theme.qml"
import "UiState.qml"
import "system"

Rectangle {
    id: box

    property var audio
    property var nodes: []
    property var current

    signal picked()

    implicitHeight: Math.max(40, Math.min(4, nodes.length) * 36 + 8)
    radius: Theme.radius(9)
    color: Theme.surfaceRow

    ListView {
        id: list

        ScrollBoost {}

        anchors.fill: parent
        anchors.margins: 4
        clip: true
        model: box.nodes

        delegate: Rectangle {
            id: row

            required property var modelData
            readonly property bool chosen: modelData === box.current

            function choose() {
                box.audio.setDefault(modelData)
                box.picked()
            }

            width: ListView.view.width
            height: 36
            radius: Theme.radius(8)
            color: chosen ? Theme.surfaceSelected : (pointer.containsMouse ? Theme.surfaceHover : "transparent")
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true
            onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(index, ListView.Contain)
            required property int index

            Keys.onReturnPressed: row.choose()
            Keys.onEnterPressed: row.choose()
            Keys.onSpacePressed: row.choose()

            Text {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                text: box.audio.label(row.modelData)
                color: row.chosen ? Theme.accent : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.choose()
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: box.nodes.length === 0
        textFormat: Text.PlainText
        text: UiState.tr("Нет устройств", "No devices")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }
}
