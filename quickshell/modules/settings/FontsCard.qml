import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitCard {
    id: card

    title: UiState.tr("Шрифты", "Fonts")
    hint: FontSettings.family

    Component.onCompleted: FontSettings.loadLists()

    Text {
        Layout.fillWidth: true
        text: UiState.tr("Съешь ещё этих мягких французских булок · 0123456789 · 󰏘 󰂯 󰕾 󰍹", "The quick brown fox jumps over the lazy dog · 0123456789 · 󰏘 󰂯 󰕾 󰍹")
        color: Theme.fg
        font.family: FontSettings.family
        font.pixelSize: 15
        wrapMode: Text.WordWrap
    }

    Text {
        text: UiState.tr("Шрифт интерфейса", "Interface font")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    KitDropdown {
        options: FontSettings.families
        value: FontSettings.family
        previewFonts: true
        placeholder: UiState.tr("Выберите шрифт", "Choose a font")
        onPicked: (name) => FontSettings.setFamily(name)
    }

    Text {
        text: UiState.tr("Моноширинный шрифт", "Monospace font")
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    KitDropdown {
        options: FontSettings.monoFamilies
        value: FontSettings.mono
        previewFonts: true
        placeholder: UiState.tr("Выберите шрифт", "Choose a font")
        onPicked: (name) => FontSettings.setMono(name)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        KitButton {
            label: UiState.tr("Шрифты по умолчанию", "Default fonts")
            onClicked: FontSettings.reset()
        }

        KitNote {
            text: UiState.tr("Значки берутся из Nerd Font; если у выбранного шрифта их нет, подставляется другой установленный. Размер текста пока не настраивается.",
                             "Icons come from a Nerd Font; when the chosen font has none, another installed font is used. Text size is not configurable yet.")
        }
    }
}
