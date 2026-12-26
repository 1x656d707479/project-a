pragma Singleton
import QtQuick

QtObject {
    readonly property var names: ({
        9: ["Escape", "Esc"], 10: ["1", "1"], 11: ["2", "2"], 12: ["3", "3"], 13: ["4", "4"], 14: ["5", "5"], 15: ["6", "6"], 16: ["7", "7"], 17: ["8", "8"], 18: ["9", "9"], 19: ["0", "0"],
        20: ["minus", "-"], 21: ["equal", "="], 22: ["BackSpace", "Backspace"], 23: ["Tab", "Tab"],
        24: ["Q", "Q"], 25: ["W", "W"], 26: ["E", "E"], 27: ["R", "R"], 28: ["T", "T"], 29: ["Y", "Y"], 30: ["U", "U"], 31: ["I", "I"], 32: ["O", "O"], 33: ["P", "P"],
        34: ["bracketleft", "["], 35: ["bracketright", "]"], 36: ["Return", "Enter"],
        38: ["A", "A"], 39: ["S", "S"], 40: ["D", "D"], 41: ["F", "F"], 42: ["G", "G"], 43: ["H", "H"], 44: ["J", "J"], 45: ["K", "K"], 46: ["L", "L"],
        47: ["semicolon", ";"], 48: ["apostrophe", "'"], 49: ["grave", "`"], 51: ["backslash", "\\"],
        52: ["Z", "Z"], 53: ["X", "X"], 54: ["C", "C"], 55: ["V", "V"], 56: ["B", "B"], 57: ["N", "N"], 58: ["M", "M"],
        59: ["comma", ","], 60: ["period", "."], 61: ["slash", "/"], 65: ["space", "Space"],
        67: ["F1", "F1"], 68: ["F2", "F2"], 69: ["F3", "F3"], 70: ["F4", "F4"], 71: ["F5", "F5"], 72: ["F6", "F6"], 73: ["F7", "F7"], 74: ["F8", "F8"], 75: ["F9", "F9"], 76: ["F10", "F10"],
        95: ["F11", "F11"], 96: ["F12", "F12"], 107: ["Print", "Print Screen"], 110: ["Home", "Home"], 111: ["Up", "↑"], 112: ["Prior", "Page Up"],
        113: ["Left", "←"], 114: ["Right", "→"], 115: ["End", "End"], 116: ["Down", "↓"], 117: ["Next", "Page Down"], 118: ["Insert", "Insert"], 119: ["Delete", "Delete"]
    })
    readonly property var modifiers: ({ 50: "SHIFT", 62: "SHIFT", 37: "CTRL", 105: "CTRL", 64: "ALT", 108: "ALT", 133: "SUPER", 134: "SUPER" })
    readonly property var modifierLabels: ({ SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift" })
    readonly property var modifierOrder: (["SUPER", "CTRL", "ALT", "SHIFT"])
    readonly property var special: ({ 66: "Caps Lock", 135: "Menu" })
    readonly property var sideLabels: ({ 50: "Left Shift", 62: "Right Shift", 37: "Left Ctrl", 105: "Right Ctrl", 64: "Left Alt", 108: "Right Alt", 133: "Left Super", 134: "Right Super" })
    readonly property var xkbCombos: ([
        { codes: [50, 62], option: "grp:shifts_toggle" },
        { codes: [66], option: "grp:caps_toggle" },
        { codes: [66, 50], option: "grp:shift_caps_toggle" },
        { codes: [66, 62], option: "grp:shift_caps_toggle" },
        { codes: [64], option: "grp:lalt_toggle" },
        { codes: [108], option: "grp:toggle" },
        { codes: [105], option: "grp:rctrl_toggle" },
        { codes: [133], option: "grp:lwin_toggle" },
        { codes: [134], option: "grp:rwin_toggle" },
        { codes: [135], option: "grp:menu_toggle" }
    ])

    function modifierOf(code) {
        return modifiers[code] || ""
    }

    function isModifierKey(code) {
        return modifiers[code] !== undefined || special[code] !== undefined
    }

    function keyName(code) {
        return names[code] ? names[code][0] : ""
    }

    function keyLabel(code) {
        if (names[code])
            return names[code][1]
        if (special[code])
            return special[code]
        return sideLabels[code] || ""
    }

    function uniqueSorted(list) {
        return Array.from(new Set(list)).sort((a, b) => a - b)
    }

    function sameSet(a, b) {
        const x = uniqueSorted(a)
        const y = uniqueSorted(b)
        return x.length === y.length && x.every((v, i) => v === y[i])
    }

    function xkbFor(codes, available) {
        const set = uniqueSorted(codes)
        const mods = new Set(set.map(modifierOf).filter(m => m.length > 0))
        let option = ""
        if (set.length === 2 && mods.has("ALT") && mods.has("SHIFT"))
            option = "grp:alt_shift_toggle"
        else if (set.length === 2 && mods.has("CTRL") && mods.has("SHIFT"))
            option = "grp:ctrl_shift_toggle"
        else if (set.length === 2 && mods.has("CTRL") && mods.has("ALT"))
            option = "grp:ctrl_alt_toggle"
        else if (set.length === 2 && set.indexOf(65) >= 0 && mods.has("SUPER"))
            option = "grp:win_space_toggle"
        else if (set.length === 2 && set.indexOf(65) >= 0 && mods.has("ALT"))
            option = "grp:alt_space_toggle"
        else if (set.length === 2 && set.indexOf(65) >= 0 && mods.has("CTRL"))
            option = "grp:ctrl_space_toggle"
        else {
            const hit = xkbCombos.find(c => sameSet(c.codes, set))
            option = hit ? hit.option : ""
        }
        if (option.length > 0 && available && available.indexOf(option) < 0)
            return ""
        return option
    }

    function describe(codes) {
        const set = uniqueSorted(codes)
        const mods = modifierOrder.filter(m => set.some(c => modifierOf(c) === m))
        const labels = mods.map(m => modifierLabels[m])
        const plain = set.filter(c => modifierOf(c).length === 0)
        const keys = plain.map(c => keyLabel(c)).filter(l => l.length > 0)
        const parts = labels.concat(keys)
        if (parts.length === 0 && set.length > 0)
            return set.map(c => keyLabel(c) || ("#" + c)).join(" + ")
        return parts.join(" + ")
    }

    function combo(codes) {
        const set = uniqueSorted(codes)
        const mods = modifierOrder.filter(m => set.some(c => modifierOf(c) === m))
        const keys = set.filter(c => modifierOf(c).length === 0 && names[c])
        if (keys.length !== 1)
            return ""
        return mods.concat([names[keys[0]][0]]).join(" + ")
    }

    function modmask(codes) {
        let mask = 0
        const bits = { SHIFT: 1, CTRL: 4, ALT: 8, SUPER: 64 }
        uniqueSorted(codes).forEach(c => {
            if (bits[modifierOf(c)])
                mask |= bits[modifierOf(c)]
        })
        return mask
    }
}
