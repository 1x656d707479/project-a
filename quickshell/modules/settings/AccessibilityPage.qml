import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var v: AccessibilitySettings.values

    title: UiState.tr("Специальные возможности", "Accessibility")
    subtitle: UiState.tr("Размер курсора, увеличение, меньше движения и размер текста. Изменённое сохраняется и применяется при запуске оболочки и после перезагрузки Hyprland.",
                         "Cursor size, magnifier, less motion and text size. Changes are saved and applied when the shell starts and after Hyprland reloads.")

    Component.onCompleted: AccessibilitySettings.readSystem()

    KitNote {
        visible: AccessibilitySettings.lastError.length > 0 || HyprEval.lastError.length > 0
        text: AccessibilitySettings.lastError.length > 0 ? AccessibilitySettings.lastError : HyprEval.lastError
        color: Theme.danger
    }

    KitCard {
        title: UiState.tr("Курсор мыши", "Mouse cursor")

        KitDropdown {
            objectName: "a11yCursorTheme"
            options: AccessibilitySettings.cursors
            value: String(page.v.cursorTheme || "")
            placeholder: UiState.tr("Тема курсора", "Cursor theme")
            onPicked: (name) => AccessibilitySettings.set("cursorTheme", name)
        }

        KitSlider {
            objectName: "a11yCursorSize"
            label: UiState.tr("Размер курсора", "Cursor size")
            hint: UiState.tr("Новый размер сразу получают Hyprland и приложения GTK; остальные программы подхватят его при следующем запуске.", "Hyprland and GTK applications get the new size at once; other programs take it when they are started again.")
            from: 16
            to: 64
            step: 4
            suffix: " px"
            value: Number(page.v.cursorSize || 24)
            onMoved: (value) => AccessibilitySettings.set("cursorSize", value)
        }

        KitNote {
            visible: AccessibilitySettings.cursors.length === 0
            text: UiState.tr("Темы курсора не найдены (нужна папка cursors в теме значков).", "No cursor themes were found (a cursors folder in an icon theme is needed).")
        }
    }

    KitCard {
        title: UiState.tr("Увеличение экрана", "Screen magnifier")

        KitSlider {
            objectName: "a11yZoom"
            label: UiState.tr("Масштаб лупы", "Magnification")
            hint: UiState.tr("Hyprland увеличивает экран вокруг курсора; 1× — без увеличения.", "Hyprland magnifies the screen around the cursor; 1× means no magnification.")
            from: 1
            to: 4
            step: 0.25
            decimals: 2
            suffix: "×"
            value: Number(page.v.zoom || 1)
            onMoved: (value) => AccessibilitySettings.set("zoom", value)
        }
    }

    KitCard {
        title: UiState.tr("Движение и эффекты", "Motion and effects")

        KitSwitchRow {
            objectName: "a11yMotion"
            label: UiState.tr("Меньше движения: отключить анимации окон", "Less motion: turn window animations off")
            checked: page.v.reduceMotion === true
            onToggled: (value) => AccessibilitySettings.set("reduceMotion", value)
        }

        KitSwitchRow {
            objectName: "a11yBlur"
            label: UiState.tr("Отключить размытие фона окон", "Turn the blur behind windows off")
            checked: page.v.reduceBlur === true
            onToggled: (value) => AccessibilitySettings.set("reduceBlur", value)
        }
    }

    KitCard {
        title: UiState.tr("Текст", "Text")

        KitSlider {
            objectName: "a11yTextScale"
            label: UiState.tr("Масштаб текста приложений GTK", "Text scale of GTK applications")
            hint: UiState.tr("Не влияет на размер шрифта самой оболочки: общий размер шрифта пока не настраивается.", "It does not change the font size of the shell itself: a global font size is not configurable yet.")
            from: 1
            to: 2
            step: 0.1
            decimals: 1
            suffix: "×"
            value: Number(page.v.textScale || 1)
            onMoved: (value) => AccessibilitySettings.set("textScale", value)
        }

        KitSwitchRow {
            objectName: "a11yCaret"
            label: UiState.tr("Мигание текстового курсора", "Text cursor blinking")
            checked: page.v.caretBlink !== false
            onToggled: (value) => AccessibilitySettings.set("caretBlink", value)
        }
    }

    KitCard {
        title: UiState.tr("Сброс", "Reset")

        KitButton {
            objectName: "a11yReset"
            label: UiState.tr("Вернуть настройки по умолчанию", "Restore the defaults")
            onClicked: AccessibilitySettings.resetToSystem()
        }
    }

    KitNote {
        text: UiState.tr("Залипание клавиш, экранный диктор и цветовые фильтры в Hyprland и в этой оболочке пока недоступны.", "Sticky keys, a screen reader and color filters are not available in Hyprland and in this shell yet.")
    }
}
