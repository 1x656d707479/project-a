import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: show

    readonly property var manager: WallpaperManager
    readonly property var images: {
        const rev = WallpaperLibrary.revision
        return WallpaperLibrary.entries.filter(e => e.type === "static")
    }
    readonly property int chosen: manager.slideshowEntries.length

    function minutesLabel(minutes) {
        if (minutes < 60)
            return minutes === 1 ? UiState.tr("Каждую минуту", "Every minute") : UiState.tr("Каждые " + minutes + " минут", "Every " + minutes + " minutes")
        if (minutes === 1440)
            return UiState.tr("Раз в день", "Once a day")
        const hours = minutes / 60
        return hours === 1 ? UiState.tr("Каждый час", "Every hour") : UiState.tr("Каждые " + hours + " ч", "Every " + hours + " h")
    }

    function labels() {
        return manager.slideshowMinuteOptions.map(m => minutesLabel(m))
    }

    function selectAll(on) {
        const ids = on ? show.images.map(e => e.id) : []
        manager.slideshowIds = ids
        manager.persistState()
    }

    Layout.fillWidth: true
    spacing: 12

    KitSection {
        title: UiState.tr("Слайд-шоу", "Slideshow")

        KitRow {
            title: UiState.tr("Менять обои автоматически", "Change the wallpaper automatically")
            hint: show.chosen < 2
                ? UiState.tr("Отметьте минимум две картинки ниже.", "Select at least two pictures below.")
                : UiState.tr("Выбрано картинок: ", "Pictures chosen: ") + show.chosen

            KitSwitch {
                objectName: "slideshowEnabled"
                checked: show.manager.slideshowEnabled
                onToggled: (value) => show.manager.setSlideshowEnabled(value)
            }
        }

        KitRow {
            title: UiState.tr("Как часто менять", "How often")
            active: show.manager.slideshowEnabled

            KitDropdown {
                objectName: "slideshowInterval"
                Layout.preferredWidth: 220
                Layout.preferredHeight: 34
                options: show.labels()
                value: show.minutesLabel(show.manager.slideshowMinutes)
                onPicked: (name) => show.manager.setSlideshowMinutes(show.manager.slideshowMinuteOptions[show.labels().indexOf(name)])
            }
        }

        KitRow {
            title: UiState.tr("Порядок", "Order")
            active: show.manager.slideshowEnabled

            RowLayout {
                spacing: 6

                KitChip {
                    objectName: "slideshowSequence"
                    label: UiState.tr("По кругу", "In turn")
                    picked: show.manager.slideshowOrder === "sequence"
                    onClicked: show.manager.setSlideshowOrder("sequence")
                }

                KitChip {
                    objectName: "slideshowRandom"
                    label: UiState.tr("Случайно", "Random")
                    picked: show.manager.slideshowOrder === "random"
                    onClicked: show.manager.setSlideshowOrder("random")
                }
            }
        }

        KitRow {
            objectName: "slideshowNow"
            title: UiState.tr("Сменить сейчас", "Change now")
            hint: UiState.tr("Показывает следующую картинку, не дожидаясь таймера.", "Shows the next picture without waiting for the timer.")
            interactive: true
            active: show.chosen >= 2
            chevron: true
            onActivated: show.manager.slideshowNext()
        }
    }

    KitSection {
        title: UiState.tr("Картинки для показа", "Pictures to show")

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "slideshowAdd"
                label: UiState.tr("Добавить картинку…", "Add a picture…")
                primary: true
                onClicked: show.manager.openPicker()
            }

            KitButton {
                objectName: "slideshowAll"
                label: UiState.tr("Выбрать все", "Select all")
                onClicked: show.selectAll(true)
            }

            KitButton {
                objectName: "slideshowNone"
                label: UiState.tr("Снять выбор", "Clear")
                onClicked: show.selectAll(false)
            }

            Item {
                Layout.fillWidth: true
            }
        }

        KitNote {
            visible: show.images.length === 0
            text: UiState.tr("В библиотеке пока нет статичных картинок. Добавьте их кнопкой выше.", "The library has no still pictures yet. Add some with the button above.")
        }

        Flow {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: show.images

                delegate: Rectangle {
                    id: tile

                    required property var modelData
                    required property int index
                    readonly property bool on: show.manager.isInSlideshow(modelData.id)

                    objectName: "slideTile" + index
                    width: 132
                    height: 88
                    radius: Theme.radius(10)
                    color: Theme.surfaceRow
                    border.width: activeFocus ? 2 : (on ? 2 : 1)
                    border.color: activeFocus || on ? Theme.accent : Theme.popupBorder
                    activeFocusOnTab: true

                    function flip() {
                        show.manager.toggleSlideshowId(modelData.id)
                    }

                    Keys.onReturnPressed: flip()
                    Keys.onEnterPressed: flip()
                    Keys.onSpacePressed: flip()

                    Image {
                        anchors.fill: parent
                        anchors.margins: 3
                        source: tile.modelData.thumb
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 264
                        sourceSize.height: 176
                        opacity: tile.on ? 1 : 0.55
                    }

                    Rectangle {
                        visible: tile.on
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        width: 22
                        height: 22
                        radius: width / 2
                        color: Theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "󰄬"
                            color: Theme.bg
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            tile.forceActiveFocus()
                            tile.flip()
                        }
                    }
                }
            }
        }
    }
}
