import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: view

    property var media

    spacing: 8

    MediaCover {
        Layout.fillWidth: true
        Layout.preferredHeight: width
        source: view.media.player ? view.media.player.trackArtUrl : ""
    }

    MediaTitle {
        Layout.fillWidth: true
        align: Text.AlignHCenter
        media: view.media
    }

    MediaSeek {
        Layout.fillWidth: true
        media: view.media
    }

    MediaControls {
        Layout.alignment: Qt.AlignHCenter
        media: view.media
    }

    MediaSources {
        Layout.fillWidth: true
        media: view.media
    }
}
