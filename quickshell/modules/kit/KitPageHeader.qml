import QtQuick
import QtQuick.Layouts
import "../"

RowLayout {
    id: header

    property string title: ""
    property string subtitle: ""
    property var crumbs: []
    property bool canGoBack: false

    signal backRequested()
    signal crumbActivated(int index)

    Layout.fillWidth: true
    spacing: 10

    Rectangle {
        id: backButton

        objectName: "kitHeaderBack"
        visible: header.canGoBack
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 34
        Layout.preferredHeight: 34
        radius: Theme.radius(10)
        color: backMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: header.canGoBack

        Keys.onReturnPressed: header.backRequested()
        Keys.onEnterPressed: header.backRequested()
        Keys.onSpacePressed: header.backRequested()

        Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "󰁍"
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        MouseArea {
            id: backMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                backButton.forceActiveFocus()
                header.backRequested()
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 3

        Flow {
            visible: header.crumbs.length > 0
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: header.crumbs

                delegate: Row {
                    id: crumb

                    required property string modelData
                    required property int index

                    spacing: 6

                    Rectangle {
                        objectName: "kitCrumb" + crumb.index
                        width: crumbText.implicitWidth + 8
                        height: crumbText.implicitHeight + 4
                        radius: Theme.radius(6)
                        color: crumbMouse.containsMouse ? Theme.surfaceHover : "transparent"
                        border.width: activeFocus ? 2 : 0
                        border.color: Theme.accent
                        activeFocusOnTab: true

                        Keys.onReturnPressed: header.crumbActivated(crumb.index)
                        Keys.onEnterPressed: header.crumbActivated(crumb.index)
                        Keys.onSpacePressed: header.crumbActivated(crumb.index)

                        Text {
                            id: crumbText

                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: crumb.modelData
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        MouseArea {
                            id: crumbMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: header.crumbActivated(crumb.index)
                        }
                    }

                    Text {
                        textFormat: Text.PlainText
                        height: crumbText.implicitHeight + 4
                        verticalAlignment: Text.AlignVCenter
                        text: "󰅂"
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: header.title
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 22
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
        }

        Text {
            textFormat: Text.PlainText
            visible: header.subtitle.length > 0
            Layout.fillWidth: true
            text: header.subtitle
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }
    }
}
