pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property var cameras: []
    property string selected: ""
    property var controls: []
    property bool loaded: false
    property bool failed: false
    property string lastError: ""

    readonly property var current: cameras.find(c => c.node === selected) || cameras[0] || null

    function validNode(n) {
        return /^\/dev\/video\d{1,2}$/.test(String(n))
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "cameras", "list"], "list")
    }

    function loadControls() {
        if (current)
            tasks.enqueue([PaBin.path, "cameras", "controls", current.node], "controls")
    }

    function select(node) {
        if (!validNode(node))
            return false
        selected = node
        controls = []
        loadControls()
        return true
    }

    function parseList(text) {
        cameras = String(text).split("\n").filter(l => l.indexOf("|") > 0).map(l => {
            const i = l.indexOf("|")
            return { node: l.substring(0, i), name: l.substring(i + 1).trim() }
        }).filter(c => validNode(c.node))
        loaded = true
        failed = false
        if (cameras.length > 0 && !cameras.some(c => c.node === selected))
            selected = cameras[0].node
        if (current && controls.length === 0)
            loadControls()
    }

    function parseControls(text) {
        controls = String(text).split("\n").map(l => l.split("|")).filter(p => p.length >= 8 && /^[a-z0-9_]+$/.test(p[0])).map(p => ({
            name: p[0],
            type: p[1],
            min: parseInt(p[2]),
            max: parseInt(p[3]),
            step: Math.max(1, parseInt(p[4])),
            def: parseInt(p[5]),
            value: parseInt(p[6]),
            inactive: p[7] === "yes"
        }))
    }

    function label(name) {
        const ru = { brightness: "Яркость", contrast: "Контрастность", saturation: "Насыщенность", hue: "Оттенок", gamma: "Гамма", sharpness: "Резкость", gain: "Усиление", backlight_compensation: "Компенсация подсветки", white_balance_temperature: "Температура белого", white_balance_automatic: "Автоматический баланс белого", exposure_time_absolute: "Выдержка", exposure_dynamic_framerate: "Динамическая частота кадров", power_line_frequency: "Частота сети" }
        const en = { brightness: "Brightness", contrast: "Contrast", saturation: "Saturation", hue: "Hue", gamma: "Gamma", sharpness: "Sharpness", gain: "Gain", backlight_compensation: "Backlight compensation", white_balance_temperature: "White balance temperature", white_balance_automatic: "Automatic white balance", exposure_time_absolute: "Exposure time", exposure_dynamic_framerate: "Dynamic frame rate", power_line_frequency: "Power line frequency" }
        return UiState.tr(ru[name] || name.replace(/_/g, " "), en[name] || name.replace(/_/g, " "))
    }

    function setControl(name, value) {
        if (!current || !/^[a-z0-9_]+$/.test(name))
            return false
        const c = controls.find(x => x.name === name)
        const v = Math.round(Number(value))
        if (!c || isNaN(v) || v < c.min || v > c.max)
            return false
        controls = controls.map(x => x.name === name ? Object.assign({}, x, { value: v }) : x)
        tasks.enqueue([PaBin.path, "cameras", "set", current.node, name, String(v)], "set")
        return true
    }

    function resetControls() {
        controls.forEach(c => {
            if (!c.inactive && c.value !== c.def)
                setControl(c.name, c.def)
        })
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            if (tag === "list") {
                if (code === 0)
                    root.parseList(output)
                else
                    root.failed = true
            } else if (tag === "controls") {
                if (code === 0)
                    root.parseControls(output)
            } else if (tag === "set") {
                root.lastError = code !== 0 ? String(output).trim() : ""
                if (!tasks.busy)
                    root.loadControls()
            }
        }
    }

    onWatchingChanged: {
        if (watching && !tasks.busy) {
            controls = []
            refresh()
        }
    }
}
