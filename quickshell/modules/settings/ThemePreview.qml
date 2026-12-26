import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../"
import "../system"

Rectangle {
    id: preview

    property bool compare: false
    readonly property var map: {
        const rev = AppearanceDraft.revision
        const live = Theme.themeRevision
        const pal = PaletteManager.revision
        const wall = WallpaperManager.adaptiveEnabled
        if (compare) {
            const out = {}
            for (const key of Theme.colorKeys)
                out[key] = Theme.colorValue(key)
            return out
        }
        return AppearanceDraft.snapshot()
    }
    readonly property var shape: compare ? ({}) : AppearanceDraft.shapeDraft
    readonly property real cornerScale: shape.cornerPercent !== undefined ? shape.cornerPercent / 100 : Theme.cornerScale
    readonly property bool framed: shape.screenBorderEnabled !== undefined ? shape.screenBorderEnabled : Theme.screenBorderEnabled
    readonly property real sceneW: 1700
    readonly property real k: width / sceneW
    readonly property int barH: BarSettings.barHeight
    readonly property int frameW: framed ? Math.max(Theme.screenBorderWidth, Math.ceil(2 / k)) : 0
    readonly property int fillet: pr(16)
    readonly property int groupH: BarSettings.groupHeight
    readonly property int groupR: pr(BarSettings.groupRadius)
    readonly property int side: Math.max(BarSettings.buttonSize, groupH - 4)

    signal keyRequested(string key)

    function pr(base) {
        return Math.max(0, Math.round(base * cornerScale))
    }

    implicitHeight: 218
    radius: Theme.radius(8)
    color: map.bg
    border.width: 1
    border.color: map.popupBorder
    clip: true

    Item {
        id: scene

        width: preview.sceneW
        height: preview.height / preview.k
        scale: preview.k
        transformOrigin: Item.TopLeft

        Image {
            objectName: "previewWallpaper"
            anchors.fill: parent
            source: WallpaperManager.source.length > 0 ? WallpaperManager.previewSource : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            smooth: true
            sourceSize.width: 960
            visible: status === Image.Ready
        }

        MouseArea {
            anchors.fill: parent
            onClicked: preview.keyRequested("bg")
        }

        Shape {
            objectName: "previewFrame"
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: preview.map.barBg
                strokeWidth: -1
                fillRule: ShapePath.OddEvenFill
                startX: 0
                startY: 0

                PathLine { x: scene.width; y: 0 }
                PathLine { x: scene.width; y: scene.height }
                PathLine { x: 0; y: scene.height }
                PathLine { x: 0; y: 0 }
                PathMove { x: preview.frameW + preview.fillet; y: preview.barH }
                PathLine { x: scene.width - preview.frameW - preview.fillet; y: preview.barH }
                PathArc {
                    x: scene.width - preview.frameW
                    y: preview.barH + preview.fillet
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Clockwise
                }
                PathLine { x: scene.width - preview.frameW; y: scene.height - preview.frameW - preview.fillet }
                PathArc {
                    x: scene.width - preview.frameW - preview.fillet
                    y: scene.height - preview.frameW
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Clockwise
                }
                PathLine { x: preview.frameW + preview.fillet; y: scene.height - preview.frameW }
                PathArc {
                    x: preview.frameW
                    y: scene.height - preview.frameW - preview.fillet
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Clockwise
                }
                PathLine { x: preview.frameW; y: preview.barH + preview.fillet }
                PathArc {
                    x: preview.frameW + preview.fillet
                    y: preview.barH
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Clockwise
                }
            }
        }

        MouseArea {
            objectName: "previewFrameArea"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.max(preview.frameW, 12)
            onClicked: preview.keyRequested("barBg")
        }

        Item {
            id: bar

            objectName: "previewBar"
            width: parent.width
            height: preview.barH

            MouseArea {
                anchors.fill: parent
                onClicked: preview.keyRequested("barBg")
            }

            Item {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14

                RowLayout {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: preview.groupH
                        Layout.preferredHeight: preview.groupH
                        radius: preview.groupR
                        color: preview.map.surface

                        Text {
                            anchors.centerIn: parent
                            text: "󰐥"
                            color: preview.map.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSize
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: preview.groupH
                        Layout.preferredWidth: wsRow.implicitWidth + 8
                        radius: preview.groupR
                        color: preview.map.surface

                        Row {
                            id: wsRow

                            anchors.centerIn: parent
                            spacing: 2

                            Repeater {
                                model: 5

                                delegate: Rectangle {
                                    required property int index

                                    width: Math.max(preview.side, 22) + (index === 1 ? 4 : 0)
                                    height: preview.side
                                    radius: preview.pr(BarSettings.buttonRadius)
                                    color: index === 1 ? preview.map.accent : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: index + 1
                                        color: index === 1 ? preview.map.bg : preview.map.subtle
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: (index === 1) ? Theme.boldWeight : Font.Normal
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: "kitty"
                        color: preview.map.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: 190
                    height: preview.groupH
                    radius: preview.groupR
                    color: preview.map.surface

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Text {
                            text: UiState.tr("Название трека", "Track title")
                            color: preview.map.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Theme.boldWeight
                        }

                        Text {
                            text: UiState.tr("Исполнитель", "Artist")
                            color: preview.map.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: width / 2
                        color: preview.map.accent
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        width: 70
                        height: 2
                        radius: 1
                        color: preview.map.accent
                    }
                }

                RowLayout {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        Layout.preferredHeight: preview.groupH
                        Layout.preferredWidth: infoRow.implicitWidth + 16
                        radius: preview.groupR
                        color: preview.map.surface

                        Row {
                            id: infoRow

                            anchors.centerIn: parent
                            spacing: 10

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰃭"
                                color: preview.map.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSize
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: UiState.tr("13 ноя Пт 17:16", "Fri Nov 13 17:16")
                                color: preview.map.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: preview.groupH
                        Layout.preferredWidth: actionRow.implicitWidth + 16
                        radius: preview.groupR
                        color: preview.map.surface

                        Row {
                            id: actionRow

                            anchors.centerIn: parent
                            spacing: 10

                            Repeater {
                                model: ["󰅍", "󰒓", "󰂚"]

                                delegate: Text {
                                    required property string modelData

                                    text: modelData
                                    color: preview.map.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.iconSize
                                }
                            }
                        }
                    }
                }
            }
        }

        Shape {
            id: launcher

            objectName: "previewLauncher"
            readonly property real bodyW: 820
            readonly property real bodyH: 320
            readonly property real bx: (scene.width - bodyW) / 2
            readonly property real by: preview.barH
            readonly property real cr: preview.pr(18)

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: preview.map.popupBg
                strokeWidth: -1
                startX: launcher.bx - preview.fillet
                startY: launcher.by

                PathArc {
                    x: launcher.bx
                    y: launcher.by + preview.fillet
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Clockwise
                }
                PathLine { x: launcher.bx; y: launcher.by + launcher.bodyH - launcher.cr }
                PathArc {
                    x: launcher.bx + launcher.cr
                    y: launcher.by + launcher.bodyH
                    radiusX: launcher.cr
                    radiusY: launcher.cr
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: launcher.bx + launcher.bodyW - launcher.cr; y: launcher.by + launcher.bodyH }
                PathArc {
                    x: launcher.bx + launcher.bodyW
                    y: launcher.by + launcher.bodyH - launcher.cr
                    radiusX: launcher.cr
                    radiusY: launcher.cr
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: launcher.bx + launcher.bodyW; y: launcher.by + preview.fillet }
                PathArc {
                    x: launcher.bx + launcher.bodyW + preview.fillet
                    y: launcher.by
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Clockwise
                }
                PathLine { x: launcher.bx - preview.fillet; y: launcher.by }
            }
        }

        Item {
            objectName: "previewPopup"
            x: launcher.bx
            y: launcher.by
            width: launcher.bodyW
            height: launcher.bodyH

            MouseArea {
                anchors.fill: parent
                onClicked: preview.keyRequested("popupBg")
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                Rectangle {
                    objectName: "previewInput"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    Layout.bottomMargin: 4
                    radius: preview.pr(12)
                    color: preview.map.surfaceInput

                    MouseArea {
                        anchors.fill: parent
                        onClicked: preview.keyRequested("surfaceInput")
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9

                        Text {
                            text: "󰍉"
                            color: preview.map.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                        }

                        Text {
                            text: UiState.tr("Поиск приложений и команд", "Search apps and commands")
                            color: preview.map.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                        }
                    }
                }

                Repeater {
                    model: [
                        { name: "Firefox", detail: UiState.tr("Веб-браузер", "Web browser"), key: "launcherSelection", object: "previewRowSelected" },
                        { name: UiState.tr("Файлы", "Files"), detail: UiState.tr("Файловый менеджер", "File manager"), key: "surfaceHover", object: "previewRowHover" },
                        { name: UiState.tr("Настройки", "Settings"), detail: "Project A", key: "surfaceRow", object: "previewRow" },
                        { name: "Kitty", detail: UiState.tr("Терминал", "Terminal"), key: "popupBg", object: "previewRowPlain" }
                    ]

                    delegate: Rectangle {
                        required property var modelData

                        objectName: modelData.object
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: preview.pr(12)
                        color: preview.map[modelData.key]

                        MouseArea {
                            anchors.fill: parent
                            onClicked: preview.keyRequested(modelData.key === "popupBg" ? "surfaceRow" : modelData.key)
                        }

                        Rectangle {
                            id: dot

                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 26
                            height: 26
                            radius: preview.pr(8)
                            color: preview.map.accent
                        }

                        Column {
                            anchors.left: dot.right
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                text: modelData.name
                                color: preview.map.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }

                            Text {
                                text: modelData.detail
                                color: preview.map.dim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }

        Shape {
            id: quick

            readonly property real bodyW: Theme.popupWidth
            readonly property real bodyH: Theme.popupHeight
            readonly property real edgeR: scene.width - preview.frameW
            readonly property real edgeL: edgeR - bodyW
            readonly property real edgeT: preview.barH
            readonly property real rb: preview.pr(18)

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: preview.map.popupBg
                strokeWidth: -1
                startX: quick.edgeL - preview.fillet
                startY: quick.edgeT

                PathLine { x: quick.edgeR; y: quick.edgeT }
                PathLine { x: quick.edgeR; y: quick.edgeT + quick.bodyH + preview.fillet }
                PathArc {
                    x: quick.edgeR - preview.fillet
                    y: quick.edgeT + quick.bodyH
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Counterclockwise
                }
                PathLine { x: quick.edgeL + quick.rb; y: quick.edgeT + quick.bodyH }
                PathArc {
                    x: quick.edgeL
                    y: quick.edgeT + quick.bodyH - quick.rb
                    radiusX: quick.rb
                    radiusY: quick.rb
                    direction: PathArc.Clockwise
                }
                PathLine { x: quick.edgeL; y: quick.edgeT + preview.fillet }
                PathArc {
                    x: quick.edgeL - preview.fillet
                    y: quick.edgeT
                    radiusX: preview.fillet
                    radiusY: preview.fillet
                    direction: PathArc.Counterclockwise
                }
            }
        }

        Item {
            objectName: "previewQuick"
            x: quick.edgeL
            y: quick.edgeT
            width: quick.bodyW
            height: quick.bodyH

            MouseArea {
                anchors.fill: parent
                onClicked: preview.keyRequested("popupBg")
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 9

                Text {
                    Layout.preferredHeight: 30
                    text: UiState.tr("Настройки", "Settings")
                    color: preview.map.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Theme.boldWeight
                    verticalAlignment: Text.AlignVCenter
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            { icon: "󰤨", title: "Wi-Fi", sub: UiState.tr("Включён", "On"), on: true },
                            { icon: "󰂯", title: "Bluetooth", sub: UiState.tr("Выключен", "Off"), on: false },
                            { icon: "󰕾", title: UiState.tr("Громкость", "Volume"), sub: "60%", on: false },
                            { icon: "󰃟", title: UiState.tr("Яркость", "Brightness"), sub: "80%", on: false },
                            { icon: "󰂄", title: UiState.tr("Заряд", "Power"), sub: UiState.tr("Баланс", "Balanced"), on: false },
                            { icon: "󰄀", title: UiState.tr("Скриншот", "Screenshot"), sub: UiState.tr("Меню снимков", "Screenshot menu"), on: false }
                        ]

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 68
                            radius: preview.pr(13)
                            color: modelData.on ? preview.map.surfaceSelected : preview.map.surface

                            MouseArea {
                                anchors.fill: parent
                                onClicked: preview.keyRequested(modelData.on ? "surfaceSelected" : "surface")
                            }

                            Rectangle {
                                id: tileIcon

                                anchors.left: parent.left
                                anchors.leftMargin: 11
                                anchors.verticalCenter: parent.verticalCenter
                                width: 36
                                height: 36
                                radius: preview.pr(10)
                                color: modelData.on ? preview.map.accent : preview.map.surfaceRaised

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: modelData.on ? preview.map.bg : preview.map.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 18
                                }
                            }

                            Column {
                                anchors.left: tileIcon.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    width: parent.width
                                    text: modelData.title
                                    color: preview.map.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Theme.boldWeight
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: modelData.sub
                                    color: preview.map.dim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }
            }
        }

        Rectangle {
            id: toast

            objectName: "previewNotification"
            x: preview.frameW + 20
            y: preview.barH + 8
            width: 340
            height: 92
            radius: preview.pr(16)
            color: preview.map.surface

            MouseArea {
                anchors.fill: parent
                onClicked: preview.keyRequested("surface")
            }

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.top: parent.top
                anchors.topMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 16
                spacing: 4

                Text {
                    width: parent.width
                    text: UiState.tr("Сборка завершена", "Build finished")
                    color: preview.map.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Theme.boldWeight
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: "Project A"
                    color: preview.map.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                objectName: "previewButton"
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                width: 140
                height: 3
                radius: 1
                color: preview.map.accent
            }
        }
    }

    Rectangle {
        objectName: "previewCompareBadge"
        visible: preview.compare
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 10
        height: 20
        width: badgeText.implicitWidth + 16
        radius: height / 2
        color: preview.map.accent

        Text {
            id: badgeText

            anchors.centerIn: parent
            text: UiState.tr("применено сейчас", "applied now")
            color: preview.map.bg
            font.family: Theme.fontFamily
            font.pixelSize: 10
            font.weight: Theme.boldWeight
        }
    }
}
