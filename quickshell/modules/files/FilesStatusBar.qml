import QtQuick
import QtQuick.Layouts
import "../"
import "FilesState.qml"
import "FilesOps.qml"
import "FilesStyle.qml"

Item {
    id: root

    required property var manager
    property bool expanded: false

    readonly property var job: FilesOps.activeJob
    readonly property var shown: FilesOps.shownJobs
    readonly property bool hasJobs: shown.length > 0

    implicitHeight: 24
    z: 3

    function actionTitle(action) {
        switch (action) {
        case "copy": return UiState.tr("Копирование", "Copying")
        case "move": return UiState.tr("Перемещение", "Moving")
        case "trash": return UiState.tr("В корзину", "To trash")
        case "delete": return UiState.tr("Удаление", "Deleting")
        case "compress": return UiState.tr("Архивация", "Archiving")
        case "extract": return UiState.tr("Распаковка", "Extracting")
        case "rename": return UiState.tr("Переименование", "Renaming")
        case "mkdir": return UiState.tr("Новая директория", "New directory")
        case "mkfile": return UiState.tr("Новый файл", "New file")
        default: return action
        }
    }

    function durationText(seconds) {
        const d = FilesPaths.durationParts(seconds)
        if (d.unit === "few")
            return UiState.tr("несколько секунд", "a few seconds")
        if (d.unit === "s")
            return d.a + UiState.tr(" с", " s")
        if (d.unit === "min")
            return d.a + UiState.tr(" мин", " min")
        return d.a + UiState.tr(" ч ", " h ") + d.b + UiState.tr(" мин", " min")
    }

    function percent(item) {
        return item.total > 0 ? Math.max(0, Math.min(1, item.done / item.total)) : -1
    }

    function etaText(item) {
        if (item.state !== "running" || item.eta < 0)
            return ""
        return UiState.tr("осталось ~", "about ") + durationText(item.eta) + UiState.tr("", " left")
    }

    function detailText(item) {
        if (item.state === "queued")
            return UiState.tr("В очереди", "Queued")
        if (item.state === "failed")
            return item.error
        const parts = []
        if (item.state === "running") {
            if (item.total > 0)
                parts.push(FilesPaths.humanSize(item.done) + UiState.tr(" из ", " of ") + FilesPaths.humanSize(item.total))
            else if (item.done > 0)
                parts.push(UiState.tr("обработано ", "processed ") + FilesPaths.humanSize(item.done))
            else
                parts.push(UiState.tr("подготовка…", "preparing…"))
            if (item.speed > 1)
                parts.push(FilesPaths.humanSpeed(item.speed))
            const eta = etaText(item)
            if (eta.length > 0)
                parts.push(eta)
        } else {
            const seconds = Math.max(0, (item.finishedAt - item.startedAt) / 1000)
            parts.push(item.partial ? UiState.tr("выполнено частично", "partly done") : UiState.tr("готово", "done"))
            if (seconds >= 1)
                parts.push(durationText(seconds))
            if (item.summary.length > 0)
                parts.push(item.summary)
        }
        return parts.join(" · ")
    }

    function glyph(item) {
        if (item.state === "running")
            return "▶"
        if (item.state === "queued")
            return "…"
        if (item.state === "failed")
            return "✗"
        return item.partial ? "!" : "✓"
    }

    function tone(item) {
        if (item.state === "failed")
            return Theme.danger
        if (item.state === "done")
            return item.partial ? Theme.warn : Theme.ok
        return Theme.accent
    }

    function summaryText() {
        const j = FilesOps.activeJob
        if (j) {
            const p = percent(j)
            const extra = FilesOps.queuedCount > 0 ? "  +" + FilesOps.queuedCount : ""
            return actionTitle(j.action) + (p >= 0 ? " " + Math.round(p * 100) + "%" : "") + (j.speed > 1 ? " · " + FilesPaths.humanSpeed(j.speed) : "") + extra
        }
        if (FilesOps.failedCount > 0)
            return UiState.tr("Ошибок: ", "Failed: ") + FilesOps.failedCount
        return UiState.tr("Выполнено: ", "Finished: ") + FilesOps.finishedCount
    }

    Rectangle {
        id: panel

        anchors.right: parent.right
        anchors.bottom: bar.top
        anchors.bottomMargin: 6
        width: Math.min(root.width, 520)
        height: Math.min(300, panelColumn.implicitHeight + 20)
        visible: root.expanded && root.hasJobs
        radius: FilesStyle.radius(12)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: panelColumn

            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: UiState.tr("Операции", "Operations") + "  ·  " + UiState.tr("в работе: ", "active: ") + FilesOps.runningCount + UiState.tr(", в очереди: ", ", queued: ") + FilesOps.queuedCount
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Theme.boldWeight
                }

                Text {
                    textFormat: Text.PlainText
                    visible: FilesOps.finishedCount > 0
                    text: UiState.tr("Очистить завершённые", "Clear finished")
                    color: clearMouse.containsMouse ? Theme.accent : FilesStyle.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11

                    MouseArea {
                        id: clearMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: FilesOps.clearFinished()
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    text: "×"
                    color: FilesStyle.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 16

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.expanded = false
                    }
                }
            }

            ListView {
                id: jobList

                ScrollBoost {}

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(240, contentHeight)
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: root.shown.slice().reverse()

                delegate: Rectangle {
                    id: card

                    required property var modelData

                    readonly property real fraction: root.percent(modelData)

                    width: jobList.width
                    height: cardColumn.implicitHeight + 14
                    radius: FilesStyle.radius(9)
                    color: Theme.surfaceRow

                    ColumnLayout {
                        id: cardColumn

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 7
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                textFormat: Text.PlainText
                                text: root.glyph(card.modelData)
                                color: root.tone(card.modelData)
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Theme.boldWeight
                            }

                            Text {
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                text: root.actionTitle(card.modelData.action)
                                    + (card.modelData.itemCount > 1 && card.modelData.state === "running" ? " · " + card.modelData.itemIndex + "/" + card.modelData.itemCount : "")
                                    + (card.modelData.current.length > 0 && card.modelData.state === "running" ? " · " + card.modelData.current : "")
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                elide: Text.ElideMiddle
                            }

                            Text {
                                textFormat: Text.PlainText
                                visible: card.modelData.state === "queued"
                                text: "×"
                                color: Theme.dim
                                font.family: Theme.fontFamily
                                font.pixelSize: 15

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -5
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: FilesOps.cancelQueued(card.modelData.id)
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 5
                            visible: card.modelData.state === "running"
                            radius: height / 2
                            color: Theme.surfaceStrong
                            clip: true

                            Rectangle {
                                visible: card.fraction >= 0
                                height: parent.height
                                width: parent.width * Math.max(0, card.fraction)
                                radius: height / 2
                                color: Theme.accent
                            }

                            Rectangle {
                                id: sweep

                                visible: card.fraction < 0
                                height: parent.height
                                width: parent.width * 0.25
                                radius: height / 2
                                color: Theme.accent

                                SequentialAnimation on x {
                                    running: sweep.visible && root.expanded
                                    loops: Animation.Infinite

                                    NumberAnimation { from: 0; to: sweep.parent.width * 0.75; duration: 900; easing.type: Easing.InOutQuad }
                                    NumberAnimation { from: sweep.parent.width * 0.75; to: 0; duration: 900; easing.type: Easing.InOutQuad }
                                }
                            }
                        }

                        Text {
                            textFormat: Text.PlainText
                            Layout.fillWidth: true
                            text: root.detailText(card.modelData)
                            color: card.modelData.state === "failed" ? Theme.danger : FilesStyle.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        id: bar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 24
        spacing: 12

        Text {
            textFormat: Text.PlainText
            text: UiState.tr("Элементов: ", "Items: ") + root.manager.itemCount
            color: FilesStyle.textDim
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Text {
            textFormat: Text.PlainText
            visible: root.manager.selectionText.length > 0
            text: root.manager.selectionText
            color: FilesStyle.text
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Text {
            textFormat: Text.PlainText
            visible: FilesState.clipboardPaths.length > 0
            text: (FilesState.clipboardMode === "cut" ? UiState.tr("Вырезано: ", "Cut: ") : UiState.tr("Скопировано: ", "Copied: ")) + FilesState.clipboardPaths.length
            color: FilesStyle.accent
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Item {
            Layout.fillWidth: true
        }

        Text {
            textFormat: Text.PlainText
            visible: FilesOps.error.length > 0
            text: FilesOps.error
            color: Theme.danger
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
            Layout.maximumWidth: 360

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: FilesOps.clearMessages()
            }
        }

        Text {
            textFormat: Text.PlainText
            visible: FilesOps.error.length === 0 && FilesOps.message.length > 0 && !root.job
            text: FilesOps.message
            color: FilesStyle.textDim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            elide: Text.ElideRight
            Layout.maximumWidth: 360
        }

        Rectangle {
            visible: root.hasJobs
            Layout.preferredHeight: 20
            Layout.preferredWidth: queueRow.implicitWidth + 16
            radius: FilesStyle.radius(7)
            color: queueMouse.containsMouse || root.expanded ? Theme.surfaceHover : Theme.surfaceRaised

            Row {
                id: queueRow

                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    visible: !!root.job
                    anchors.verticalCenter: parent.verticalCenter
                    width: 54
                    height: 4
                    radius: height / 2
                    color: Theme.surfaceStrong

                    Rectangle {
                        height: parent.height
                        width: parent.width * (root.job ? Math.max(0.06, root.percent(root.job)) : 0)
                        radius: height / 2
                        color: Theme.accent
                    }
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.summaryText()
                    color: FilesOps.failedCount > 0 && !root.job ? Theme.danger : Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Theme.boldWeight
                }

                Text {
                    textFormat: Text.PlainText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.expanded ? "▾" : "▴"
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            MouseArea {
                id: queueMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.expanded = !root.expanded
            }
        }
    }
}
