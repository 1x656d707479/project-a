import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: view

    property var bt
    property string chosenMac: ""
    property bool forgetting: false
    readonly property var linked: bt.pairedDevices.filter(d => d.connected)
    readonly property var idle: bt.pairedDevices.filter(d => !d.connected)
    readonly property var chosen: linked.find(d => d.mac === chosenMac) || (linked.length > 0 ? linked[0] : null)

    spacing: 6

    BluetoothHeader {
        Layout.fillWidth: true
        bt: view.bt
    }

    ListView {
        id: circles

        Layout.fillWidth: true
        Layout.preferredHeight: 90
        visible: count > 0
        orientation: ListView.Horizontal
        clip: true
        spacing: 6
        model: view.linked

        delegate: Rectangle {
            id: circle

            required property var modelData
            required property int index
            readonly property bool picked: !!view.chosen && view.chosen.mac === modelData.mac
            readonly property int battery: view.bt.batteryOf(modelData.mac)

            function choose() {
                view.forgetting = false
                view.chosenMac = modelData.mac
            }

            width: 94
            height: 90
            radius: Theme.radius(10)
            color: picked ? Theme.surfaceSelected : (pointer.containsMouse ? Theme.surfaceHover : Theme.surface)
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            onActiveFocusChanged: if (activeFocus) circles.positionViewAtIndex(index, ListView.Contain)
            Keys.onReturnPressed: circle.choose()
            Keys.onSpacePressed: circle.choose()

            Shape {
                x: (parent.width - width) / 2
                y: 8
                width: 50
                height: 50
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.surfaceStrong
                    strokeWidth: 4
                    PathAngleArc { centerX: 25; centerY: 25; radiusX: 22; radiusY: 22; startAngle: 0; sweepAngle: 360 }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.accent
                    strokeWidth: 4
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 25; centerY: 25; radiusX: 22; radiusY: 22; startAngle: -90; sweepAngle: circle.battery >= 0 ? 3.6 * circle.battery : 360 }
                }

                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: view.bt.iconOf(circle.modelData.mac)
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                }
            }

            Text {
                x: 6
                y: 66
                width: parent.width - 12
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.PlainText
                text: circle.modelData.name
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }

            MouseArea {
                id: pointer

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: circle.choose()
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: !!view.chosen
        textFormat: Text.PlainText
        text: view.chosen ? view.chosen.name + (view.bt.batteryOf(view.chosen.mac) >= 0 ? " · " + view.bt.batteryOf(view.chosen.mac) + "%" : "") : ""
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 12
        elide: Text.ElideRight
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !!view.chosen
        spacing: 6

        PopupChoiceButton {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            glyph: "󰅖"
            text: UiState.tr("Отключить", "Disconnect")
            onClicked: view.bt.toggleDevice(view.chosen)
        }

        PopupChoiceButton {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            glyph: "󰆴"
            alert: true
            text: view.forgetting ? UiState.tr("Точно?", "Sure?") : UiState.tr("Забыть", "Forget")
            onClicked: {
                if (!view.forgetting) {
                    view.forgetting = true
                    return
                }
                view.forgetting = false
                view.bt.forget(view.chosen.mac)
            }
        }
    }

    ListView {
        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(3, count) * 34
        visible: count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: view.idle

        delegate: PopupChoiceButton {
            required property var modelData

            width: ListView.view.width
            glyph: view.bt.iconOf(modelData.mac)
            text: modelData.name
            keyText: UiState.tr("подключить", "connect")
            onClicked: view.bt.toggleDevice(modelData)
        }
    }

    BluetoothOthers {
        Layout.fillWidth: true
        bt: view.bt
    }
}
