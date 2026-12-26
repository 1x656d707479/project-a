import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "system"

ColumnLayout {
    id: sources

    property var media
    property bool opened: false

    spacing: 4

    PopupChoiceButton {
        objectName: "mediaSources"
        Layout.fillWidth: true
        color: activeFocus ? Theme.surfaceHover : Theme.surface
        glyph: "󰕾"
        text: sources.media.player ? (sources.media.player.identity || "MPRIS") : ""
        keyText: UiState.tr("источники и громкость ", "sources and volume ") + (sources.opened ? "󰅃" : "󰅀")
        onClicked: sources.opened = !sources.opened
    }

    ListView {
        ScrollBoost {}

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(3, count) * 44 - 4
        visible: sources.opened
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: sources.opened ? sources.media.players : []

        delegate: AudioStrip {
            required property var modelData

            width: ListView.view.width
            audio: sources.media.mixer
            node: modelData
            limit: 100
            text: (modelData.identity || "MPRIS") + (modelData.trackTitle ? " — " + modelData.trackTitle : "")
            expandable: true
            moreGlyph: modelData === sources.media.player ? "󰄬" : "󰐊"
            moreName: UiState.tr("Выбрать источник", "Choose the source")
            onExpandRequested: sources.media.selectPlayer(modelData)
        }
    }
}
