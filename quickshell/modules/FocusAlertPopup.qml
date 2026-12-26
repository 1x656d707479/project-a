import Quickshell
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "TimeState.qml"
import "BarPlace.qml"

PopupWindow {
    id: popup

    property var anchorWindow

    visible: TimeState.alertVisible
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? Math.round((anchorWindow.width - width) / 2) : 0
    anchor.rect.y: anchorWindow ? BarPlace.below(anchorWindow) + 44 : 0
    implicitWidth: 420
    implicitHeight: 78
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius(14)
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.accent

        MouseArea {
            anchors.fill: parent
            onClicked: TimeState.dismissAlert()
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: Theme.radius(10)
                color: Theme.accent

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "󰀠"
                    color: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: TimeState.alertTitle
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Theme.boldWeight
                    elide: Text.ElideRight
                }

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: TimeState.alertBody
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Text {
                    textFormat: Text.PlainText
                    text: UiState.tr("Нажмите, чтобы закрыть", "Click to close")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                }
            }

            Text {
                textFormat: Text.PlainText
                text: "×"
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 21

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -7
                    onClicked: TimeState.dismissAlert()
                }
            }
        }
    }
}
