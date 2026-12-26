import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: view

    property var audio
    property bool input: false
    property string tab: input ? "in" : "out"
    readonly property bool mic: tab === "in"
    readonly property var node: mic ? audio.mic : audio.out
    readonly property bool silent: audio.muted(node)
    readonly property int value: audio.percent(node)
    readonly property var tabs: [
        { id: "out", text: UiState.tr("Вывод", "Output") },
        { id: "in", text: UiState.tr("Ввод", "Input") },
        { id: "apps", text: UiState.tr("Приложения", "Applications") + " · " + audio.apps.length }
    ]

    function step(delta) {
        audio.setVolume(node, value + delta)
    }

    spacing: 9

    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Text {
            textFormat: Text.PlainText
            text: view.value
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 44
            font.weight: Theme.boldWeight
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                textFormat: Text.PlainText
                text: view.mic ? UiState.tr("Микрофон", "Microphone") : UiState.tr("Громкость", "Volume")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: view.audio.label(view.node)
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        AudioButton {
            filled: true
            glyph: view.mic ? (view.silent ? "󰍭" : "󰍬") : (view.silent ? "󰝟" : "󰕾")
            alert: view.silent
            name: UiState.tr("Заглушить", "Mute")
            onClicked: view.audio.toggleMute(view.node)
        }
    }

    Rectangle {
        id: track

        Layout.fillWidth: true
        Layout.preferredHeight: 20
        radius: height / 2
        color: Theme.surface
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: true
        Accessible.role: Accessible.Slider
        Keys.onLeftPressed: view.step(-5)
        Keys.onRightPressed: view.step(5)

        Rectangle {
            width: Math.round(parent.width * Math.min(150, view.value) / 150)
            height: parent.height
            radius: height / 2
            color: view.silent ? Theme.dim : Theme.accent
        }

        MouseArea {
            function apply(x) {
                view.audio.setVolume(view.node, Math.round(x / width * 150))
            }

            anchors.fill: parent
            preventStealing: true
            onPressed: (mouse) => apply(mouse.x)
            onPositionChanged: (mouse) => { if (pressed) apply(mouse.x) }
            onWheel: (wheel) => view.step(wheel.angleDelta.y > 0 ? 5 : -5)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 0

        Repeater {
            model: view.tabs

            Rectangle {
                id: tabButton

                required property var modelData
                readonly property bool picked: view.tab === modelData.id

                objectName: "audioTab_" + modelData.id
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: Theme.radius(8)
                color: pointer.containsMouse ? Theme.surfaceHover : "transparent"
                border.width: activeFocus ? 2 : 0
                border.color: Theme.accent
                activeFocusOnTab: true
                Keys.onReturnPressed: view.tab = modelData.id
                Keys.onEnterPressed: view.tab = modelData.id
                Keys.onSpacePressed: view.tab = modelData.id

                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: tabButton.modelData.text
                    color: tabButton.picked ? Theme.fg : Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 20
                    height: 2
                    radius: height / 2
                    visible: tabButton.picked
                    color: Theme.accent
                }

                MouseArea {
                    id: pointer

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.tab = tabButton.modelData.id
                }
            }
        }
    }

    AudioDeviceList {
        Layout.fillWidth: true
        visible: view.tab !== "apps"
        audio: view.audio
        nodes: view.mic ? view.audio.sources : view.audio.sinks
        current: view.node
    }

    ListView {
        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(40, Math.min(4, count) * 45 - 5)
        visible: view.tab === "apps"
        clip: true
        spacing: 5
        model: view.audio.apps

        delegate: AudioStrip {
            required property var modelData

            width: ListView.view.width
            audio: view.audio
            node: modelData
            text: view.audio.label(modelData)
        }
    }
}
