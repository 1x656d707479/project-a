import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "IconResolver.qml"
import "kit"

Item {
    id: root

    property var popup: null

    readonly property var players: Mpris.players.values

    readonly property var fallbackPlayer: {
        const list = root.players.filter(p => p && p.playbackState !== MprisPlaybackState.Stopped)

        for (let i = 0; i < list.length; ++i) {
            if (list[i].isPlaying)
                return list[i]
        }

        return list.length > 0 ? list[0] : null
    }

    readonly property var player: root.popup ? root.popup.player : root.fallbackPlayer
    property bool expanded: false
    property real controls: root.expanded ? 1 : 0
    readonly property real progress: {
        const p = root.player
        if (!p || !p.lengthSupported || !p.positionSupported || Number(p.length) <= 0)
            return 0
        return Math.max(0, Math.min(1, Number(root.position) / Number(p.length)))
    }
    property real position: 0
    readonly property string iconName: {
        const p = root.player
        if (!p)
            return ""
        const entry = String(p.desktopEntry || "").replace(/\.desktop$/, "")
        const names = [entry, String(p.identity || "")]
        for (let i = 0; i < names.length; ++i) {
            if (names[i].length === 0)
                continue
            const found = DesktopEntries.heuristicLookup(names[i])
            if (found && String(found.icon || "").length > 0)
                return found.icon
        }
        return entry.length > 0 ? entry : String(p.identity || "").toLowerCase().replace(/\s+/g, "-")
    }

    function imageSource(path) {
        const value = String(path || "")
        if (value.length === 0)
            return ""
        return value.startsWith("file://") ? value : "file://" + value
    }

    function togglePlaying() {
        if (!root.player)
            return

        if (root.player.canTogglePlaying)
            root.player.togglePlaying()
        else if (root.player.isPlaying && root.player.canPause)
            root.player.pause()
        else if (!root.player.isPlaying && root.player.canPlay)
            root.player.play()
    }

    function openPopup() {
        const wasOpen = UiState.mediaPopupOpen
        UiState.closePopups()
        if (!wasOpen)
            UiState.mediaPopupOpen = true
    }

    function refreshPosition() {
        const p = root.player
        if (p && p.positionSupported) {
            p.positionChanged()
            root.position = Number(p.position) || 0
        } else {
            root.position = 0
        }
    }

    visible: root.player !== null && (root.player.isPlaying || String(root.player.trackTitle || "").length > 0)
    Layout.alignment: Qt.AlignHCenter
    implicitWidth: capsule.width
    implicitHeight: 24

    onPlayerChanged: refreshPosition()

    Timer {
        interval: 1000
        running: root.visible && root.player !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshPosition()
    }

    Connections {
        target: root.player

        function onPositionChanged() {
            if (root.player && root.player.positionSupported)
                root.position = Number(root.player.position) || 0
        }
    }

    Behavior on controls {
        NumberAnimation { duration: 220; easing.type: Easing.InOutCubic }
    }

    Timer {
        id: collapseTimer

        interval: 220
        onTriggered: root.expanded = false
    }

    Rectangle {
        id: capsule

        anchors.verticalCenter: parent.verticalCenter
        height: 24
        width: 2 * Math.round((row.implicitWidth + 12) / 2)
        radius: height / 2
        color: hover.hovered || UiState.mediaPopupOpen ? Theme.surfaceHover : Theme.surfaceRow
        clip: true

        Behavior on color {
            ColorAnimation { duration: 160 }
        }

        HoverHandler {
            id: hover

            onHoveredChanged: {
                if (hovered) {
                    collapseTimer.stop()
                    root.expanded = true
                } else {
                    collapseTimer.restart()
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openPopup()
        }

        Row {
            id: row

            x: 6
            height: parent.height
            spacing: 5

            Rectangle {
                objectName: "mediaIcon"
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: width / 2
                color: Theme.surfaceRaised
                clip: true

                Image {
                    id: icon

                    anchors.fill: parent
                    anchors.margins: 2
                    source: IconResolver.sourceFor(root.iconName)
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    visible: status === Image.Ready
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: icon.status !== Image.Ready
                    text: "󰎆"
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            Item {
                id: titleArea

                objectName: "mediaTitle"
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(70, Math.min(Math.max(title.implicitWidth, artist.implicitWidth) + 4, 150))
                height: 20
                clip: true

                Column {
                    width: parent.width
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -1
                    spacing: -1

                    KitMarquee {
                        id: title

                        width: titleArea.width
                        height: 12
                        fadeColor: capsule.color
                        pixelSize: 10
                        textColor: Theme.fg
                        maxWidth: 150
                        text: root.player ? (root.player.trackTitle || root.player.identity || UiState.tr("Без названия", "Untitled")) : ""
                    }

                    Text {
                        id: artist

                        textFormat: Text.PlainText
                        width: parent.width
                        visible: text.length > 0
                        text: root.player ? ((root.player.trackArtist || "") + ((root.player.trackArtist && root.player.identity) ? " · " : "") + (root.player.identity || "")) : ""
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 8
                        elide: Text.ElideRight
                    }
                }
            }

            Item {
                objectName: "mediaPrev"
                anchors.verticalCenter: parent.verticalCenter
                width: root.player && root.player.canGoPrevious ? 20 * root.controls : 0
                height: 20
                clip: true
                opacity: root.controls

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "󰒮"
                    color: previousMouse.containsMouse ? Theme.accent : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                MouseArea {
                    id: previousMouse

                    anchors.fill: parent
                    enabled: root.controls > 0.6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.previous()
                }
            }

            Rectangle {
                objectName: "mediaPlay"
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: width / 2
                color: root.player && root.player.canTogglePlaying ? Theme.accent : Theme.popupBorder

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: root.player && root.player.isPlaying ? "󰏤" : "󰐊"
                    color: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.player && root.player.canTogglePlaying
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePlaying()
                }
            }

            Item {
                objectName: "mediaNext"
                anchors.verticalCenter: parent.verticalCenter
                width: root.player && root.player.canGoNext ? 20 * root.controls : 0
                height: 20
                clip: true
                opacity: root.controls

                Text {
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "󰒭"
                    color: nextMouse.containsMouse ? Theme.accent : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                MouseArea {
                    id: nextMouse

                    anchors.fill: parent
                    enabled: root.controls > 0.6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player.next()
                }
            }
        }

        Rectangle {
            objectName: "mediaProgress"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: capsule.radius * 0.7
            anchors.rightMargin: capsule.radius * 0.7
            anchors.bottomMargin: 0
            height: 2
            radius: 1
            visible: root.player && root.player.lengthSupported && root.player.positionSupported
            color: Theme.surfaceStrong

            Rectangle {
                objectName: "mediaProgressFill"
                width: parent.width * root.progress
                height: parent.height
                radius: 1
                color: Theme.accent
            }
        }
    }
}
