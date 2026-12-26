import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: colors

    readonly property var groups: [
        { ru: "Основные", en: "Main", keys: ["bg", "panelBg", "barBg", "fg", "accent", "dim", "subtle"] },
        { ru: "Состояния", en: "States", keys: ["danger", "ok", "warn", "privacy"] },
        { ru: "Поверхности", en: "Surfaces", keys: ["surface", "surfaceInput", "surfaceRow", "surfaceRaised", "surfaceHover", "surfaceStrong", "surfaceSelected", "groupHover", "surfaceDanger", "surfaceDangerHover"] },
        { ru: "Окна и границы", en: "Windows and borders", keys: ["popupBg", "popupBorder", "borderStrong", "launcherSelection"] }
    ]
    readonly property var names: ({
        bg: ["Фон", "Background"],
        panelBg: ["Фон панелей", "Panel background"],
        barBg: ["Фон верхней панели", "Bar background"],
        fg: ["Основной текст", "Main text"],
        accent: ["Акцент", "Accent"],
        dim: ["Приглушённый текст", "Dim text"],
        subtle: ["Вторичный текст", "Secondary text"],
        danger: ["Опасность", "Danger"],
        ok: ["Успех", "Success"],
        warn: ["Предупреждение", "Warning"],
        privacy: ["Приватность", "Privacy"],
        surface: ["Поверхность", "Surface"],
        surfaceInput: ["Поле ввода", "Input field"],
        surfaceRow: ["Строка", "Row"],
        surfaceRaised: ["Приподнятый блок", "Raised block"],
        surfaceHover: ["Под курсором", "Hover"],
        surfaceStrong: ["Сильный акцент поверхности", "Strong surface"],
        surfaceSelected: ["Выбранная строка", "Selected row"],
        groupHover: ["Под курсором на группе панели", "Hover on a bar group"],
        surfaceDanger: ["Опасная кнопка", "Danger button"],
        surfaceDangerHover: ["Опасная кнопка под курсором", "Danger button hover"],
        popupBg: ["Фон окон", "Window background"],
        popupBorder: ["Граница окон", "Window border"],
        borderStrong: ["Сильная граница", "Strong border"],
        launcherSelection: ["Выбор в запуске", "Launcher selection"]
    })

    signal editRequested(string key)

    function nameOf(key) {
        const pair = names[key] || [key, key]
        return UiState.tr(pair[0], pair[1])
    }

    Layout.fillWidth: true
    spacing: 12

    KitSection {
        id: advanced

        objectName: "colorsAdvanced"
        title: UiState.tr("Продвинутое: все цвета темы", "Advanced: all theme colors")
        foldable: true
        open: false

        Repeater {
            model: colors.groups

            delegate: KitSection {
                id: group

                required property var modelData
                required property int index

                objectName: "colorsGroup" + index
                title: UiState.tr(modelData.ru, modelData.en)

                Repeater {
                    model: group.modelData.keys

                    delegate: KitRow {
                        id: row

                        required property string modelData

                        objectName: "colorRow_" + modelData
                        title: colors.nameOf(modelData)
                        hint: AppearanceDraft.adaptiveWanted ? UiState.tr("Берётся из обоев", "Taken from the wallpaper") : ""
                        value: AppearanceDraft.value(modelData)
                        interactive: true
                        chevron: true
                        onActivated: colors.editRequested(modelData)

                        Rectangle {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 22
                            radius: Theme.radius(6)
                            color: AppearanceDraft.value(row.modelData)
                            border.width: 1
                            border.color: Theme.popupBorder
                        }
                    }
                }
            }
        }
    }
}
