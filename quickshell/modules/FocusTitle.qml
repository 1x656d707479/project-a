import Quickshell.Hyprland
import QtQuick
import "Theme.qml"
import "BarSettings.qml"
import "kit"

Item {
    id: root

    readonly property var toplevel: Hyprland.activeToplevel
    readonly property var focusedWorkspace: Hyprland.focusedWorkspace
    readonly property bool sameWorkspace: toplevel !== null && (!toplevel.workspace || !focusedWorkspace || toplevel.workspace.id === focusedWorkspace.id)
    readonly property string title: toplevel && sameWorkspace ? String(toplevel.title || "") : ""

    objectName: "focusTitle"
    visible: title.length > 0
    implicitWidth: visible ? Math.min(label.implicitWidth, BarSettings.titleMaxWidth) : 0
    implicitHeight: label.implicitHeight

    KitMarquee {
        id: label

        anchors.fill: parent
        text: root.title
        textColor: Theme.fg
        fadeColor: Theme.barBg
        maxWidth: BarSettings.titleMaxWidth
    }
}
