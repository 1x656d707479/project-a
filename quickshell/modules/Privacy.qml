pragma Singleton
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick
import "ScriptRunner.qml"
import "AppSettings.qml"
import "screenshot"

Item {
    id: root

    property real anchorX: 0
    property var cameraProcesses: []
    property int confirmPid: 0
    property var noticeEntries: []
    property bool noticeOpen: false
    property var knownKeys: ({})
    property var shownAt: ({})
    property var leftAt: ({})

    readonly property int noticeHold: 4000
    readonly property int noticeCooldown: 5000
    readonly property int noticeRegrace: 60000
    readonly property int noticeMaxRows: 4

    readonly property var streams: Pipewire.ready ? Pipewire.nodes.values.filter(n => n && n.isStream) : []
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sourceMuted: root.source && root.source.audio ? root.source.audio.muted : false
    readonly property var micEntries: root.streamEntries(root.streams, "Stream/Input/Audio")
    readonly property var nodes: Pipewire.ready ? Pipewire.nodes.values.filter(n => n) : []
    readonly property var links: Pipewire.ready ? Pipewire.linkGroups.values.filter(l => l && l.source && l.target) : []
    readonly property var screenStreams: root.nodes.filter(n => root.isScreenStream(n))
    property var casts: []
    readonly property var screenEntries: root.shareEntries(root.screenStreams, root.links, root.casts)
    readonly property var screenViewers: root.viewerIds(root.screenStreams, root.links)
    readonly property var videoEntries: root.mergeVideo(root.streamEntries(root.streams.filter(n => root.screenViewers.indexOf(n.id) < 0), "Stream/Input/Video"), root.cameraProcesses)
    readonly property var sharedMonitors: root.casts.filter(c => c.owner === "monitor").map(c => c.name)
    readonly property bool screenActive: root.screenEntries.length > 0
    readonly property bool shareFrame: AppSettings.loaded && AppSettings.get("privacy", ({})).shareFrame !== false
    readonly property bool frameWanted: root.shareFrame && ((root.screenActive && root.sharedMonitors.length > 0) || root.recordingActive)
    readonly property string frameRule: "hl.layer_rule({ name = \"pa-share-frame\", match = { namespace = \"quickshell-share-frame\" }, no_screen_share = true })"
    property bool frameRuled: false
    readonly property var frameMonitors: root.frameWanted && root.frameRuled ? (root.screenActive ? root.sharedMonitors : []) : []
    readonly property var frameAreas: root.frameWanted && root.frameRuled ? root.recordedAreas : []
    readonly property var micApps: root.micEntries.map(e => e.name)
    readonly property var videoApps: root.videoEntries.map(e => e.name)
    readonly property bool micActive: root.micEntries.length > 0
    readonly property bool cameraActive: root.videoEntries.length > 0
    readonly property bool recordingActive: Screenshot.recording
    readonly property var recordingEntries: Screenshot.recording ? [{ name: "recording" }] : []
    readonly property bool recordingOnly: root.recordingActive && !root.micActive && !root.cameraActive && !root.screenActive
    readonly property var recordedAreas: Screenshot.recording && Screenshot.recordShape.length === 4 ? [{ monitor: Screenshot.recordMonitor, x: Screenshot.recordShape[0], y: Screenshot.recordShape[1], w: Screenshot.recordShape[2], h: Screenshot.recordShape[3] }] : []
    readonly property bool active: root.micActive || root.cameraActive || root.screenActive || root.recordingActive

    function prop(node, key) {
        const p = node.properties
        return p && p[key] !== undefined ? String(p[key]) : ""
    }

    function clean(text) {
        return String(text || "").replace(/\s+/g, " ").trim().slice(0, 64)
    }

    function nameOf(node) {
        return root.clean(root.prop(node, "application.name") || root.prop(node, "application.process.binary") || node.nickname || node.description || node.name) || "?"
    }

    function streamEntries(nodes, mediaClass) {
        const out = []
        for (let i = 0; i < nodes.length; ++i) {
            const node = nodes[i]
            if (root.prop(node, "media.class") !== mediaClass)
                continue
            if (root.prop(node, "stream.capture.sink") === "true")
                continue
            out.push({ name: root.nameOf(node), node: node, pids: [], kind: "stream" })
        }
        return out
    }

    function mergeVideo(streamList, processList) {
        const out = streamList.slice()
        for (let i = 0; i < processList.length; ++i) {
            if (!out.some(e => e.name === processList[i].name))
                out.push(processList[i])
        }
        return out
    }

    function parseCameras(text) {
        const byName = {}
        const order = []
        const lines = String(text || "").split("\n")
        for (let i = 0; i < lines.length; ++i) {
            const parts = lines[i].split("|")
            const pid = /^[0-9]+$/.test(parts[0]) ? parseInt(parts[0]) : 0
            const name = root.clean(parts.slice(1).join("|"))
            if (parts.length < 2 || name.length === 0 || pid <= 1)
                continue
            if (!byName[name]) {
                byName[name] = { name: name, node: null, pids: [], kind: "device" }
                order.push(name)
            }
            byName[name].pids.push(pid)
        }
        return order.map(n => byName[n])
    }

    function isScreenStream(node) {
        return String(node.name || "").indexOf("xdph-streaming-") === 0
    }

    function viewerIds(streamList, linkList) {
        const sources = streamList.map(n => n.id)
        return linkList.filter(l => sources.indexOf(l.source.id) >= 0).map(l => l.target.id)
    }

    function castEvent(data, known) {
        const parts = String(data).split(",")
        if (parts.length < 3 || (parts[0] !== "0" && parts[0] !== "1"))
            return known
        const owner = parts[1] === "1" ? "window" : "monitor"
        const name = root.clean(parts.slice(2).join(","))
        const list = known.slice()
        const at = list.findIndex(c => c.owner === owner && c.name === name)
        if (parts[0] === "1")
            list.push({ owner: owner, name: name })
        else if (at >= 0)
            list.splice(at, 1)
        return list.slice(-16)
    }

    function castLabel(cast) {
        return cast.owner === "window"
            ? UiState.tr("окно «", "window “") + cast.name + UiState.tr("»", "”")
            : UiState.tr("монитор ", "monitor ") + cast.name
    }

    function shared(castList) {
        const seen = []
        castList.forEach(c => {
            const label = root.castLabel(c)
            if (seen.indexOf(label) < 0)
                seen.push(label)
        })
        return seen.join(", ")
    }

    function shareEntries(streamList, linkList, castList) {
        const what = root.shared(castList)
        return streamList.map(stream => {
            const viewers = linkList.filter(l => l.source.id === stream.id).map(l => root.nameOf(l.target))
            return {
                name: viewers.length > 0 ? viewers.join(", ") : UiState.tr("Программа", "A program"),
                what: what.length > 0 ? what : UiState.tr("экран", "the screen"),
                node: stream
            }
        })
    }

    function stopShare(entry) {
        if (entry && entry.node)
            actionRunner.run(["pw-cli", "destroy", String(entry.node.id)])
    }

    function toggleShareFrame() {
        const stored = Object.assign({}, AppSettings.get("privacy", ({})))
        stored.shareFrame = !root.shareFrame
        AppSettings.set("privacy", stored)
    }

    function hideFrameFromViewers() {
        if (root.frameWanted && !root.frameRuled)
            ruleRunner.run(["hyprctl", "eval", root.frameRule])
    }

    function muted(entry) {
        return !!(entry && entry.node && entry.node.audio && entry.node.audio.muted)
    }

    function toggleMicEntry(entry) {
        if (entry && entry.node && entry.node.audio)
            entry.node.audio.muted = !entry.node.audio.muted
    }

    function toggleSource() {
        if (root.source && root.source.audio)
            root.source.audio.muted = !root.source.audio.muted
    }

    function stopCamera(entry) {
        if (!entry)
            return
        if (entry.kind === "stream" && entry.node) {
            actionRunner.run(["pw-cli", "destroy", String(entry.node.id)])
            return
        }
        if (entry.pids.length === 0)
            return
        if (root.confirmPid === entry.pids[0]) {
            root.confirmPid = 0
            confirmTimer.stop()
            actionRunner.run(["kill", "-TERM", "--"].concat(entry.pids.map(p => String(p))))
        } else {
            root.confirmPid = entry.pids[0]
            confirmTimer.restart()
        }
    }

    function activeKeys() {
        const out = []
        const seen = {}
        const add = (kind, list) => {
            for (let i = 0; i < list.length; ++i) {
                const key = kind + ":" + list[i].name
                if (seen[key])
                    continue
                seen[key] = true
                out.push({ key: key, kind: kind, name: list[i].name })
            }
        }
        add("mic", root.micEntries)
        add("cam", root.videoEntries)
        add("screen", root.screenEntries)
        add("rec", root.recordingEntries)
        return out
    }

    function checkNew(list) {
        const now = Date.now()
        const current = list || root.activeKeys()
        const fresh = current.filter(e => !root.knownKeys[e.key]
            && (e.kind === "rec" || (now - (root.shownAt[e.key] || 0) > root.noticeCooldown
            && now - (root.leftAt[e.key] || 0) > root.noticeRegrace)))
        const known = {}
        for (let i = 0; i < current.length; ++i)
            known[current[i].key] = true
        const left = {}
        for (const k in root.leftAt) {
            if (now - root.leftAt[k] <= root.noticeRegrace && !known[k])
                left[k] = root.leftAt[k]
        }
        for (const k in root.knownKeys) {
            if (!known[k])
                left[k] = now
        }
        root.leftAt = left
        root.knownKeys = known
        const stamps = {}
        for (const k in root.shownAt) {
            if (now - root.shownAt[k] <= root.noticeCooldown)
                stamps[k] = root.shownAt[k]
        }
        if (fresh.length === 0) {
            root.shownAt = stamps
            return
        }
        const merged = root.noticeOpen ? root.noticeEntries.map(e => ({ name: e.name, mic: e.mic, cam: e.cam, screen: e.screen, rec: e.rec, what: e.what })) : []
        for (let j = 0; j < fresh.length; ++j) {
            stamps[fresh[j].key] = now
            let item = merged.find(e => e.name === fresh[j].name)
            if (!item) {
                item = { name: fresh[j].name, mic: false, cam: false, screen: false, rec: false, what: "" }
                merged.push(item)
            }
            if (fresh[j].kind === "mic")
                item.mic = true
            else if (fresh[j].kind === "cam")
                item.cam = true
            else if (fresh[j].kind === "rec")
                item.rec = true
            else {
                item.screen = true
                item.what = root.shared(root.casts)
            }
        }
        root.shownAt = stamps
        root.noticeEntries = merged.slice(0, root.noticeMaxRows)
        root.noticeOpen = true
        noticeTimer.restart()
    }

    function dismissNotice() {
        noticeTimer.stop()
        root.noticeOpen = false
    }

    function info() {
        return {
            sourceMuted: root.sourceMuted,
            mic: root.micEntries.map(e => ({ name: e.name, muted: root.muted(e) })),
            video: root.videoEntries.map(e => ({ name: e.name, kind: e.kind, pids: e.pids })),
            screen: root.screenEntries.map(e => ({ name: e.name, what: e.what })),
            monitors: root.sharedMonitors,
            recording: root.recordingActive,
            frame: root.frameMonitors,
            frameAreas: root.frameAreas
        }
    }

    PwObjectTracker { objects: root.streams.concat(root.screenStreams, root.links, root.source ? [root.source] : []) }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "screencastv2")
                root.casts = root.castEvent(event.data, root.casts)
            if (event.name === "configreloaded") {
                root.frameRuled = false
                root.hideFrameFromViewers()
            }
        }
    }

    ScriptRunner { id: actionRunner }

    ScriptRunner {
        id: ruleRunner

        onFinished: (code, output) => root.frameRuled = code === 0 && output.trim() === "ok"
    }

    onFrameWantedChanged: root.hideFrameFromViewers()
    onScreenActiveChanged: if (!root.screenActive) root.casts = []

    ScriptRunner {
        id: cameraRunner

        onFinished: (code, output) => {
            if (code === 0)
                root.cameraProcesses = root.parseCameras(output)
        }
    }

    onMicEntriesChanged: if (!checkTimer.running) checkTimer.start()
    onVideoEntriesChanged: if (!checkTimer.running) checkTimer.start()
    onScreenEntriesChanged: if (!checkTimer.running) checkTimer.start()
    onRecordingActiveChanged: if (!checkTimer.running) checkTimer.start()

    Timer {
        id: checkTimer

        interval: 500
        onTriggered: root.checkNew()
    }

    Timer {
        id: noticeTimer

        interval: root.noticeHold
        onTriggered: root.noticeOpen = false
    }

    Timer {
        id: confirmTimer

        interval: 4000
        onTriggered: root.confirmPid = 0
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: cameraRunner.run([PaBin.path, "camera-users"])
    }
}
