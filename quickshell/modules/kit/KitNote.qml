import QtQuick
import QtQuick.Layouts
import "../"

Text {
    id: note

    readonly property bool grouped: inCard()
    readonly property bool firstInCard: isFirst()

    function inCard() {
        let node = note.parent
        for (let i = 0; i < 6 && node; ++i) {
            if (node.cardBody === true)
                return true
            node = node.parent
        }
        return false
    }

    function isFirst() {
        const siblings = note.parent ? note.parent.children : []
        for (let i = 0; i < siblings.length; ++i) {
            const kid = siblings[i]
            if (kid === note)
                return true
            if (kid.visible)
                return false
        }
        return true
    }

    Layout.fillWidth: true
    leftPadding: grouped ? 16 : 0
    rightPadding: grouped ? 16 : 0
    topPadding: grouped ? 10 : 0
    bottomPadding: grouped ? 10 : 0
    color: Theme.dim
    font.family: Theme.fontFamily
    font.pixelSize: 11
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap

    Rectangle {
        visible: note.grouped && !note.firstInCard
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Theme.popupBorder
    }
}
