import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../"

Scope {
    id: launcher

    Component.onCompleted: LauncherState.load()

    Connections {
        target: UiState

        function onLauncherOpenChanged() {
            if (!UiState.launcherOpen)
                LauncherState.noteClosed()
        }
    }

    Connections {
        target: LauncherState

        function onCloseRequested() {
            UiState.launcherOpen = false
        }

        function onSelectedChanged() {
            resultList.currentIndex = LauncherState.selected
            if (LauncherState.selected >= 0)
                resultList.positionViewAtIndex(LauncherState.selected, ListView.Contain)
        }

        function onInputTextChanged() {
            if (searchField.text !== LauncherState.inputText)
                searchField.text = LauncherState.inputText
        }

        function onEntriesChanged() {
            resultList.currentIndex = LauncherState.selected
            if (LauncherState.selected <= 0)
                resultList.positionViewAtBeginning()
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            UiState.launcherOpen = !UiState.launcherOpen
        }

        function run(id: string): string {
            const status = LauncherState.deeplink(id, null)
            if (status === "ui") {
                UiState.launcherOpen = true
                LauncherState.activate(LauncherState.findItem(id))
            }
            return status
        }

        function runArgs(id: string, json: string): string {
            let given = null
            try {
                given = JSON.parse(json)
            } catch (e) {
                return "invalid: json"
            }
            if (!Array.isArray(given))
                return "invalid: json"
            return LauncherState.deeplink(id, given)
        }

        function setting(key: string, value: string): string {
            LauncherRegistry.set(key, value)
            return LauncherRegistry.navigation
        }

        function select(id: string): bool {
            const at = LauncherState.entries.findIndex(e => e.id === id)
            if (at < 0)
                return false
            LauncherState.selected = at
            return true
        }

        function state(): string {
            const list = LauncherState.entries
            return JSON.stringify({
                open: UiState.launcherOpen,
                query: LauncherState.query,
                count: list.length,
                selected: LauncherState.selected,
                pages: LauncherState.stack.length,
                page: LauncherState.page !== null ? LauncherState.page.id : "",
                itemConfirm: LauncherState.itemConfirm,
                navigation: LauncherRegistry.navigation,
                actionsOpen: LauncherState.actionsOpen,
                actionSelected: LauncherState.actionSelected,
                panelTop: actionPanel.visible ? actionPanel.y : -1,
                panelHeight: actionPanel.visible ? actionPanel.height : 0,
                frameHeight: frame.height,
                actions: LauncherState.actionList.map(a => a.title),
                alias: LauncherState.aliasTarget ? LauncherState.aliasDraft : null,
                arguments: LauncherState.argTarget ? LauncherState.argumentSummary() : null,
                argError: LauncherState.argError,
                groups: list.slice(0, 8).map(e => e.group || ""),
                currentGroup: LauncherState.current ? (LauncherState.current.group || "") : "",
                current: LauncherState.current ? LauncherState.current.title : "",
                titles: list.slice(0, 8).map(e => e.title),
                types: list.slice(0, 8).map(e => e.type)
            })
        }
    }

    function prepareLauncher() {
        LauncherState.open()
        searchField.text = LauncherState.inputText
        searchField.forceActiveFocus()
        if (searchField.text.length > 0)
            searchField.selectAll()
    }

    NotesWindow {}

    HyprlandFocusGrab {
        windows: [popup]
        active: UiState.launcherOpen
        onCleared: UiState.launcherOpen = false
    }

    PanelWindow {
        id: popup

        visible: UiState.launcherOpen || frame.progress > 0.001
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: UiState.launcherOpen
            ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore

        property int popupOverlap: 0
        readonly property int barHeight: BarPlace.barBottom(Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "", BarSettings.barHeight)

        anchors { top: true }
        margins { top: popup.barHeight - popup.popupOverlap }

        readonly property int listWidth: Math.min(PopupStyle.view("launcher") === "single" ? 560 : 820, (popup.screen ? popup.screen.width : 1920) - 2 * Theme.fillet - 40)
        readonly property int maxHeight: Math.round((popup.screen ? popup.screen.height : 1000) / 2) - popup.barHeight
        readonly property bool previewShown: LauncherState.argTarget === null
            && LauncherState.aliasTarget === null
            && LauncherState.current !== null
            && popup.listWidth >= 640
            && PopupStyle.view("launcher") !== "single"

        implicitWidth: popup.listWidth + 2 * Theme.fillet
        readonly property int targetHeight: Math.min(popup.maxHeight, Math.max(320, LauncherState.listHeight + 140))

        implicitHeight: popup.maxHeight
        mask: Region { item: frame }

        onVisibleChanged: {
            if (!visible) {
                UiState.launcherOpen = false
                return
            }

            launcher.prepareLauncher()
        }

        PopupFrame {
            id: frame
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: popup.targetHeight
            animateSize: false
            centered: true
            escapeCloses: false
            open: UiState.launcherOpen

            Behavior on height {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: Theme.radius(12)
                    color: Theme.surfaceInput

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 9

                        Text {
                            textFormat: Text.PlainText
                            text: "󰍉"
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            TextInput {
                                id: searchField
                                anchors.fill: parent

                                color: Theme.fg
                                selectionColor: Theme.launcherSelection
                                selectedTextColor: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                verticalAlignment: Text.AlignVCenter
                                clip: true
                                readOnly: LauncherState.argField !== null && LauncherState.argField.type === "dropdown"
                                echoMode: LauncherState.argField !== null && LauncherState.argField.type === "password"
                                          ? TextInput.Password
                                          : TextInput.Normal

                                onTextChanged: LauncherState.typed(text)

                                Keys.onDownPressed: LauncherState.navigate(1)
                                Keys.onUpPressed: LauncherState.navigate(-1)
                                Keys.onTabPressed: LauncherState.tabStep(1)
                                Keys.onBacktabPressed: LauncherState.tabStep(-1)

                                Keys.onPressed: (event) => {
                                    const delta = LauncherState.navDelta(event.key, event.modifiers, event.nativeScanCode)
                                    if (delta !== 0) {
                                        LauncherState.navigate(delta)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.ControlModifier) && LauncherKeys.is(event.key, event.nativeScanCode, "K")) {
                                        LauncherState.toggleActions()
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Backspace && searchField.text.length === 0) {
                                        LauncherState.backspaceOnEmpty()
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Tab) {
                                        LauncherState.tabStep(1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Backtab) {
                                        LauncherState.tabStep(-1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_PageDown) {
                                        LauncherState.pageMove(5)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_PageUp) {
                                        LauncherState.pageMove(-5)
                                        event.accepted = true
                                    } else if ((event.modifiers & Qt.AltModifier) !== 0) {
                                        event.accepted = true
                                    }
                                }

                                Keys.onReturnPressed:
                                    LauncherState.confirm()

                                Keys.onEnterPressed:
                                    LauncherState.confirm()

                                Keys.onEscapePressed:
                                    LauncherState.dismiss()

                                Text {
                                    textFormat: Text.PlainText
                                    x: searchField.positionToRectangle(searchField.text.length).x
                                    height: parent.height
                                    visible: LauncherState.argTarget !== null && LauncherState.argGhost.length > 0 && searchField.cursorPosition === searchField.text.length
                                    text: LauncherState.argGhost
                                    color: Theme.dim
                                    font: searchField.font
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Text {
                                    textFormat: Text.PlainText
                                    anchors.fill: parent
                                    visible: searchField.text.length === 0
                                    text: LauncherState.aliasTarget
                                          ? UiState.tr("Псевдоним для «", "Alias for “") + LauncherState.aliasTarget.title + UiState.tr("»", "”")
                                          : (LauncherState.argField !== null
                                             ? String(LauncherState.argField.placeholder || LauncherState.argField.name || UiState.tr("Аргумент", "Argument"))
                                             : (LauncherState.page !== null ? String(LauncherState.page.title) : ""))
                                    color: Theme.dim
                                    font: searchField.font
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    ListView {
                        id: resultList

                        ScrollBoost {}
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        model: LauncherState.entries
                        clip: true
                        currentIndex: 0
                        keyNavigationEnabled: false
                        highlightMoveDuration: 0
                        highlightMoveVelocity: -1
                        boundsBehavior: Flickable.StopAtBounds
                        spacing: LauncherState.rowSpacing

                        delegate: Item {
                            id: row

                            required property var modelData
                            required property int index

                            readonly property string groupName: row.modelData.group || ""
                            readonly property bool headed: groupName.length > 0
                                && (row.index === 0 || LauncherState.entries[row.index - 1].group !== groupName)
                            readonly property int headerHeight: headed ? LauncherState.groupHeaderHeight : 0

                            width: ListView.view.width
                            height: LauncherState.rowHeight + headerHeight

                            Text {
                                textFormat: Text.PlainText
                                visible: row.headed
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.top: parent.top
                                text: row.groupName === "favorites"
                                      ? UiState.tr("Избранное", "Favorites")
                                      : (row.groupName === "suggestions"
                                         ? UiState.tr("Предложения", "Suggestions")
                                         : (row.groupName === "fallback"
                                            ? UiState.tr("Запасные команды", "Fallback commands")
                                            : (row.groupName === "files"
                                               ? UiState.tr("Файлы", "Files")
                                               : (row.groupName === "games"
                                              ? UiState.tr("Игры Steam", "Steam games")
                                              : (row.groupName === "recent"
                                                  ? UiState.tr("Недавние", "Recent")
                                                  : (row.groupName === "pinned"
                                               ? UiState.tr("Закреплённые", "Pinned")
                                               : (row.groupName === "history"
                                                  ? UiState.tr("История", "History")
                                                  : UiState.tr("Приложения и команды", "Applications and commands"))))))))
                                color: Theme.dim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: row.headerHeight
                                radius: Theme.radius(10)
                                readonly property bool selected: row.ListView.isCurrentItem

                                color: selected
                                       ? Theme.launcherSelection
                                       : (rowMouse.containsMouse
                                          ? Theme.surfaceHover
                                          : (row.modelData.type === "calc"
                                             ? Theme.surfaceHover
                                             : Theme.surfaceInput))

                                border.width: selected ? 2 : (row.modelData.type === "calc" ? 1 : 0)
                                border.color: selected ? Theme.accent : Theme.borderStrong

                                Rectangle {
                                    visible: parent.selected
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 3
                                    width: 3
                                    height: parent.height * 0.5
                                    radius: width / 2
                                    color: Theme.accent
                                }
                            }

                            Rectangle {
                                visible: String(row.modelData.color || "").length > 0
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: row.headerHeight / 2
                                anchors.leftMargin: 9
                                width: 28
                                height: 28
                                radius: Theme.radius(8)
                                color: String(row.modelData.color || "transparent")
                                border.width: 1
                                border.color: Theme.borderStrong
                            }

                            AppIcon {
                                id: iconBox

                                visible: String(row.modelData.color || "").length === 0 && String(row.modelData.emoji || "").length === 0
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: row.headerHeight / 2
                                anchors.leftMargin: 9
                                size: LauncherState.denseRows ? 22 : 28
                                name: String(row.modelData.icon || "")
                            }

                            Text {
                                textFormat: Text.PlainText
                                visible: String(row.modelData.emoji || "").length > 0
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: row.headerHeight / 2
                                anchors.leftMargin: 9
                                width: 28
                                horizontalAlignment: Text.AlignHCenter
                                text: String(row.modelData.emoji || "")
                                font.pixelSize: 22
                            }

                            GridLayout {
                                anchors.left: iconBox.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: row.modelData.type === "calc" ? 135 : 10
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: row.headerHeight / 2
                                columns: LauncherState.denseRows ? 2 : 1
                                rowSpacing: 0
                                columnSpacing: 10

                                Text {
                                    textFormat: Text.PlainText
                                    Layout.fillWidth: true

                                    text: row.modelData.title
                                    color: row.modelData.type === "calc"
                                           ? Theme.accent
                                           : Theme.fg

                                    font.family: Theme.fontFamily
                                    font.pixelSize: row.modelData.type === "calc"
                                                     ? 14
                                                     : 13

                                    font.weight: (row.modelData.type === "calc") ? Theme.boldWeight : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Text {
                                    textFormat: Text.PlainText
                                    Layout.fillWidth: !LauncherState.denseRows
                                    Layout.maximumWidth: LauncherState.denseRows ? 200 : -1

                                    visible: row.modelData.type !== "calc"

                                    text: row.modelData.type === "app"
                                          ? (row.modelData.detail || row.modelData.subtitle || "")
                                          : (row.modelData.place || row.modelData.subtitle || "")
                                    color: Theme.dim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                textFormat: Text.PlainText
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: row.headerHeight / 2
                                anchors.rightMargin: 10

                                visible: row.modelData.type === "calc"

                                text: UiState.tr("Enter — копировать", "Enter — copy")
                                color: Theme.dim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: rowMouse

                                anchors.fill: parent
                                anchors.topMargin: row.headerHeight
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                onEntered:
                                    LauncherState.selected = row.index

                                onClicked:
                                    LauncherState.activate(row.modelData)
                            }
                        }
                    }

                    LauncherPreview {
                        visible: popup.previewShown
                        Layout.preferredWidth: popup.previewShown ? 330 : 0
                        Layout.fillHeight: true
                        item: LauncherState.current
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.popupBorder
                }

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true

                    text: LauncherState.argTarget
                          ? (LauncherState.argError.length > 0
                             ? LauncherState.argError
                             : LauncherState.argHint.length > 0
                             ? LauncherState.argHint
                             : LauncherState.argumentSummary() + "    " + LauncherState.tabHint() + UiState.tr("Enter — выполнить, Esc — отмена", "Enter — run, Esc — cancel"))
                          : LauncherState.aliasTarget
                          ? (LauncherState.aliasProblem.length > 0
                             ? LauncherState.aliasProblemText()
                             : UiState.tr("Enter — сохранить (пусто — убрать), Esc — отмена", "Enter — save (empty removes), Esc — cancel"))
                          : (LauncherState.itemConfirm.length > 0
                             ? UiState.tr("Enter ещё раз — подтвердить: ", "Enter again to confirm: ") + (LauncherState.current ? LauncherState.current.title : "") + UiState.tr("    Esc — отмена", "    Esc — cancel")
                          : LauncherState.current
                             ? "Enter — " + (LauncherState.current.primaryLabel || UiState.tr("Открыть", "Open")) + "    Ctrl+K — " + UiState.tr("Действия", "Actions")
                             : "")
                    color: LauncherState.aliasProblem.length > 0 || LauncherState.argError.length > 0 ? Theme.accent : Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            LauncherActions {
                id: actionPanel

                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 12
                anchors.bottomMargin: 30
            }
        }
    }

    HyprlandFocusGrab {
        windows: [popup]
        active: UiState.launcherOpen
        onCleared: UiState.launcherOpen = false
    }
}
