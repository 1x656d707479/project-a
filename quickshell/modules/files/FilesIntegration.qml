pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property var info: ({})
    property string notice: ""
    property bool busy: false

    readonly property bool installed: info.service === "yes" && info.configured === "yes"

    function parse(text) {
        const out = {}
        String(text).split("\n").forEach(line => {
            const i = line.indexOf(" ")
            if (i > 0)
                out[line.substring(0, i)] = line.substring(i + 1).trim()
        })
        return out
    }

    function refresh() {
        if (!statusRunner.running)
            statusRunner.run([PaBin.path, "portal-install", "status"])
    }

    function install() {
        if (actionRunner.running)
            return
        busy = true
        notice = ""
        actionRunner.run([PaBin.path, "portal-install", "install", PaBin.path, Quickshell.shellDir])
    }

    function remove() {
        if (actionRunner.running)
            return
        busy = true
        notice = ""
        actionRunner.run([PaBin.path, "portal-install", "remove"])
    }

    function describe(output) {
        const lines = String(output).split("\n").map(s => s.trim()).filter(s => s.length > 0)
        const bad = lines.find(s => s.indexOf("error") === 0)
        if (!bad)
            return UiState.tr("Готово", "Done")
        if (bad.indexOf("bus-reload") >= 0)
            return UiState.tr("Файлы записаны, но шина D-Bus не перечитала службы: выполните busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig или войдите заново", "The files are written, but the D-Bus bus did not reload its services: run busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig or log in again")
        if (bad.indexOf("restart") >= 0)
            return UiState.tr("Файлы записаны, но xdg-desktop-portal не перезапущен: перезапустите его или войдите заново", "The files are written, but xdg-desktop-portal was not restarted: restart it or log in again")
        if (bad.indexOf("path-with-space") >= 0)
            return UiState.tr("Путь к конфигурации Project A не должен содержать пробелов", "The Project A configuration path must not contain spaces")
        return bad
    }

    ScriptRunner {
        id: statusRunner

        onFinished: (code, output, errors) => root.info = root.parse(code === 0 ? output : "")
    }

    ScriptRunner {
        id: actionRunner

        onFinished: (code, output, errors) => {
            root.busy = false
            root.notice = root.describe(output)
            root.refresh()
        }
    }
}
