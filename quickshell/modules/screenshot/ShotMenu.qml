import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

PopupWindow {
    id: panel

    property var anchorWindow
    property bool openPage: false
    property bool video: false
    property string cursor: "region"
    property string mode: "region"
    readonly property bool busyRecording: Screenshot.recording || Screenshot.countdown > 0
    readonly property var modes: [
        { id: "region", icon: "󰩭", label: UiState.tr("Область", "Region") },
        { id: "window", icon: "󰖯", label: UiState.tr("Окно", "Window") },
        { id: "monitor", icon: "󰍹", label: UiState.tr("Монитор", "Monitor") },
        { id: "all", icon: "󰍺", label: UiState.tr("Все", "All") }
    ]
    readonly property var sounds: [
        { id: "soundSystem", icon: "󰕾", label: UiState.tr("Звук ПК", "PC sound"), on: ShotEditorState.recordSystem },
        { id: "soundMic", icon: "󰍬", label: UiState.tr("Микрофон", "Microphone"), on: ShotEditorState.recordMic },
        { id: "timer", icon: "󰔛", label: UiState.tr("Таймер", "Timer"), on: ShotEditorState.recordTimer }
    ]
    readonly property var tools: [
        { id: "last", icon: "󰑐", label: UiState.tr("Последняя область · B", "Last region · B"), off: Screenshot.lastRegion === null },
        { id: "ocr", icon: "󰊄", label: UiState.tr("Распознать текст · R", "Recognize text · R") },
        { id: "pick", icon: "󰈊", label: UiState.tr("Пипетка цвета · P", "Color picker · P") },
        { id: "measure", icon: "󰆾", label: UiState.tr("Линейка · U", "Screen ruler · U") },
        { id: "open", icon: "󰋩", label: UiState.tr("Открыть картинку · O", "Open an image · O") }
    ]
    readonly property var order: modes.filter(m => !(video && m.id === "all")).map(m => m.id)
        .concat(video ? sounds.map(s => s.id) : [])
        .concat(tools.filter(t => !t.off).map(t => t.id))
    function setVideo(value) {
        video = value
        if (video && mode === "all")
            mode = "region"
        if (order.indexOf(cursor) < 0)
            cursor = mode
    }

    function point(id) {
        cursor = id
        if (modes.some(m => m.id === id))
            mode = id
    }

    function step(delta) {
        const at = order.indexOf(cursor)
        point(order[(at + delta + order.length) % order.length])
    }

    function arrow(dx, dy) {
        const at = modes.findIndex(m => m.id === cursor)
        if (at < 0) {
            step(dx + dy)
            return
        }
        const next = at + dx + dy * 2
        if (next >= 0 && next < modes.length && order.indexOf(modes[next].id) >= 0)
            point(modes[next].id)
        else if (dy > 0)
            cursor = order[modes.filter(m => order.indexOf(m.id) >= 0).length]
    }

    function go() {
        activate(mode)
    }

    function activate(id) {
        if (id === "open") {
            openPage = true
            Screenshot.loadRecent()
            pathField.text = ""
            recentList.currentIndex = 0
            recentList.forceActiveFocus()
            return
        }
        if (id === "soundSystem") {
            ShotEditorState.setRecordSound("system", !ShotEditorState.recordSystem)
            return
        }
        if (id === "soundMic") {
            ShotEditorState.setRecordSound("mic", !ShotEditorState.recordMic)
            return
        }
        if (id === "timer") {
            ShotEditorState.setRecordSound("timer", !ShotEditorState.recordTimer)
            return
        }
        if (id === "pause") {
            Screenshot.pauseRecording()
            return
        }
        if (id === "stop")
            Screenshot.toggleRecording()
        else if (id === "pick")
            Screenshot.pickColor()
        else if (id === "measure")
            Screenshot.measure()
        else if (id === "ocr")
            Screenshot.capture("region", "ocr")
        else if (id === "last")
            Screenshot.captureLast()
        else if (video && id === "monitor")
            Screenshot.recordScreen()
        else if (video && (id === "region" || id === "window"))
            Screenshot.recordArea(id)
        else if (!video)
            Screenshot.capture(id, "save")
        else
            return
        UiState.closePopups()
    }

    function press(event) {
        const letter = event.text.toLowerCase()
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
        if (event.key === Qt.Key_Escape) {
            UiState.closePopups()
            return true
        }
        if (busyRecording) {
            if (enter)
                activate("stop")
            else if (event.key === Qt.Key_Space)
                activate("pause")
            else
                return false
            return true
        }
        const number = event.key - Qt.Key_1
        if (number >= 0 && number < modes.length) {
            if (order.indexOf(modes[number].id) >= 0)
                point(modes[number].id)
        } else if (enter || (event.key === Qt.Key_Space && modes.some(m => m.id === cursor))) {
            if (enter && tools.some(t => t.id === cursor))
                activate(cursor)
            else
                go()
        } else if (event.key === Qt.Key_Space) {
            activate(cursor)
        } else if (event.key === Qt.Key_Tab) {
            step(1)
        } else if (event.key === Qt.Key_Backtab) {
            step(-1)
        } else if (event.key === Qt.Key_Left) {
            arrow(-1, 0)
        } else if (event.key === Qt.Key_Right) {
            arrow(1, 0)
        } else if (event.key === Qt.Key_Up) {
            arrow(0, -1)
        } else if (event.key === Qt.Key_Down) {
            arrow(0, 1)
        } else if (letter === "v" || letter === "м") {
            setVideo(!video)
        } else if (video && (letter === "s" || letter === "ы")) {
            activate("soundSystem")
        } else if (video && (letter === "m" || letter === "ь")) {
            activate("soundMic")
        } else if (video && (letter === "t" || letter === "е")) {
            activate("timer")
        } else if ((letter === "b" || letter === "и") && Screenshot.lastRegion !== null) {
            activate("last")
        } else if (letter === "r" || letter === "к") {
            activate("ocr")
        } else if (letter === "p" || letter === "з") {
            activate("pick")
        } else if (letter === "u" || letter === "г") {
            activate("measure")
        } else if (letter === "o" || letter === "щ") {
            activate("open")
        } else {
            return false
        }
        return true
    }

    function openPath(path) {
        if (String(path).trim().length === 0)
            return
        Screenshot.openFile(String(path).trim())
    }

    visible: frame.open || frame.progress > 0.001
    grabFocus: false
    anchor.window: anchorWindow
    anchor.rect.x: anchorWindow ? Math.round((anchorWindow.width - width) / 2) : 0
    anchor.rect.y: BarPlace.below(anchorWindow)
    implicitWidth: 360 + 2 * Theme.fillet
    implicitHeight: openPage ? 420 : (busyRecording ? recordRow.implicitHeight : chooser.implicitHeight) + 24
    color: "transparent"

    onVisibleChanged: {
        if (!visible)
            openPage = false
    }

    Connections {
        target: UiState

        function onScreenshotMenuOpenChanged() {
            if (UiState.screenshotMenuOpen) {
                panel.openPage = false
                panel.video = false
                panel.cursor = "region"
                panel.mode = "region"
                menuKeys.forceActiveFocus()
            }
        }
    }

    PopupFrame {
        id: frame

        anchors.fill: parent
        centered: true
        open: UiState.screenshotMenuOpen
        duration: Screenshot.instantMenu ? 0 : 220

        Item {
            id: menuKeys

            objectName: "shotMenuList"
            visible: !panel.openPage
            anchors.fill: parent
            anchors.margins: 12
            anchors.leftMargin: 12 + frame.leftInset
            anchors.rightMargin: 12 + frame.rightInset
            focus: panel.visible && !panel.openPage

            Keys.onPressed: (event) => event.accepted = panel.press(event)

            ColumnLayout {
                id: chooser

                visible: !panel.busyRecording
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 8

                Rectangle {
                    objectName: "shotMenuSwitch"
                    Layout.fillWidth: true
                    implicitHeight: 38
                    radius: Theme.radius(18)
                    color: Theme.surfaceRaised

                    Rectangle {
                        x: panel.video ? parent.width / 2 : 3
                        y: 3
                        width: parent.width / 2 - 3
                        height: parent.height - 6
                        radius: Theme.radius(16)
                        color: panel.video ? Theme.danger : Theme.accent

                        Behavior on x {
                            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                        }

                        Behavior on color {
                            ColorAnimation { duration: 160 }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 0

                        ShotMenuButton {
                            objectName: "shotMenu_photo"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            segment: true
                            icon: "󰄀"
                            label: UiState.tr("Снимок", "Screenshot")
                            filled: !panel.video
                            onClicked: panel.setVideo(false)
                        }

                        ShotMenuButton {
                            objectName: "shotMenu_video"
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            segment: true
                            icon: "󰕧"
                            label: UiState.tr("Видео", "Video")
                            keyText: "V"
                            filled: panel.video
                            onClicked: panel.setVideo(true)
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: panel.modes

                        ShotMenuButton {
                            required property var modelData
                            required property int index

                            objectName: "shotMenu_" + modelData.id
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 40
                            spread: true
                            icon: modelData.icon
                            label: modelData.label
                            keyText: String(index + 1)
                            off: panel.video && modelData.id === "all"
                            current: panel.mode === modelData.id
                            onClicked: {
                                panel.point(modelData.id)
                                panel.go()
                            }
                        }
                    }
                }

                RowLayout {
                    visible: panel.video
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: panel.sounds

                        ShotMenuButton {
                            required property var modelData

                            objectName: "shotMenu_" + modelData.id
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            icon: modelData.icon
                            label: modelData.label
                            lit: modelData.on
                            current: panel.cursor === modelData.id
                            onClicked: panel.activate(modelData.id)
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        model: panel.tools

                        ShotMenuButton {
                            required property var modelData

                            objectName: "shotMenu_" + modelData.id
                            implicitWidth: 34
                            plain: true
                            icon: modelData.icon
                            off: modelData.off === true
                            current: panel.cursor === modelData.id
                            tip: modelData.label
                            onClicked: panel.activate(modelData.id)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    ShotMenuButton {
                        objectName: "shotMenu_go"
                        label: UiState.tr("Выбрать", "Choose")
                        keyText: "Enter"
                        filled: true
                        danger: panel.video
                        onClicked: panel.go()
                    }
                }
            }

            RowLayout {
                id: recordRow

                visible: panel.busyRecording
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 8

                Text {
                    text: Screenshot.paused ? "󰏤" : "󰑊"
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSize
                }

                Text {
                    Layout.fillWidth: true
                    text: Screenshot.countdown > 0 ? UiState.tr("Старт через ", "Starts in ") + Screenshot.countdown
                        : Screenshot.paused ? UiState.tr("Пауза", "Paused") : UiState.tr("Идёт запись", "Recording")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.weight: Theme.boldWeight
                    elide: Text.ElideRight
                }

                ShotMenuButton {
                    objectName: "shotMenu_pause"
                    visible: Screenshot.countdown === 0
                    icon: Screenshot.paused ? "󰐊" : "󰏤"
                    label: Screenshot.paused ? UiState.tr("Продолжить", "Resume") : UiState.tr("Пауза", "Pause")
                    onClicked: panel.activate("pause")
                }

                ShotMenuButton {
                    objectName: "shotMenu_stop"
                    icon: "󰓛"
                    label: Screenshot.countdown > 0 ? UiState.tr("Отмена", "Cancel") : UiState.tr("Стоп", "Stop")
                    filled: true
                    danger: true
                    onClicked: panel.activate("stop")
                }
            }
        }

        ColumnLayout {
            visible: panel.openPage
            anchors.fill: parent
            anchors.margins: 10
            anchors.leftMargin: 10 + frame.leftInset
            anchors.rightMargin: 10 + frame.rightInset
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰁍"
                    color: backMouse.containsMouse ? Theme.accent : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSize

                    MouseArea {
                        id: backMouse

                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            panel.openPage = false
                            menuKeys.forceActiveFocus()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: UiState.tr("Открыть картинку", "Open an image")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.weight: Theme.boldWeight
                }
            }

            ListView {
                id: recentList

                objectName: "shotRecentList"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: Screenshot.recent
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                spacing: 2

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Down) {
                        recentList.currentIndex = Math.min(recentList.count - 1, recentList.currentIndex + 1)
                    } else if (event.key === Qt.Key_Up) {
                        recentList.currentIndex = Math.max(0, recentList.currentIndex - 1)
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (recentList.currentIndex >= 0 && recentList.currentIndex < recentList.count)
                            panel.openPath(Screenshot.recent[recentList.currentIndex])
                    } else if (event.key === Qt.Key_Tab) {
                        pathField.focusInput()
                    } else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
                        panel.openPage = false
                        menuKeys.forceActiveFocus()
                    } else {
                        return
                    }
                    event.accepted = true
                }

                delegate: Rectangle {
                    id: recentRow

                    required property var modelData
                    required property int index

                    objectName: "shotRecent" + recentRow.index
                    width: ListView.view.width
                    height: 52
                    radius: Theme.radius(8)
                    color: ListView.isCurrentItem || recentMouse.containsMouse ? Theme.surfaceHover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 72
                            Layout.preferredHeight: 44
                            source: Screenshot.fileUrl(recentRow.modelData)
                            sourceSize.width: 144
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }

                        Text {
                            Layout.fillWidth: true
                            text: String(recentRow.modelData).split("/").pop()
                            textFormat: Text.PlainText
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideMiddle
                        }
                    }

                    MouseArea {
                        id: recentMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.openPath(recentRow.modelData)
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: recentList.count === 0
                    text: UiState.tr("В папке снимков пока пусто", "The screenshots folder is empty")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                KitField {
                    id: pathField

                    objectName: "shotPathField"
                    placeholder: UiState.tr("Путь к картинке", "Path to an image")
                    onAccepted: panel.openPath(pathField.text)

                    Keys.onTabPressed: recentList.forceActiveFocus()
                }

                KitButton {
                    label: UiState.tr("Открыть", "Open")
                    primary: true
                    onClicked: panel.openPath(pathField.text)
                }
            }
        }
    }
}
