import QtQuick
import "../"

Rectangle {
    id: button

    property string icon: ""
    property string label: ""
    property string keyText: ""
    property bool filled: false
    property bool danger: false
    property bool lit: false
    property bool current: false
    property bool off: false
    property bool plain: false
    property bool spread: false
    property bool segment: false
    property string tip: ""
    readonly property bool iconOnly: label.length === 0 && keyText.length === 0
    readonly property bool hovered: area.containsMouse
    readonly property color ink: filled ? Theme.bg : (lit ? Theme.accent : Theme.fg)

    signal clicked()

    implicitHeight: 32
    implicitWidth: (icon.length > 0 ? glyph.implicitWidth + content.spacing : 0) + caption.implicitWidth
        + (keyText.length > 0 ? keyLabel.implicitWidth + 12 : 0) + 20
    radius: Theme.radius(10)
    opacity: off ? 0.45 : 1
    color: segment ? "transparent"
        : filled ? Qt.lighter(danger ? Theme.danger : Theme.accent, area.containsMouse ? 1.1 : 1)
        : lit ? Qt.alpha(Theme.accent, area.containsMouse ? 0.3 : 0.2)
        : area.containsMouse && !off ? Theme.surfaceHover
        : plain ? "transparent" : Theme.surfaceRaised
    border.width: current ? 2 : 0
    border.color: filled && !danger ? Theme.fg : Theme.accent

    Text {
        visible: button.iconOnly
        anchors.centerIn: parent
        text: button.icon
        color: button.ink
        font.family: Theme.fontFamily
        font.pixelSize: Theme.iconSize
    }

    Rectangle {
        visible: button.tip.length > 0 && (button.hovered || button.current)
        anchors.bottom: parent.top
        anchors.bottomMargin: 4
        width: tipText.implicitWidth + 16
        height: tipText.implicitHeight + 8
        radius: Theme.radius(8)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        Text {
            id: tipText

            anchors.centerIn: parent
            text: button.tip
            textFormat: Text.PlainText
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
    }

    Row {
        id: content

        visible: !button.iconOnly
        anchors.verticalCenter: parent.verticalCenter
        x: button.spread ? 10 : Math.round((parent.width - width - (button.keyText.length > 0 ? keyLabel.implicitWidth + 6 : 0)) / 2)
        spacing: 6

        Text {
            id: glyph

            visible: button.icon.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: button.icon
            color: button.ink
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        Text {
            id: caption

            visible: button.label.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.max(0, button.width - 8 - (button.icon.length > 0 ? glyph.implicitWidth + 6 : 0) - (button.keyText.length > 0 ? keyLabel.implicitWidth + 12 : 0)))
            elide: Text.ElideRight
            text: button.label
            textFormat: Text.PlainText
            color: button.ink
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }
    }

    Text {
        id: keyLabel

        visible: button.keyText.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: button.keyText
        color: button.filled ? Theme.bg : Theme.subtle
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: button.off ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: {
            if (!button.off)
                button.clicked()
        }
    }
}
