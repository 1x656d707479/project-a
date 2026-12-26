import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

Rectangle {
    id: top

    property bool collapsed: false
    property bool comparing: false
    readonly property bool shown: !collapsed

    signal editRequested(string key)

    function hold() {
        if (AppearanceDraft.dirty)
            comparing = true
    }

    function release() {
        comparing = false
    }

    onCollapsedChanged: if (collapsed) comparing = false

    implicitHeight: head.implicitHeight + (collapsed ? 0 : mock.height + 8) + 20
    color: Theme.panelBg
    z: 6

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.popupBorder
    }

    Connections {
        target: AppearanceDraft

        function onDirtyChanged() {
            if (!AppearanceDraft.dirty)
                top.comparing = false
        }
    }

    RowLayout {
        id: head

        x: Math.max(20, (top.width - 764) / 2)
        y: 10
        width: Math.min(764, top.width - 40)
        spacing: 8

        Text {
            text: UiState.tr("Предпросмотр", "Preview")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }

        Rectangle {
            objectName: "colorsDirtyChip"
            visible: AppearanceDraft.dirty
            Layout.preferredHeight: 22
            Layout.preferredWidth: chipText.implicitWidth + 18
            radius: height / 2
            color: Theme.surfaceRaised
            border.width: 1
            border.color: Theme.warn

            Text {
                id: chipText

                anchors.centerIn: parent
                text: UiState.tr("изменения не применены", "changes not applied")
                color: Theme.warn
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        Item {
            Layout.fillWidth: true
        }

        Repeater {
            model: [
                { id: "dark", ru: "Тёмная", en: "Dark" },
                { id: "light", ru: "Светлая", en: "Light" }
            ]

            delegate: KitChip {
                required property var modelData

                objectName: "previewBase_" + modelData.id
                label: UiState.tr(modelData.ru, modelData.en)
                picked: AppearanceDraft.baseOf() === modelData.id
                onClicked: AppearanceDraft.setBase(modelData.id)
            }
        }

        Rectangle {
            id: compareButton

            objectName: "colorsCompare"
            readonly property bool held: compareMouse.pressed || top.comparing

            Layout.preferredHeight: 30
            Layout.preferredWidth: compareText.implicitWidth + 24
            radius: Theme.radius(12)
            color: held ? Theme.accent : (compareMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)
            border.width: activeFocus ? 2 : 1
            border.color: activeFocus ? Theme.accent : Theme.popupBorder
            opacity: AppearanceDraft.dirty ? 1 : 0.4
            activeFocusOnTab: AppearanceDraft.dirty
            Accessible.role: Accessible.Button
            Accessible.name: compareText.text

            Keys.onPressed: (event) => {
                if ((event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !event.isAutoRepeat) {
                    top.hold()
                    event.accepted = true
                }
            }
            Keys.onReleased: (event) => {
                if ((event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !event.isAutoRepeat) {
                    top.release()
                    event.accepted = true
                }
            }

            Text {
                id: compareText

                anchors.centerIn: parent
                text: UiState.tr("Сравнить с текущим", "Compare with current")
                color: compareButton.held ? Theme.bg : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            MouseArea {
                id: compareMouse

                anchors.fill: parent
                hoverEnabled: true
                enabled: AppearanceDraft.dirty
                cursorShape: Qt.PointingHandCursor
                onPressed: top.hold()
                onReleased: top.release()
                onCanceled: top.release()
                onExited: top.release()
            }
        }

        KitIconButton {
            objectName: "colorsCollapse"
            glyph: top.collapsed ? "▾" : "▴"
            name: top.collapsed ? UiState.tr("Показать предпросмотр", "Show preview") : UiState.tr("Свернуть предпросмотр", "Hide preview")
            onClicked: top.collapsed = !top.collapsed
        }
    }

    Item {
        id: mock

        visible: top.shown
        x: Math.max(20, (top.width - 764) / 2)
        y: head.y + head.implicitHeight + 8
        width: Math.min(764, top.width - 40)
        height: top.shown ? 218 : 0

        ThemePreview {
            objectName: "colorsPreview"
            anchors.fill: parent
            compare: top.comparing && AppearanceDraft.dirty
            onKeyRequested: (key) => top.editRequested(key)
        }
    }
}
