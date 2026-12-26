import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: dialog

    property bool open: false
    property string title: ""
    property string message: ""
    property string acceptLabel: UiState.tr("Готово", "Done")
    property string rejectLabel: UiState.tr("Отмена", "Cancel")
    property bool showReject: true
    property bool danger: false
    property bool dismissOnOutside: false
    property Item previousFocus: null
    property Item backdrop: null
    readonly property Item focusItem: dialog.Window.window ? dialog.Window.window.activeFocusItem : null
    readonly property bool focusInside: focusItem !== null && within(focusItem, box)
    default property alias content: extra.data

    signal accepted()
    signal rejected()

    function within(item, container) {
        let node = item
        while (node) {
            if (node === container)
                return true
            node = node.parent
        }
        return false
    }

    function accept() {
        open = false
        accepted()
    }

    function reject() {
        open = false
        rejected()
    }

    visible: open
    z: 100

    onOpenChanged: {
        if (open) {
            const window = dialog.Window.window
            previousFocus = window ? window.activeFocusItem : null
            if (backdrop)
                backdrop.enabled = false
            box.forceActiveFocus()
        } else {
            if (backdrop)
                backdrop.enabled = true
            if (previousFocus) {
                previousFocus.forceActiveFocus()
                previousFocus = null
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.bg, 0.65)

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
            onClicked: {
                if (dialog.dismissOnOutside)
                    dialog.reject()
            }
        }
    }

    Rectangle {
        id: box

        objectName: "kitDialogBox"
        anchors.centerIn: parent
        width: Math.min(460, dialog.width - 40)
        implicitHeight: column.implicitHeight + 36
        height: implicitHeight
        radius: Theme.radius(16)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Keys.onPressed: (event) => {
            if (!dialog.open) {
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                dialog.accept()
                event.accepted = true
            } else if (event.key === Qt.Key_Escape) {
                dialog.reject()
                event.accepted = true
            }
        }

        ColumnLayout {
            id: column

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 18
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: dialog.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.weight: Theme.boldWeight
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
            }

            Text {
                visible: dialog.message.length > 0
                Layout.fillWidth: true
                text: dialog.message
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
            }

            ColumnLayout {
                id: extra

                Layout.fillWidth: true
                spacing: 8
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item {
                    Layout.fillWidth: true
                }

                KitButton {
                    objectName: "kitDialogReject"
                    visible: dialog.showReject
                    label: dialog.rejectLabel
                    onClicked: dialog.reject()
                }

                KitButton {
                    objectName: "kitDialogAccept"
                    label: dialog.acceptLabel
                    primary: !dialog.danger
                    danger: dialog.danger
                    onClicked: dialog.accept()
                }
            }
        }
    }
}
