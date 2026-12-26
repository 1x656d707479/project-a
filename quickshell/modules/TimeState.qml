pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "UiState.qml"

QtObject {
    property var timers: []
    property int nextTimerId: 1

    readonly property bool timerRunning: runningTimerCount > 0
    readonly property int timerCount: timers.length
    readonly property int runningTimerCount: {
        let count = 0
        for (let i = 0; i < timers.length; ++i) {
            if (timers[i].running)
                ++count
        }
        return count
    }

    readonly property var primaryTimer: {
        for (let i = 0; i < timers.length; ++i) {
            if (timers[i].running)
                return timers[i]
        }
        return timers.length > 0 ? timers[0] : null
    }

    property bool focusRunning: false
    property bool focusStarting: false
    property string focusPhase: "focus"
    property double focusEndMs: 0
    property int focusRemainingMs: 0
    property int focusDurationSec: 25 * 60
    property int breakDurationSec: 5 * 60
    property int totalCycles: 4
    property int currentCycle: 1
    property string focusDescription: ""


    property bool alertVisible: false
    property string alertTitle: ""
    property string alertBody: ""

    readonly property bool active: timerRunning || focusRunning

    readonly property string indicatorText: {
        if (focusRunning)
            return "󰒲 " + formatMs(focusRemainingMs)

        const timer = primaryTimer
        if (!timer || !timerRunning)
            return ""

        const extra = runningTimerCount > 1 ? " · +" + (runningTimerCount - 1) : ""
        return "󰔛 " + formatMs(timer.remainingMs) + extra
    }

    function formatMs(ms) {
        let totalSec = Math.max(0, Math.ceil(ms / 1000))
        let h = Math.floor(totalSec / 3600)
        let m = Math.floor((totalSec % 3600) / 60)
        let s = totalSec % 60

        if (h > 0)
            return pad(h) + ":" + pad(m) + ":" + pad(s)
        return pad(m) + ":" + pad(s)
    }

    function pad(n) {
        return n < 10 ? "0" + n : "" + n
    }

    function sanitizePositiveInt(value, fallback, maximum) {
        let n = parseInt(value, 10)
        if (!isFinite(n) || n <= 0)
            n = fallback
        if (maximum !== undefined)
            n = Math.min(n, maximum)
        return n
    }

    function normalizeDescription(value) {
        return value === undefined || value === null ? "" : value.toString().trim()
    }

    function addTimer(seconds, description) {
        seconds = sanitizePositiveInt(seconds, 60, 24 * 60 * 60)
        const now = Date.now()
        const id = nextTimerId++
        const timer = {
            id: id,
            durationMs: seconds * 1000,
            remainingMs: seconds * 1000,
            endMs: now + seconds * 1000,
            description: normalizeDescription(description),
            running: true,
            paused: false
        }

        timers = timers.concat([timer])
        return id
    }

    function startTimer(seconds, description) {
        return addTimer(seconds, description)
    }

    function timerIndex(id) {
        for (let i = 0; i < timers.length; ++i) {
            if (timers[i].id === id)
                return i
        }
        return -1
    }

    function updateTimerAt(index, patch) {
        if (index < 0 || index >= timers.length)
            return

        const updated = timers.slice()
        const old = updated[index]
        const merged = {
            id: old.id,
            durationMs: old.durationMs,
            remainingMs: old.remainingMs,
            endMs: old.endMs,
            description: old.description,
            running: old.running,
            paused: old.paused
        }

        for (const key in patch)
            merged[key] = patch[key]

        updated[index] = merged
        timers = updated
    }

    function pauseTimer(id) {
        const index = timerIndex(id)
        if (index < 0 || !timers[index].running)
            return

        const timer = timers[index]
        const remaining = Math.max(0, timer.endMs - Date.now())
        if (remaining <= 0) {
            finishTimer(id)
            return
        }

        updateTimerAt(index, {
            remainingMs: remaining,
            endMs: 0,
            running: false,
            paused: true
        })
    }

    function resumeTimer(id) {
        const index = timerIndex(id)
        if (index < 0 || timers[index].running)
            return

        const timer = timers[index]
        if (timer.remainingMs <= 0) {
            finishTimer(id)
            return
        }

        updateTimerAt(index, {
            endMs: Date.now() + timer.remainingMs,
            running: true,
            paused: false
        })
    }

    function removeTimer(id) {
        const index = timerIndex(id)
        if (index < 0)
            return
        timers = timers.slice(0, index).concat(timers.slice(index + 1))
    }

    function stopTimer(id) {
        if (id === undefined || id === null) {
            timers = []
            return
        }
        removeTimer(id)
    }

    function finishTimer(id) {
        const index = timerIndex(id)
        if (index < 0)
            return

        const timer = timers[index]
        timers = timers.slice(0, index).concat(timers.slice(index + 1))

        const description = timer.description.length ? timer.description : UiState.tr("Таймер", "Timer")
        showAlert(UiState.tr("Таймер завершён", "Timer finished"), description, true)
    }

    function startFocus(focusMinutes, breakMinutes, cycles, description) {
        focusMinutes = sanitizePositiveInt(focusMinutes, 25, 24 * 60)
        breakMinutes = sanitizePositiveInt(breakMinutes, 5, 24 * 60)
        cycles = sanitizePositiveInt(cycles, 4, 99)

        if (focusRunning || focusStarting)
            stopFocus()

        focusDurationSec = focusMinutes * 60
        breakDurationSec = breakMinutes * 60
        totalCycles = cycles
        currentCycle = 1
        focusPhase = "focus"
        focusDescription = normalizeDescription(description)

        focusStarting = false
        focusRunning = true
        focusEndMs = Date.now() + focusDurationSec * 1000
        focusRemainingMs = focusDurationSec * 1000

    }

    function startPhase(seconds) {
        focusEndMs = Date.now() + seconds * 1000
        focusRemainingMs = seconds * 1000
    }

    function stopFocus() {
        focusStarting = false
        focusRunning = false
        focusPhase = "focus"
        focusEndMs = 0
        focusRemainingMs = 0
    }

    function showAlert(title, body, playSound) {
        alertTitle = title
        alertBody = body
        alertVisible = true
        alertTimer.restart()

        if (playSound)
            playAlertSound()
    }

    function dismissAlert() {
        alertTimer.stop()
        alertVisible = false
    }

    readonly property string soundFilePath: Qt.resolvedUrl("../sounds/timer-expired.wav").toString().replace(/^file:\/\//, "")

    function playAlertSound() {
        Quickshell.execDetached([PaBin.path, "play-sound", soundFilePath])
    }

    function finishFocus() {
        if (focusPhase === "focus") {
            if (currentCycle < totalCycles) {
                focusPhase = "break"
                startPhase(breakDurationSec)
                showAlert(
                    UiState.tr("Время отдохнуть", "Break time"),
                    (focusDescription.length ? focusDescription + " · " : "") +
                    UiState.tr("Пауза ", "Pause ") + formatMs(breakDurationSec) + " · " +
                    UiState.tr("цикл ", "cycle ") + currentCycle + "/" + totalCycles,
                    true
                )
            } else {
                focusRunning = false
                focusEndMs = 0
                focusRemainingMs = 0
                showAlert(
                    UiState.tr("Фокус завершён", "Focus completed"),
                    focusDescription.length
                        ? focusDescription + " · " + UiState.tr("все " + totalCycles + " цикла завершены", "all " + totalCycles + " cycles completed")
                        : UiState.tr("Все " + totalCycles + " цикла завершены", "All " + totalCycles + " cycles completed"),
                    true
                )
            }
        } else {
            currentCycle += 1
            focusPhase = "focus"
            startPhase(focusDurationSec)
        }
    }

    property Timer tickTimer: Timer {
        interval: 250
        running: timerRunning || focusRunning
        repeat: true
        triggeredOnStart: true

        onTriggered: {
            const now = Date.now()

            if (timerRunning) {
                let changed = false
                const updated = []

                for (let i = 0; i < timers.length; ++i) {
                    const timer = timers[i]
                    if (!timer.running) {
                        updated.push(timer)
                        continue
                    }

                    const remaining = Math.max(0, timer.endMs - now)
                    if (remaining <= 0) {
                        changed = true
                        const description = timer.description.length ? timer.description : UiState.tr("Таймер", "Timer")
                        showAlert(UiState.tr("Таймер завершён", "Timer finished"), description, true)
                        continue
                    }

                    changed = true
                    updated.push({
                        id: timer.id,
                        durationMs: timer.durationMs,
                        remainingMs: remaining,
                        endMs: timer.endMs,
                        description: timer.description,
                        running: true,
                        paused: false
                    })
                }

                if (changed)
                    timers = updated
            }

            if (focusRunning) {
                focusRemainingMs = Math.max(0, focusEndMs - now)
                if (focusRemainingMs === 0)
                    finishFocus()
            }
        }
    }

    property Timer alertTimer: Timer {
        interval: 4500
        repeat: false
        onTriggered: dismissAlert()
    }
}
