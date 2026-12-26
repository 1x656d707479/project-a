import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: root

    property string iconText: ""
    property string title: ""
    property string subtitle: ""
    property bool interactive: true
    property bool highlighted: false
    property bool showSlider: false
    property real sliderValue: 0
    property real sliderFrom: 0
    property real sliderTo: 100
    signal clicked()
    signal sliderMoved(real value)

    Layout.fillWidth: true
    Layout.preferredHeight: showSlider ? 82 : 48
    radius: Theme.radius(10)
    color: highlighted ? Theme.surfaceSelected : (mouse.containsMouse ? Theme.surfaceHover : Theme.surface)
    opacity: interactive ? 1.0 : 0.75

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 11
        anchors.rightMargin: 11
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
            radius: Theme.radius(8)
            color: highlighted ? Theme.accent : Theme.surfaceRaised

            Text {
                anchors.centerIn: parent
                text: root.iconText
                color: highlighted ? Theme.bg : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 16
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: showSlider ? 2 : 0

            Text {
                Layout.fillWidth: true
                text: root.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: !root.showSlider
                text: root.subtitle
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            Slider {
                visible: root.showSlider
                Layout.fillWidth: true
                height: 18
                from: root.sliderFrom
                to: root.sliderTo
                value: root.sliderValue
                onMoved: (value) => root.sliderMoved(value)
            }
        }

        Text {
            visible: root.interactive && !root.showSlider
            text: "›"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 20
        }

        Text {
            visible: root.showSlider
            text: Math.round(root.sliderValue) + "%"
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.weight: Theme.boldWeight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.interactive && !root.showSlider
        onClicked: root.clicked()
    }
}
