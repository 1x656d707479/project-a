import QtQuick
import "Theme.qml"
import "UiState.qml"

Rectangle {
    id: fader

    property var audio
    property var node
    property string text: ""
    readonly property bool silent: audio.muted(node)
    readonly property bool capture: audio.isCapture(node)
    readonly property int value: audio.percent(node)

    function step(delta) {
        audio.setVolume(node, value + delta)
    }

    implicitWidth: 112
    implicitHeight: 258
    radius: Theme.radius(10)
    color: Theme.surface

    Text {
        id: amount

        anchors.top: parent.top
        anchors.topMargin: 9
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: fader.value + "%"
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    Rectangle {
        id: track

        anchors.top: amount.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: 36
        height: 160
        radius: Theme.radius(9)
        color: Theme.surfaceRow
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: fader.text
        Keys.onUpPressed: fader.step(5)
        Keys.onDownPressed: fader.step(-5)
        Keys.onRightPressed: fader.step(5)
        Keys.onLeftPressed: fader.step(-5)

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.round(parent.height * Math.min(150, fader.value) / 150)
            radius: track.radius
            color: fader.silent ? Theme.dim : Theme.accent
        }

        MouseArea {
            function apply(y) {
                fader.audio.setVolume(fader.node, Math.round((1 - y / height) * 150))
            }

            anchors.fill: parent
            preventStealing: true
            onPressed: (mouse) => apply(mouse.y)
            onPositionChanged: (mouse) => { if (pressed) apply(mouse.y) }
            onWheel: (wheel) => fader.step(wheel.angleDelta.y > 0 ? 5 : -5)
        }
    }

    AudioButton {
        id: mute

        anchors.top: track.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        glyph: fader.capture ? (fader.silent ? "󰍭" : "󰍬") : (fader.silent ? "󰝟" : "󰕾")
        alert: fader.silent
        name: UiState.tr("Заглушить", "Mute")
        onClicked: fader.audio.toggleMute(fader.node)
    }

    Text {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 5
        anchors.top: mute.bottom
        anchors.topMargin: 2
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: fader.text
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 10
        elide: Text.ElideRight
    }
}
