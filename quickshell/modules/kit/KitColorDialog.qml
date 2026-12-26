import QtQuick
import QtQuick.Layouts
import "../"

KitDialog {
    id: dlg

    property string initial: String(Theme.bg)
    property real hue: 0
    property real sat: 0
    property real val: 1
    property real alpha: 1
    property bool touched: false
    property var recent: []
    readonly property color current: Qt.hsva(hue, sat, val, alpha)
    readonly property string result: touched ? String(current) : initial

    signal picked(string hex)

    function begin(hex) {
        const c = Qt.color(Theme.validColor(hex) ? hex : String(Theme.bg))
        initial = String(c)
        alpha = c.a
        touched = false
        if (c.hsvSaturation > 0.001 && c.hsvHue >= 0)
            hue = c.hsvHue
        sat = c.hsvSaturation
        val = c.hsvValue
        hexInput.text = String(c)
        open = true
        svArea.forceActiveFocus()
    }

    function syncHex() {
        hexInput.text = String(current)
    }

    function setSv(s, v) {
        touched = true
        sat = Math.max(0, Math.min(1, s))
        val = Math.max(0, Math.min(1, v))
        syncHex()
    }

    function setHue(h) {
        touched = true
        hue = ((h % 1) + 1) % 1
        syncHex()
    }

    function applyHex(text) {
        if (!Theme.validColor(text))
            return
        touched = true
        const c = Qt.color(text.trim())
        alpha = c.a
        if (c.hsvSaturation > 0.001 && c.hsvHue >= 0)
            hue = c.hsvHue
        sat = c.hsvSaturation
        val = c.hsvValue
    }

    acceptLabel: UiState.tr("Выбрать", "Select")
    dismissOnOutside: true
    onAccepted: picked(result)

    Rectangle {
        id: svArea

        objectName: "colorSv"
        Layout.fillWidth: true
        Layout.preferredHeight: 170
        radius: Theme.radius(10)
        color: Qt.hsva(dlg.hue, 1, 1, 1)
        activeFocusOnTab: true
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? Theme.accent : Theme.popupBorder

        Keys.onPressed: (event) => {
            const step = (event.modifiers & Qt.ShiftModifier) ? 0.1 : 0.02
            if (event.key === Qt.Key_Left)
                dlg.setSv(dlg.sat - step, dlg.val)
            else if (event.key === Qt.Key_Right)
                dlg.setSv(dlg.sat + step, dlg.val)
            else if (event.key === Qt.Key_Up)
                dlg.setSv(dlg.sat, dlg.val + step)
            else if (event.key === Qt.Key_Down)
                dlg.setSv(dlg.sat, dlg.val - step)
            else
                return
            event.accepted = true
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.pickerWhite }
                GradientStop { position: 1; color: Qt.alpha(Theme.pickerWhite, 0) }
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Theme.pickerBlack, 0) }
                GradientStop { position: 1; color: Theme.pickerBlack }
            }
        }

        Rectangle {
            width: 16
            height: 16
            radius: width / 2
            x: dlg.sat * (svArea.width - 2) - 7
            y: (1 - dlg.val) * (svArea.height - 2) - 7
            color: dlg.current
            border.width: 2
            border.color: Theme.fg
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrossCursor
            onPressed: (mouse) => {
                svArea.forceActiveFocus()
                dlg.setSv(mouse.x / width, 1 - mouse.y / height)
            }
            onPositionChanged: (mouse) => {
                if (pressed)
                    dlg.setSv(mouse.x / width, 1 - mouse.y / height)
            }
        }
    }

    Rectangle {
        id: hueBar

        objectName: "colorHue"
        Layout.fillWidth: true
        Layout.preferredHeight: 22
        radius: height / 2
        activeFocusOnTab: true
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? Theme.accent : Theme.popupBorder

        Keys.onPressed: (event) => {
            const step = (event.modifiers & Qt.ShiftModifier) ? 10 / 360 : 1 / 360
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Down)
                dlg.setHue(dlg.hue - step)
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Up)
                dlg.setHue(dlg.hue + step)
            else
                return
            event.accepted = true
        }

        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.hsva(0, 1, 1, 1) }
            GradientStop { position: 0.17; color: Qt.hsva(0.17, 1, 1, 1) }
            GradientStop { position: 0.33; color: Qt.hsva(0.33, 1, 1, 1) }
            GradientStop { position: 0.5; color: Qt.hsva(0.5, 1, 1, 1) }
            GradientStop { position: 0.67; color: Qt.hsva(0.67, 1, 1, 1) }
            GradientStop { position: 0.83; color: Qt.hsva(0.83, 1, 1, 1) }
            GradientStop { position: 1; color: Qt.hsva(0.999, 1, 1, 1) }
        }

        Rectangle {
            width: 12
            height: 26
            radius: width / 2
            y: -2
            x: dlg.hue * (hueBar.width - 12)
            color: Qt.hsva(dlg.hue, 1, 1, 1)
            border.width: 2
            border.color: Theme.fg
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: (mouse) => {
                hueBar.forceActiveFocus()
                dlg.setHue(Math.min(0.999, mouse.x / width))
            }
            onPositionChanged: (mouse) => {
                if (pressed)
                    dlg.setHue(Math.max(0, Math.min(0.999, mouse.x / width)))
            }
        }
    }

    Row {
        visible: dlg.recent.length > 0
        spacing: 8

        Repeater {
            model: dlg.recent

            Rectangle {
                id: past

                required property string modelData

                function use() {
                    dlg.applyHex(modelData)
                    dlg.syncHex()
                }

                objectName: "colorRecent"
                width: 24
                height: 24
                radius: width / 2
                color: modelData
                activeFocusOnTab: true
                border.width: activeFocus ? 2 : 1
                border.color: activeFocus ? Theme.accent : Theme.popupBorder

                Keys.onReturnPressed: use()
                Keys.onEnterPressed: use()
                Keys.onSpacePressed: use()

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: past.use()
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            objectName: "colorOld"
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: Theme.radius(8)
            color: dlg.initial
            border.width: 1
            border.color: Theme.popupBorder
        }

        Rectangle {
            objectName: "colorNew"
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            radius: Theme.radius(8)
            color: dlg.current
            border.width: 1
            border.color: Theme.popupBorder
        }

        KitField {
            id: hexInput

            objectName: "colorHex"
            Layout.fillWidth: true
            placeholder: "#rrggbb"
            onEdited: (text) => dlg.applyHex(text)
            onAccepted: {
                if (Theme.validColor(text))
                    dlg.accept()
            }
        }
    }
}
