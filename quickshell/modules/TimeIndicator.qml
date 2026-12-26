import QtQuick
import "Theme.qml"
import "UiState.qml"
import "TimeState.qml"

Item {
    id: root

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    visible: TimeState.active

    Text {
        id: label
        text: TimeState.indicatorText
        color: TimeState.focusRunning
               ? (TimeState.focusPhase === "focus" ? Theme.warn : Theme.ok)
               : Theme.accent
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            UiState.closePopups()
            UiState.timePopupOpen = true
        }
    }
}
