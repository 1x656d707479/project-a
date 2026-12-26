import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    property string sub: ""
    property string tab: "wall"
    readonly property var tabList: [
        { id: "wall", ru: "Обои", en: "Wallpaper" },
        { id: "colors", ru: "Тема и цвета", en: "Theme and colors" },
        { id: "shape", ru: "Форма", en: "Shape" },
        { id: "fonts", ru: "Шрифты и значки", en: "Fonts and icons" },
        { id: "mine", ru: "Мои темы", en: "My themes" }
    ]
    property string editKey: ""
    stickyHeight: pinned.visible ? pinned.height : 0
    readonly property var subNames: ({
        "wallpaper": UiState.tr("Обои", "Wallpaper")
    })
    readonly property string currentAccent: AppearanceDraft.value("accent").toLowerCase()
    readonly property bool accentIsChoice: AppearanceDraft.accentChoices.some(c => c.hex === currentAccent)

    function settle() {
        Qt.callLater(() => page.forceActiveFocus())
    }

    function holds(item, target) {
        const kids = item.children || []
        for (let i = 0; i < kids.length; ++i) {
            const kid = kids[i]
            if ((kid.title !== undefined || kid.label !== undefined) && page.matchesTarget(kid, target))
                return true
            if (page.holds(kid, target))
                return true
        }
        return false
    }

    function pickTabFor(target) {
        if (!target)
            return
        const hosts = { wall: tabWall, colors: tabColors, shape: tabShape, fonts: tabFonts, mine: tabMine }
        for (const id in hosts) {
            if (page.holds(hosts[id], target)) {
                page.sub = ""
                page.tab = id
                return
            }
        }
    }

    function open(name) {
        sub = name
        page.contentY = 0
        page.settle()
    }

    function goBack() {
        sub = ""
        page.contentY = 0
        page.settle()
    }

    function paletteDebug() {
        const a = PaletteManager.analysis
        const p = PaletteManager.palette
        if (!a || !p)
            return UiState.tr("Анализ ещё не делался.", "No analysis yet.")
        const f = (v, n) => v === undefined || v === null ? "—" : Number(v).toFixed(n)
        const dom = a.dominant
        const lines = [
            UiState.tr("Основа: ", "Base: ") + p.scheme + " (" + a.basis + "), L " + f(a.medianL, 2),
            UiState.tr("Фон обоев (преобладающий цвет): ", "Wallpaper background (dominant color): ") + (dom ? "L " + f(dom.l, 2) + " C " + f(dom.c, 3) + " h " + f(dom.h, 0) + " · " + f(dom.share * 100, 0) + "%" : "—"),
            UiState.tr("Главный оттенок акцента: ", "Main accent hue: ") + (a.primary ? "h " + f(a.primary.h, 0) + " C " + f(a.primary.c, 3) : "—"),
            UiState.tr("Второй оттенок: ", "Second hue: ") + (a.secondary ? "h " + f(a.secondary.h, 0) + " C " + f(a.secondary.c, 3) : "—"),
            UiState.tr("Итог: фон ", "Result: background ") + p.background + ", " + UiState.tr("акцент ", "accent ") + p.accent + ", " + UiState.tr("второй акцент ", "second accent ") + p.accentSecondary,
            UiState.tr("Пикселей в выборке: ", "Sampled pixels: ") + a.count
        ]
        return lines.join("\n")
    }

    function edit(key) {
        editKey = key
        colorDialog.title = UiState.tr("Цвет: ", "Color: ") + colorsList.nameOf(key)
        colorDialog.begin(AppearanceDraft.value(key))
    }

    function editGradient(index) {
        editKey = "gradient:" + index
        colorDialog.title = UiState.tr("Цвет градиента ", "Gradient color ") + (index + 1)
        colorDialog.begin(String(GradientStyle.stopColor(index, Theme.panelBg)))
    }

    title: sub === "" ? UiState.tr("Оформление", "Appearance") : subNames[sub]
    subtitle: sub === "" ? UiState.tr("Обои, акцентный цвет, цвета интерфейса, форма и шрифты.", "Wallpaper, the accent color, interface colors, shape and fonts.") : ""
    crumbs: sub === "" ? [] : [UiState.tr("Оформление", "Appearance")]
    canGoBack: sub !== ""

    onBackRequested: page.goBack()
    onCrumbActivated: (index) => {
        sub = ""
        page.contentY = 0
        page.settle()
    }

    Component.onDestruction: AppearanceDraft.discard()

    Connections {
        target: UiState

        function onSettingsRevealSerialChanged() {
            page.pickTabFor(UiState.settingsRevealTarget)
        }
    }

    ColumnLayout {
        visible: page.sub === ""
        Layout.fillWidth: true
        spacing: 12

        Item {
            id: previewSpace

            Layout.fillWidth: true
            Layout.preferredHeight: pinned.height - 12
        }

        RowLayout {
            objectName: "appearanceTabs"
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            spacing: 4

            Repeater {
                model: page.tabList

                delegate: KitTab {
                    required property var modelData

                    objectName: "appearanceTabButton_" + modelData.id
                    label: UiState.tr(modelData.ru, modelData.en)
                    picked: page.tab === modelData.id
                    onClicked: page.tab = modelData.id
                }
            }
        }

        ColumnLayout {
            id: tabWall

            objectName: "appearanceTab_wall"
            visible: page.tab === "wall"
            Layout.fillWidth: true
            spacing: 12

            KitSection {
                title: UiState.tr("Обои", "Wallpaper")

                KitRow {
                    objectName: "appearanceWallpaper"
                    title: UiState.tr("Обои рабочего стола", "Desktop wallpaper")
                    hint: (WallpaperManager.source.length > 0 ? WallpaperManager.name : UiState.tr("Не выбраны", "Not chosen"))
                        + (WallpaperManager.slideshowEnabled ? UiState.tr(" · слайд-шоу включено", " · slideshow on") : "")
                    interactive: true
                    chevron: true
                    onActivated: page.open("wallpaper")
                }
            }

            WallpaperHow {
                objectName: "wallpaperHow"
            }

            KitSection {
                title: UiState.tr("Цвета по обоям", "Colors from the wallpaper")

                KitRow {
                    objectName: "wallpaperAdaptiveRow"
                    title: UiState.tr("Подбирать цвета по обоям", "Match the colors to the wallpaper")
                    hint: WallpaperManager.source.length === 0
                        ? UiState.tr("Сначала выберите обои.", "Choose a wallpaper first.")
                        : UiState.tr("Фон, акцент и подсветки считаются из обоев. Действует после «Применить».", "The background, the accent and the highlights are taken from the wallpaper. Takes effect after Apply.")
                    active: WallpaperManager.source.length > 0

                    KitSwitch {
                        objectName: "wallpaperAdaptive"
                        checked: AppearanceDraft.adaptiveWanted
                        onToggled: (value) => value ? AppearanceDraft.useWallpaper() : AppearanceDraft.stopWallpaper()
                    }
                }

                KitNote {
                    objectName: "wallpaperAdaptiveOff"
                    visible: !WallpaperManager.adaptiveEnabled
                    text: UiState.tr("Подбор сейчас выключен, поэтому кнопки ниже не активны. Включите переключатель и нажмите «Применить».", "Matching is off, so the buttons below are not active. Turn the switch on and press Apply.")
                }

                KitRow {
                    title: UiState.tr("Когда пересчитывать", "When to recalculate")
                    active: WallpaperManager.adaptiveEnabled

                    RowLayout {
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "auto", ru: "Авто", en: "Auto" },
                                { id: "change", ru: "При смене обоев", en: "On change" },
                                { id: "dynamic", ru: "Постоянно", en: "Always" }
                            ]

                            delegate: KitChip {
                                required property var modelData

                                objectName: "mode_" + modelData.id
                                label: UiState.tr(modelData.ru, modelData.en)
                                picked: WallpaperManager.paletteMode === modelData.id
                                onClicked: WallpaperManager.setPaletteMode(modelData.id)
                            }
                        }
                    }
                }

                KitRow {
                    objectName: "wallpaperInterval"
                    visible: WallpaperManager.dynamicActive
                    title: UiState.tr("Как часто брать кадр", "How often to take a frame")
                    hint: UiState.tr("Для видео и интерактивных обоев цвета пересчитываются по кадру, а не по всему потоку. Анализов за сессию: ", "For video and interactive wallpapers the colors are recalculated from a frame, not from the whole stream. Analyses this session: ") + WallpaperManager.analysisCount
                    active: WallpaperManager.adaptiveEnabled

                    RowLayout {
                        spacing: 6

                        Repeater {
                            model: WallpaperManager.intervalOptions

                            delegate: KitChip {
                                required property int modelData

                                objectName: "interval_" + modelData
                                label: modelData + UiState.tr(" с", " s")
                                picked: WallpaperManager.dynamicIntervalSec === modelData
                                onClicked: WallpaperManager.setDynamicInterval(modelData)
                            }
                        }
                    }
                }

                KitRow {
                    title: UiState.tr("Пересчитать сейчас", "Recalculate now")
                    interactive: true
                    active: WallpaperManager.adaptiveEnabled && WallpaperManager.source.length > 0
                    onActivated: WallpaperManager.reanalyze()
                }
            }

            KitSection {
                title: UiState.tr("Отладка подбора", "Matching debug")
                foldable: true
                open: false

                KitNote {
                    objectName: "paletteDebug"
                    text: page.paletteDebug()
                }

                KitNote {
                    visible: WallpaperManager.paletteError.length > 0
                    text: WallpaperManager.paletteError
                    color: Theme.danger
                }
            }
        }

        ColumnLayout {
            id: tabColors

            objectName: "appearanceTab_colors"
            visible: page.tab === "colors"
            Layout.fillWidth: true
            spacing: 12

            KitButton {
                objectName: "colorsDefaults"
                label: UiState.tr("Стандартные цвета", "Default colors")
                onClicked: AppearanceDraft.loadColors(Theme.builtInThemes.midnight.colors)
            }

            KitSection {
                title: UiState.tr("Основа интерфейса", "Interface base")

                KitRow {
                    title: UiState.tr("Светлая или тёмная", "Light or dark")
                    hint: AppearanceDraft.adaptiveWanted
                        ? UiState.tr("Цвета подбираются по обоям; выбор действует сразу.", "Colors follow the wallpaper; the choice applies at once.")
                        : UiState.tr("Пересчитывает цвета интерфейса и показывает их в предпросмотре; действует после «Применить».", "Recalculates the interface colors and shows them in the preview; takes effect after Apply.")

                    RowLayout {
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "auto", ru: "Авто", en: "Auto" },
                                { id: "dark", ru: "Тёмная", en: "Dark" },
                                { id: "light", ru: "Светлая", en: "Light" }
                            ]

                            delegate: KitChip {
                                required property var modelData

                                objectName: "base_" + modelData.id
                                visible: modelData.id !== "auto" || AppearanceDraft.adaptiveWanted
                                label: UiState.tr(modelData.ru, modelData.en)
                                picked: AppearanceDraft.adaptiveWanted ? WallpaperManager.paletteScheme === modelData.id : AppearanceDraft.baseOf() === modelData.id
                                onClicked: AppearanceDraft.setBase(modelData.id)
                            }
                        }
                    }
                }
            }

            KitSection {
                title: UiState.tr("Акцентный цвет", "Accent color")

                KitNote {
                    text: AppearanceDraft.adaptiveWanted
                        ? UiState.tr("Сейчас цвета подбираются по обоям. Выбор цвета ниже отключит автоподбор.", "The colors now follow the wallpaper. Picking a color below turns that off.")
                        : UiState.tr("Выбранный цвет фиксирован и не меняется вместе с обоями.", "The chosen color is fixed and does not change with the wallpaper.")
                }

                KitRow {
                    objectName: "accentAdaptiveRow"
                    title: UiState.tr("Подбирать цвета по обоям", "Match the colors to the wallpaper")
                    active: WallpaperManager.source.length > 0

                    KitSwitch {
                        objectName: "accentAdaptive"
                        checked: AppearanceDraft.adaptiveWanted
                        onToggled: (value) => value ? AppearanceDraft.useWallpaper() : AppearanceDraft.stopWallpaper()
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        objectName: "accentWallpaper"
                        width: 64
                        height: 64
                        radius: Theme.radius(12)
                        color: AppearanceDraft.adaptiveMap().accent !== undefined ? AppearanceDraft.adaptiveMap().accent : Theme.surfaceRaised
                        border.width: activeFocus || AppearanceDraft.adaptiveWanted ? 3 : 1
                        border.color: activeFocus || AppearanceDraft.adaptiveWanted ? Theme.fg : Theme.popupBorder
                        activeFocusOnTab: true

                        Keys.onReturnPressed: AppearanceDraft.useWallpaper()
                        Keys.onEnterPressed: AppearanceDraft.useWallpaper()
                        Keys.onSpacePressed: AppearanceDraft.useWallpaper()

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 0

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "󰋩"
                                color: Theme.bg
                                font.family: Theme.fontFamily
                                font.pixelSize: 20
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: UiState.tr("Из обоев", "Wallpaper")
                                color: Theme.bg
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Theme.boldWeight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                parent.forceActiveFocus()
                                AppearanceDraft.useWallpaper()
                            }
                        }
                    }

                    Repeater {
                        model: AppearanceDraft.accentChoices

                        delegate: Rectangle {
                            id: swatch

                            required property var modelData
                            required property int index
                            readonly property bool picked: !AppearanceDraft.adaptiveWanted && page.currentAccent === modelData.hex

                            objectName: "accent_" + modelData.id
                            width: 64
                            height: 64
                            radius: Theme.radius(12)
                            color: modelData.hex
                            border.width: activeFocus || picked ? 3 : 1
                            border.color: activeFocus || picked ? Theme.fg : Theme.popupBorder
                            activeFocusOnTab: true

                            Keys.onReturnPressed: AppearanceDraft.setAccent(modelData.hex)
                            Keys.onEnterPressed: AppearanceDraft.setAccent(modelData.hex)
                            Keys.onSpacePressed: AppearanceDraft.setAccent(modelData.hex)

                            Text {
                                visible: swatch.picked
                                anchors.centerIn: parent
                                text: "󰄬"
                                color: Theme.bg
                                font.family: Theme.fontFamily
                                font.pixelSize: 22
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    swatch.forceActiveFocus()
                                    AppearanceDraft.setAccent(swatch.modelData.hex)
                                }
                            }
                        }
                    }

                    Rectangle {
                        objectName: "accentCustom"
                        width: 64
                        height: 64
                        radius: Theme.radius(12)
                        color: Theme.surfaceRow
                        border.width: activeFocus || (!AppearanceDraft.adaptiveWanted && !page.accentIsChoice) ? 3 : 1
                        border.color: activeFocus || (!AppearanceDraft.adaptiveWanted && !page.accentIsChoice) ? Theme.accent : Theme.popupBorder
                        activeFocusOnTab: true

                        Keys.onReturnPressed: page.edit("accent")
                        Keys.onEnterPressed: page.edit("accent")
                        Keys.onSpacePressed: page.edit("accent")

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 0

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "󰏘"
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 20
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: UiState.tr("Свой…", "Custom…")
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Theme.boldWeight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                parent.forceActiveFocus()
                                page.edit("accent")
                            }
                        }
                    }
                }
            }

            AppearanceColors {
                id: colorsList

                onEditRequested: (key) => page.edit(key)
            }

            AppearanceSurfaces {
            }

            AppearanceGradient {
                id: gradientList

                onColorRequested: (index) => page.editGradient(index)
            }
        }

        ColumnLayout {
            id: tabShape

            objectName: "appearanceTab_shape"
            visible: page.tab === "shape"
            Layout.fillWidth: true
            spacing: 12

            KitSection {
                title: UiState.tr("Форма", "Shape")

                KitRow {
                    title: UiState.tr("Рамка вокруг экрана", "Frame around the screen")

                    KitSwitch {
                        objectName: "shapeFrame"
                        checked: Theme.screenBorderEnabled
                        onToggled: (value) => Theme.setScreenBorderEnabled(value)
                    }
                }

                KitRow {
                    title: UiState.tr("Магнитные углы", "Magnetic corners")
                    hint: UiState.tr("Рамка прилипает к окнам и скругляет углы у их краёв. Выключите, чтобы рамка оставалась ровной.", "The frame sticks to windows and rounds the corners at their edges. Turn off to keep the frame plain.")
                    active: Theme.screenBorderEnabled

                    KitSwitch {
                        objectName: "shapeMagnetic"
                        checked: Theme.magneticCorners
                        onToggled: (value) => Theme.setMagneticCorners(value)
                    }
                }

                KitRow {
                    title: UiState.tr("Скругление углов", "Corner rounding")

                    KitSliderBar {
                        objectName: "shapeCorners"
                        Layout.preferredWidth: 260
                        from: 0
                        to: 100
                        step: 5
                        suffix: "%"
                        value: Math.round(Theme.cornerScale * 100)
                        onMoved: (value) => Theme.setCornerPercent(value)
                    }
                }
            }
        }

        ColumnLayout {
            id: tabFonts

            objectName: "appearanceTab_fonts"
            visible: page.tab === "fonts"
            Layout.fillWidth: true
            spacing: 12

            KitSection {
                title: UiState.tr("Значки", "Icons")

                Component.onCompleted: IconResolver.loadThemes()

                KitRow {
                    title: UiState.tr("Тема значков", "Icon theme")
                    hint: UiState.tr("Авто: сначала тема Qt, затем GTK (", "Auto: the Qt theme first, then GTK (") + (IconResolver.gtkTheme.length > 0 ? IconResolver.gtkTheme : "—") + ")"

                    KitDropdown {
                        objectName: "shapeIcons"
                        Layout.preferredWidth: 220
                        Layout.preferredHeight: 34
                        options: [UiState.tr("Авто", "Auto")].concat(IconResolver.themes)
                        value: IconResolver.theme.length > 0 ? IconResolver.theme : UiState.tr("Авто", "Auto")
                        onPicked: (name) => IconResolver.setTheme(name === UiState.tr("Авто", "Auto") ? "" : name)
                    }
                }
            }

            FontsCard {}

            SystemThemeCard {}

            ScrollSpeedCard {}
        }

        ColumnLayout {
            id: tabMine

            objectName: "appearanceTab_mine"
            visible: page.tab === "mine"
            Layout.fillWidth: true
            spacing: 12

            AppearanceThemes {
                id: themesView

                host: page
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: applyBar.visible ? applyBar.height : 0
        }
    }

    AppearanceSlideshow {
        visible: page.sub === "wallpaper"
    }

    WallpaperPage {
        id: wallpaperPage

        visible: page.sub === "wallpaper"
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? contentHeight : 0
        section: "wallpaper"
        showHeader: false
        edge: 0
        pad: 0
        interactive: false
    }

    AppearancePreview {
        id: pinned

        parent: page
        visible: page.sub === ""
        x: 0
        y: Math.max(0, page.pad + previewSpace.parent.y + previewSpace.y - page.contentY)
        width: page.width
        height: implicitHeight
        onEditRequested: (key) => page.edit(key)
    }

    AppearanceApplyBar {
        id: applyBar

        parent: page
        visible: page.sub === "" && AppearanceDraft.dirty
        x: 0
        y: page.height - height
        width: page.width
        height: implicitHeight
        onSaveAsRequested: themesView.askSave()
    }

    KitColorDialog {
        id: colorDialog

        objectName: "appearanceColorDialog"
        parent: page.parent ? page.parent : page
        anchors.fill: parent
        z: 100
        backdrop: page
        onPicked: (hex) => {
            if (page.editKey.indexOf("gradient:") === 0)
                GradientStyle.pickColor(Number(page.editKey.substring(9)), hex.length > 7 ? "#" + hex.substring(hex.length - 6) : hex)
            else if (page.editKey === "accent")
                AppearanceDraft.setAccent(hex)
            else
                AppearanceDraft.set(page.editKey, hex)
        }
    }
}
