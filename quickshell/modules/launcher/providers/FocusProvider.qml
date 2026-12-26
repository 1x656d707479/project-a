pragma Singleton
import Quickshell
import QtQuick
import "../../"
import "../"

Item {
    id: root

    readonly property string id: "focus"

    property var candidates: []

    signal changed()

    Component.onCompleted: build()

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }
    }

    Connections {
        target: TimeState

        function onFocusRunningChanged() {
            root.build()
        }
    }

    function build() {
        const place = UiState.tr("Фокус", "Focus")
        const start = {
            id: "focus-start",
            provider: "focus",
            type: "focus-command",
            command: "start",
            section: "focus",
            title: UiState.tr("Начать сессию фокуса", "Start Focus Session"),
            subtitle: "",
            place: place,
            keywords: "focus session pomodoro timer concentrate start фокус сессия помодоро таймер начать",
            icon: "alarm",
            glyph: "󰒲",
            primaryLabel: UiState.tr("Начать", "Start"),
            defaults: ["", "25", "5"],
            arguments: [
                { name: UiState.tr("Цель", "Goal"), type: "text", placeholder: UiState.tr("Над чем работаете (необязательно)", "What you work on (optional)"), optional: true },
                { name: UiState.tr("Фокус, мин", "Focus, min"), type: "text", placeholder: "25", optional: false },
                { name: UiState.tr("Перерыв, мин", "Break, min"), type: "text", placeholder: "5", optional: false }
            ]
        }
        const list = [start]
        if (TimeState.focusRunning) {
            list.push({
                id: "focus-stop",
                provider: "focus",
                type: "focus-command",
                command: "stop",
                section: "focus",
                title: UiState.tr("Завершить сессию фокуса", "Stop Focus Session"),
                subtitle: TimeState.focusDescription,
                place: place,
                keywords: "focus session stop end pomodoro фокус сессия завершить остановить",
                icon: "process-stop",
                glyph: "󰓛",
                primaryLabel: UiState.tr("Завершить", "Stop")
            })
        }
        candidates = list
        changed()
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        return []
    }

    function validate(item, args) {
        if (item.command !== "start")
            return ""
        for (let i = 1; i <= 2; ++i) {
            const text = String(args[i]).trim()
            if (!/^\d{1,4}$/.test(text) || Number(text) < 1 || Number(text) > 1440)
                return UiState.tr("Минуты: число от 1 до 1440", "Minutes: a number from 1 to 1440")
        }
        return ""
    }

    function run(item) {
        if (item.command === "start") {
            const a = item.args || []
            TimeState.startFocus(Number(a[1]), Number(a[2]), 4, String(a[0] || "").trim())
            return true
        }
        if (item.command === "stop")
            TimeState.stopFocus()
        return false
    }
}
