import QtQuick
import "../"
import "FilesStyle.qml"

Item {
    id: root

    property var items: []
    property real menuX: 0
    property real menuY: 0
    property bool wide: false
    property int kbdIndex: -1
    readonly property int menuWidth: wide ? 360 : 228

    visible: false

    function usable(index) {
        const it = items[index]
        return it !== undefined && it.separator !== true && it.enabled !== false
    }

    function stepKbd(direction) {
        const count = items.length
        if (count === 0)
            return
        let next = kbdIndex
        for (let n = 0; n < count; ++n) {
            next = (next + direction + count) % count
            if (usable(next)) {
                kbdIndex = next
                return
            }
        }
    }

    function activateKbd() {
        if (!usable(kbdIndex))
            return
        const action = items[kbdIndex].action
        close()
        if (action)
            action()
    }

    function handleKey(key) {
        if (key === Qt.Key_Down || key === Qt.Key_Tab) {
            stepKbd(1)
        } else if (key === Qt.Key_Up || key === Qt.Key_Backtab) {
            stepKbd(-1)
        } else if (key === Qt.Key_Home) {
            kbdIndex = -1
            stepKbd(1)
        } else if (key === Qt.Key_End) {
            kbdIndex = 0
            stepKbd(-1)
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space || key === Qt.Key_Right) {
            if (usable(kbdIndex))
                activateKbd()
            else
                stepKbd(1)
        } else if (key === Qt.Key_Escape || key === Qt.Key_Left || key === Qt.Key_Menu || key === Qt.Key_MenuKB) {
            close()
        }
    }

    function openAt(x, y, list, wideMenu, selectFirst) {
        items = list
        kbdIndex = -1
        wide = wideMenu === true
        const height = list.reduce((sum, it) => sum + (it.separator ? 9 : 30), 12)
        menuX = Math.max(4, Math.min(x, root.width - menuWidth - 4))
        menuY = Math.max(4, Math.min(y, root.height - height - 4))
        visible = true
        if (selectFirst === true)
            stepKbd(1)
    }

    function close() {
        visible = false
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: root.close()
    }

    Rectangle {
        x: root.menuX
        y: root.menuY
        width: root.menuWidth
        height: list.implicitHeight + 12
        radius: FilesStyle.radius(11)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: list

            x: 6
            y: 6
            width: parent.width - 12

            Repeater {
                model: root.items

                delegate: Item {
                    id: entry

                    required property var modelData
                    required property int index

                    width: list.width
                    height: modelData.separator ? 9 : 30

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 8
                        x: 4
                        height: 1
                        visible: entry.modelData.separator === true
                        color: Theme.popupBorder
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: entry.modelData.separator !== true
                        radius: FilesStyle.radius(8)
                        color: (itemMouse.containsMouse || root.kbdIndex === entry.index) && entry.modelData.enabled !== false ? Theme.surfaceHover : "transparent"

                        Text {
                            textFormat: Text.PlainText
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 78
                            anchors.verticalCenter: parent.verticalCenter
                            elide: root.wide ? Text.ElideLeft : Text.ElideRight
                            text: entry.modelData.label || ""
                            color: entry.modelData.danger ? Theme.danger : Theme.fg
                            opacity: entry.modelData.enabled === false ? 0.4 : 1
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            textFormat: Text.PlainText
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.hint || ""
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }

                        MouseArea {
                            id: itemMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: entry.modelData.enabled === false ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: {
                                if (entry.modelData.enabled === false)
                                    return
                                const action = entry.modelData.action
                                root.close()
                                if (action)
                                    action()
                            }
                        }
                    }
                }
            }
        }
    }
}
