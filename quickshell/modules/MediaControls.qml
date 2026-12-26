import QtQuick
import Quickshell.Services.Mpris
import "Theme.qml"
import "UiState.qml"

Row {
    id: controls

    property var media
    readonly property var player: media.player

    spacing: 4

    AudioButton {
        filled: true
        visible: !!controls.player && controls.player.loopSupported === true
        glyph: "󰑖"
        alert: false
        border.width: activeFocus || (controls.player && controls.player.loopState === MprisLoopState.Track) ? 2 : 0
        name: UiState.tr("Повторять трек", "Repeat the track")
        onClicked: controls.media.toggleRepeat()
    }

    AudioButton {
        filled: true
        enabled: !!controls.player && controls.player.canGoPrevious === true
        opacity: enabled ? 1 : 0.4
        glyph: "󰒮"
        name: UiState.tr("Предыдущий", "Previous")
        onClicked: controls.player.previous()
    }

    AudioButton {
        objectName: "mediaPlay"
        width: 44
        filled: true
        glyph: controls.player && controls.player.isPlaying ? "󰏤" : "󰐊"
        name: UiState.tr("Играть или пауза", "Play or pause")
        onClicked: controls.media.togglePlaying()
    }

    AudioButton {
        filled: true
        enabled: !!controls.player && controls.player.canGoNext === true
        opacity: enabled ? 1 : 0.4
        glyph: "󰒭"
        name: UiState.tr("Следующий", "Next")
        onClicked: controls.player.next()
    }

    AudioButton {
        filled: true
        glyph: "󰏌"
        name: UiState.tr("Открыть окно плеера", "Open player window")
        onClicked: controls.media.openPlayerWindow()
    }
}
