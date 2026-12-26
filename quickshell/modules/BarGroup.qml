import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "BarSettings.qml"

Rectangle {
    id: root

    property bool framed: true
    property int gap: BarSettings.groupGap + 8
    property int inset: BarSettings.groupPadding + 4
    default property alias content: row.data

    implicitWidth: row.implicitWidth + (framed ? 2 * inset : 0)
    implicitHeight: BarSettings.groupHeight
    radius: Theme.radius(BarSettings.groupRadius)
    color: framed ? Theme.surface : "transparent"

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: root.gap
    }
}
