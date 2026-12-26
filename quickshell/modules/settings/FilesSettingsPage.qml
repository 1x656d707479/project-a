import QtQuick
import QtQuick.Layouts
import "../"
import "../files"

Flickable {
    id: page

    ScrollBoost {}
    interactive: false

    property string section: "behavior"
    property real edge: 20
    property real pad: 18
    property bool showHeader: true
    property string customMime: ""

    readonly property var densityLabels: ({
        compact: { ru: "Компактно", en: "Compact" },
        normal: { ru: "Обычно", en: "Normal" },
        comfortable: { ru: "Просторно", en: "Comfortable" }
    })
    readonly property var modeLabels: ({
        list: { ru: "Список", en: "List" },
        details: { ru: "Подробный список", en: "Detailed list" },
        compact: { ru: "Компактный список", en: "Compact list" },
        grid: { ru: "Плитки", en: "Tiles" }
    })

    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + pad * 2
    boundsBehavior: Flickable.StopAtBounds

    function pickLabel(map, key) {
        const item = map[key]
        return item ? UiState.tr(item.ru, item.en) : key
    }

    component Card: Rectangle {
        id: card

        property string title: ""
        property string hint: ""
        default property alias content: cardColumn.data

        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + 24
        radius: Theme.radius(13)
        color: Theme.surfaceRow

        ColumnLayout {
            id: cardColumn

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 9

            RowLayout {
                visible: card.title.length > 0
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: card.title
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Theme.boldWeight
                }

                Text {
                    visible: card.hint.length > 0
                    Layout.fillWidth: true
                    text: card.hint
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }

                Item { Layout.fillWidth: card.hint.length === 0 }
            }
        }
    }

    component Note: Text {
        Layout.fillWidth: true
        color: Theme.dim
        font.family: Theme.fontFamily
        font.pixelSize: 11
        wrapMode: Text.WordWrap
    }

    component Btn: Rectangle {
        id: btn

        property string label: ""
        property bool primary: false
        property bool danger: false
        property bool active: true

        signal clicked()

        implicitHeight: 32
        implicitWidth: btnLabel.implicitWidth + 26
        radius: Theme.radius(10)
        opacity: active ? 1 : 0.45
        color: btn.danger
            ? (btnMouse.containsMouse ? Theme.surfaceDangerHover : Theme.surfaceDanger)
            : (btn.primary
                ? (btnMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent)
                : (btnMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised))

        Text {
            id: btnLabel

            anchors.centerIn: parent
            text: btn.label
            color: btn.danger ? Theme.danger : (btn.primary ? Theme.bg : Theme.fg)
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }

        MouseArea {
            id: btnMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btn.active ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (btn.active)
                    btn.clicked()
            }
        }
    }

    component Chip: Rectangle {
        id: chip

        property string label: ""
        property bool picked: false
        property color swatch: "transparent"
        property bool showSwatch: false

        signal clicked()

        height: 30
        width: chipRow.implicitWidth + 24
        radius: Theme.radius(9)
        color: picked ? Theme.accent : (chipMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

        Row {
            id: chipRow

            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                visible: chip.showSwatch
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                radius: width / 2
                color: chip.swatch
                border.width: 1
                border.color: chip.picked ? Theme.bg : Theme.popupBorder
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.label
                color: chip.picked ? Theme.bg : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: (chip.picked) ? Theme.boldWeight : Font.Normal
            }
        }

        MouseArea {
            id: chipMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    component SwitchRow: RowLayout {
        id: switchRow

        property string label: ""
        property string hint: ""
        property bool checked: false

        signal toggled(bool value)

        Layout.fillWidth: true
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                text: switchRow.label
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Text {
                visible: switchRow.hint.length > 0
                Layout.fillWidth: true
                text: switchRow.hint
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 22
            radius: height / 2
            color: switchRow.checked ? Theme.accent : Theme.surfaceStrong

            Rectangle {
                width: 16
                height: 16
                radius: width / 2
                y: 3
                x: switchRow.checked ? parent.width - width - 3 : 3
                color: switchRow.checked ? Theme.bg : Theme.fg
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: switchRow.toggled(!switchRow.checked)
            }
        }
    }

    component Stepper: RowLayout {
        id: stepper

        property string label: ""
        property int value: 0
        property int from: 0
        property int to: 100
        property int step: 1
        property string suffix: ""

        signal changed(int value)

        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: stepper.label
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Btn {
            label: "−"
            active: stepper.value > stepper.from
            onClicked: stepper.changed(Math.max(stepper.from, stepper.value - stepper.step))
        }

        Text {
            Layout.preferredWidth: 64
            horizontalAlignment: Text.AlignHCenter
            text: stepper.value + stepper.suffix
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }

        Btn {
            label: "+"
            active: stepper.value < stepper.to
            onClicked: stepper.changed(Math.min(stepper.to, stepper.value + stepper.step))
        }
    }

    component ChoiceRow: ColumnLayout {
        id: choiceRow

        property string label: ""
        property var tokens: []
        property var labels: ({})
        property string current: ""
        property bool swatches: true

        signal picked(string token)

        Layout.fillWidth: true
        spacing: 6

        Text {
            text: choiceRow.label
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: choiceRow.tokens

                delegate: Chip {
                    id: option

                    required property string modelData

                    label: page.pickLabel(choiceRow.labels, modelData)
                    picked: choiceRow.current === modelData
                    showSwatch: choiceRow.swatches
                    swatch: FilesStyle.token(modelData)
                    onClicked: choiceRow.picked(modelData)
                }
            }
        }
    }

    ColumnLayout {
        id: column

        x: page.edge
        y: page.pad
        width: page.width - page.edge * 2
        spacing: 14

        Text {
            visible: page.showHeader
            text: UiState.tr("Файловый менеджер", "File Manager")
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 20
            font.weight: Theme.boldWeight
        }

        Card {
            visible: page.section === "behavior"
            title: UiState.tr("Приложения по умолчанию", "Default applications")
            hint: UiState.tr("переехали на отдельную страницу", "moved to a page of their own")

            Note {
                text: UiState.tr("Выбор приложений для открытия файлов и ссылок, файловый менеджер по умолчанию и выбор файлов в приложениях теперь на странице «Приложения по умолчанию».",
                                 "The choice of applications that open files and links, the default file manager and choosing files in applications are now on the page Default Applications.")
            }

            Btn {
                primary: true
                label: UiState.tr("Открыть «Приложения по умолчанию»", "Open Default Applications")
                onClicked: UiState.requestedSettingsPage = "defaults"
            }
        }

        Card {
            visible: page.section === "behavior"
            title: UiState.tr("Поведение", "Behavior")

            ChoiceRow {
                label: UiState.tr("Режим просмотра", "View mode")
                tokens: FilesState.viewModes
                labels: page.modeLabels
                current: FilesState.viewMode
                swatches: false
                onPicked: (token) => FilesState.viewMode = token
            }

            Stepper {
                label: UiState.tr("Размер плиток", "Tile size")
                value: FilesState.gridSize
                from: 72
                to: 200
                step: 16
                suffix: " px"
                onChanged: (v) => FilesState.gridSize = v
            }

            SwitchRow {
                label: UiState.tr("Показывать скрытые файлы", "Show hidden files")
                checked: FilesState.showHidden
                onToggled: (v) => FilesState.showHidden = v
            }

            SwitchRow {
                label: UiState.tr("Папки сначала", "Folders first")
                checked: FilesState.dirsFirst
                onToggled: (v) => FilesState.dirsFirst = v
            }

            SwitchRow {
                label: UiState.tr("Миниатюры изображений в плитках", "Image thumbnails in tiles")
                hint: UiState.tr("Выключите, если папки с большими картинками открываются медленно.", "Turn off if folders with large pictures open slowly.")
                checked: FilesState.thumbnails
                onToggled: (v) => FilesState.thumbnails = v
            }

            SwitchRow {
                label: UiState.tr("Открывать архивы внутри менеджера", "Open archives inside the manager")
                hint: UiState.tr("Двойной щелчок по архиву показывает его содержимое без распаковки. Выключите, чтобы открывать архивы внешним приложением.", "A double click shows the archive contents without extracting. Turn off to open archives with an external application.")
                checked: FilesState.openArchives
                onToggled: (v) => FilesState.openArchives = v
            }

            SwitchRow {
                label: UiState.tr("Панель предпросмотра", "Preview panel")
                hint: UiState.tr("Показывает изображения и кадр видео. Включается в меню «Вид».", "Shows images and a video frame. Turn it on in the View menu.")
                checked: FilesState.previewOpen
                onToggled: (v) => FilesState.previewOpen = v
            }

            SwitchRow {
                label: UiState.tr("Автоскрытие боковой панели", "Auto-hide the sidebar")
                hint: UiState.tr("Панель выезжает при наведении на левый край и во время перетаскивания. Ctrl+B держит её открытой.", "The sidebar slides out when you hover the left edge and while dragging. Ctrl+B keeps it open.")
                checked: FilesState.sidebarAuto
                onToggled: (v) => FilesState.sidebarAuto = v
            }

            SwitchRow {
                label: UiState.tr("Запоминать историю мест", "Remember visited places")
                checked: FilesState.keepHistory
                onToggled: (v) => FilesState.keepHistory = v
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Btn {
                    label: UiState.tr("Очистить историю", "Clear history") + " (" + FilesState.history.length + ")"
                    active: FilesState.history.length > 0
                    onClicked: FilesState.clearHistory()
                }

                Item { Layout.fillWidth: true }
            }
        }

        Card {
            visible: page.section === "behavior"
            title: UiState.tr("Вид списков", "List look")
            hint: UiState.tr("цвета берутся из общей темы Project A", "colors come from the common Project A theme")

            ChoiceRow {
                label: UiState.tr("Плотность списков", "List density")
                tokens: FilesState.densityModes
                labels: page.densityLabels
                current: FilesState.styleDensity
                swatches: false
                onPicked: (token) => FilesState.styleDensity = token
            }

            Stepper {
                label: UiState.tr("Скругление (доля общего скругления)", "Corner radius (share of global rounding)")
                value: FilesState.styleRadius
                from: 4
                to: 16
                step: 1
                suffix: " px"
                onChanged: (v) => FilesState.styleRadius = v
            }

            RowLayout {
                Layout.fillWidth: true

                Btn {
                    label: UiState.tr("Сбросить вид", "Reset look")
                    onClicked: FilesState.resetStyle()
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
