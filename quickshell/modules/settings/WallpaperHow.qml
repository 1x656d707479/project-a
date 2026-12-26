import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

ColumnLayout {
    id: how

    readonly property var manager: WallpaperManager
    readonly property string kind: manager.sourceType
    readonly property bool dynamic: WallpaperTypes.isDynamic(kind)
    readonly property bool movie: kind === "animated" || kind === "video"
    readonly property string tool: manager.requiredTool(kind)
    readonly property bool ready: manager.toolReady(kind)
    readonly property int load: kind === "interactive" ? 2 : (dynamic ? 1 : 0)

    visible: manager.source.length > 0
    onVisibleChanged: {
        if (visible)
            manager.refreshTools()
    }
    Layout.fillWidth: true
    spacing: 8

    KitSection {
        title: UiState.tr("Как это работает: ", "How it works: ") + how.manager.name

        KitRow {
            objectName: "howType"
            title: UiState.tr("Тип обоев", "Wallpaper type")
            hint: how.kind === "interactive"
                ? UiState.tr("Проект Wallpaper Engine: запускается через linux-wallpaperengine, реагирует на мышь и звук.", "A Wallpaper Engine project: runs through linux-wallpaperengine and reacts to the mouse and sound.")
                : (how.movie
                    ? UiState.tr("Проигрывается под всеми окнами через mpvpaper.", "Plays under all the windows through mpvpaper.")
                    : UiState.tr("Один кадр, ставится демоном обоев, нагрузки почти нет.", "A single frame set by the wallpaper daemon, almost no load."))

            Text {
                text: how.manager.typeLabel
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }
        }

        KitRow {
            objectName: "howLoad"
            title: UiState.tr("Нагрузка", "Load")
            hint: how.load === 0
                ? UiState.tr("Не заметна.", "Not noticeable.")
                : (how.load === 1
                    ? UiState.tr("Заметна на слабых видеокартах и при работе от батареи.", "Noticeable on weak graphics cards and on battery.")
                    : UiState.tr("Высокая: включите паузу от батареи и предел кадров.", "High: turn on the battery pause and the frame limit."))

            Text {
                text: how.load === 0 ? UiState.tr("Низкая", "Low") : (how.load === 1 ? UiState.tr("Средняя", "Medium") : UiState.tr("Высокая", "High"))
                color: how.load === 0 ? Theme.success : (how.load === 1 ? Theme.warning : Theme.danger)
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Theme.boldWeight
            }
        }

        KitRow {
            objectName: "howTool"
            title: UiState.tr("Инструмент", "Tool")
            hint: !how.manager.toolsKnown
                ? UiState.tr("Проверяется…", "Checking…")
                : (how.ready
                    ? how.tool + UiState.tr(" найден.", " is installed.")
                    : UiState.tr("Не найден: ", "Not found: ") + how.tool + UiState.tr(". Установите его пакетным менеджером (команда копируется, Project A её не запускает).", ". Install it with the package manager (the command is copied, Project A does not run it)."))

            RowLayout {
                spacing: 8

                Text {
                    objectName: "howToolState"
                    visible: how.manager.toolsKnown
                    text: how.ready ? UiState.tr("Готово", "Ready") : UiState.tr("Нужен ", "Needs ") + how.tool
                    color: how.ready ? Theme.success : Theme.warning
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                }

                KitButton {
                    objectName: "howCopy"
                    visible: how.manager.toolsKnown && !how.ready
                    label: UiState.tr("Скопировать команду", "Copy the command")
                    onClicked: how.manager.copyInstallCommand(how.tool)
                }
            }
        }

        KitRow {
            objectName: "howSound"
            visible: how.dynamic
            active: how.ready
            title: UiState.tr("Звук", "Sound")
            hint: UiState.tr("По умолчанию обои не шумят.", "By default the wallpaper is silent.")

            KitSwitch {
                checked: how.manager.playSound
                onToggled: (value) => how.manager.setPlayOption("playSound", value)
            }
        }

        KitRow {
            objectName: "howLoop"
            visible: how.movie
            active: how.ready
            title: UiState.tr("Зациклить", "Loop")
            hint: UiState.tr("После конца начинать сначала.", "Start again after the end.")

            KitSwitch {
                checked: how.manager.playLoop
                onToggled: (value) => how.manager.setPlayOption("playLoop", value)
            }
        }

        KitRow {
            objectName: "howCovered"
            visible: how.dynamic
            active: how.ready
            title: UiState.tr("Пауза, когда рабочий стол закрыт", "Pause when the desktop is covered")
            hint: UiState.tr("Окно на весь экран или окна поверх: обои замирают и не греют видеокарту.", "A full-screen window or windows on top: the wallpaper freezes and does not heat the graphics card.")

            KitSwitch {
                checked: how.manager.pauseCovered
                onToggled: (value) => how.manager.setPlayOption("pauseCovered", value)
            }
        }

        KitRow {
            objectName: "howBattery"
            visible: how.dynamic
            active: how.ready
            title: UiState.tr("Пауза от батареи", "Pause on battery")
            hint: UiState.tr("При работе от батареи обои замирают на текущем кадре.", "On battery the wallpaper freezes on the current frame.")

            KitSwitch {
                checked: how.manager.pauseBattery
                onToggled: (value) => how.manager.setPlayOption("pauseBattery", value)
            }
        }

        KitRow {
            objectName: "howFps"
            visible: how.kind === "interactive"
            active: how.ready
            title: UiState.tr("Предел кадров", "Frame limit")
            hint: UiState.tr("Меньше кадров, меньше нагрузка.", "Fewer frames, less load.")

            RowLayout {
                spacing: 6

                Repeater {
                    model: [30, 60]

                    delegate: KitChip {
                        required property int modelData

                        objectName: "howFps_" + modelData
                        label: String(modelData)
                        picked: how.manager.engineFps === modelData
                        onClicked: how.manager.setPlayOption("engineFps", modelData)
                    }
                }
            }
        }

        KitRow {
            objectName: "howColours"
            title: UiState.tr("Цвета по обоям", "Colors from the wallpaper")
            hint: how.dynamic
                ? UiState.tr("Берутся из кадров периодически (интервал в разделе «Цвета по обоям»), а не из потока.", "Taken from frames periodically (the interval is in the Colors from the wallpaper section), not from the stream.")
                : UiState.tr("Считаются один раз при смене обоев.", "Calculated once when the wallpaper changes.")

            Text {
                text: how.dynamic ? UiState.tr("периодически", "periodically") : UiState.tr("один раз", "once")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }
        }
    }
}
