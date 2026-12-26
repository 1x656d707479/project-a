import QtQuick
import "Theme.qml"
import "UiState.qml"

Rectangle {
    id: strip

    property var audio
    property var node
    property string text: ""
    property bool expandable: false
    property bool expanded: false
    property int limit: 150
    property string moreGlyph: ""
    property string moreName: ""
    readonly property bool silent: audio.muted(node)
    readonly property bool capture: audio.isCapture(node)
    readonly property int value: audio.percent(node)

    signal expandRequested()

    function step(delta) {
        audio.setVolume(node, value + delta)
    }

    implicitHeight: 40
    radius: Theme.radius(9)
    color: Theme.surface
    clip: true

    Rectangle {
        width: Math.round(parent.width * Math.min(strip.limit, strip.value) / strip.limit)
        height: parent.height
        radius: strip.radius
        color: Theme.surfaceSelected

        Rectangle {
            anchors.right: parent.right
            width: 2
            height: parent.height
            visible: parent.width > 4
            color: strip.silent ? Theme.dim : Theme.accent
        }
    }

    AudioButton {
        id: mute

        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        glyph: strip.capture ? (strip.silent ? "󰍭" : "󰍬") : (strip.silent ? "󰝟" : "󰕾")
        alert: strip.silent
        name: UiState.tr("Заглушить", "Mute")
        onClicked: strip.audio.toggleMute(strip.node)
    }

    Item {
        id: track

        anchors.left: mute.right
        anchors.right: more.left
        height: parent.height
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Accessible.name: strip.text
        Keys.onLeftPressed: strip.step(-5)
        Keys.onRightPressed: strip.step(5)

        Text {
            anchors.left: parent.left
            anchors.right: amount.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: strip.text
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            id: amount

            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: strip.value + "%"
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        MouseArea {
            function apply(x) {
                const at = mapToItem(strip, x, 0).x
                strip.audio.setVolume(strip.node, Math.round(at / strip.width * strip.limit))
            }

            anchors.fill: parent
            preventStealing: true
            onPressed: (mouse) => apply(mouse.x)
            onPositionChanged: (mouse) => { if (pressed) apply(mouse.x) }
            onWheel: (wheel) => strip.step(wheel.angleDelta.y > 0 ? 5 : -5)
        }
    }

    AudioButton {
        id: more

        anchors.right: parent.right
        anchors.rightMargin: strip.expandable ? 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: strip.expandable ? 32 : 4
        visible: true
        enabled: strip.expandable
        opacity: strip.expandable ? 1 : 0
        glyph: strip.moreGlyph.length > 0 ? strip.moreGlyph : (strip.expanded ? "󰅃" : "󰅀")
        name: strip.moreName.length > 0 ? strip.moreName : UiState.tr("Выбрать устройство", "Choose a device")
        onClicked: strip.expandRequested()
    }

    Rectangle {
        anchors.fill: parent
        radius: strip.radius
        color: "transparent"
        border.width: track.activeFocus ? 2 : 0
        border.color: Theme.accent
    }
}
