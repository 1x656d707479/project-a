import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: view

    property var media

    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        MediaCover {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            source: view.media.player ? view.media.player.trackArtUrl : ""
        }

        MediaTitle {
            Layout.fillWidth: true
            media: view.media
        }

        MediaControls {
            media: view.media
        }
    }

    MediaSeek {
        Layout.fillWidth: true
        times: false
        media: view.media
    }

    MediaSources {
        Layout.fillWidth: true
        media: view.media
    }
}
