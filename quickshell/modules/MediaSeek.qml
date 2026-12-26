import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"

Column {
    id: seek

    property var media
    property bool times: true
    readonly property var player: media.player
    readonly property bool movable: !!player && player.lengthSupported === true && player.positionSupported === true && player.canSeek === true
    readonly property real position: media.seeking ? media.seekValue : media.currentPosition()
    readonly property real ratio: player && player.length > 0 ? Math.max(0, Math.min(1, position / player.length)) : 0

    function step(delta) {
        if (!movable)
            return
        media.seekTo(ratio + delta / player.length)
        media.commitSeek()
    }

    Item {
        width: parent.width
        height: 16
        activeFocusOnTab: seek.movable
        Accessible.role: Accessible.Slider
        Accessible.name: UiState.tr("Позиция", "Position")
        Keys.onLeftPressed: seek.step(-5)
        Keys.onRightPressed: seek.step(5)

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: parent.activeFocus ? 7 : 5
            radius: height / 2
            color: Theme.surfaceStrong

            Rectangle {
                width: parent.width * seek.ratio
                height: parent.height
                radius: height / 2
                color: Theme.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: seek.movable
            preventStealing: true
            onPressed: (mouse) => seek.media.seekTo(mouse.x / width)
            onPositionChanged: (mouse) => { if (pressed) seek.media.seekTo(mouse.x / width) }
            onReleased: seek.media.commitSeek()
        }
    }

    Item {
        width: parent.width
        height: seek.times ? 13 : 0
        visible: seek.times

        Text {
            textFormat: Text.PlainText
            text: seek.media.formatTime(seek.position)
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 10
        }

        Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: seek.player && seek.player.lengthSupported ? seek.media.formatTime(seek.player.length) : "--:--"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 10
        }
    }
}
