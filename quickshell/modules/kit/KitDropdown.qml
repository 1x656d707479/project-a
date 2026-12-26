import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: root

    property var options: []
    property var labels: ({})
    property string value: ""
    property string placeholder: ""
    property bool previewFonts: false
    property int maxRows: 8
    property bool open: false
    property string query: ""
    property int highlight: 0
    property real panelX: 0
    property real panelY: 0
    readonly property real panelHeight: Math.min(root.matches.length, root.maxRows) * 30 + 10
    readonly property var matches: filtered(options, query)
    readonly property bool typing: input.activeFocus

    signal picked(string name)

    function labelOf(name) {
        const label = labels[name]
        return label === undefined ? name : label
    }

    function filtered(list, text) {
        const q = text.trim().toLowerCase()
        if (q.length === 0)
            return list
        const first = []
        const inner = []
        for (let i = 0; i < list.length; ++i) {
            const at = labelOf(list[i]).toLowerCase().indexOf(q)
            if (at === 0)
                first.push(list[i])
            else if (at > 0)
                inner.push(list[i])
        }
        return first.concat(inner)
    }

    function placePanel() {
        const win = root.Window.window
        if (!win)
            return
        const p = root.mapToItem(win.contentItem, 0, 0)
        const room = win.contentItem.height - (p.y + field.height + 4)
        panelX = p.x
        panelY = room >= root.panelHeight || p.y < root.panelHeight + 4 ? p.y + field.height + 4 : p.y - 4 - root.panelHeight
    }

    function openList() {
        query = ""
        highlight = Math.max(0, options.indexOf(value))
        placePanel()
        open = true
        input.forceActiveFocus()
        Qt.callLater(() => rows.positionViewAtIndex(Math.min(highlight, Math.max(0, matches.length - 1)), ListView.Center))
    }

    function closeList() {
        open = false
        query = ""
        field.forceActiveFocus()
    }

    function choose(name) {
        if (name === undefined)
            return
        closeList()
        picked(name)
    }

    function move(delta) {
        if (matches.length === 0)
            return
        highlight = Math.max(0, Math.min(matches.length - 1, highlight + delta))
        rows.positionViewAtIndex(highlight, ListView.Contain)
    }

    Layout.fillWidth: Layout.preferredWidth < 0
    Layout.preferredHeight: 34
    implicitHeight: 34

    onQueryChanged: highlight = 0

    Rectangle {
        id: field

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 34
        radius: Theme.radius(10)
        color: Theme.surfaceInput
        border.width: field.activeFocus || input.activeFocus ? 2 : 1
        border.color: field.activeFocus || input.activeFocus ? Theme.accent : Theme.popupBorder
        activeFocusOnTab: true

        Keys.onReturnPressed: root.openList()
        Keys.onEnterPressed: root.openList()
        Keys.onSpacePressed: root.openList()
        Keys.onDownPressed: root.openList()

        Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: arrow.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.open
            text: root.value.length > 0 ? root.labelOf(root.value) : root.placeholder
            color: root.value.length > 0 ? Theme.fg : Theme.subtle
            font.family: root.previewFonts && root.value.length > 0 ? root.value : Theme.fontFamily
            font.pixelSize: 13
            elide: Text.ElideRight
        }

        TextInput {
            id: input

            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: arrow.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            visible: root.open
            color: Theme.fg
            selectionColor: Theme.accent
            selectedTextColor: Theme.bg
            font.family: Theme.fontFamily
            font.pixelSize: 13
            clip: true
            text: root.query
            onTextEdited: root.query = text
            onActiveFocusChanged: {
                if (!activeFocus && root.open)
                    root.open = false
            }
            Keys.onDownPressed: root.move(1)
            Keys.onUpPressed: root.move(-1)
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_PageDown) {
                    root.move(root.maxRows)
                    event.accepted = true
                } else if (event.key === Qt.Key_PageUp) {
                    root.move(-root.maxRows)
                    event.accepted = true
                }
            }
            Keys.onReturnPressed: root.choose(root.matches[root.highlight])
            Keys.onEnterPressed: root.choose(root.matches[root.highlight])
            Keys.onEscapePressed: root.closeList()

            Text {
                textFormat: Text.PlainText
                anchors.fill: parent
                visible: input.text.length === 0
                text: root.value.length > 0 ? root.labelOf(root.value) : root.placeholder
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }

        Text {
            id: arrow

            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: root.open ? "▴" : "▾"
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 13
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.open)
                    root.closeList()
                else
                    root.openList()
            }
        }
    }

    Item {
        id: overlay

        objectName: "dropdownOverlay"
        parent: root.Window.window ? root.Window.window.contentItem : root
        anchors.fill: parent
        visible: root.open
        z: 100000

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            opacity: 0.55
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: (mouse) => {
                root.closeList()
                mouse.accepted = true
            }
            onWheel: (wheel) => wheel.accepted = true
        }

        Rectangle {
            id: panel

            objectName: "dropdownPanel"
            x: root.panelX
            y: root.panelY
            width: root.width
            height: root.panelHeight
            radius: Theme.radius(10)
            color: Theme.popupBg
            border.width: 2
            border.color: Theme.accent
            clip: true

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onWheel: (wheel) => wheel.accepted = false
            }

            ListView {
                id: rows

                ScrollBoost {}

                anchors.fill: parent
                anchors.margins: 5
                clip: true
                model: root.matches
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: row

                    required property string modelData
                    required property int index

                    width: rows.width
                    height: 30
                    radius: Theme.radius(7)
                    color: root.highlight === index || rowMouse.containsMouse ? Theme.surfaceHover : "transparent"

                    Text {
                        textFormat: Text.PlainText
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: mark.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.labelOf(row.modelData)
                        color: row.modelData === root.value ? Theme.accent : Theme.fg
                        font.family: root.previewFonts ? row.modelData : Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: (row.modelData === root.value) ? Theme.boldWeight : Font.Normal
                        elide: Text.ElideRight
                    }

                    Text {
                        id: mark

                        textFormat: Text.PlainText
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData === root.value ? "✓" : ""
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: rowMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.choose(row.modelData)
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: root.matches.length === 0
                    text: UiState.tr("Ничего не найдено", "Nothing found")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }
        }
    }
}
