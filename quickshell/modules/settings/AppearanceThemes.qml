import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: themes

    property Item host: null
    property string status: ""
    property string target: ""
    property bool targetBuiltIn: false
    property string saveWhich: "both"
    property var saveKeys: []
    property string dialogError: ""
    property string shareValue: ""
    property string exportPath: ""
    readonly property var saved: Theme.savedThemesModel
    readonly property var presets: Object.keys(Theme.builtInThemes).map(id => ({
        id: id,
        name: id.charAt(0).toUpperCase() + id.slice(1),
        variants: Theme.themeVariants(Theme.builtInThemes[id])
    }))

    function describe(entry) {
        switch (entry.code) {
        case "empty": return UiState.tr("Код пустой.", "The code is empty.")
        case "count": return UiState.tr("Сохранено слишком много тем (не больше 200).", "Too many saved themes (200 at most).")
        case "size": return UiState.tr("Код больше 64 КБ.", "The code is larger than 64 KB.")
        case "json": return UiState.tr("Это не JSON: проверьте, что код скопирован целиком.", "This is not JSON: check that the whole code was copied.")
        case "format": return UiState.tr("Это не тема Project A (нет format: quickshell-theme).", "This is not a Project A theme (no format: quickshell-theme).")
        case "version": return UiState.tr("Версия темы новее этой программы.", "The theme version is newer than this program.")
        case "name": return UiState.tr("Имя темы: от 1 до 40 знаков.", "Theme name: 1 to 40 characters.")
        case "colors": return UiState.tr("В теме нет ни одного цвета.", "The theme has no colors.")
        case "color": return UiState.tr("Цвет «", "Color \"") + entry.key + UiState.tr("» должен быть вида #rrggbb.", "\" must look like #rrggbb.")
        case "shape": return UiState.tr("Неверное значение формы: ", "Invalid shape value: ") + entry.key
        default: return entry.code
        }
    }

    function warnings(list) {
        const ignored = list.filter(w => w.code === "ignored").map(w => w.key)
        return ignored.length > 0 ? UiState.tr("Обои и пути из файла игнорируются: ", "Wallpapers and paths in the file are ignored: ") + ignored.join(", ") : ""
    }

    function useTheme(name) {
        const item = Theme.savedByName(name)
        if (item === null)
            return
        AppearanceDraft.loadTheme(item)
        status = UiState.tr("Тема «", "Theme \"") + name + UiState.tr("» загружена в предпросмотр. Нажмите «Применить».", "\" is loaded into the preview. Press Apply.")
    }

    function usePreset(id) {
        const item = Theme.builtInThemes[id]
        if (!item)
            return
        AppearanceDraft.loadTheme(item)
        status = UiState.tr("Тема «", "Theme \"") + id.charAt(0).toUpperCase() + id.slice(1) + UiState.tr("» загружена в предпросмотр. Нажмите «Применить».", "\" is loaded into the preview. Press Apply.")
    }

    function askMenu(name, builtIn) {
        target = name
        targetBuiltIn = builtIn
        menuDialog.open = true
    }

    function duplicate(name) {
        const key = name.toLowerCase()
        const item = targetBuiltIn ? Theme.builtInThemes[key] : Theme.savedByName(name)
        if (!item)
            return
        const copy = Object.assign({}, item, { name: Theme.uniqueThemeName(item.name.charAt(0).toUpperCase() + item.name.slice(1) + UiState.tr(" копия", " copy")) })
        if (Theme.addSaved(copy))
            status = UiState.tr("Создана тема «", "Created the theme \"") + copy.name + UiState.tr("».", "\".")
    }

    function askSave() {
        dialogError = ""
        saveField.text = Theme.uniqueThemeName(UiState.tr("Моя тема", "My theme"))
        saveWhich = "both"
        saveKeys = AppearanceDraft.variantKeys(saveField.text)
        saveDialog.open = true
    }

    function askRename(name) {
        target = name
        dialogError = ""
        renameField.text = name
        renameDialog.open = true
    }

    function askDelete(name) {
        target = name
        deleteDialog.open = true
    }

    function askShare(name) {
        target = name
        shareValue = Theme.shareText(name)
        shareDialog.open = true
    }

    function askImport(text) {
        dialogError = ""
        importField.text = text
        importDialog.open = true
    }

    function readImport(text) {
        const check = Theme.checkThemeText(text)
        if (!check.ok) {
            dialogError = check.errors.map(e => themes.describe(e)).join("\n")
            return false
        }
        const done = Theme.importSaved(text)
        AppearanceDraft.loadTheme(done.theme)
        const note = themes.warnings(check.warnings)
        status = UiState.tr("Тема «", "Theme \"") + done.name + UiState.tr("» сохранена и загружена в предпросмотр. Нажмите «Применить».", "\" is saved and loaded into the preview. Press Apply.") + (note.length > 0 ? " " + note : "")
        return true
    }

    function pickFile(mode, name) {
        if (picker.running)
            return
        picker.mode = mode
        picker.run([PaBin.path, "theme-pick", mode, name])
    }

    Layout.fillWidth: true
    spacing: 12

    ScriptRunner {
        id: picker

        property string mode: ""

        onFinished: (code, output, errors) => {
            const chosen = String(output).trim().split("\n").pop().trim()
            if (code === 2) {
                themes.status = UiState.tr("Файловый диалог не найден (zenity, kdialog или yad).", "No file dialog found (zenity, kdialog or yad).")
            } else if (code === 0 && chosen.length > 0) {
                if (picker.mode === "save") {
                    saveFile.path = chosen
                    saveFile.setText(themes.shareValue)
                } else {
                    importFile.path = chosen
                    importFile.reload()
                }
            }
        }
    }

    FileView {
        id: saveFile

        onSaved: themes.status = UiState.tr("Тема сохранена в файл.", "The theme is saved to a file.")
        onSaveFailed: themes.status = UiState.tr("Не удалось сохранить файл.", "Could not save the file.")
    }

    FileView {
        id: importFile

        onLoaded: {
            const text = importFile.text()
            if (text.length > Theme.themeLimits.bytes)
                themes.status = UiState.tr("Файл больше 64 КБ, это не тема.", "The file is larger than 64 KB, this is not a theme.")
            else
                themes.askImport(text)
        }
        onLoadFailed: themes.status = UiState.tr("Не удалось открыть файл темы.", "Could not open the theme file.")
    }

    KitNote {
        objectName: "themesStatus"
        visible: themes.status.length > 0
        text: themes.status
    }

    KitSection {
        title: UiState.tr("Темы", "Themes")

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "themeSaveAs"
                label: UiState.tr("Сохранить текущее как тему…", "Save the current look as a theme…")
                primary: true
                onClicked: themes.askSave()
            }

            KitDropdown {
                objectName: "themeImport"
                Layout.preferredWidth: 150
                options: ["file", "paste"]
                labels: ({ file: UiState.tr("Из файла…", "From a file…"), paste: UiState.tr("Вставить код…", "Paste a code…") })
                value: ""
                placeholder: UiState.tr("Импорт", "Import")
                onPicked: (name) => name === "file" ? themes.pickFile("open", "") : themes.askImport("")
            }

            Item {
                Layout.fillWidth: true
            }
        }

        GridLayout {
            id: grid

            objectName: "themesGrid"
            Layout.fillWidth: true
            columns: Math.max(1, Math.floor((width + 12) / 222))
            rowSpacing: 12
            columnSpacing: 12

            Repeater {
                model: themes.presets

                delegate: ThemeCard {
                    required property var modelData

                    objectName: "presetRow_" + modelData.id
                    suffix: "preset_" + modelData.id
                    name: modelData.name
                    variants: modelData.variants
                    builtIn: true
                    current: Theme.themeName.toLowerCase() === modelData.id
                    onUseRequested: themes.usePreset(modelData.id)
                    onMoreRequested: themes.askMenu(modelData.name, true)
                }
            }

            Repeater {
                model: themes.saved

                delegate: ThemeCard {
                    required property var modelData
                    required property int index

                    objectName: "themeRow_" + index
                    suffix: String(index)
                    name: modelData.name
                    variants: Theme.themeVariants(modelData)
                    current: Theme.themeName === modelData.name
                    onUseRequested: themes.useTheme(modelData.name)
                    onMoreRequested: themes.askMenu(modelData.name, false)
                }
            }
        }

        KitNote {
            objectName: "themesEmpty"
            visible: themes.saved.length === 0
            text: UiState.tr("Своих тем пока нет. Настройте цвета и форму, затем нажмите «Сохранить текущее как тему…». Темы можно отправлять другим файлом или кодом.", "There are no themes of your own yet. Set the colors and the shape, then press \"Save the current look as a theme…\". Themes can be shared as a file or a code.")
        }

        KitNote {
            text: UiState.tr("Тема хранит цвета и форму. Обои и пути в неё не попадают и при импорте игнорируются.", "A theme keeps the colors and the shape. Wallpapers and paths are not part of it and are ignored on import.")
        }
    }

    KitDialog {
        id: menuDialog

        objectName: "themeMenuDialog"
        parent: themes.host && themes.host.parent ? themes.host.parent : themes.host
        anchors.fill: parent
        z: 100
        backdrop: themes.host
        showReject: false
        acceptLabel: UiState.tr("Закрыть", "Close")
        title: UiState.tr("Тема «", "Theme \"") + themes.target + UiState.tr("»", "\"")

        KitButton {
            objectName: "themeShare"
            visible: !themes.targetBuiltIn
            Layout.fillWidth: true
            label: UiState.tr("Поделиться…", "Share…")
            onClicked: {
                menuDialog.open = false
                themes.askShare(themes.target)
            }
        }

        KitButton {
            objectName: "themeDuplicate"
            Layout.fillWidth: true
            label: UiState.tr("Дублировать в мои темы", "Duplicate into my themes")
            onClicked: {
                menuDialog.open = false
                themes.duplicate(themes.target)
            }
        }

        KitButton {
            objectName: "themeRename"
            visible: !themes.targetBuiltIn
            Layout.fillWidth: true
            label: UiState.tr("Переименовать…", "Rename…")
            onClicked: {
                menuDialog.open = false
                themes.askRename(themes.target)
            }
        }

        KitButton {
            objectName: "themeDelete"
            visible: !themes.targetBuiltIn
            Layout.fillWidth: true
            danger: true
            label: UiState.tr("Удалить…", "Delete…")
            onClicked: {
                menuDialog.open = false
                themes.askDelete(themes.target)
            }
        }
    }

    KitDialog {
        id: saveDialog

        objectName: "themeSaveDialog"
        parent: themes.host && themes.host.parent ? themes.host.parent : themes.host
        anchors.fill: parent
        z: 100
        backdrop: themes.host
        title: UiState.tr("Сохранить как тему", "Save as a theme")
        message: UiState.tr("Имя темы, до 40 знаков.", "Theme name, up to 40 characters.")
        acceptLabel: UiState.tr("Сохранить", "Save")
        onOpenChanged: {
            if (open)
                Qt.callLater(() => saveField.focusInput())
        }
        onAccepted: {
            const name = saveField.text.trim()
            if (name.length === 0 || name.length > Theme.themeLimits.nameLength || Theme.savedByName(name) !== null) {
                themes.dialogError = name.length === 0 || name.length > Theme.themeLimits.nameLength
                    ? UiState.tr("Имя: от 1 до 40 знаков.", "Name: 1 to 40 characters.")
                    : UiState.tr("Тема с таким именем уже есть.", "A theme with this name already exists.")
                Qt.callLater(() => saveDialog.open = true)
                return
            }
            Theme.addSaved(AppearanceDraft.themeObject(name, themes.saveWhich === "both" ? undefined : themes.saveWhich))
            themes.dialogError = ""
            themes.status = UiState.tr("Тема «", "Theme \"") + name + UiState.tr("» сохранена.", "\" is saved.")
        }

        KitField {
            id: saveField

            objectName: "themeSaveName"
            Layout.fillWidth: true
            onAccepted: saveDialog.accept()
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: themes.saveKeys.length > 1

            Repeater {
                model: [
                    { id: "both", ru: "Тёмная и светлая", en: "Dark and light" },
                    { id: "dark", ru: "Только тёмная", en: "Dark only" },
                    { id: "light", ru: "Только светлая", en: "Light only" }
                ]

                delegate: KitChip {
                    required property var modelData

                    objectName: "saveVariant_" + modelData.id
                    label: UiState.tr(modelData.ru, modelData.en)
                    picked: themes.saveWhich === modelData.id
                    onClicked: themes.saveWhich = modelData.id
                }
            }
        }

        KitNote {
            visible: themes.dialogError.length > 0 && saveDialog.open
            text: themes.dialogError
            color: Theme.danger
        }
    }

    KitDialog {
        id: renameDialog

        objectName: "themeRenameDialog"
        parent: themes.host && themes.host.parent ? themes.host.parent : themes.host
        anchors.fill: parent
        z: 100
        backdrop: themes.host
        title: UiState.tr("Переименовать тему", "Rename the theme")
        acceptLabel: UiState.tr("Переименовать", "Rename")
        onOpenChanged: {
            if (open)
                Qt.callLater(() => renameField.focusInput())
        }
        onAccepted: {
            if (!Theme.renameSaved(themes.target, renameField.text)) {
                themes.dialogError = UiState.tr("Имя занято или длиннее 40 знаков.", "The name is taken or longer than 40 characters.")
                Qt.callLater(() => renameDialog.open = true)
                return
            }
            themes.dialogError = ""
        }

        KitField {
            id: renameField

            objectName: "themeRenameName"
            Layout.fillWidth: true
            onAccepted: renameDialog.accept()
        }

        KitNote {
            visible: themes.dialogError.length > 0 && renameDialog.open
            text: themes.dialogError
            color: Theme.danger
        }
    }

    KitDialog {
        id: deleteDialog

        objectName: "themeDeleteDialog"
        parent: themes.host && themes.host.parent ? themes.host.parent : themes.host
        anchors.fill: parent
        z: 100
        backdrop: themes.host
        danger: true
        title: UiState.tr("Удалить тему «", "Delete the theme \"") + themes.target + UiState.tr("»?", "\"?")
        message: UiState.tr("Это нельзя отменить. Текущий вид системы не изменится.", "This cannot be undone. The current look of the system does not change.")
        acceptLabel: UiState.tr("Удалить", "Delete")
        onAccepted: Theme.deleteSaved(themes.target)
    }

    KitDialog {
        id: shareDialog

        objectName: "themeShareDialog"
        parent: themes.host && themes.host.parent ? themes.host.parent : themes.host
        anchors.fill: parent
        z: 100
        backdrop: themes.host
        dismissOnOutside: true
        showReject: false
        title: UiState.tr("Поделиться темой «", "Share the theme \"") + themes.target + UiState.tr("»", "\"")
        message: UiState.tr("Код содержит только цвета и форму. Его можно вставить через «Вставить код…».", "The code has only the colors and the shape. Paste it with Paste a code….")
        acceptLabel: UiState.tr("Закрыть", "Close")

        KitField {
            objectName: "themeShareCode"
            Layout.fillWidth: true
            text: themes.shareValue.replace(/\s+/g, " ")
        }

        RowLayout {
            spacing: 8

            KitButton {
                objectName: "themeShareCopy"
                label: UiState.tr("Скопировать код", "Copy the code")
                primary: true
                onClicked: {
                    Quickshell.execDetached(["wl-copy", "--", themes.shareValue])
                    themes.status = UiState.tr("Код темы скопирован.", "The theme code is copied.")
                }
            }

            KitButton {
                objectName: "themeShareFile"
                label: UiState.tr("Сохранить в файл…", "Save to a file…")
                onClicked: themes.pickFile("save", "theme.json")
            }
        }
    }

    KitDialog {
        id: importDialog

        objectName: "themeImportDialog"
        parent: themes.host && themes.host.parent ? themes.host.parent : themes.host
        anchors.fill: parent
        z: 100
        backdrop: themes.host
        title: UiState.tr("Импорт темы", "Import a theme")
        message: UiState.tr("Вставьте код темы. Обои и пути из него игнорируются.", "Paste the theme code. Wallpapers and paths in it are ignored.")
        acceptLabel: UiState.tr("Импортировать", "Import")
        onOpenChanged: {
            if (open)
                Qt.callLater(() => importField.focusInput())
        }
        onAccepted: {
            if (!themes.readImport(importField.text))
                Qt.callLater(() => importDialog.open = true)
            else
                themes.dialogError = ""
        }

        KitField {
            id: importField

            objectName: "themeImportCode"
            Layout.fillWidth: true
            placeholder: "{ \"format\": \"quickshell-theme\", … }"
            onAccepted: importDialog.accept()
        }

        KitNote {
            objectName: "themeImportErrors"
            visible: themes.dialogError.length > 0 && importDialog.open
            text: themes.dialogError
            color: Theme.danger
        }
    }
}
