import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: row

    property string title: ""
    property string hint: ""
    property string value: ""
    property bool active: true
    property bool interactive: false
    property bool chevron: false
    readonly property bool hovered: rowMouse.containsMouse
    readonly property bool grouped: inCard()
    readonly property bool firstInCard: isFirst()
    default property alias content: controls.data

    signal activated()

    function inCard() {
        let node = row.parent
        for (let i = 0; i < 6 && node; ++i) {
            if (node.cardBody === true)
                return true
            node = node.parent
        }
        return false
    }

    function isFirst() {
        const siblings = row.parent ? row.parent.children : []
        for (let i = 0; i < siblings.length; ++i) {
            const kid = siblings[i]
            if (kid === row)
                return true
            if (kid.visible)
                return false
        }
        return true
    }

    function press() {
        if (active && interactive)
            activated()
    }

    Layout.fillWidth: true
    implicitHeight: Math.max(56, body.implicitHeight + 20)
    radius: 0
    color: interactive && active && (hovered || activeFocus) ? Theme.surfaceHover : "transparent"
    border.width: activeFocus ? 2 : 0
    border.color: activeFocus ? Theme.accent : Theme.popupBorder
    opacity: active ? 1 : 0.5
    activeFocusOnTab: interactive && active
    z: activeFocus ? 1 : 0

    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onSpacePressed: press()

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.borderStrong
    }

    MouseArea {
        id: rowMouse

        anchors.fill: parent
        enabled: row.interactive && row.active
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            row.forceActiveFocus()
            row.press()
        }
    }

    RowLayout {
        id: body

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 14

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                visible: row.title.length > 0
                Layout.fillWidth: true
                text: row.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
            }

            Text {
                visible: row.hint.length > 0
                Layout.fillWidth: true
                text: row.hint
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
            }
        }

        Text {
            visible: row.value.length > 0
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: Math.ceil(implicitWidth) + 8
            Layout.maximumWidth: Math.max(80, body.width * 0.55)
            horizontalAlignment: Text.AlignRight
            text: row.value
            textFormat: Text.PlainText
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        RowLayout {
            id: controls

            Layout.fillWidth: false
            Layout.alignment: Qt.AlignVCenter
            spacing: 10
            enabled: row.active
        }

        Text {
            textFormat: Text.PlainText
            visible: row.chevron
            Layout.alignment: Qt.AlignVCenter
            text: "󰅂"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }
    }
}
