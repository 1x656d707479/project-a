import QtQuick
import "Theme.qml"
import "UiState.qml"

Column {
    id: title

    property var media
    property int align: Text.AlignLeft

    Text {
        width: parent.width
        horizontalAlignment: title.align
        textFormat: Text.PlainText
        text: title.media.player ? (title.media.player.trackTitle || UiState.tr("Без названия", "Untitled")) : ""
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: 14
        font.weight: Theme.boldWeight
        elide: Text.ElideRight
    }

    Text {
        width: parent.width
        horizontalAlignment: title.align
        textFormat: Text.PlainText
        text: title.media.player ? (title.media.player.trackArtist || title.media.player.identity || "") : ""
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        elide: Text.ElideRight
    }
}
