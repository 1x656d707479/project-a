pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    readonly property var positions: ["top-right", "top-left", "bottom-right", "bottom-left"]
    readonly property var modes: ["normal", "silent", "important", "blocked"]
    readonly property var timeChoices: {
        const out = []
        for (let h = 0; h < 24; ++h) {
            out.push((h < 10 ? "0" : "") + h + ":00")
            out.push((h < 10 ? "0" : "") + h + ":30")
        }
        return out
    }
    readonly property string defaultSound: Quickshell.shellPath("sounds/notification.wav")

    property bool popupsEnabled: true
    property real duration: 6.5
    property real cardHeight: 0
    property string position: "top-right"
    property bool dnd: false
    property bool scheduleEnabled: false
    property string scheduleFrom: "22:00"
    property string scheduleTo: "07:00"
    property bool criticalBypass: true
    property bool suppressInFocus: true
    property bool soundEnabled: false
    property string soundFile: ""
    property int soundVolume: 70
    property int collapseAt: 0
    property var rules: ({})
    property var seenApps: []
    property var soundChoices: []
    property bool loaded: false
    property bool touched: false
    property int nowMinutes: 0
    property int played: 0
    property int liveToasts: 0
    property int trackedCount: 0
    property int tested: 0

    readonly property string statePath: Quickshell.statePath("notifications.json")
    readonly property string soundsDir: Quickshell.shellPath("sounds")
    readonly property bool atTop: position.indexOf("top") === 0
    readonly property bool atLeft: position.indexOf("left") > 0
    readonly property bool scheduled: scheduleEnabled && inSchedule(nowMinutes)
    readonly property bool focusSuppressed: suppressInFocus && TimeState.focusRunning && TimeState.focusPhase === "focus"
    readonly property bool dndActive: dnd || scheduled
    readonly property bool suppressed: dndActive || focusSuppressed
    readonly property string soundPath: soundFile.length > 0 ? soundFile : defaultSound
    readonly property var apps: {
        const names = {}
        seenApps.forEach(n => names[n] = true)
        Object.keys(rules).forEach(n => names[n] = true)
        return Object.keys(names).sort((a, b) => a.localeCompare(b))
    }

    function minutesOf(text) {
        const m = /^(\d{2}):(\d{2})$/.exec(String(text))
        return m && Number(m[1]) < 24 && Number(m[2]) < 60 ? Number(m[1]) * 60 + Number(m[2]) : -1
    }

    function inSchedule(minutes) {
        const from = minutesOf(scheduleFrom)
        const to = minutesOf(scheduleTo)
        if (from < 0 || to < 0 || from === to)
            return false
        return from < to ? (minutes >= from && minutes < to) : (minutes >= from || minutes < to)
    }

    function clock() {
        const d = TimeZone.shifted(Date.now())
        nowMinutes = d.getUTCHours() * 60 + d.getUTCMinutes()
    }

    function validApp(name) {
        const t = String(name)
        return t.length >= 1 && t.length <= 80 && !/[\u0000-\u001f|]/.test(t) && t !== "__proto__" && t !== "constructor" && t !== "prototype"
    }

    function validSound(path) {
        return path === "" || /^\/[A-Za-z0-9._\/+ -]+\.(wav|oga|ogg|flac)$/.test(String(path)) && String(path).indexOf("..") < 0
    }

    function set(key, value) {
        let v = value
        if (key === "popupsEnabled" || key === "dnd" || key === "scheduleEnabled" || key === "criticalBypass" || key === "suppressInFocus" || key === "soundEnabled")
            v = value === true
        else if (key === "duration")
            v = Math.max(2, Math.min(30, Math.round(Number(value) * 2) / 2))
        else if (key === "soundVolume")
            v = Math.max(0, Math.min(100, Math.round(Number(value))))
        else if (key === "collapseAt")
            v = Math.max(0, Math.min(12, Math.round(Number(value))))
        else if (key === "position")
            v = positions.indexOf(value) >= 0 ? value : null
        else if (key === "scheduleFrom" || key === "scheduleTo")
            v = minutesOf(value) >= 0 ? String(value) : null
        else if (key === "soundFile")
            v = validSound(value) ? String(value) : null
        else
            return false
        if (v === null || (typeof v === "number" && isNaN(v)))
            return false
        touched = true
        root[key] = v
        saveTimer.restart()
        return true
    }

    function ruleFor(app) {
        return Object.prototype.hasOwnProperty.call(rules, app) ? rules[app] : { mode: "normal", hideBody: false }
    }

    function setRule(app, mode, hideBody) {
        if (!validApp(app) || modes.indexOf(mode) < 0)
            return false
        touched = true
        const r = Object.assign({}, rules)
        if (mode === "normal" && hideBody !== true)
            delete r[app]
        else
            r[app] = { mode: mode, hideBody: hideBody === true }
        rules = r
        saveTimer.restart()
        return true
    }

    function forgetApp(app) {
        touched = true
        const r = Object.assign({}, rules)
        delete r[app]
        rules = r
        seenApps = seenApps.filter(n => n !== app)
        saveTimer.restart()
        return true
    }

    property double lastNoted: 0

    function noteApp(app) {
        const name = String(app || "").trim()
        if (!validApp(name) || seenApps.indexOf(name) >= 0)
            return
        const now = Date.now()
        if (now - lastNoted < 1000)
            return
        lastNoted = now
        touched = true
        seenApps = [name].concat(seenApps).slice(0, 40)
        saveTimer.restart()
    }

    function hidesBody(app) {
        return ruleFor(String(app || "")).hideBody === true
    }

    function decide(app, urgency) {
        const rule = ruleFor(String(app || ""))
        const critical = urgency === "critical"
        const out = { block: false, show: false, sound: false, hideBody: rule.hideBody === true }
        if (rule.mode === "blocked") {
            out.block = true
            return out
        }
        if (rule.mode === "silent" || !popupsEnabled)
            return out
        if (suppressed && rule.mode !== "important" && !(criticalBypass && critical))
            return out
        out.show = true
        out.sound = soundEnabled
        return out
    }

    function loadSounds() {
        if (!lister.running)
            lister.run([PaBin.path, "notification-sound", soundsDir, "list"])
    }

    function playSound() {
        player.run([PaBin.path, "notification-sound", soundsDir, "play", soundPath, String(soundVolume)])
        played += 1
    }

    function sendTest() {
        tester.run(["notify-send", "-a", "Project A", UiState.tr("Проверка уведомлений", "Notification test"), UiState.tr("Так выглядит всплывающее уведомление.", "This is how a popup notification looks.")])
        tested += 1
    }

    function soundName(path) {
        const hit = soundChoices.find(c => c.path === path)
        return hit ? hit.name : String(path).split("/").pop()
    }

    function snapshot() {
        return {
            version: 1,
            popupsEnabled: popupsEnabled, duration: duration, position: position, dnd: dnd,
            scheduleEnabled: scheduleEnabled, scheduleFrom: scheduleFrom, scheduleTo: scheduleTo, criticalBypass: criticalBypass,
            suppressInFocus: suppressInFocus, soundEnabled: soundEnabled, soundFile: soundFile, soundVolume: soundVolume, collapseAt: collapseAt,
            rules: rules, seenApps: seenApps
        }
    }

    function applyState(text) {
        try {
            const d = JSON.parse(String(text).trim())
            if (d && typeof d === "object" && !touched) {
                const keys = ["popupsEnabled", "duration", "position", "dnd", "scheduleEnabled", "scheduleFrom", "scheduleTo", "criticalBypass", "suppressInFocus", "soundEnabled", "soundFile", "soundVolume", "collapseAt"]
                keys.forEach(k => {
                    if (k in d)
                        set(k, d[k])
                })
                if (d.rules && typeof d.rules === "object") {
                    const r = {}
                    Object.keys(d.rules).forEach(app => {
                        const x = d.rules[app]
                        if (validApp(app) && x && modes.indexOf(x.mode) >= 0)
                            r[app] = { mode: x.mode, hideBody: x.hideBody === true }
                    })
                    rules = r
                }
                if (Array.isArray(d.seenApps))
                    seenApps = d.seenApps.filter(validApp).slice(0, 40)
            }
        } catch (e) {
        }
        touched = false
        loaded = true
    }

    Component.onCompleted: {
        clock()
        reader.run([PaBin.path, "state-file", "read", statePath])
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify(root.snapshot())])
    }

    Timer {
        interval: 20000
        running: true
        repeat: true
        onTriggered: root.clock()
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: lister

        onFinished: (code, output, errors) => root.soundChoices = String(output).split("\n").filter(l => l.indexOf("|") > 0).map(l => ({ path: l.substring(0, l.indexOf("|")), name: l.substring(l.indexOf("|") + 1) })).filter(c => root.validSound(c.path))
    }

    ScriptRunner {
        id: player
    }

    ScriptRunner {
        id: tester
    }
}
