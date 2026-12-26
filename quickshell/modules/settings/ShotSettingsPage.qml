import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../screenshot"

KitPage {
    id: page

    property bool rejected: false

    function applyFolder() {
        rejected = !ShotEditorState.setFolder(folderField.text)
        if (!rejected)
            folderField.text = ShotEditorState.folder
    }

    title: UiState.tr("Скриншоты и запись", "Screenshots & Recording")
    subtitle: UiState.tr("Куда сохранять снимки, как выделять область и настройки инструментов.", "Where pictures are saved, how a region is outlined and the tool settings.")

    KitSection {
        title: UiState.tr("Папка для снимков", "Screenshot folder")

        KitRow {
            title: UiState.tr("Свой путь", "Your own path")
            hint: page.rejected
                ? UiState.tr("Нужен полный путь (начинается с / или ~/) без «..».", "A full path is needed (starting with / or ~/) without “..”.")
                : UiState.tr("Сейчас: ", "Now: ") + Screenshot.saveDir

            KitField {
                id: folderField

                objectName: "shotFolderField"
                Layout.preferredWidth: 260
                text: ShotEditorState.folder
                placeholder: Screenshot.baseDir
                onAccepted: page.applyFolder()
                onEdited: page.rejected = false
            }

            KitButton {
                objectName: "shotFolderApply"
                label: UiState.tr("Применить", "Apply")
                primary: true
                onClicked: page.applyFolder()
            }

            KitButton {
                objectName: "shotFolderDefault"
                label: UiState.tr("По умолчанию", "Default")
                active: ShotEditorState.folder.length > 0
                onClicked: {
                    folderField.text = ""
                    page.applyFolder()
                }
            }
        }

        KitRow {
            title: UiState.tr("Имена файлов", "File names")
            hint: UiState.tr("Внутри папки создаются папки по месяцам. Имя файла: приложение-день-часы-минуты.", "Month folders are created inside the folder. File name: application-day-hour-minute.")
        }
    }

    KitSection {
        title: UiState.tr("Выделение окна и области", "Window and region outline")

        KitRow {
            title: UiState.tr("Вид", "Style")

            Repeater {
                model: ShotEditorState.outlines

                KitChip {
                    required property string modelData

                    objectName: "shotOutline-" + modelData
                    label: modelData === "solid" ? UiState.tr("Сплошная", "Solid")
                        : (modelData === "dash" ? UiState.tr("Пунктир", "Dashed") : UiState.tr("Бегущий пунктир", "Moving dashes"))
                    picked: ShotEditorState.outline === modelData
                    onClicked: ShotEditorState.setOutline(modelData)
                }
            }
        }
    }

    KitSection {
        title: UiState.tr("Запись экрана", "Screen recording")

        KitRow {
            title: UiState.tr("Качество", "Quality")
            hint: UiState.tr("Чем выше качество, тем больше файл.", "The higher the quality, the bigger the file.")

            Repeater {
                model: ShotEditorState.recordQualities

                KitChip {
                    required property string modelData

                    objectName: "shotQuality-" + modelData
                    label: modelData === "high" ? UiState.tr("Высокое", "High")
                        : (modelData === "medium" ? UiState.tr("Обычное", "Normal") : UiState.tr("Маленький файл", "Small file"))
                    picked: ShotEditorState.recordQuality === modelData
                    onClicked: ShotEditorState.setRecordQuality(modelData)
                }
            }
        }

        KitRow {
            title: UiState.tr("Кадров в секунду", "Frames per second")
            hint: UiState.tr("60 плавнее для игр, но сильнее нагружает процессор.", "60 is smoother for games and loads the processor more.")

            Repeater {
                model: ShotEditorState.recordRates

                KitChip {
                    required property int modelData

                    objectName: "shotFps-" + modelData
                    label: String(modelData)
                    picked: ShotEditorState.recordFps === modelData
                    onClicked: ShotEditorState.setRecordFps(modelData)
                }
            }
        }

        KitRow {
            title: UiState.tr("Звук компьютера", "Computer sound")
            hint: UiState.tr("Записывать всё, что играет на компьютере (звук из динамиков и наушников).", "Record everything that plays on the computer (the sound of the speakers and headphones).")

            KitChip {
                objectName: "shotRecordSystem"
                label: ShotEditorState.recordSystem ? UiState.tr("Включён", "On") : UiState.tr("Выключен", "Off")
                picked: ShotEditorState.recordSystem
                onClicked: ShotEditorState.setRecordSound("system", !ShotEditorState.recordSystem)
            }
        }

        KitRow {
            title: UiState.tr("Микрофон", "Microphone")
            hint: UiState.tr("Добавить ваш голос из микрофона по умолчанию.", "Add your voice from the default microphone.")

            KitChip {
                objectName: "shotRecordMic"
                label: ShotEditorState.recordMic ? UiState.tr("Включён", "On") : UiState.tr("Выключен", "Off")
                picked: ShotEditorState.recordMic
                onClicked: ShotEditorState.setRecordSound("mic", !ShotEditorState.recordMic)
            }
        }
    }

    KitSection {
        title: UiState.tr("Инструменты", "Tools")

        KitRow {
            title: UiState.tr("Настройки инструментов", "Tool settings")
            hint: UiState.tr("У каждого инструмента свои толщина, цвет и заливка. Сброс забывает их и недавние цвета.", "Each tool keeps its own width, color and fill. A reset forgets them and the recent colors.")

            KitButton {
                id: resetButton

                property bool armed: false

                objectName: "shotToolsReset"
                label: armed ? UiState.tr("Точно сбросить?", "Really reset?") : UiState.tr("Сбросить", "Reset")
                danger: true
                onClicked: {
                    if (!armed) {
                        armed = true
                        resetDisarm.restart()
                        return
                    }
                    armed = false
                    resetDisarm.stop()
                    ShotEditorState.resetTools()
                }

                Timer {
                    id: resetDisarm

                    interval: 4000
                    onTriggered: resetButton.armed = false
                }
            }
        }
    }
}
