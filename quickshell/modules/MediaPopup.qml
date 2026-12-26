import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import "Theme.qml"
import "UiState.qml"
import "PopupFrame.qml"
import "BarPlace.qml"
import "PopupStyle.qml"

PopupWindow {
    id: popup

    property var anchorWindow

    property bool pinned: false
    property string selectedDbusName: ""
    property string lastActiveName: ""
    property bool seeking: false
    property real seekValue: 0
    property var pendingPlayer: null
    property int pendingPlayerPid: 0
    property string pendingFocusAddress: ""

    readonly property var players: popup.activePlayers
    readonly property int playerCount: popup.players.length
    readonly property bool showSourceList: popup.playerCount > 1

    property var playerActivity: ({})
    readonly property int stalePlayingMs: 10000

    readonly property var activePlayers: {
        const list = Mpris.players.values
        const state = popup.playerActivity
        const result = []

        for (let i = 0; i < list.length; ++i) {
            const p = list[i]
            if (!p)
                continue

            if (p.playbackState === MprisPlaybackState.Stopped)
                continue

            if (!p.isPlaying && String(p.trackTitle || "").length === 0)
                continue

            const key = String(p.dbusName || i)
            const info = state[key]

            if (info && info.stale)
                continue

            result.push(p)
        }

        return result
    }

    readonly property var player: {
        const list = popup.players

        if (popup.pinned && popup.selectedDbusName.length > 0) {
            for (let i = 0; i < list.length; ++i) {
                const p = list[i]
                if (p && p.dbusName === popup.selectedDbusName)
                    return p
            }
        }

        for (let i = 0; i < list.length; ++i) {
            const p = list[i]
            if (p && p.isPlaying)
                return p
        }

        if (popup.lastActiveName.length > 0) {
            for (let i = 0; i < list.length; ++i) {
                const p = list[i]
                if (p && p.dbusName === popup.lastActiveName)
                    return p
            }
        }

        return list.length > 0 ? list[0] : null
    }

    onPlayerChanged: {
        if (player)
            lastActiveName = player.dbusName
        seeking = false
    }

    function refreshPlayerActivity() {
        const sourcePlayers = Mpris.players.values
        const now = Date.now()
        const previous = popup.playerActivity
        const next = ({})

        for (let i = 0; i < sourcePlayers.length; ++i) {
            const p = sourcePlayers[i]
            if (!p)
                continue

            const key = String(p.dbusName || i)
            const old = previous[key] || null
            let lastPosition = old ? Number(old.position) : NaN
            let lastMovement = old ? Number(old.lastMovement) : now
            let stale = false

            if (p.isPlaying && p.lengthSupported && p.positionSupported && Number(p.length) > 1) {
                const current = Number(p.position)

                if (!isFinite(current)) {
                    lastPosition = NaN
                    lastMovement = now
                } else if (!isFinite(lastPosition) || Math.abs(current - lastPosition) > 0.15) {
                    lastPosition = current
                    lastMovement = now
                }

                stale = now - lastMovement >= popup.stalePlayingMs
            } else {
                lastPosition = isFinite(Number(p.position)) ? Number(p.position) : 0
                lastMovement = now
            }

            next[key] = {
                position: lastPosition,
                lastMovement: lastMovement,
                stale: stale
            }
        }

        popup.playerActivity = next
    }

    function volumeHonored(p) {
        if (!p || !p.volumeSupported || !p.canControl)
            return false
        const id = (String(p.dbusName || "") + " " + String(p.desktopEntry || "")).toLowerCase()
        return !/chrom|vivaldi|brave|opera|edge/.test(id)
    }

    function streamOf(p) {
        if (!p)
            return null
        const wanted = String(p.identity || "").toLowerCase()
        if (wanted.length === 0)
            return null
        return audio.apps.find(node => {
            if (!audio.isOutputApp(node))
                return false
            const name = String(audio.label(node)).toLowerCase()
            return name.indexOf(wanted) >= 0 || wanted.indexOf(name) >= 0
        }) || null
    }

    AudioModel {
        id: audio

        active: popup.visible
    }

    readonly property QtObject mixer: QtObject {
        function muted(p) {
            const node = popup.streamOf(p)
            return node ? audio.muted(node) : false
        }

        function isCapture(p) {
            return false
        }

        function percent(p) {
            const node = popup.streamOf(p)
            if (node)
                return audio.percent(node)
            return popup.volumeHonored(p) ? Math.round(p.volume * 100) : 0
        }

        function setVolume(p, value) {
            const node = popup.streamOf(p)
            if (node)
                audio.setVolume(node, value)
            else if (popup.volumeHonored(p))
                p.volume = Math.max(0, Math.min(1, value / 100))
        }

        function toggleMute(p) {
            const node = popup.streamOf(p)
            if (node)
                audio.toggleMute(node)
        }
    }

    function toggleRepeat() {
        if (!player || !player.loopSupported || !player.canControl)
            return

        if (player.loopState === MprisLoopState.Track)
            player.loopState = MprisLoopState.None
        else
            player.loopState = MprisLoopState.Track
    }

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? Math.round((anchorWindow.width - width) / 2) : 0
    anchor.rect.y: BarPlace.below(anchorWindow)
    implicitWidth: (PopupStyle.view("media") === "cover" ? 270 : (PopupStyle.view("media") === "bar" ? 420 : 460)) + 2 * Theme.fillet
    implicitHeight: body.implicitHeight + 24
    color: "transparent"

    onVisibleChanged: {
        if (!visible) {
            seeking = false
            pinned = false
            selectedDbusName = ""
        }
    }

    function selectPlayer(p) {
        if (!p)
            return
        selectedDbusName = p.dbusName
        pinned = true
        seeking = false
    }

    function formatTime(seconds) {
        if (!isFinite(seconds) || seconds < 0)
            return "0:00"

        const total = Math.floor(seconds)
        const minutes = Math.floor(total / 60)
        const secs = total % 60
        const hours = Math.floor(minutes / 60)

        if (hours > 0)
            return hours + ":" + String(minutes % 60).padStart(2, "0") + ":" + String(secs).padStart(2, "0")

        return minutes + ":" + String(secs).padStart(2, "0")
    }

    function currentPosition() {
        if (!player)
            return 0
        return Math.max(0, player.position || 0)
    }

    function seekTo(share) {
        if (!player || !player.lengthSupported || !player.positionSupported || !player.canSeek)
            return

        const ratio = Math.max(0, Math.min(1, share))
        seeking = true
        seekValue = ratio * player.length
    }

    function commitSeek() {
        if (!player || !seeking)
            return

        if (player.lengthSupported && player.positionSupported && player.canSeek)
            player.position = seekValue

        seeking = false
    }

    function togglePlaying() {
        if (!player)
            return

        if (player.canTogglePlaying)
            player.togglePlaying()
        else if (player.isPlaying && player.canPause)
            player.pause()
        else if (!player.isPlaying && player.canPlay)
            player.play()
    }

    function trackUrl(p) {
        if (!p)
            return ""

        try {
            const metadata = p.metadata
            if (metadata && metadata["xesam:url"])
                return String(metadata["xesam:url"])
        } catch (e) {
        }

        return ""
    }


    function windowKeys(p) {
        const keys = []
        const ignore = ["org", "com", "net", "io", "www", "app", "client", "desktop",
                        "media", "player", "mediaplayer2", "mpris", "instance"]

        function add(value) {
            const v = String(value || "").toLowerCase().trim()
            if (v.length >= 3 && keys.indexOf(v) < 0)
                keys.push(v)
        }

        const entry = String(p.desktopEntry || "").toLowerCase().replace(/\.desktop$/, "")
        add(entry)
        for (const seg of entry.split(".")) {
            if (ignore.indexOf(seg) < 0)
                add(seg)
        }

        add(p.identity)

        const bus = String(p.dbusName || "").toLowerCase()
            .replace("org.mpris.mediaplayer2.", "")
            .replace(/\.instance[0-9_]+$/, "")
        add(bus)

        return keys
    }

    function luaString(text) {
        return "\"" + String(text).replace(/[\x00-\x1f]/g, "").replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\""
    }

    function workspaceSelector(client) {
        if (!client || !client.workspace)
            return ""

        const ws = client.workspace
        const name = String(ws.name || "").trim()

        if (name.indexOf("special:") === 0)
            return name

        const id = Number(ws.id)
        if (isFinite(id) && id > 0)
            return String(id)

        if (name.length > 0)
            return name.indexOf("name:") === 0 ? name : "name:" + name

        return ""
    }

    function findPlayerWindow(clients, p, pid) {
        const keys = windowKeys(p)
        const title = String(p.trackTitle || "").toLowerCase().trim()
        const artist = String(p.trackArtist || "").toLowerCase().trim()
        let best = null
        let bestScore = -1

        for (const c of clients) {
            if (!c || !c.address)
                continue

            const cls = String(c.class || "").toLowerCase()
            const initCls = String(c.initialClass || "").toLowerCase()
            const winTitle = String(c.title || "").toLowerCase()
            const clientPid = Number(c.pid) || 0

            let score = 0

            if (pid > 0 && clientPid === pid)
                score += 300

            for (const k of keys) {
                if (cls === k || initCls === k)
                    score = Math.max(score, 120)
                else if (cls.length >= 3 && (cls.includes(k) || k.includes(cls)))
                    score = Math.max(score, 70)
            }

            if (title.length >= 3 && winTitle.includes(title))
                score += 100

            if (artist.length >= 3 && winTitle.includes(artist))
                score += 25

            if (score <= 0)
                continue

            if (score > bestScore) {
                best = c
                bestScore = score
            }
        }

        return best
    }

    function focusPlayerFromClients(raw) {
        const p = popup.pendingPlayer
        const pid = Number(popup.pendingPlayerPid) || 0
        popup.pendingPlayer = null
        popup.pendingPlayerPid = 0

        if (!p)
            return

        let clients = []
        try {
            clients = JSON.parse(raw)
        } catch (e) {
            clients = []
        }

        const win = findPlayerWindow(clients, p, pid)
        if (win) {
            const ws = workspaceSelector(win)
            const address = String(win.address || "").trim()

            if (address.length === 0)
                return

            if (ws.length > 0) {
                const workspaceCommand = "hl.dsp.focus({ workspace = " + luaString(ws) + " })"
                Quickshell.execDetached(["hyprctl", "dispatch", workspaceCommand])
            }

            popup.pendingFocusAddress = address
            focusWindowTimer.restart()
            return
        }

        if (p.canRaise) {
            p.raise()
            return
        }

        const url = trackUrl(p)
        if (/^https?:\/\/[^\s]+$/i.test(url))
            Quickshell.execDetached(["xdg-open", url])
    }

    function resolvePlayerPid(raw) {
        const p = popup.pendingPlayer
        if (!p)
            return

        const text = String(raw || "")
        const match = text.match(/\bu\s+(\d+)\b/)
        const pid = match ? Number(match[1]) : 0
        popup.pendingPlayerPid = isFinite(pid) ? pid : 0

        clientsProc.running = true
    }

    function openPlayerWindow() {
        if (!player)
            return

        popup.pendingPlayer = player
        popup.pendingPlayerPid = 0
        UiState.mediaPopupOpen = false

        const busName = String(player.dbusName || "").trim()
        if (busName.length === 0) {
            clientsProc.running = true
            return
        }

        playerPidProc.command = [
            "busctl", "--user", "call",
            "org.freedesktop.DBus",
            "/org/freedesktop/DBus",
            "org.freedesktop.DBus",
            "GetConnectionUnixProcessID",
            "s", busName
        ]
        playerPidProc.running = true
    }

    Process {
        id: playerPidProc
        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: popup.resolvePlayerPid(text)
        }
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: popup.focusPlayerFromClients(text)
        }
    }

    Timer {
        id: focusWindowTimer
        interval: 80
        repeat: false
        onTriggered: {
            const address = popup.pendingFocusAddress
            popup.pendingFocusAddress = ""

            if (address.length === 0)
                return

            const windowCommand = "hl.dsp.focus({ window = " + luaString("address:" + address) + " })"
            Quickshell.execDetached(["hyprctl", "dispatch", windowCommand])
        }
    }

    Timer {
        interval: 500
        running: popup.visible && popup.player && popup.player.isPlaying
        repeat: true
        onTriggered: popup.player.positionChanged()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: popup.refreshPlayerActivity()
    }

    PopupFrame {
        id: frame
        anchors.fill: parent
        centered: true
        open: UiState.mediaPopupOpen && popup.playerCount > 0

        PopupView {
            id: body

            x: 12
            y: 12
            width: frame.bodyWidth - 24
            values: ({ media: popup })
            view: !popup.visible ? "" : (PopupStyle.view("media") === "cover" ? "MediaViewCover.qml"
                : (PopupStyle.view("media") === "bar" ? "MediaViewBar.qml" : "MediaViewSide.qml"))
        }
    }
}
