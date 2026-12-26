pragma Singleton
import Quickshell.Hyprland
import QtQuick
import "../"

Item {
    id: root

    property string name: ""
    property var choices: []
    property var codes: []
    property real anchorX: 0
    property bool choicesLoaded: false
    readonly property bool ready: name.length > 0 && choicesLoaded
    readonly property string code: root.codeFor(name)

    function codeFor(layoutName) {
        if (layoutName.length === 0)
            return ""
        const hit = root.choices.find(c => c.name === layoutName)
        const base = hit ? hit.code : layoutName.replace(/[^A-Za-z]/g, "").slice(0, 2)
        return base.toUpperCase().slice(0, 3)
    }

    function parseChoices(text) {
        return String(text).split("\n").filter(l => l.indexOf("|") > 0).map(l => ({ code: l.substring(0, l.indexOf("|")), name: l.substring(l.indexOf("|") + 1) }))
    }

    function mainLayout(text) {
        let data = null
        try {
            data = JSON.parse(text)
        } catch (e) {
            return ""
        }
        const list = data && data.keyboards ? data.keyboards : []
        const main = list.find(k => k.main) || list[0]
        return main && main.active_keymap ? String(main.active_keymap) : ""
    }

    function mainCodes(text) {
        let data = null
        try {
            data = JSON.parse(text)
        } catch (e) {
            return []
        }
        const list = data && data.keyboards ? data.keyboards : []
        const main = list.find(k => k.main) || list[0]
        return main && main.layout ? String(main.layout).split(",").map(c => c.trim()).filter(c => /^[a-z0-9_]{2,}$/.test(c)) : []
    }

    function nameOfCode(code) {
        const hit = root.choices.find(c => c.code === code)
        return hit ? hit.name : code.toUpperCase()
    }

    function currentIndex() {
        return root.codes.findIndex(c => root.nameOfCode(c) === root.name)
    }

    function select(index) {
        if (index < 0 || index >= root.codes.length)
            return
        switcher.run(["hyprctl", "switchxkblayout", "all", String(index)])
    }

    function refresh() {
        reader.run(["hyprctl", "-j", "devices"])
    }

    function next() {
        switcher.run(["hyprctl", "switchxkblayout", "all", "next"])
    }

    Component.onCompleted: {
        namesRunner.run([PaBin.path, "xkb-list", "layouts"])
        refresh()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "activelayout")
                settle.restart()
        }
    }

    Timer {
        id: settle

        interval: 60
        onTriggered: root.refresh()
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            if (code !== 0)
                return
            const found = root.mainLayout(output)
            if (found.length > 0)
                root.name = found
            root.codes = root.mainCodes(output)
        }
    }

    ScriptRunner {
        id: namesRunner

        onFinished: (code, output, errors) => {
            if (code === 0)
                root.choices = root.parseChoices(output)
            root.choicesLoaded = true
        }
    }

    ScriptRunner {
        id: switcher

        onFinished: (code, output, errors) => root.refresh()
    }
}
