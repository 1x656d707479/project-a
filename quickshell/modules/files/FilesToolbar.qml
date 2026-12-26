import QtQuick
import QtQuick.Layouts
import "../"
import "FilesState.qml"
import "FilesStyle.qml"

Item {
    id: root

    required property var manager
    property alias searchField: search
    property alias pathBox: pathBox
    property bool editingPath: false
    property string pathError: ""
    property var suggestions: []
    property int suggestIndex: -1
    property alias suggestBox: suggest

    implicitHeight: 40

    function segmentsOf(path) {
        return path.split("/").filter(part => part.length > 0)
    }

    function closeness(path, reference) {
        const a = segmentsOf(path)
        const b = segmentsOf(reference)
        let shared = 0
        while (shared < a.length && shared < b.length && a[shared] === b[shared])
            shared += 1
        return shared * 10 - Math.abs(a.length - b.length)
    }

    function rebuildSuggestions(text) {
        const current = manager.currentPath
        const typed = text.trim()
        const typing = typed.length > 0 && text !== manager.displayPath
        let needle = typed.toLowerCase()
        if (needle.charAt(0) === "~")
            needle = (manager.homePath + needle.substring(1)).toLowerCase()
        const seen = {}
        const pool = []
        const add = (path, kind, order) => {
            if (!path || path.charAt(0) !== "/" || path === current || seen[path] === true)
                return
            seen[path] = true
            pool.push({ path: path, kind: kind, order: order })
        }
        const parent = current.length > 1 ? current.substring(0, Math.max(1, current.lastIndexOf("/"))) : ""
        add(parent, "up", -1)
        FilesState.history.forEach((p, i) => add(p, FilesState.isBookmarked(p) ? "bookmark" : "history", i))
        FilesState.bookmarks.forEach((p, i) => add(p, "bookmark", 100 + i))
        const result = pool
            .filter(item => !typing || item.path.toLowerCase().indexOf(needle) >= 0)
            .map(item => ({
                path: item.path,
                kind: item.kind,
                order: item.order,
                score: closeness(item.path, current) + (typing && item.path.toLowerCase().indexOf(needle) === 0 ? 1000 : 0)
            }))
            .sort((x, y) => y.score - x.score || x.order - y.order)
            .slice(0, 8)
        suggestions = result
        suggestIndex = -1
    }

    function beginPathEdit() {
        pathError = ""
        editingPath = true
        pathInput.text = manager.displayPath
        rebuildSuggestions(pathInput.text)
        pathInput.forceActiveFocus()
        pathInput.selectAll()
    }

    function releaseFocus() {
        search.focus = false
        pathInput.focus = false
    }

    function endPathEdit() {
        editingPath = false
        suggestions = []
        suggestIndex = -1
        pathError = ""
    }

    function togglePathEdit() {
        if (editingPath) {
            endPathEdit()
            manager.focusContent()
        } else {
            beginPathEdit()
        }
    }

    function showPathError(text) {
        pathError = text
        if (!editingPath)
            beginPathEdit()
        pathError = text
    }

    component ToolButton: Rectangle {
        id: button

        property string glyph: ""
        property string tip: ""
        property bool enabledButton: true
        property bool checked: false

        signal clicked()

        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        radius: FilesStyle.radius(10)
        color: checked ? Theme.accent : (mouse.containsMouse && enabledButton ? Theme.surfaceHover : Theme.surfaceRaised)
        opacity: enabledButton ? 1 : 0.4
        z: mouse.containsMouse ? 10 : 0

        Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: button.glyph
            color: button.checked ? Theme.bg : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Theme.boldWeight
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: button.enabledButton ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (button.enabledButton)
                    button.clicked()
            }
        }

        Timer {
            id: tipDelay

            interval: 600
            running: mouse.containsMouse && button.tip.length > 0
        }

        Rectangle {
            visible: mouse.containsMouse && !tipDelay.running && button.tip.length > 0
            anchors.top: parent.bottom
            anchors.topMargin: 4
            anchors.right: parent.right
            width: tipText.implicitWidth + 16
            height: 22
            radius: Theme.radius(7)
            color: Theme.popupBg
            border.width: 1
            border.color: Theme.popupBorder

            Text {
                id: tipText

                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: button.tip
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
    }

    Connections {
        target: root.manager

        function onSearchTextChanged() {
            if (search.text !== root.manager.searchText)
                search.text = root.manager.searchText
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 6

        ToolButton {
            glyph: "←"
            tip: UiState.tr("Назад (Alt+←)", "Back (Alt+←)")
            enabledButton: root.manager.canBack
            onClicked: root.manager.goBack()
        }

        ToolButton {
            glyph: "→"
            tip: UiState.tr("Вперёд (Alt+→)", "Forward (Alt+→)")
            enabledButton: root.manager.canForward
            onClicked: root.manager.goForward()
        }

        ToolButton {
            glyph: "↑"
            tip: UiState.tr("Вверх (Alt+↑)", "Up (Alt+↑)")
            enabledButton: root.manager.currentPath !== "/"
            onClicked: root.manager.goUp()
        }

        Rectangle {
            id: pathBox

            Layout.fillWidth: true
            Layout.minimumWidth: 120
            Layout.preferredHeight: 32
            radius: FilesStyle.radius(10)
            color: Theme.surfaceInput
            border.width: 1
            border.color: root.pathError.length > 0 ? Theme.danger : (root.editingPath ? Theme.accent : FilesStyle.border)
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.rightMargin: 4
                spacing: 2

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    TextInput {
                        id: pathInput

                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        visible: root.editingPath
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.fg
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.bg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        clip: true
                        onTextEdited: {
                            root.pathError = ""
                            root.rebuildSuggestions(text)
                        }
                        onAccepted: root.manager.submitPath(root.suggestIndex >= 0 && root.suggestIndex < root.suggestions.length ? root.suggestions[root.suggestIndex].path : text)
                        Keys.onDownPressed: {
                            if (root.suggestions.length > 0)
                                root.suggestIndex = (root.suggestIndex + 1) % root.suggestions.length
                        }
                        Keys.onUpPressed: {
                            if (root.suggestions.length > 0)
                                root.suggestIndex = root.suggestIndex <= 0 ? root.suggestions.length - 1 : root.suggestIndex - 1
                        }
                        Keys.onEscapePressed: {
                            root.endPathEdit()
                            root.manager.focusContent()
                        }
                        onActiveFocusChanged: {
                            if (!activeFocus)
                                root.endPathEdit()
                        }
                    }

                    Flickable {
                        id: crumbs

                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 44
                        visible: !root.editingPath
                        interactive: contentWidth > width
                        contentWidth: crumbRow.implicitWidth
                        contentHeight: height
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        onContentWidthChanged: contentX = Math.max(0, contentWidth - width)

                        Row {
                            id: crumbRow

                            height: crumbs.height
                            spacing: 2

                            Repeater {
                                model: root.manager.crumbs

                                delegate: Row {
                                    id: crumb

                                    required property var modelData
                                    required property int index

                                    height: crumbRow.height
                                    spacing: 2

                                    Text {
                                        textFormat: Text.PlainText
                                        visible: crumb.index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "›"
                                        color: Theme.subtle
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 24
                                        width: crumbLabel.implicitWidth + 14
                                        radius: FilesStyle.radius(7)
                                        color: crumbMouse.containsMouse || crumbDrop.containsDrag ? Theme.surfaceHover : "transparent"

                                        Text {
                                            id: crumbLabel

                                            textFormat: Text.PlainText
                                            anchors.centerIn: parent
                                            text: crumb.modelData.label
                                            color: crumb.index === root.manager.crumbs.length - 1 ? Theme.fg : Theme.dim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            font.weight: (crumb.index === root.manager.crumbs.length - 1) ? Theme.boldWeight : Font.Normal
                                        }

                                        MouseArea {
                                            id: crumbMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (mouse) => {
                                                if (mouse.button === Qt.MiddleButton)
                                                    root.manager.addTab(crumb.modelData.path)
                                                else
                                                    root.manager.navigate(crumb.modelData.path)
                                            }
                                        }

                                        DropArea {
                                            id: crumbDrop

                                            anchors.fill: parent
                                            keys: ["files"]
                                            onDropped: (event) => {
                                                root.manager.dropOn(crumb.modelData.path, event.source.paths)
                                                event.accept()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        visible: !root.editingPath
                        z: -1
                        cursorShape: Qt.IBeamCursor
                        onClicked: root.beginPathEdit()
                    }

                    Text {
                        textFormat: Text.PlainText
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.6)
                        visible: root.pathError.length > 0
                        text: root.pathError
                        color: Theme.danger
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Theme.boldWeight
                        elide: Text.ElideLeft
                    }
                }
            }
        }

        Rectangle {
            Layout.preferredWidth: 160
            Layout.preferredHeight: 32
            radius: FilesStyle.radius(10)
            color: Theme.surfaceInput
            border.width: 1
            border.color: search.activeFocus ? Theme.accent : FilesStyle.border

            TextInput {
                id: search

                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 26
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                selectionColor: Theme.accent
                selectedTextColor: Theme.bg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                clip: true
                onTextChanged: root.manager.setSearch(text)
                Keys.onEscapePressed: {
                    text = ""
                    root.manager.focusContent()
                }
                Keys.onDownPressed: {
                    root.manager.focusContent()
                    root.manager.activePane.moveSelection(1, false)
                }
                Keys.onUpPressed: (event) => { event.accepted = true }
                onAccepted: {
                    root.manager.focusContent()
                    root.manager.activePane.moveSelection(1, false)
                }
            }

            Text {
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text.length === 0 && !search.activeFocus
                text: UiState.tr("Поиск", "Search")
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                visible: search.text.length > 0
                text: "×"
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 15

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: search.text = ""
                }
            }
        }

        ToolButton {
            glyph: FilesState.viewMode === "grid" ? "▦" : (FilesState.viewMode === "compact" ? "▥" : (FilesState.viewMode === "details" ? "▤" : "☰"))
            tip: UiState.tr("Вид", "View")
            onClicked: root.manager.openViewMenu(root.mapToItem(root.manager.overlayRoot, x, 0).x, root.mapToItem(root.manager.overlayRoot, 0, root.height + 4).y)
        }

        ToolButton {
            glyph: "＋"
            tip: UiState.tr("Создать (F7)", "Create (F7)")
            onClicked: root.manager.openCreateMenu(root.mapToItem(root.manager.overlayRoot, x, 0).x, root.mapToItem(root.manager.overlayRoot, 0, root.height + 4).y)
        }

        ToolButton {
            glyph: "⇅"
            tip: UiState.tr("Сортировка", "Sorting")
            onClicked: root.manager.openSortMenu(root.mapToItem(root.manager.overlayRoot, x, 0).x, root.mapToItem(root.manager.overlayRoot, 0, root.height + 4).y)
        }
    }

    Rectangle {
        id: suggest

        visible: root.editingPath && root.suggestions.length > 0
        x: pathBox.x
        y: pathBox.y + pathBox.height + 4
        width: pathBox.width
        height: suggestColumn.implicitHeight + 10
        radius: FilesStyle.radius(11)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder
        z: 30

        Column {
            id: suggestColumn

            x: 5
            y: 5
            width: parent.width - 10

            Repeater {
                model: root.suggestions

                delegate: Rectangle {
                    id: suggestRow

                    required property var modelData
                    required property int index

                    width: suggestColumn.width
                    height: 28
                    radius: FilesStyle.radius(8)
                    color: root.suggestIndex === index || suggestMouse.containsMouse ? Theme.surfaceHover : "transparent"

                    Text {
                        id: suggestMark

                        textFormat: Text.PlainText
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        text: suggestRow.modelData.kind === "bookmark" ? "★" : (suggestRow.modelData.kind === "up" ? "↑" : "◷")
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    Text {
                        textFormat: Text.PlainText
                        anchors.left: suggestMark.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.manager.shortPath(suggestRow.modelData.path)
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        elide: Text.ElideLeft
                    }

                    MouseArea {
                        id: suggestMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.manager.submitPath(suggestRow.modelData.path)
                    }
                }
            }

            Rectangle {
                visible: FilesState.history.length > 0
                width: suggestColumn.width
                height: 24
                radius: FilesStyle.radius(8)
                color: clearMouse.containsMouse ? Theme.surfaceHover : "transparent"

                Text {
                    textFormat: Text.PlainText
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: UiState.tr("Очистить историю", "Clear history")
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                MouseArea {
                    id: clearMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        FilesState.clearHistory()
                        root.rebuildSuggestions(pathInput.text)
                    }
                }
            }
        }
    }
}
