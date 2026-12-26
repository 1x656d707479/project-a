import QtQuick
import QtQuick.Layouts
import "Theme.qml"

Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property string iconText: ""
    signal backRequested()

    implicitHeight: 44
    Layout.fillWidth: true

    RowLayout {
        anchors.fill: parent
        spacing: 9

        Rectangle {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            radius: Theme.radius(9)
            color: backMouse.containsMouse ? Theme.surfaceHover : Theme.surface

            Text {
                anchors.centerIn: parent
                text: "‹"
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 23
                verticalAlignment: Text.AlignVCenter
            }

            MouseArea {
                id: backMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.backRequested()
            }
        }

        Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            radius: Theme.radius(10)
            color: Theme.surfaceStrong
            visible: root.iconText.length > 0

            Text {
                anchors.centerIn: parent
                text: root.iconText
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 17
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: root.title
                textFormat: Text.PlainText
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: root.subtitle.length > 0
                text: root.subtitle
                textFormat: Text.PlainText
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
