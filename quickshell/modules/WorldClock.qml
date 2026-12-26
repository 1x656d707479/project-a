pragma Singleton
import Quickshell
import QtQuick
import "ScriptRunner.qml"
import "TimeZone.qml"

Item {
    id: root

    readonly property var tabIds: ["timers", "focus", "world"]
    readonly property int maxCities: 24

    property string lastTab: "timers"
    property var cities: []
    property var offsets: ({})
    property bool loaded: false
    property bool pendingRefresh: false

    readonly property string statePath: Quickshell.statePath("world-clock.json")

    function validZone(name) {
        return typeof name === "string" && /^[A-Za-z0-9_+][A-Za-z0-9_+\/-]{0,63}$/.test(name)
    }

    function setTab(id) {
        if (tabIds.indexOf(id) < 0 || id === lastTab)
            return
        lastTab = id
        save()
    }

    function addCity(zone) {
        if (!validZone(zone) || cities.indexOf(zone) >= 0 || cities.length >= maxCities)
            return false
        cities = cities.concat([zone])
        save()
        refreshOffsets()
        return true
    }

    function removeCity(zone) {
        cities = cities.filter(z => z !== zone)
        save()
    }

    function cityName(zone) {
        const parts = String(zone).split("/")
        return parts[parts.length - 1].replace(/_/g, " ")
    }

    function regionName(zone) {
        const parts = String(zone).split("/")
        return parts.length > 1 ? parts.slice(0, -1).join(" / ").replace(/_/g, " ") : ""
    }

    function hasOffset(zone) {
        return offsets[zone] !== undefined
    }

    function shiftedDate(zone, nowMs) {
        return new Date(nowMs + (offsets[zone] || 0) * 60000)
    }

    function pad(n) {
        return n < 10 ? "0" + n : "" + n
    }

    function timeText(zone, nowMs) {
        if (!hasOffset(zone))
            return "--:--"
        const d = shiftedDate(zone, nowMs)
        let h = d.getUTCHours()
        const m = d.getUTCMinutes()
        if (TimeZone.use24h)
            return pad(h) + ":" + pad(m)
        const suffix = h >= 12 ? " PM" : " AM"
        h = h % 12 || 12
        return h + ":" + pad(m) + suffix
    }

    function dayNumber(ms, offsetMinutes) {
        return Math.floor((ms + offsetMinutes * 60000) / 86400000)
    }

    function dayDelta(zone, nowMs) {
        if (!hasOffset(zone))
            return 0
        return dayNumber(nowMs, offsets[zone]) - dayNumber(nowMs, TimeZone.offsetMinutes)
    }

    function isDay(zone, nowMs) {
        if (!hasOffset(zone))
            return true
        const h = shiftedDate(zone, nowMs).getUTCHours()
        return h >= 6 && h < 20
    }

    function diffMinutes(zone) {
        return hasOffset(zone) ? offsets[zone] - TimeZone.offsetMinutes : 0
    }

    function search(query, limit) {
        const q = String(query).trim().toLowerCase().replace(/_/g, " ")
        if (q.length === 0)
            return []
        const out = []
        const zones = TimeZone.zones
        for (let i = 0; i < zones.length && out.length < limit; ++i) {
            const z = zones[i]
            if (cities.indexOf(z) >= 0)
                continue
            if (z.toLowerCase().replace(/_/g, " ").indexOf(q) >= 0)
                out.push(z)
        }
        return out
    }

    function refreshOffsets() {
        if (cities.length === 0)
            return
        if (offsetRunner.running) {
            pendingRefresh = true
            return
        }
        offsetRunner.run([PaBin.path, "timezone", "offsets"].concat(cities))
    }

    function applyOffsets(text) {
        const next = {}
        String(text).split("\n").forEach(line => {
            const i = line.indexOf(" ")
            if (i <= 0)
                return
            const zone = line.substring(0, i)
            const value = TimeZone.parseOffset(line.substring(i + 1))
            if (value !== null && validZone(zone))
                next[zone] = value
        })
        offsets = next
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object") {
                if (tabIds.indexOf(data.lastTab) >= 0)
                    lastTab = data.lastTab
                if (Array.isArray(data.cities)) {
                    const clean = []
                    data.cities.forEach(z => {
                        if (validZone(z) && clean.indexOf(z) < 0 && clean.length < maxCities)
                            clean.push(z)
                    })
                    cities = clean
                }
            }
        } catch (e) {
        }
        loaded = true
        refreshOffsets()
    }

    function save() {
        if (!loaded)
            return
        saveTimer.restart()
    }

    Component.onCompleted: reader.run([PaBin.path, "state-file", "read", statePath])

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, lastTab: root.lastTab, cities: root.cities })])
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => root.applyState(code === 0 ? output : "")
    }

    ScriptRunner {
        id: writer
    }

    ScriptRunner {
        id: offsetRunner

        onFinished: (code, output, errors) => {
            root.applyOffsets(code === 0 ? output : "")
            if (root.pendingRefresh) {
                root.pendingRefresh = false
                root.refreshOffsets()
            }
        }
    }
}
