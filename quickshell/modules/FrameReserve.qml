import Quickshell
import Quickshell.Wayland
import QtQuick
import "Theme.qml"
import "FrameState.qml"

Scope {
    id: root

    property var screen: null
    readonly property int zone: FrameState.zone

    PanelWindow {
        screen: root.screen
        visible: root.zone > 0
        anchors { top: true; bottom: true; left: true }
        implicitWidth: root.zone
        color: "transparent"
        focusable: false
        mask: Region { width: 0; height: 0 }
        WlrLayershell.namespace: "project-a-frame-left"
        WlrLayershell.layer: WlrLayer.Bottom
    }

    PanelWindow {
        screen: root.screen
        visible: root.zone > 0
        anchors { top: true; bottom: true; right: true }
        implicitWidth: root.zone
        color: "transparent"
        focusable: false
        mask: Region { width: 0; height: 0 }
        WlrLayershell.namespace: "project-a-frame-right"
        WlrLayershell.layer: WlrLayer.Bottom
    }

    PanelWindow {
        screen: root.screen
        visible: root.zone > 0
        anchors { left: true; right: true; bottom: true }
        implicitHeight: root.zone
        color: "transparent"
        focusable: false
        mask: Region { width: 0; height: 0 }
        WlrLayershell.namespace: "project-a-frame-bottom"
        WlrLayershell.layer: WlrLayer.Bottom
    }
}
