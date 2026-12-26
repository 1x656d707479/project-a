import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "SurfaceStyle.qml"
import "UiState.qml"
import "system"

Item {
    id: toast

    required property int tid
    required property bool closing
    property int depth: 0
    property bool held: false

    property var notif: null
    property bool expanded: false
    property string iconSource: ""
    property string imageSource: ""

    property bool hideBody: false
    property int duration: Math.round(NotificationSettings.duration * 1000)
    property real remaining: 1.0

    readonly property bool hovered: hover.hovered
    readonly property bool critical: notif !== null && notif !== undefined
                                     && notif.urgency === NotificationUrgency.Critical

    readonly property int collapsedHeight: Theme.toastCardHeight
    readonly property int maxExpandedHeight: 380
    readonly property int pad: 10

    signal timeout()
    signal dismissRequested()
    signal openRequested()
    signal toggleRequested()
    signal removed()

    readonly property real targetHeight: expanded
        ? Math.min(maxExpandedHeight, content.implicitHeight + pad * 2 + 4)
        : collapsedHeight

    property bool layoutExpanded: expanded

    onExpandedChanged: {
        if (expanded) {
            layoutTimer.stop()
            layoutExpanded = true
        } else {
            layoutTimer.restart()
        }
    }

    Timer {
        id: layoutTimer

        interval: 160
        repeat: false
        onTriggered: toast.layoutExpanded = false
    }

    width: Theme.toastWidth
    height: card.height
    readonly property real cardHeight: card.height

    readonly property real offscreenX: (toast.width + Theme.toastGap + 12) * (NotificationSettings.atLeft ? -1 : 1)

    HoverHandler { id: hover }

    Connections {
        target: toast.notif
        ignoreUnknownSignals: true

        function onClosed() {
            toast.timeout()
        }
    }

    NumberAnimation {
        id: life
        target: toast
        property: "remaining"
        from: 1.0
        to: 0.0
        duration: toast.duration
        paused: toast.hovered || toast.expanded || toast.held

        onFinished: {
            if (!toast.closing)
                toast.timeout()
        }
    }

    NumberAnimation {
        id: enterAnimation
        target: card
        property: "x"
        from: toast.offscreenX
        to: 0
        duration: 260
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: exitAnimation
        target: card
        property: "x"
        to: toast.offscreenX
        duration: 220
        easing.type: Easing.InCubic
        onFinished: toast.removed()
    }

    onClosingChanged: {
        if (closing) {
            life.stop()
            enterAnimation.stop()
            exitAnimation.restart()
        }
    }

    Component.onCompleted: {
        card.x = toast.offscreenX
        enterAnimation.start()
        life.start()
    }

    Rectangle {
        id: card

        width: toast.width
        height: toast.targetHeight

        radius: Theme.radius(14)
        color: "transparent"
        border.width: 1
        border.color: toast.critical ? Theme.danger : Theme.popupBorder
        clip: true

        GradientRect {
            z: -1
            anchors.fill: parent
            radius: parent.radius
            alpha: SurfaceStyle.notifications
        }

        Behavior on height {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: toast.toggleRequested()
        }

        RowLayout {
            id: content

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: toast.pad
            spacing: 10

            Rectangle {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                radius: Theme.radius(11)
                color: Theme.surfaceRaised

                IconImage {
                    id: appIcon
                    anchors.fill: parent
                    anchors.margins: 6
                    asynchronous: true
                    mipmap: true
                    source: toast.iconSource !== "" ? toast.iconSource : toast.imageSource
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: appIcon.status !== Image.Ready
                    text: "󰂚"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 19
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: toast.notif ? String(toast.notif.appName || UiState.tr("Уведомление", "Notification")).slice(0, 120) : UiState.tr("Уведомление", "Notification")
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Theme.boldWeight
                        elide: Text.ElideRight
                    }

                    Text {
                        textFormat: Text.PlainText
                        visible: toast.critical
                        text: "●"
                        color: Theme.danger
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: toast.notif ? String(toast.notif.summary || "").slice(0, 300) : ""
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                    maximumLineCount: toast.layoutExpanded ? 3 : 1
                    elide: Text.ElideRight
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    textFormat: Text.PlainText
                }

                Flickable {
                    id: bodyFlick

                    ScrollBoost {}

                    visible: bodyText.text.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(bodyText.implicitHeight, toast.layoutExpanded ? 190 : 40)
                    contentWidth: width
                    contentHeight: bodyText.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: toast.expanded && contentHeight > height

                    Text {
                        id: bodyText
                        width: bodyFlick.width
                        text: toast.notif && !toast.hideBody ? String(toast.notif.body || "").slice(0, 4000) : ""
                        color: toast.expanded ? Theme.fg : Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        maximumLineCount: toast.layoutExpanded ? 1000 : 2
                        elide: Text.ElideRight
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        textFormat: Text.PlainText

                        Behavior on color {
                            ColorAnimation { duration: 140 }
                        }
                    }
                }

                Image {
                    visible: toast.layoutExpanded && toast.imageSource !== "" && toast.iconSource !== ""
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: visible ? 56 : 0
                    source: toast.imageSource
                    sourceSize.width: 112
                    sourceSize.height: 112
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    mipmap: true
                }

                RowLayout {
                    visible: toast.layoutExpanded
                    opacity: toast.expanded ? 1 : 0
                    Layout.fillWidth: true
                    Layout.topMargin: 2

                    Behavior on opacity {
                        NumberAnimation { duration: 160 }
                    }

                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: openLabel.implicitWidth + 20
                        Layout.preferredHeight: 24
                        radius: Theme.radius(8)
                        color: openArea.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent

                        Text {
                            id: openLabel

                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: UiState.tr("Открыть", "Open")
                            color: Theme.bg
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Theme.boldWeight
                        }

                        MouseArea {
                            id: openArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: toast.openRequested()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: closeLabel.implicitWidth + 20
                        Layout.preferredHeight: 24
                        radius: Theme.radius(8)
                        color: closeArea.containsMouse ? Theme.surfaceDangerHover : Theme.surfaceRaised

                        Text {
                            id: closeLabel

                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: UiState.tr("Закрыть", "Close")
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Theme.boldWeight
                        }

                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: toast.dismissRequested()
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                spacing: 4

                Rectangle {
                    visible: toast.layoutExpanded
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 24
                    radius: Theme.radius(9)
                    color: minimizeArea.containsMouse ? Theme.surfaceDangerHover : Theme.surfaceRaised

                    Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: "−"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Theme.boldWeight
                    }

                    MouseArea {
                        id: minimizeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: toast.toggleRequested()
                    }
                }

                NotificationCloseButton {
                    objectName: "toastClose"
                    Layout.alignment: Qt.AlignRight
                    size: 30
                    name: UiState.tr("Закрыть уведомление", "Close notification")
                    onClicked: toast.dismissRequested()
                }
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            width: Math.max(0, (parent.width - 28) * toast.remaining)
            height: 2
            radius: height / 2
            color: toast.critical ? Theme.danger : Theme.accent
        }
    }
}
