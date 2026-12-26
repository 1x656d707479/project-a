import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: view

    property var media

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        MediaCover {
            Layout.preferredWidth: 104
            Layout.preferredHeight: 104
            source: view.media.player ? view.media.player.trackArtUrl : ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            MediaTitle {
                Layout.fillWidth: true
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
        }
    }

    MediaSources {
        Layout.fillWidth: true
        media: view.media
    }
}
