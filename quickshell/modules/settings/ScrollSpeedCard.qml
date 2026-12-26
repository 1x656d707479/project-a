import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: card

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 24
    radius: Theme.radius(13)
    color: Theme.surfaceRow

    ColumnLayout {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: UiState.tr("Прокрутка", "Scrolling")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
            }

            Text {
                Layout.fillWidth: true
                text: Math.round(ScrollSettings.notch) + UiState.tr(" px на щелчок колеса", " px per wheel notch")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Text {
            Layout.fillWidth: true
            text: UiState.tr("Скорость прокрутки колесом мыши и тачпадом во всех меню, списках и окнах Project A.",
                             "Speed of mouse wheel and touchpad scrolling in all menus, lists and windows of Project A.")
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: ScrollSettings.presets

                delegate: Rectangle {
                    id: chip

                    required property var modelData

                    readonly property bool picked: Math.abs(ScrollSettings.speed - modelData.value) < 0.01

                    height: 30
                    width: chipLabel.implicitWidth + 24
                    radius: Theme.radius(9)
                    color: picked ? Theme.accent : (chipMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

                    Text {
                        id: chipLabel

                        anchors.centerIn: parent
                        text: UiState.tr(chip.modelData.ru, chip.modelData.en)
                        color: chip.picked ? Theme.bg : Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: (chip.picked) ? Theme.boldWeight : Font.Normal
                    }

                    MouseArea {
                        id: chipMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ScrollSettings.setSpeed(chip.modelData.value)
                    }
                }
            }
        }
    }
}
