pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../"

Item {
    id: root

    readonly property var transforms: [0, 1, 2, 3]
    readonly property var scalePresets: [1, 1.25, 1.5, 1.75, 2]
    readonly property int confirmSeconds: 20
    readonly property var commonResolutions: ["1024x768", "1280x720", "1280x800", "1366x768", "1440x900", "1600x900", "1680x1050", "1920x1080", "1920x1200", "2560x1440", "2560x1600", "3840x2160"]
    readonly property var commonRates: [24, 30, 50, 60, 75, 90, 100, 120, 144, 165, 240]

    property var monitors: []
    property string selected: ""
    property var saved: ({})
    property int vrr: 0
    property bool vrrSaved: false
    property bool loaded: false
    property bool touched: false
    property int brightness: -1
    property bool brightnessKnown: false
    property int pendingBrightness: -1
    property string lastError: ""
    property var trial: null
    property int countdown: 0
    property int applied: 0
    property var draft: null
    property var held: ({})
    readonly property bool hasDrafts: draft !== null || Object.keys(held).length > 0
    readonly property int snapPixels: 14
    readonly property int gridPixels: 80

    readonly property string statePath: Quickshell.statePath("display.json")
    readonly property var current: monitors.find(m => m.name === selected) || monitors[0] || null
    readonly property var enabledMonitors: monitors.filter(m => !m.disabled)

    function parseModes(list) {
        const out = []
        ;(list || []).forEach(text => {
            const m = /^(\d+)x(\d+)@([\d.]+)Hz$/.exec(String(text))
            if (m)
                out.push({ width: Number(m[1]), height: Number(m[2]), hz: Number(m[3]), mode: m[1] + "x" + m[2] + "@" + m[3] })
        })
        return out
    }

    function parseMonitors(text) {
        let rows = []
        try {
            rows = JSON.parse(text)
        } catch (e) {
            rows = []
        }
        return rows.filter(m => m && /^[A-Za-z0-9_.:-]+$/.test(String(m.name))).map(m => ({
            name: String(m.name),
            description: String(m.description || m.name),
            width: Number(m.width),
            height: Number(m.height),
            hz: Math.round(Number(m.refreshRate) * 100) / 100,
            scale: Math.round(Number(m.scale) * 100) / 100,
            transform: Number(m.transform) || 0,
            x: Number(m.x) || 0,
            y: Number(m.y) || 0,
            disabled: m.disabled === true,
            focused: m.focused === true,
            modes: parseModes(m.availableModes)
        }))
    }

    function maxSize(mon) {
        let w = mon ? mon.width : 0
        let h = mon ? mon.height : 0
        ;(mon ? mon.modes : []).forEach(m => {
            w = Math.max(w, m.width)
            h = Math.max(h, m.height)
        })
        return { width: w, height: h }
    }

    function maxHz(mon) {
        let hz = mon ? mon.hz : 0
        ;(mon ? mon.modes : []).forEach(m => {
            hz = Math.max(hz, m.hz)
        })
        return hz
    }

    function listedResolutions(mon) {
        const seen = {}
        const out = []
        ;(mon ? mon.modes : []).forEach(m => {
            const key = m.width + "x" + m.height
            if (!seen[key]) {
                seen[key] = true
                out.push(key)
            }
        })
        return out
    }

    function isListed(mon, resolution) {
        return listedResolutions(mon).indexOf(resolution) >= 0
    }

    function area(resolution) {
        const p = String(resolution).split("x")
        return Number(p[0]) * Number(p[1])
    }

    function resolutions(mon) {
        if (!mon)
            return []
        const out = listedResolutions(mon)
        const cur = currentResolution(mon)
        if (out.indexOf(cur) < 0)
            out.push(cur)
        const limit = maxSize(mon)
        commonResolutions.forEach(r => {
            const p = r.split("x")
            if (out.indexOf(r) < 0 && Number(p[0]) <= limit.width && Number(p[1]) <= limit.height)
                out.push(r)
        })
        return out.sort((a, b) => area(b) - area(a))
    }

    function ratesFor(mon, resolution) {
        return (mon ? mon.modes : []).filter(m => m.width + "x" + m.height === resolution)
    }

    function ratesAll(mon, resolution) {
        if (!mon)
            return []
        const listed = ratesFor(mon, resolution)
        const p = String(resolution).split("x")
        const out = listed.map(m => Object.assign({ custom: false }, m))
        const top = maxHz(mon) + 0.6
        commonRates.forEach(hz => {
            if (hz <= top && !out.some(m => Math.abs(m.hz - hz) < 0.6))
                out.push({ width: Number(p[0]), height: Number(p[1]), hz: hz, mode: resolution + "@" + hz, custom: true })
        })
        return out.sort((a, b) => b.hz - a.hz)
    }

    function currentResolution(mon) {
        return mon ? mon.width + "x" + mon.height : ""
    }

    function bestRate(mon, resolution) {
        const list = ratesFor(mon, resolution)
        if (list.length === 0)
            return null
        const same = list.find(m => Math.abs(m.hz - mon.hz) < 0.6)
        return same || list.reduce((a, b) => b.hz > a.hz ? b : a)
    }

    function logicalSize(mon) {
        const swap = mon.transform % 2 === 1
        const w = swap ? mon.height : mon.width
        const h = swap ? mon.width : mon.height
        return { width: Math.round(w / mon.scale), height: Math.round(h / mon.scale) }
    }

    function snapshot(mon) {
        return {
            name: mon.name,
            mode: mon.width + "x" + mon.height + "@" + mon.hz,
            x: mon.x,
            y: mon.y,
            scale: mon.scale,
            transform: mon.transform,
            disabled: mon.disabled
        }
    }

    function luaFor(state) {
        if (state.disabled === true)
            return "hl.monitor({ output = " + JSON.stringify(state.name) + ", disabled = true })"
        return "hl.monitor({ output = " + JSON.stringify(state.name) + ", disabled = false, mode = " + JSON.stringify(String(state.mode))
            + ", position = " + JSON.stringify(Math.round(state.x) + "x" + Math.round(state.y))
            + ", scale = " + Number(state.scale) + ", transform = " + Math.round(state.transform) + " })"
    }

    function validState(state) {
        if (!state || !/^[A-Za-z0-9_.:-]+$/.test(String(state.name)))
            return false
        if (state.disabled === true)
            return true
        return /^\d+x\d+@[\d.]+$/.test(String(state.mode)) && isFinite(state.x) && isFinite(state.y)
            && state.scale >= 0.5 && state.scale <= 4 && state.transform >= 0 && state.transform <= 3
    }

    function requestChange(name, changes) {
        const mon = monitors.find(m => m.name === name)
        if (!mon || trial)
            return false
        const next = Object.assign(snapshot(mon), changes)
        if (!validState(next))
            return false
        if (next.disabled === true && enabledMonitors.filter(m => m.name !== name).length === 0)
            return false
        trial = { previous: snapshot(mon), next: next }
        countdown = confirmSeconds
        tick.restart()
        runApply(luaFor(next))
        return true
    }

    function trialSummary() {
        if (!trial)
            return ""
        const a = trial.previous
        const b = trial.next
        const parts = []
        if (b.disabled === true)
            parts.push(UiState.tr("монитор ", "monitor ") + b.name + UiState.tr(" будет выключен", " will be turned off"))
        else {
            if (a.disabled === true)
                parts.push(UiState.tr("монитор ", "monitor ") + b.name + UiState.tr(" будет включён", " will be turned on"))
            if (a.mode !== b.mode)
                parts.push(UiState.tr("режим ", "mode ") + String(b.mode).replace("@", " @ ") + UiState.tr(" Гц", " Hz"))
            if (a.scale !== b.scale)
                parts.push(UiState.tr("масштаб ", "scale ") + Math.round(b.scale * 100) + "%")
            if (a.transform !== b.transform)
                parts.push(UiState.tr("поворот ", "rotation ") + [UiState.tr("обычный", "normal"), "90°", "180°", "270°"][b.transform])
            if (a.x !== b.x || a.y !== b.y)
                parts.push(UiState.tr("положение ", "position ") + b.x + ", " + b.y)
        }
        return b.name + ": " + (parts.length > 0 ? parts.join("; ") : UiState.tr("без изменений", "no change"))
    }

    function setResolution(name, resolution) {
        const mon = monitors.find(m => m.name === name)
        if (!mon || !/^\d+x\d+$/.test(String(resolution)))
            return false
        const rate = bestRate(mon, resolution)
        return requestChange(name, { mode: rate ? rate.mode : resolution + "@" + Math.max(24, Math.round(mon.hz)) })
    }

    function setRate(name, mode) {
        return requestChange(name, { mode: mode })
    }

    function setScale(name, scale) {
        return requestChange(name, { scale: scale })
    }

    function setTransform(name, transform) {
        return requestChange(name, { transform: transform })
    }

    function setEnabled(name, enabled) {
        return requestChange(name, { disabled: !enabled })
    }

    function rectOf(mon, x, y) {
        const size = logicalSize(mon)
        return { name: mon.name, x: x, y: y, w: size.width, h: size.height }
    }

    function layoutRects() {
        return enabledMonitors.map(m => {
            const d = draft && draft.name === m.name ? draft : held[m.name]
            return d ? rectOf(m, d.x, d.y) : rectOf(m, m.x, m.y)
        })
    }

    function committedRects() {
        return enabledMonitors.map(m => rectOf(m, m.x, m.y))
    }

    function draftRect() {
        return layoutRects().find(r => draft && r.name === draft.name) || null
    }

    function positionOf(name) {
        if (draft && draft.name === name)
            return { x: draft.x, y: draft.y }
        if (held[name])
            return { x: held[name].x, y: held[name].y }
        const mon = monitors.find(m => m.name === name)
        return mon ? { x: mon.x, y: mon.y } : { x: 0, y: 0 }
    }

    function setDraft(name, x, y, snap, grid) {
        const mon = monitors.find(m => m.name === name)
        if (!mon || mon.disabled || !isFinite(x) || !isFinite(y))
            return false
        let nx = Math.round(x)
        let ny = Math.round(y)
        if (grid > 0) {
            nx = Math.round(nx / grid) * grid
            ny = Math.round(ny / grid) * grid
        } else if (snap > 0) {
            const others = layoutRects().filter(r => r.name !== name)
            const hit = DisplayLayout.snap(rectOf(mon, nx, ny), others, snap)
            nx = Math.round(hit.x)
            ny = Math.round(hit.y)
        }
        keepDraft(name)
        draft = { name: name, x: nx, y: ny }
        return true
    }

    function nudgeDraft(name, dx, dy) {
        const pos = positionOf(name)
        return setDraft(name, pos.x + dx, pos.y + dy, 0)
    }

    function keepDraft(name) {
        if (draft && draft.name !== name) {
            const next = Object.assign({}, held)
            next[draft.name] = { x: draft.x, y: draft.y }
            held = next
        }
        if (held[name]) {
            const next = Object.assign({}, held)
            delete next[name]
            held = next
        }
    }

    function clearDraft() {
        draft = null
        held = ({})
    }

    function draftMoved() {
        const mon = draft ? monitors.find(m => m.name === draft.name) : null
        return mon !== null && mon !== undefined && (mon.x !== draft.x || mon.y !== draft.y)
    }

    function draftOverlaps() {
        const r = draftRect()
        return r !== null && DisplayLayout.overlapsAny(r, layoutRects().filter(o => o.name !== r.name))
    }

    function draftDetached() {
        const r = draftRect()
        return r !== null && !DisplayLayout.touchesAny(r, layoutRects().filter(o => o.name !== r.name))
    }

    function applyDraft() {
        if (!draft || trial || !draftMoved() || draftOverlaps())
            return false
        const ok = requestChange(draft.name, { x: draft.x, y: draft.y })
        if (ok)
            draft = null
        return ok
    }

    onSelectedChanged: {
        if (draft && draft.name === selected)
            return
        const at = held[selected]
        keepDraft(selected)
        draft = at ? { name: selected, x: at.x, y: at.y } : null
    }

    function place(name, otherName, side) {
        const mon = monitors.find(m => m.name === name)
        const other = monitors.find(m => m.name === otherName)
        if (!mon || !other || mon.name === other.name)
            return false
        const a = logicalSize(mon)
        const b = logicalSize(other)
        const pos = {
            right: { x: other.x + b.width, y: other.y },
            left: { x: other.x - a.width, y: other.y },
            above: { x: other.x, y: other.y - a.height },
            below: { x: other.x, y: other.y + b.height }
        }[side]
        return pos ? requestChange(name, pos) : false
    }

    function confirm() {
        if (!trial)
            return false
        tick.stop()
        const s = Object.assign({}, saved)
        s[trial.next.name] = trial.next
        saved = s
        trial = null
        countdown = 0
        touched = true
        saveTimer.restart()
        readMonitors()
        return true
    }

    function revert() {
        if (!trial)
            return false
        tick.stop()
        const previous = trial.previous
        trial = null
        countdown = 0
        runApply(luaFor(previous))
        Qt.callLater(readMonitors)
        return true
    }

    function setVrr(value) {
        const v = Math.max(0, Math.min(2, Math.round(Number(value))))
        if (isNaN(v))
            return false
        vrr = v
        vrrSaved = true
        touched = true
        runApply("hl.config({ misc = { vrr = " + v + " } })")
        saveTimer.restart()
        return true
    }

    function setBrightness(percent) {
        const p = Math.max(5, Math.min(100, Math.round(Number(percent))))
        if (isNaN(p))
            return false
        brightness = p
        OsdState.markInternal("brightness")
        if (!brightRunner.run(["brightnessctl", "set", p + "%"]))
            pendingBrightness = p
        return true
    }

    function readBrightness() {
        if (!brightReader.running)
            brightReader.run(["brightnessctl", "-m"])
    }

    function readMonitors() {
        if (!reader.running)
            reader.run(["hyprctl", "monitors", "all", "-j"])
        if (!vrrSaved && !vrrReader.running)
            vrrReader.run(["hyprctl", "getoption", "misc:vrr", "-j"])
    }

    function runApply(lua) {
        if (applier.running) {
            retry.lua = lua
            retry.restart()
            return
        }
        applier.run(["hyprctl", "eval", lua])
    }

    function applySaved() {
        Object.keys(saved).forEach(name => {
            const s = saved[name]
            if (monitors.some(m => m.name === name) && validState(s))
                runApply(luaFor(s))
        })
        if (vrrSaved)
            runApply("hl.config({ misc = { vrr = " + vrr + " } })")
        Qt.callLater(readMonitors)
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object" && !touched) {
                const s = {}
                Object.keys(data.monitors || {}).forEach(name => {
                    if (validState(data.monitors[name]))
                        s[name] = data.monitors[name]
                })
                saved = s
                if (typeof data.vrr === "number" && data.vrr >= 0 && data.vrr <= 2) {
                    vrr = Math.round(data.vrr)
                    vrrSaved = true
                }
            }
        } catch (e) {
        }
        loaded = true
        readMonitors()
    }

    Component.onCompleted: {
        stateReader.run([PaBin.path, "state-file", "read", statePath])
        readBrightness()
    }

    property bool startApplied: false

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded")
                root.applySaved()
            else if (event.name === "monitoraddedv2" || event.name === "monitorremoved")
                root.readMonitors()
        }
    }

    Timer {
        id: tick

        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown -= 1
            if (root.countdown <= 0)
                root.revert()
        }
    }

    Timer {
        id: saveTimer

        interval: 300
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, monitors: root.saved, vrr: root.vrrSaved ? root.vrr : null })])
    }

    Timer {
        id: retry

        property string lua: ""

        interval: 200
        onTriggered: root.runApply(lua)
    }

    Timer {
        id: after

        interval: 900
        onTriggered: root.readMonitors()
    }

    ScriptRunner {
        id: stateReader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            if (code !== 0)
                return
            root.monitors = root.parseMonitors(output)
            if (root.draft && !root.monitors.some(m => m.name === root.draft.name && !m.disabled))
                root.draft = null
            const alive = {}
            Object.keys(root.held).forEach(n => {
                const mon = root.monitors.find(m => m.name === n && !m.disabled)
                if (mon && (mon.x !== root.held[n].x || mon.y !== root.held[n].y))
                    alive[n] = root.held[n]
            })
            if (Object.keys(alive).length !== Object.keys(root.held).length)
                root.held = alive
            if (!root.monitors.some(m => m.name === root.selected))
                root.selected = root.monitors.length > 0 ? (root.monitors.find(m => m.focused) || root.monitors[0]).name : ""
            if (root.loaded && !root.startApplied) {
                root.startApplied = true
                root.applySaved()
            }
        }
    }

    ScriptRunner {
        id: applier

        onFinished: (code, output, errors) => {
            const text = (output + errors).trim()
            root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
            root.applied += 1
            after.restart()
        }
    }

    ScriptRunner {
        id: vrrReader

        onFinished: (code, output, errors) => {
            try {
                const row = JSON.parse(output)
                if (code === 0 && typeof row.int === "number" && !root.vrrSaved)
                    root.vrr = Math.max(0, Math.min(2, row.int))
            } catch (e) {
            }
        }
    }

    ScriptRunner {
        id: brightRunner

        onFinished: {
            if (root.pendingBrightness >= 0) {
                const p = root.pendingBrightness
                root.pendingBrightness = -1
                brightRunner.run(["brightnessctl", "set", p + "%"])
            }
        }
    }

    ScriptRunner {
        id: brightReader

        onFinished: (code, output, errors) => {
            const parts = output.trim().split(",")
            const value = parts.length > 3 ? parseInt(parts[3]) : NaN
            root.brightnessKnown = code === 0 && !isNaN(value)
            if (root.brightnessKnown)
                root.brightness = value
        }
    }
}
