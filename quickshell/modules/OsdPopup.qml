import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "system"
import "."
import "SurfaceStyle.qml"
import "BarPlace.qml"

PanelWindow {
    id: win

    property var anchorWindow

    readonly property string direction: OsdState.direction
    readonly property bool vertical: OsdState.vertical
    readonly property int cardW: win.vertical ? 38 : 168
    readonly property int cardH: win.vertical ? 140 : 38
    readonly property bool towardToasts: NotificationSettings.liveToasts > 0
        && NotificationSettings.popupsEnabled
        && ((win.direction === "top" && NotificationSettings.atTop)
            || (win.direction === "bottom" && !NotificationSettings.atTop)
            || (win.direction === "right" && !NotificationSettings.atLeft)
            || (win.direction === "left" && NotificationSettings.atLeft))
    readonly property int toastShift: Theme.toastWidth + Theme.toastGap
    readonly property int barSpace: BarPlace.barBottom(win.screen ? win.screen.name : "", BarSettings.barHeight)
    readonly property int pad: (win.direction === "top" ? win.barSpace + Theme.toastEdge : Theme.toastInset)
        + (win.vertical && win.towardToasts ? win.toastShift : 0)
    property real presence: OsdState.shown ? 1 : 0

    screen: anchorWindow ? anchorWindow.screen : null
    visible: OsdState.shown || presence > 0.001

    anchors {
        top: win.direction === "top"
        bottom: win.direction === "bottom"
        left: win.direction === "left" || (!win.vertical && win.towardToasts && NotificationSettings.atLeft)
        right: win.direction === "right" || (!win.vertical && win.towardToasts && !NotificationSettings.atLeft)
    }

    margins {
        top: win.vertical ? win.barSpace : 0
        left: !win.vertical && win.towardToasts && NotificationSettings.atLeft ? Theme.toastInset + win.toastShift : 0
        right: !win.vertical && win.towardToasts && !NotificationSettings.atLeft ? Theme.toastInset + win.toastShift : 0
    }

    exclusionMode: ExclusionMode.Ignore
    focusable: false
    aboveWindows: true
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    implicitWidth: win.vertical ? win.cardW + win.pad : win.cardW
    implicitHeight: win.vertical ? win.cardH : win.cardH + win.pad

    mask: Region { item: card }

    Behavior on presence {
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    function iconFor() {
        if (OsdState.kind === "brightness")
            return "󰃟"
        if (OsdState.muted || OsdState.value === 0)
            return "󰝟"
        return OsdState.value > 50 ? "󰕾" : "󰖀"
    }

    function nameFor() {
        return OsdState.kind === "brightness" ? UiState.tr("Яркость", "Brightness") : UiState.tr("Громкость", "Volume")
    }

    Rectangle {
        id: card

        objectName: "osdCard"
        width: win.cardW
        height: win.cardH
        radius: Theme.radius(11)
        color: "transparent"
        border.width: 1
        border.color: Theme.popupBorder
        x: win.direction === "left" ? -win.cardW + (win.pad + win.cardW) * win.presence
            : (win.direction === "right" ? win.width - win.cardW - win.pad + (win.cardW + win.pad) * (1 - win.presence) : 0)
        y: win.direction === "top" ? -win.cardH + (win.pad + win.cardH) * win.presence
            : (win.direction === "bottom" ? win.height - win.cardH - win.pad + (win.cardH + win.pad) * (1 - win.presence) : 0)

        GradientRect {
            z: -1
            anchors.fill: parent
            radius: parent.radius
            alpha: SurfaceStyle.notifications
        }

        HoverHandler {
            onHoveredChanged: OsdState.setHovered(hovered)
        }

        Accessible.role: Accessible.Slider
        Accessible.name: win.nameFor() + " " + OsdState.value + "%"

        RowLayout {
            visible: !win.vertical
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 10
            spacing: 6

            Item {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius(8)
                    color: Theme.surfaceHover
                    visible: muteH.containsMouse && OsdState.kind === "volume"
                }

                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: win.iconFor()
                    color: OsdState.muted ? Theme.dim : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                }

                MouseArea {
                    id: muteH

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: OsdState.kind === "volume"
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdState.toggleMute()
                }
            }

            OsdSlider {
                objectName: "osdSliderH"
                Layout.fillWidth: true
                Layout.preferredHeight: 20
                value: OsdState.value
                dimmed: OsdState.muted
                onMoved: v => OsdState.apply(v)
            }

            Text {
                Layout.preferredWidth: Math.max(30, implicitWidth)
                horizontalAlignment: Text.AlignRight
                textFormat: Text.PlainText
                text: OsdState.value + "%"
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Theme.boldWeight
            }
        }

        ColumnLayout {
            visible: win.vertical
            anchors.fill: parent
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 3

            Text {
                Layout.alignment: Qt.AlignHCenter
                textFormat: Text.PlainText
                text: OsdState.value
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Theme.boldWeight
            }

            OsdSlider {
                objectName: "osdSliderV"
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: true
                Layout.preferredWidth: 20
                vertical: true
                dimmed: OsdState.muted
                value: OsdState.value
                onMoved: v => OsdState.apply(v)
            }

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius(8)
                    color: Theme.surfaceHover
                    visible: muteV.containsMouse && OsdState.kind === "volume"
                }

                Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: win.iconFor()
                    color: OsdState.muted ? Theme.dim : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                }

                MouseArea {
                    id: muteV

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: OsdState.kind === "volume"
                    cursorShape: Qt.PointingHandCursor
                    onClicked: OsdState.toggleMute()
                }
            }
        }
    }
}
