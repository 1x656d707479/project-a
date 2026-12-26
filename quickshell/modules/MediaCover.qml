import QtQuick
import "Theme.qml"

Rectangle {
    id: box

    property string source: ""

    radius: Theme.radius(10)
    color: Theme.surface
    clip: true

    Image {
        id: art

        anchors.fill: parent
        source: box.source
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(512, 512)
        visible: status === Image.Ready
    }

    Text {
        anchors.centerIn: parent
        visible: !art.visible
        textFormat: Text.PlainText
        text: "󰝚"
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(18, box.height / 4)
    }
}
