import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../"
import "../kit"

Flickable {
    id: page

    ScrollBoost {}
    interactive: false

    property string section: "wallpaper"
    property real edge: 20
    property real pad: 18
    property bool showHeader: true
    readonly property var manager: WallpaperManager
    readonly property var library: WallpaperLibrary
    readonly property var currentPalette: PaletteManager.palette
    property string typeFilter: "all"
    readonly property var typeGroups: ({
        image: ["static"],
        video: ["animated", "video"],
        interactive: ["interactive"]
    })
    readonly property var shownEntries: typeFilter === "all" ? library.entries : library.entries.filter(e => typeGroups[typeFilter].indexOf(e.type) >= 0)

    function groupCount(group) {
        return group === "all" ? library.entries.length : library.entries.filter(e => typeGroups[group].indexOf(e.type) >= 0).length
    }

    function formatOf(entry) {
        const dot = String(entry.path).lastIndexOf(".")
        return entry.type === "interactive" || dot < 0 ? WallpaperTypes.label(entry.type, "en").split(" ")[0].toUpperCase() : String(entry.path).substring(dot + 1).toUpperCase()
    }

    function paletteState() {
        if (!manager.adaptiveEnabled)
            return UiState.tr("Выключена", "Off")
        if (manager.analyzing)
            return UiState.tr("Анализ…", "Analyzing…")
        if (manager.paletteError.length > 0)
            return UiState.tr("Ошибка, используется прошлая палитра", "Error, keeping last palette")
        if (PaletteManager.hasPalette)
            return UiState.tr("Активна", "Active")
        return UiState.tr("Ожидает анализа", "Waiting for analysis")
    }

    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + pad * 2
    boundsBehavior: Flickable.StopAtBounds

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

    component Btn: Rectangle {
        id: btn

        property string label: ""
        property bool primary: false
        property bool busy: false

        signal clicked()

        implicitHeight: 34
        implicitWidth: btnLabel.implicitWidth + 28
        radius: Theme.radius(10)
        opacity: busy ? 0.6 : 1
        color: btn.primary
            ? (btnMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent)
            : (btnMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised)

        Text {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.label
            color: btn.primary ? Theme.bg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Theme.boldWeight
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !btn.busy
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component Segmented: Row {
        id: seg

        property var options: []
        property var current

        signal picked(var value)

        spacing: 4

        Repeater {
            model: seg.options

            delegate: Rectangle {
                id: opt

                required property var modelData

                readonly property bool selected: seg.current === modelData.value

                width: optLabel.implicitWidth + 24
                height: 30
                radius: Theme.radius(9)
                color: selected ? Theme.surfaceSelected : (optMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                border.width: selected ? 1 : 0
                border.color: Theme.accent

                Text {
                    id: optLabel
                    anchors.centerIn: parent
                    text: opt.modelData.label
                    color: opt.selected ? Theme.fg : Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: (opt.selected) ? Theme.boldWeight : Font.Normal
                }

                MouseArea {
                    id: optMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: seg.picked(opt.modelData.value)
                }
            }
        }
    }

    component SwitchRow: RowLayout {
        id: sw

        property string label: ""
        property string description: ""
        property bool on: false

        signal toggled(bool value)

        Layout.fillWidth: true
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: sw.label
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                elide: Text.ElideRight
            }

            Text {
                visible: sw.description.length > 0
                Layout.fillWidth: true
                text: sw.description
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }

        Rectangle {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 24
            radius: 12
            color: sw.on ? Theme.accent : Theme.surfaceRaised

            Rectangle {
                width: 18
                height: 18
                radius: 9
                y: 3
                x: sw.on ? 23 : 3
                color: sw.on ? Theme.bg : Theme.fg

                Behavior on x {
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sw.toggled(!sw.on)
            }
        }
    }

    component OptionRow: RowLayout {
        id: optionRow

        property string label: ""
        default property alias content: slot.data

        Layout.fillWidth: true
        spacing: 12

        Text {
            Layout.preferredWidth: 190
            text: optionRow.label
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 13
            elide: Text.ElideRight
        }

        RowLayout {
            id: slot
            Layout.fillWidth: true
            spacing: 4
        }
    }

    component InfoRow: RowLayout {
        id: info

        property string label: ""
        property string value: ""

        Layout.fillWidth: true
        spacing: 12

        Text {
            Layout.preferredWidth: 150
            text: info.label
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            text: info.value
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            elide: Text.ElideMiddle
        }
    }

    component Notice: Rectangle {
        id: notice

        property string text: ""
        property bool danger: true

        signal dismissed()

        Layout.fillWidth: true
        implicitHeight: noticeText.implicitHeight + 20
        radius: Theme.radius(10)
        color: danger ? Theme.surfaceDanger : Theme.surfaceSelected

        Text {
            id: noticeText
            anchors.left: parent.left
            anchors.right: closeMark.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            text: notice.text
            color: notice.danger ? Theme.danger : Theme.accent
            font.family: Theme.fontFamily
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Text {
            id: closeMark
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: 12
            text: "×"
            color: notice.danger ? Theme.danger : Theme.accent
            font.family: Theme.fontFamily
            font.pixelSize: 16

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: notice.dismissed()
            }
        }
    }

    ColumnLayout {
        id: column

        x: page.edge
        y: page.pad
        width: page.width - page.edge * 2
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: page.showHeader

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: Theme.radius(12)
                color: Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: "󰋩"
                    color: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                }
            }

            Text {
                Layout.fillWidth: true
                text: UiState.tr("Обои", "Wallpaper")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 20
                font.weight: Theme.boldWeight
                elide: Text.ElideRight
            }
        }

        Card {
            visible: page.section === "wallpaper"
            title: UiState.tr("Текущие обои", "Current wallpaper")

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(160, Math.min(300, width * 9 / 16))
                radius: Theme.radius(12)
                color: Theme.surfaceInput

                Image {
                    id: previewImage
                    anchors.fill: parent
                    anchors.margins: 4
                    source: page.manager.previewSource
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    smooth: true
                    sourceSize.width: 1280
                    visible: status === Image.Ready
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: previewImage.status !== Image.Ready
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰋩"
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 36
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: page.manager.source.length === 0
                            ? UiState.tr("Обои не выбраны", "No wallpaper selected")
                            : UiState.tr("Предпросмотр недоступен", "Preview unavailable")
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }

            InfoRow {
                label: UiState.tr("Имя", "Name")
                value: page.manager.source.length > 0 ? page.manager.name : "—"
            }

            InfoRow {
                label: UiState.tr("Тип", "Type")
                value: page.manager.sourceType.length > 0 ? page.manager.typeLabel : "—"
            }

            InfoRow {
                label: UiState.tr("Источник", "Source")
                value: page.manager.source.length > 0 ? page.manager.source : "—"
            }

            InfoRow {
                label: UiState.tr("Бэкенд", "Backend")
                value: page.manager.backendId.length > 0
                    ? page.manager.backendId + (page.manager.backendTool.length > 0 ? " (" + page.manager.backendTool + ")" : "")
                    : "—"
            }

            InfoRow {
                label: UiState.tr("Адаптивная палитра", "Adaptive palette")
                value: page.paletteState()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Btn {
                    visible: page.manager.adaptiveEnabled && page.manager.source.length > 0
                    busy: page.manager.analyzing
                    label: UiState.tr("Пересчитать палитру", "Recalculate palette")
                    onClicked: page.manager.reanalyze()
                }

                Item { Layout.fillWidth: true }
            }

            Notice {
                visible: page.manager.lastError.length > 0
                text: page.manager.lastError
                onDismissed: page.manager.clearError()
            }

            Text {
                Layout.fillWidth: true
                visible: page.manager.diagnostic.length > 0
                text: page.manager.diagnostic
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            OptionRow {
                label: UiState.tr("Заполнение экрана", "Screen fill")

                Segmented {
                    current: page.manager.fillMode
                    options: [
                        { value: "fill", label: UiState.tr("Заполнить", "Fill") },
                        { value: "fit", label: UiState.tr("Вписать", "Fit") },
                        { value: "stretch", label: UiState.tr("Растянуть", "Stretch") },
                        { value: "center", label: UiState.tr("По центру", "Center") }
                    ]
                    onPicked: (value) => page.manager.setFillMode(value)
                }
            }

            Text {
                Layout.fillWidth: true
                text: UiState.tr("Как показывать обои, которые не совпадают с экраном по размеру или пропорциям. Свободное место при «Вписать» и «По центру» заливается цветом фона темы.",
                                 "How to show a wallpaper that does not match the screen size or proportions. Free space with Fit and Center is filled with the theme background color.")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            SwitchRow {
                label: UiState.tr("Восстанавливать обои при запуске", "Restore wallpaper on startup")
                on: page.manager.restoreOnStart
                onToggled: (value) => page.manager.setRestoreOnStart(value)
            }
        }

        Card {
            visible: page.section === "wallpaper"
            title: UiState.tr("Библиотека обоев", "Wallpaper library")
            hint: page.library.entries.length > 0 ? String(page.library.entries.length) : ""

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Btn {
                    primary: true
                    busy: page.manager.applying || page.library.busy
                    label: UiState.tr("Добавить обои", "Add wallpaper")
                    onClicked: page.manager.openPicker()
                }

                Text {
                    Layout.fillWidth: true
                    text: UiState.tr("Файлы копируются в хранилище Project A и не зависят от исходного расположения.",
                                     "Files are copied into the Project A storage and do not depend on the original location.")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }

            Flow {
                objectName: "wallpaperFilter"
                Layout.fillWidth: true
                visible: page.library.entries.length > 0
                spacing: 8

                Repeater {
                    model: [
                        { id: "all", ru: "Все", en: "All" },
                        { id: "image", ru: "Картинки", en: "Pictures" },
                        { id: "video", ru: "Анимированные и видео", en: "Animated and video" },
                        { id: "interactive", ru: "Интерактивные", en: "Interactive" }
                    ]

                    delegate: KitChip {
                        required property var modelData

                        objectName: "wallpaperFilter_" + modelData.id
                        label: UiState.tr(modelData.ru, modelData.en) + " · " + page.groupCount(modelData.id)
                        picked: page.typeFilter === modelData.id
                        onClicked: page.typeFilter = modelData.id
                    }
                }
            }

            Text {
                objectName: "wallpaperFilterEmpty"
                Layout.fillWidth: true
                visible: page.library.entries.length > 0 && page.shownEntries.length === 0
                horizontalAlignment: Text.AlignHCenter
                topPadding: 12
                bottomPadding: 12
                text: UiState.tr("В этой категории пока ничего нет.", "Nothing in this category yet.")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Text {
                Layout.fillWidth: true
                visible: page.library.ready && page.library.entries.length === 0
                horizontalAlignment: Text.AlignHCenter
                topPadding: 18
                bottomPadding: 18
                text: UiState.tr("Библиотека пуста. Добавьте первые обои.", "The library is empty. Add your first wallpaper.")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Item {
                id: gridHost

                readonly property int gap: 10
                readonly property int cols: Math.max(1, Math.floor((width + gap) / (176 + gap)))
                readonly property real cellW: (width - gap * (cols - 1)) / cols
                readonly property real thumbH: cellW * 10 / 16
                readonly property real cellH: thumbH + 46
                readonly property int rows: Math.ceil(page.shownEntries.length / cols)
                readonly property int shownRows: Math.min(rows, 3)

                Layout.fillWidth: true
                Layout.preferredHeight: shownRows * cellH + Math.max(0, shownRows - 1) * gap
                visible: page.shownEntries.length > 0

                GridView {
                    id: grid

                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: gridHost.width + gridHost.gap
                    clip: true
                    cellWidth: gridHost.cellW + gridHost.gap
                    cellHeight: gridHost.cellH + gridHost.gap
                    boundsBehavior: Flickable.StopAtBounds
                    model: page.shownEntries

                    delegate: Item {
                        id: tile

                        required property var modelData

                        readonly property bool current: page.manager.source === modelData.path
                        readonly property color cardColor: current ? Theme.surfaceSelected : (tileMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRow)
                        property bool confirming: false

                        width: gridHost.cellW
                        height: gridHost.cellH

                        Timer {
                            id: confirmReset
                            interval: 3000
                            onTriggered: tile.confirming = false
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius(12)
                            color: tile.cardColor
                            border.width: tile.current ? 2 : 1
                            border.color: tile.current ? Theme.accent : Theme.popupBorder
                        }

                        Item {
                            id: thumbBox

                            x: 6
                            y: 6
                            width: parent.width - 12
                            height: gridHost.thumbH - 6

                            Image {
                                id: thumbImage
                                anchors.fill: parent
                                source: tile.modelData.thumb.length > 0
                                    ? tile.modelData.thumb
                                    : (tile.modelData.type === "static" || tile.modelData.type === "animated" ? page.manager.fileUrl(tile.modelData.path) : "")
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                smooth: true
                                sourceSize.width: 420
                                visible: status === Image.Ready
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radius(8)
                                color: Theme.surfaceInput
                                visible: thumbImage.status !== Image.Ready

                                Text {
                                    anchors.centerIn: parent
                                    text: tile.modelData.type === "video" ? "󰕧" : "󰋩"
                                    color: Theme.dim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 24
                                }
                            }

                            Shape {
                                id: cornerCover

                                readonly property real r: Math.min(Theme.radius(8), width / 2, height / 2)

                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                visible: thumbImage.status === Image.Ready

                                ShapePath {
                                    fillColor: tile.cardColor
                                    strokeColor: "transparent"
                                    strokeWidth: -1
                                    fillRule: ShapePath.OddEvenFill

                                    startX: 0
                                    startY: 0
                                    PathLine { x: cornerCover.width; y: 0 }
                                    PathLine { x: cornerCover.width; y: cornerCover.height }
                                    PathLine { x: 0; y: cornerCover.height }
                                    PathLine { x: 0; y: 0 }

                                    PathMove { x: cornerCover.r; y: 0 }
                                    PathLine { x: cornerCover.width - cornerCover.r; y: 0 }
                                    PathArc {
                                        x: cornerCover.width; y: cornerCover.r
                                        radiusX: cornerCover.r; radiusY: cornerCover.r
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine { x: cornerCover.width; y: cornerCover.height - cornerCover.r }
                                    PathArc {
                                        x: cornerCover.width - cornerCover.r; y: cornerCover.height
                                        radiusX: cornerCover.r; radiusY: cornerCover.r
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine { x: cornerCover.r; y: cornerCover.height }
                                    PathArc {
                                        x: 0; y: cornerCover.height - cornerCover.r
                                        radiusX: cornerCover.r; radiusY: cornerCover.r
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine { x: 0; y: cornerCover.r }
                                    PathArc {
                                        x: cornerCover.r; y: 0
                                        radiusX: cornerCover.r; radiusY: cornerCover.r
                                        direction: PathArc.Clockwise
                                    }
                                }
                            }
                        }

                        Rectangle {
                            objectName: "wallpaperBadge"
                            x: thumbBox.x + 6
                            y: thumbBox.y + 6
                            height: 18
                            width: badgeText.implicitWidth + 12
                            radius: height / 2
                            color: Theme.surfaceStrong

                            Text {
                                id: badgeText

                                anchors.centerIn: parent
                                text: page.formatOf(tile.modelData)
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Theme.boldWeight
                            }
                        }

                        Text {
                            x: 10
                            y: thumbBox.y + thumbBox.height + 5
                            width: parent.width - 20
                            text: tile.modelData.name
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Theme.boldWeight
                            elide: Text.ElideRight
                        }

                        Text {
                            x: 10
                            y: thumbBox.y + thumbBox.height + 21
                            width: parent.width - 20
                            text: tile.current
                                ? UiState.tr("Текущие · ", "Current · ") + WallpaperTypes.label(tile.modelData.type, UiState.language)
                                : WallpaperTypes.label(tile.modelData.type, UiState.language)
                            color: tile.current ? Theme.accent : Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                tile.confirming = false
                                page.manager.selectEntry(tile.modelData.id)
                            }
                        }

                        Rectangle {
                            id: removeButton

                            visible: !tile.current && (tileMouse.containsMouse || removeMouse.containsMouse || tile.confirming)
                            anchors.right: thumbBox.right
                            anchors.top: thumbBox.top
                            anchors.margins: 6
                            height: 22
                            width: tile.confirming ? removeLabel.implicitWidth + 16 : 22
                            radius: 11
                            color: tile.confirming ? Theme.danger : Theme.surfaceStrong

                            Text {
                                id: removeLabel
                                anchors.centerIn: parent
                                text: tile.confirming ? UiState.tr("Удалить?", "Delete?") : "×"
                                color: tile.confirming ? Theme.bg : Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: tile.confirming ? 10 : 14
                                font.weight: Theme.boldWeight
                            }

                            MouseArea {
                                id: removeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (tile.confirming) {
                                        tile.confirming = false
                                        page.manager.removeEntry(tile.modelData.id)
                                    } else {
                                        tile.confirming = true
                                        confirmReset.restart()
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: grid.contentHeight - gridHost.gap > grid.height + 1
                    anchors.right: parent.right
                    width: 3
                    radius: 2
                    color: Theme.surfaceStrong
                    y: grid.height > 0 ? grid.visibleArea.yPosition * grid.height : 0
                    height: Math.max(24, grid.visibleArea.heightRatio * grid.height)
                }
            }
        }
    }
}
