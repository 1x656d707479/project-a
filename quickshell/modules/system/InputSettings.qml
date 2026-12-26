pragma Singleton
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "../"
import "../kit"

Item {
    id: root

    readonly property var specs: [
        { key: "sensitivity", option: "input:sensitivity", path: ["input", "sensitivity"], type: "float", min: -1, max: 1, def: 0 },
        { key: "accelProfile", option: "input:accel_profile", path: ["input", "accel_profile"], type: "enum", choices: ["adaptive", "flat"], def: "adaptive" },
        { key: "naturalScroll", option: "input:natural_scroll", path: ["input", "natural_scroll"], type: "bool", def: false },
        { key: "leftHanded", option: "input:left_handed", path: ["input", "left_handed"], type: "bool", def: false },
        { key: "scrollFactor", option: "input:scroll_factor", path: ["input", "scroll_factor"], type: "float", min: 0.1, max: 5, def: 1 },
        { key: "tpNaturalScroll", option: "input:touchpad:natural_scroll", path: ["input", "touchpad", "natural_scroll"], type: "bool", def: false },
        { key: "tpTapToClick", option: "input:touchpad:tap-to-click", path: ["input", "touchpad", "tap_to_click"], type: "bool", def: true },
        { key: "tpTapAndDrag", option: "input:touchpad:tap-and-drag", path: ["input", "touchpad", "tap_and_drag"], type: "bool", def: true },
        { key: "tpDragLock", option: "input:touchpad:drag_lock", path: ["input", "touchpad", "drag_lock"], type: "boolint", def: false },
        { key: "tpDisableWhileTyping", option: "input:touchpad:disable_while_typing", path: ["input", "touchpad", "disable_while_typing"], type: "bool", def: true },
        { key: "tpClickfinger", option: "input:touchpad:clickfinger_behavior", path: ["input", "touchpad", "clickfinger_behavior"], type: "bool", def: false },
        { key: "tpMiddleEmulation", option: "input:touchpad:middle_button_emulation", path: ["input", "touchpad", "middle_button_emulation"], type: "bool", def: false },
        { key: "tpScrollFactor", option: "input:touchpad:scroll_factor", path: ["input", "touchpad", "scroll_factor"], type: "float", min: 0.1, max: 5, def: 1 },
        { key: "repeatRate", option: "input:repeat_rate", path: ["input", "repeat_rate"], type: "int", min: 1, max: 100, def: 25 },
        { key: "repeatDelay", option: "input:repeat_delay", path: ["input", "repeat_delay"], type: "int", min: 100, max: 2000, def: 600 },
        { key: "numlock", option: "input:numlock_by_default", path: ["input", "numlock_by_default"], type: "bool", def: false },
        { key: "kbLayout", option: "input:kb_layout", path: ["input", "kb_layout"], type: "layouts", def: "us" },
        { key: "kbOptions", option: "input:kb_options", path: ["input", "kb_options"], type: "options", def: "" },
        { key: "kbSwitch", option: "", path: [], type: "switch", def: "" },
        { key: "tpAutoOff", option: "", path: [], type: "local", def: false }
    ]

    property var values: ({})
    property var overrides: ({})
    property var pending: ({})
    property bool loaded: false
    property bool touched: false
    property bool systemRead: false
    property string lastError: ""
    property var layoutChoices: []
    property var switchChoices: []
    property int applied: 0

    property var pendingBind: null
    property var evalQueue: []
    property string boundCombo: ""
    property string bindError: ""
    property int externalMice: 0
    property var touchpads: []
    property string legacyWatcher: ""
    property bool autoDisabled: false
    property bool touchpadChecked: false

    readonly property string statePath: Quickshell.statePath("input.json")
    readonly property var layouts: splitList(String(values.kbLayout || "us"))
    readonly property var otherOptions: splitList(String(values.kbOptions || "")).filter(o => !o.startsWith("grp:"))
    readonly property string switchOption: splitList(String(values.kbOptions || "")).find(o => o.startsWith("grp:")) || ""
    readonly property string switchKind: String(values.kbSwitch || "").split(":")[0] === "bind" ? "bind" : (switchOption.length > 0 ? "xkb" : "")
    readonly property string switchBind: String(values.kbSwitch || "").startsWith("bind:") ? String(values.kbSwitch).substring(5).split("|")[0] : ""
    readonly property string switchLabel: {
        const raw = String(values.kbSwitch || "")
        if (raw.length > 0 && raw.indexOf("|") > 0)
            return raw.substring(raw.indexOf("|") + 1)
        if (switchOption.length > 0) {
            const hit = switchChoices.find(c => c.code === switchOption)
            return hit ? hit.name : switchOption
        }
        return ""
    }
    readonly property bool autoOff: values.tpAutoOff === true

    function spec(key) {
        return specs.find(s => s.key === key) || null
    }

    function splitList(text) {
        return String(text).split(",").map(s => s.trim()).filter(s => s.length > 0)
    }

    function clean(s, value) {
        if (s.type === "bool" || s.type === "local")
            return value === true
        if (s.type === "switch") {
            const text = String(value)
            if (text.length === 0)
                return ""
            return /^(xkb:grp:[a-z0-9_]+|bind:[A-Za-z0-9_ +]+\|[^|\n]{1,60})(\|[^|\n]{1,60})?$/.test(text) ? text : null
        }
        if (s.type === "boolint")
            return value === true
        if (s.type === "float") {
            const n = Number(value)
            return isNaN(n) ? s.def : Math.round(Math.max(s.min, Math.min(s.max, n)) * 100) / 100
        }
        if (s.type === "int") {
            const n = Math.round(Number(value))
            return isNaN(n) ? s.def : Math.max(s.min, Math.min(s.max, n))
        }
        if (s.type === "enum")
            return s.choices.indexOf(value) >= 0 ? value : s.def
        if (s.type === "layouts") {
            const list = splitList(value).filter(c => /^[a-z0-9_]{2,}$/.test(c))
            return list.length > 0 ? list.join(",") : null
        }
        if (s.type === "options") {
            const list = splitList(value).filter(o => /^[a-z0-9_]+:[a-z0-9_]+$/.test(o))
            return list.join(",")
        }
        return null
    }

    function fromHyprland(s, row) {
        if (s.type === "bool")
            return row.bool === true
        if (s.type === "boolint")
            return Number(row.int) > 0
        if (s.type === "float")
            return Math.round(Number(row.float) * 100) / 100
        if (s.type === "int")
            return Number(row.int)
        if (s.type === "enum")
            return s.choices.indexOf(row.str) >= 0 ? row.str : s.def
        if (s.type === "layouts")
            return splitList(row.str).join(",") || s.def
        if (s.type === "options")
            return splitList(row.str).join(",")
        return null
    }

    function luaValue(s, value) {
        if (s.type === "bool")
            return value ? "true" : "false"
        if (s.type === "boolint")
            return value ? "1" : "0"
        if (s.type === "float" || s.type === "int")
            return String(value)
        return JSON.stringify(String(value))
    }

    function luaFor(map) {
        const tree = {}
        if (Object.keys(map).every(k => { const q = spec(k); return !q || q.path.length === 0 }))
            return ""
        Object.keys(map).forEach(key => {
            const s = spec(key)
            if (!s || s.path.length === 0)
                return
            let node = tree
            for (let i = 0; i < s.path.length - 1; ++i) {
                node[s.path[i]] = node[s.path[i]] || {}
                node = node[s.path[i]]
            }
            node[s.path[s.path.length - 1]] = luaValue(s, map[key])
        })
        const render = (node) => "{ " + Object.keys(node).map(k => k + " = " + (typeof node[k] === "string" ? node[k] : render(node[k]))).join(", ") + " }"
        return "hl.config(" + render(tree) + ")"
    }

    function set(key, value) {
        const s = spec(key)
        if (!s)
            return false
        const v = clean(s, value)
        if (v === null)
            return false
        touched = true
        const a = Object.assign({}, values)
        a[key] = v
        values = a
        const o = Object.assign({}, overrides)
        o[key] = v
        overrides = o
        const p = Object.assign({}, pending)
        p[key] = v
        pending = p
        applyTimer.restart()
        saveTimer.restart()
        return true
    }

    function setLayouts(list) {
        return set("kbLayout", list.join(","))
    }

    function addLayout(code) {
        if (!/^[a-z0-9_]{2,}$/.test(code) || layouts.indexOf(code) >= 0)
            return false
        return setLayouts(layouts.concat([code]))
    }

    function removeLayout(code) {
        if (layouts.length <= 1 || layouts.indexOf(code) < 0)
            return false
        return setLayouts(layouts.filter(c => c !== code))
    }

    function moveLayout(code, step) {
        const list = layouts.slice()
        const i = list.indexOf(code)
        const j = i + step
        if (i < 0 || j < 0 || j >= list.length)
            return false
        list.splice(i, 1)
        list.splice(j, 0, code)
        return setLayouts(list)
    }

    function setSwitchOption(option) {
        if (option.length === 0)
            return clearSwitch()
        const hit = switchChoices.find(c => c.code === option)
        return setSwitchXkb(option, hit ? hit.name : option)
    }

    function setSwitchXkb(option, label) {
        if (!/^grp:[a-z0-9_]+$/.test(option))
            return false
        const next = otherOptions.slice()
        next.push(option)
        bindError = ""
        return set("kbOptions", next.join(",")) && set("kbSwitch", "xkb:" + option + "|" + String(label).replace(/\|/g, " "))
    }

    function clearSwitch() {
        bindError = ""
        return set("kbOptions", otherOptions.join(",")) && set("kbSwitch", "")
    }

    function comboValid(combo) {
        return /^((SUPER|CTRL|ALT|SHIFT) \+ )*[A-Za-z0-9_]+$/.test(combo)
    }

    function setSwitchFromKeys(codes, label) {
        bindError = ""
        const option = KeyNames.xkbFor(codes, switchChoices.map(c => c.code))
        if (option.length > 0)
            return setSwitchXkb(option, label)
        const combo = KeyNames.combo(codes)
        const mask = KeyNames.modmask(codes)
        const plain = codes.filter(c => !KeyNames.isModifierKey(c))
        const functionKey = plain.length === 1 && /^(F\d+|Print)$/.test(KeyNames.keyName(plain[0]))
        if (combo.length === 0 || !comboValid(combo)) {
            bindError = UiState.tr("Это сочетание нельзя назначить: нужна одна обычная клавиша с Ctrl, Alt, Shift или Super, либо только клавиши-модификаторы.", "This combination cannot be used: it needs one ordinary key with Ctrl, Alt, Shift or Super, or only modifier keys.")
            return false
        }
        if (mask === 0 && !functionKey) {
            bindError = UiState.tr("Клавиша без Ctrl, Alt, Shift или Super помешала бы набору текста.", "A key without Ctrl, Alt, Shift or Super would get in the way of typing.")
            return false
        }
        pendingBind = { combo: combo, mask: mask, key: KeyNames.keyName(plain[0]), label: label }
        bindChecker.run(["hyprctl", "binds", "-j"])
        return true
    }

    function finishBind(text) {
        const want = pendingBind
        pendingBind = null
        if (!want)
            return
        let rows = []
        try {
            rows = JSON.parse(text)
        } catch (e) {
            rows = []
        }
        const own = boundCombo === want.combo
        const clash = rows.find(b => Number(b.modmask) === want.mask && String(b.key).toLowerCase() === want.key.toLowerCase())
        if (clash && !own) {
            bindError = UiState.tr("Это сочетание уже занято в Hyprland (", "This combination is already used in Hyprland (") + want.label + UiState.tr("). Выберите другое.", "). Choose another one.")
            return
        }
        bindError = ""
        const next = otherOptions.slice()
        set("kbOptions", next.join(","))
        set("kbSwitch", "bind:" + want.combo + "|" + want.label)
    }

    function applyBind() {
        const want = switchKind === "bind" && comboValid(switchBind) ? switchBind : ""
        if (want === boundCombo)
            return
        if (boundCombo.length > 0)
            runApply("hl.unbind(" + JSON.stringify(boundCombo) + ")")
        if (want.length > 0)
            runApply("hl.bind(" + JSON.stringify(want) + ", hl.dsp.exec_cmd(\"hyprctl switchxkblayout all next\"))")
        boundCombo = want
    }

    function switchLayoutNow() {
        switcher.run(["hyprctl", "switchxkblayout", "all", "next"])
    }

    function flush() {
        const map = pending
        pending = {}
        const lua = luaFor(map)
        if (lua.length > 0)
            runApply(lua)
        applyBind()
        if ("tpAutoOff" in map)
            checkTouchpad()
    }

    function runApply(lua) {
        evalQueue = evalQueue.concat([lua])
        pump()
    }

    function pump() {
        if (applier.running || evalQueue.length === 0)
            return
        const next = evalQueue[0]
        evalQueue = evalQueue.slice(1)
        applier.run(["hyprctl", "eval", next])
    }

    function applyAll() {
        const lua = luaFor(overrides)
        if (lua.length > 0)
            runApply(lua)
        applyBind()
        if (overrides.tpAutoOff === true)
            checkTouchpad()
    }

    function checkTouchpad() {
        if (!touchChecker.running)
            touchChecker.run([PaBin.path, "touchpad-auto", "status"])
    }

    function parseTouchpad(text) {
        let ext = 0
        const pads = []
        let legacy = ""
        String(text).split("\n").forEach(line => {
            const t = line.trim()
            if (t.startsWith("external "))
                ext = parseInt(t.substring(9)) || 0
            else if (t.startsWith("touchpad ") && /^[a-z0-9_:.\/-]+$/.test(t.substring(9)))
                pads.push(t.substring(9))
            else if (t.startsWith("legacy "))
                legacy = t.substring(7)
        })
        externalMice = ext
        touchpads = pads
        legacyWatcher = legacy
        touchpadChecked = true
        applyTouchpad()
    }

    function applyTouchpad() {
        if (autoOff) {
            const off = externalMice > 0
            touchpads.forEach(name => runApply("hl.device({ name = " + JSON.stringify(name) + ", enabled = " + (off ? "false" : "true") + " })"))
            autoDisabled = off
        } else if (autoDisabled) {
            touchpads.forEach(name => runApply("hl.device({ name = " + JSON.stringify(name) + ", enabled = true })"))
            autoDisabled = false
        }
    }

    function resetToSystem() {
        overrides = {}
        pending = {}
        touched = true
        const v = Object.assign({}, values)
        v.tpAutoOff = false
        v.kbSwitch = ""
        values = v
        if (boundCombo.length > 0) {
            runApply("hl.unbind(" + JSON.stringify(boundCombo) + ")")
            boundCombo = ""
        }
        applyTouchpad()
        saveTimer.restart()
        reloader.run(["hyprctl", "reload"])
    }

    function readSystem() {
        if (!reader.running)
            reader.run([PaBin.path, "input-read"].concat(specs.filter(s => s.option.length > 0).map(s => s.option)))
    }

    function parseSystem(text) {
        const next = Object.assign({}, values)
        String(text).split("\n").forEach(line => {
            if (line.trim().length === 0)
                return
            let row = null
            try {
                row = JSON.parse(line)
            } catch (e) {
                return
            }
            const s = specs.find(x => x.option === row.option)
            if (s && !(s.key in overrides))
                next[s.key] = fromHyprland(s, row)
        })
        values = next
        systemRead = true
    }

    function applyState(text) {
        try {
            const data = JSON.parse(String(text).trim())
            if (data && typeof data === "object" && data.values && typeof data.values === "object") {
                const o = {}
                Object.keys(data.values).forEach(key => {
                    const s = spec(key)
                    if (!s)
                        return
                    const v = clean(s, data.values[key])
                    if (v !== null)
                        o[key] = v
                })
                if (!touched)
                    overrides = o
            }
        } catch (e) {
        }
        loaded = true
        const merged = Object.assign({}, values)
        Object.keys(overrides).forEach(k => merged[k] = overrides[k])
        values = merged
        readSystem()
        applyAll()
    }

    function loadChoices() {
        if (layoutChoices.length === 0 && !layoutRunner.running)
            layoutRunner.run([PaBin.path, "xkb-list", "layouts"])
        if (switchChoices.length === 0 && !switchRunner.running)
            switchRunner.run([PaBin.path, "xkb-list", "switches"])
    }

    function choiceName(list, code) {
        const hit = list.find(c => c.code === code)
        return hit ? hit.code + " — " + hit.name : code
    }

    function parseChoices(text) {
        return String(text).split("\n").filter(l => l.indexOf("|") > 0).map(l => ({ code: l.substring(0, l.indexOf("|")), name: l.substring(l.indexOf("|") + 1) }))
    }

    Component.onCompleted: stateReader.run([PaBin.path, "state-file", "read", statePath])

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                root.boundCombo = ""
                root.applyAll()
                root.readSystem()
            }
        }
    }

    Timer {
        id: applyTimer

        interval: 250
        onTriggered: root.flush()
    }

    Timer {
        id: saveTimer

        interval: 400
        onTriggered: writer.run([PaBin.path, "state-file", "write", root.statePath, JSON.stringify({ version: 1, values: root.overrides })])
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
            if (code === 0)
                root.parseSystem(output)
        }
    }

    ScriptRunner {
        id: applier

        onFinished: (code, output, errors) => {
            const text = (output + errors).trim()
            root.lastError = code !== 0 || /^error/i.test(text) ? text : ""
            root.applied += 1
            root.pump()
        }
    }

    ScriptRunner {
        id: switcher
    }

    ScriptRunner {
        id: reloader

        onFinished: (code, output, errors) => Qt.callLater(root.readSystem)
    }

    ScriptRunner {
        id: layoutRunner

        onFinished: (code, output, errors) => root.layoutChoices = root.parseChoices(output)
    }

    ScriptRunner {
        id: switchRunner

        onFinished: (code, output, errors) => root.switchChoices = root.parseChoices(output)
    }

    ScriptRunner {
        id: bindChecker

        onFinished: (code, output, errors) => root.finishBind(code === 0 ? output : "[]")
    }

    ScriptRunner {
        id: touchChecker

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.parseTouchpad(output)
        }
    }

    Timer {
        id: touchDebounce

        interval: 700
        onTriggered: root.checkTouchpad()
    }

    Process {
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=input"]
        running: root.autoOff && root.loaded

        stdout: SplitParser {
            onRead: touchDebounce.restart()
        }
    }
}
