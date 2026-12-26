pragma Singleton
import Quickshell
import QtQuick
import "../../"

Item {
    id: root

    readonly property string id: "steam"

    property var candidates: []
    property var games: []
    property bool primeRun: false

    signal changed()

    Component.onCompleted: {
        reload()
        build()
    }

    Connections {
        target: UiState

        function onLanguageRevisionChanged() {
            root.build()
        }

        function onLauncherOpenChanged() {
            if (UiState.launcherOpen)
                root.reload()
        }
    }

    ScriptRunner {
        id: reader

        onFinished: (code, output, errors) => {
            if (code !== 0)
                return
            let parsed = []
            try {
                parsed = JSON.parse(String(output))
            } catch (e) {
                return
            }
            if (Array.isArray(parsed) && JSON.stringify(parsed) !== JSON.stringify(root.games)) {
                root.games = parsed
                root.build()
            }
        }
    }

    ScriptRunner {
        id: primeCheck

        onFinished: (code) => root.primeRun = code === 0
    }

    function reload() {
        primeCheck.run([PaBin.path, "which", "prime-run"])
        reader.run([PaBin.path, "steam-games"])
    }

    function sizeText(bytes) {
        const gb = bytes / 1073741824
        return gb >= 1 ? gb.toFixed(1) + " " + UiState.tr("ГБ", "GB") : Math.max(1, Math.round(bytes / 1048576)) + " " + UiState.tr("МБ", "MB")
    }

    function build() {
        const list = []
        for (let i = 0; i < root.games.length; ++i) {
            const g = root.games[i]
            if (!g || !/^[0-9]{1,10}$/.test(String(g.id)))
                continue
            list.push({
                id: "steam:" + g.id,
                provider: "steam",
                type: "game",
                section: "apps",
                title: String(g.name),
                subtitle: UiState.tr("Игра Steam", "Steam game") + " · " + root.sizeText(Number(g.size) || 0),
                keywords: "steam game games стим игра игры " + String(g.name),
                icon: "steam",
                appid: String(g.id),
                primaryLabel: UiState.tr("Играть", "Play")
            })
        }
        root.candidates = list
        root.changed()
    }

    function dynamicItems(query) {
        return []
    }

    function actions(item) {
        return []
    }

    function run(item) {
        if (!/^[0-9]{1,10}$/.test(String(item.appid)))
            return false
        const address = "steam://rungameid/" + item.appid
        Quickshell.execDetached(root.primeRun ? ["prime-run", "steam", address] : ["steam", address])
        return true
    }
}
