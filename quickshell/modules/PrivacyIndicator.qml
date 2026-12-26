import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "Privacy.qml"
import "system"
import "screenshot"

Item {
    id: root

    visible: Privacy.active
    Layout.preferredWidth: visible ? row.implicitWidth : 0
    Layout.preferredHeight: row.implicitHeight
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row

        spacing: 6

        Text {
            objectName: "privacyMic"
            visible: Privacy.micActive
            text: Privacy.sourceMuted ? "󰍭" : "󰍬"
            color: Theme.privacy
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        Text {
            objectName: "privacyRecording"
            visible: Privacy.recordingActive
            text: Screenshot.paused ? "󰏤" : "󰑊"
            color: Theme.danger
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        Text {
            objectName: "privacyScreen"
            visible: Privacy.screenActive
            text: "󰍹"
            color: Theme.privacy
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        Text {
            objectName: "privacyCamera"
            visible: Privacy.cameraActive
            text: "󰄀"
            color: Theme.privacy
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }
    }

    Connections {
        target: Privacy

        function onNoticeOpenChanged() {
            if (Privacy.noticeOpen)
                Privacy.anchorX = root.mapToItem(null, root.width / 2, 0).x
        }
    }

    SequentialAnimation on opacity {
        running: root.visible && !AccessibilitySettings.values.reduceMotion
        loops: Animation.Infinite

        NumberAnimation { to: 0.55; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Privacy.anchorX = root.mapToItem(null, root.width / 2, 0).x
            const wasOpen = UiState.privacyOpen
            UiState.closePopups()
            UiState.privacyOpen = !wasOpen
            Privacy.dismissNotice()
        }
    }
}
