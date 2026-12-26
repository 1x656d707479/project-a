import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitSection {
    id: surfaces

    readonly property var labels: ({
        bar: ["Панель и рамка", "Bar and frame"],
        popups: ["Всплывающие меню", "Popup menus"],
        notifications: ["Уведомления и индикатор", "Notifications and indicator"],
        windows: ["Окна (настройки, файлы)", "Windows (settings, files)"]
    })
    readonly property var modeLabels: ({
        auto: ["Авто", "Auto"],
        light: ["Светлый", "Light"],
        dark: ["Тёмный", "Dark"]
    })

    objectName: "surfacesSection"
    title: UiState.tr("Прозрачность (тестовый режим)", "Transparency (test mode)")
    foldable: true
    open: false

    KitNote {
        text: UiState.tr("Тестовый режим: возможны артефакты на стыке панели и рамки. Значение 100% оставляет всё как раньше.", "Test mode: artifacts are possible where the bar meets the frame. 100% keeps everything as before.")
    }

    Repeater {
        model: SurfaceStyle.groups

        delegate: KitRow {
            id: row

            required property string modelData

            title: UiState.tr(surfaces.labels[modelData][0], surfaces.labels[modelData][1])

            KitSliderBar {
                objectName: "surfaceOpacity_" + row.modelData
                from: Math.round(SurfaceStyle.minOpacity * 100)
                to: 100
                step: 5
                suffix: "%"
                value: Math.round(SurfaceStyle[row.modelData] * 100)
                onMoved: (value) => SurfaceStyle.set(row.modelData, value / 100)
            }
        }
    }

    KitRow {
        title: UiState.tr("Следить за фоном (мимикрия)", "Follow the background (mimicry)")
        hint: UiState.tr("Примерно два раза в секунду делает уменьшенный снимок экрана (grim), берёт только средний цвет и ничего не сохраняет. Нужна прозрачность или мимикрия.", "About twice a second, the shell takes a downscaled screenshot (grim), keeps only the average color and saves nothing. Needs transparency or mimicry.")

        KitSwitch {
            objectName: "surfaceBackdrop"
            checked: SurfaceStyle.backdrop
            onToggled: (value) => SurfaceStyle.set("backdrop", value)
        }
    }

    KitRow {
        visible: SurfaceStyle.backdrop
        title: UiState.tr("Сила мимикрии", "Mimicry strength")
        hint: UiState.tr("Насколько цвет фона подмешивается в цвет поверхностей.", "How much of the background color is mixed into the surfaces.")

        KitSliderBar {
            objectName: "surfaceMimicry"
            from: 0
            to: 100
            step: 5
            suffix: "%"
            value: Math.round(SurfaceStyle.mimicry * 100)
            onMoved: (value) => SurfaceStyle.set("mimicry", value / 100)
        }
    }

    KitRow {
        title: UiState.tr("Размытие обоев под поверхностями", "Blurred wallpaper under surfaces")
        hint: UiState.tr("Эксперимент: под прозрачными поверхностями рисуется размытая копия обоев, как матовое стекло. Картинка подгоняется под размер самой поверхности и не совпадает с рабочим столом. Окна под ними не просвечивают.", "Experiment: transparent surfaces get a blurred copy of the wallpaper, like frosted glass. The picture is fitted to each surface and does not line up with the desktop. Windows below do not show through.")

        KitSwitch {
            objectName: "surfaceFrost"
            checked: SurfaceStyle.frost
            onToggled: (value) => SurfaceStyle.set("frost", value)
        }
    }

    KitRow {
        visible: SurfaceStyle.frost
        title: UiState.tr("Сила размытия", "Blur strength")

        KitSliderBar {
            objectName: "surfaceFrostAmount"
            from: 10
            to: 100
            step: 10
            suffix: "%"
            value: Math.round(SurfaceStyle.frostAmount * 100)
            onMoved: (value) => SurfaceStyle.set("frostAmount", value / 100)
        }
    }

    KitNote {
        objectName: "surfaceFrostUnavailable"
        visible: SurfaceStyle.frost && !(WallpaperManager.sourceType === "static" && WallpaperManager.source.length > 0)
        text: UiState.tr("Нужны статичные обои, заданные через Project A: для видео, анимированных и внешних обоев размытие не рисуется.", "Needs a static wallpaper set through Project A: blur is not drawn for video, animated or external wallpapers.")
    }

    KitNote {
        objectName: "surfaceBackdropUnavailable"
        visible: SurfaceStyle.backdrop && !BackdropSampler.available
        text: UiState.tr("Снимок экрана недоступен (нужны grim и композитор с wlr-screencopy): мимикрия и автоцвет текста выключены.", "Screen capture is unavailable (needs grim and a compositor with wlr-screencopy): mimicry and automatic text color are off.")
    }

    KitRow {
        title: UiState.tr("Не тратить энергию", "Save power")
        hint: UiState.tr("Останавливают движение градиента и слежение за фоном автоматически.", "Automatically stop gradient motion and background tracking.")
    }

    KitRow {
        title: UiState.tr("На батарее ниже 20% и в режиме экономии", "On battery below 20% and in power-saver mode")

        KitSwitch {
            objectName: "surfaceAutoBattery"
            checked: SurfaceStyle.autoBattery
            onToggled: (value) => SurfaceStyle.set("autoBattery", value)
        }
    }

    KitRow {
        title: UiState.tr("При «Уменьшить движение»", "When reduce motion is on")

        KitSwitch {
            objectName: "surfaceAutoMotion"
            checked: SurfaceStyle.autoMotion
            onToggled: (value) => SurfaceStyle.set("autoMotion", value)
        }
    }

    KitRow {
        title: UiState.tr("При простое 2 минуты", "After 2 minutes idle")
        hint: UiState.tr("Простой считается по отсутствию ввода; блокировка экрана сама по себе не определяется. Работающий плеер с блокировкой простоя пауз не вызывает.", "Idle means no input for 2 minutes; locking the screen is not detected by itself. A player that inhibits idle prevents the pause.")

        KitSwitch {
            objectName: "surfaceAutoIdle"
            checked: SurfaceStyle.autoIdle
            onToggled: (value) => SurfaceStyle.set("autoIdle", value)
        }
    }

    KitNote {
        objectName: "surfacePaused"
        readonly property bool motionStopped: PowerGate.motionPaused && GradientStyle.enabled && GradientStyle.motion !== "none"
        readonly property bool trackingStopped: PowerGate.samplingPaused && BackdropSampler.wanted
        readonly property var reasons: [
            PowerGate.batteryPause ? UiState.tr("экономия энергии", "power saving") : "",
            PowerGate.idlePause ? UiState.tr("простой", "idle") : "",
            PowerGate.motionOffPause && motionStopped ? UiState.tr("уменьшение движения", "reduce motion") : ""
        ].filter(r => r.length > 0)
        visible: motionStopped || trackingStopped
        text: UiState.tr("Сейчас приостановлено: ", "Paused now: ") + reasons.join(", ") + "."
    }

    KitRow {
        title: UiState.tr("Цвет текста", "Text color")
        hint: UiState.tr("Работает, только когда хотя бы одна поверхность прозрачна. «Авто» следует за фоном, если включена мимикрия. Меняет текст везде, в том числе на непрозрачных карточках.", "Works only while at least one surface is transparent. Auto follows the background when mimicry is on. Changes text everywhere, including on opaque cards.")

        Repeater {
            model: SurfaceStyle.textModes

            delegate: KitChip {
                id: chip

                required property string modelData

                objectName: "surfaceText_" + chip.modelData
                label: UiState.tr(surfaces.modeLabels[chip.modelData][0], surfaces.modeLabels[chip.modelData][1])
                picked: SurfaceStyle.textMode === chip.modelData
                onClicked: SurfaceStyle.set("textMode", chip.modelData)
            }
        }
    }

    KitRow {
        title: UiState.tr("Сбросить прозрачность и цвет текста", "Reset transparency and text color")

        KitButton {
            objectName: "surfaceReset"
            label: UiState.tr("Сбросить", "Reset")
            onClicked: SurfaceStyle.reset()
        }
    }
}
