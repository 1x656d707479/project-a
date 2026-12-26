pragma Singleton
import QtQuick
import "AppSettings.qml"

Item {
    id: root

    readonly property var choices: ({
        audio: ["rows", "mixer", "tabs"],
        power: ["buttons", "list"],
        brightness: ["scale", "line"],
        calendar: ["month", "wide"],
        session: ["list", "tiles"],
        wifi: ["short", "dense"],
        bluetooth: ["list", "circles"],
        media: ["side", "cover", "bar"],
        launcher: ["current", "dense", "single"]
    })
    property var chosen: ({})

    function view(popup) {
        const options = choices[popup]
        if (!options)
            return ""
        return options.indexOf(chosen[popup]) >= 0 ? chosen[popup] : options[0]
    }

    function setView(popup, value) {
        if (!choices[popup] || choices[popup].indexOf(value) < 0)
            return
        const next = Object.assign({}, chosen)
        next[popup] = value
        chosen = next
        AppSettings.set("popups", next)
    }

    function restore() {
        const stored = AppSettings.get("popups", null)
        if (!stored || typeof stored !== "object")
            return
        const next = Object.assign({}, stored)
        if (next.audioView !== undefined && next.audio === undefined)
            next.audio = next.audioView
        delete next.audioView
        chosen = next
    }

    Connections {
        target: AppSettings

        function onLoadedChanged() {
            root.restore()
        }
    }

    Component.onCompleted: {
        if (AppSettings.loaded)
            restore()
    }
}
