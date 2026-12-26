pragma Singleton
import Quickshell
import QtQuick
import "UiState.qml"

Item {
    id: root

    readonly property int confirmSeconds: 30
    property string pending: ""
    property int countdown: 0
    property real anchorX: 0
    readonly property bool asking: pending !== ""

    readonly property var actions: [
        { id: "lock", icon: "󰌾", ru: "Заблокировать", en: "Lock", confirm: false, key: "L" },
        { id: "sleep", icon: "󰒲", ru: "Сон", en: "Sleep", confirm: false, key: "S" },
        { id: "logout", icon: "󰍃", ru: "Выйти", en: "Log out", confirm: true, key: "E" },
        { id: "reboot", icon: "󰜉", ru: "Перезагрузить", en: "Restart", confirm: true, key: "R" },
        { id: "shutdown", icon: "󰐥", ru: "Выключить", en: "Shut down", confirm: true, key: "P" }
    ]

    function find(id) {
        return actions.find(a => a.id === id) || null
    }

    function title(id) {
        const a = find(id)
        return a ? UiState.tr(a.ru, a.en) : ""
    }

    function commandFor(id) {
        switch (id) {
        case "lock": return ["hyprlock"]
        case "sleep": return ["systemctl", "suspend"]
        case "logout": return [PaBin.path, "logout"]
        case "reboot": return ["systemctl", "reboot"]
        case "shutdown": return ["systemctl", "poweroff"]
        }
        return []
    }

    function execute(id) {
        const cmd = commandFor(id)
        if (cmd.length > 0)
            Quickshell.execDetached(cmd)
    }

    function request(id) {
        const a = find(id)
        if (!a)
            return
        UiState.closePopups()
        if (!a.confirm) {
            execute(id)
            return
        }
        pending = id
        countdown = confirmSeconds
        tick.restart()
    }

    function confirm() {
        if (!asking)
            return
        const id = pending
        cancel()
        execute(id)
    }

    function cancel() {
        tick.stop()
        pending = ""
        countdown = 0
    }

    Timer {
        id: tick

        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown -= 1
            if (root.countdown <= 0)
                root.cancel()
        }
    }
}
