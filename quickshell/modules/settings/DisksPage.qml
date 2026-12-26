import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

KitPage {
    id: page

    readonly property var cameraUsers: Privacy.videoApps.filter(name => name !== "v4l2-ctl")

    title: UiState.tr("Диски и камеры", "Disks & Cameras")
    subtitle: UiState.tr("Подключение и отключение накопителей (udisks) и настройки изображения камер (video4linux).",
                         "Mounting and unmounting drives (udisks) and the image settings of cameras (video4linux).")

    Component.onCompleted: {
        StorageSettings.watching = visible
        CameraSettings.watching = visible
    }
    onVisibleChanged: {
        StorageSettings.watching = visible
        CameraSettings.watching = visible
    }
    Component.onDestruction: {
        StorageSettings.watching = false
        CameraSettings.watching = false
    }

    KitNote {
        objectName: "disksError"
        visible: StorageSettings.lastError.length > 0
        text: StorageSettings.lastError
        color: Theme.danger
    }

    KitNote {
        visible: StorageSettings.failed
        text: UiState.tr("Список дисков недоступен (нужен lsblk из util-linux).", "The drive list is unavailable (lsblk from util-linux is required).")
        color: Theme.danger
    }

    Repeater {
        model: StorageSettings.disks

        KitCard {
            id: disk

            required property var modelData
            required property int index

            objectName: "disk" + index
            title: modelData.model
            hint: StorageSettings.formatSize(modelData.size) + (modelData.tran.length > 0 ? " · " + modelData.tran : "") + (modelData.removable ? " · " + UiState.tr("съёмный", "removable") : "")

            Repeater {
                model: disk.modelData.partitions

                ColumnLayout {
                    id: part

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: (part.modelData.depth > 0 ? "↳ " : "") + (part.modelData.label.length > 0 ? part.modelData.label : part.modelData.name) + (part.modelData.fstype.length > 0 ? "  ·  " + part.modelData.fstype : "") + (part.modelData.kind === "crypt" ? "  ·  " + UiState.tr("зашифрован", "encrypted") : "")
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: StorageSettings.formatSize(part.modelData.size) + (part.modelData.mountpoint.length > 0 ? "  ·  " + part.modelData.mountpoint : "  ·  " + UiState.tr("не подключён", "not mounted"))
                                    + (part.modelData.readOnly ? "  ·  " + UiState.tr("только чтение", "read only") : "")
                                color: Theme.dim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                            }
                        }

                        KitButton {
                            objectName: "diskMount" + disk.index + "_" + part.index
                            implicitHeight: 26
                            label: part.modelData.mountpoint.length > 0 ? UiState.tr("Отключить", "Unmount") : UiState.tr("Подключить", "Mount")
                            visible: part.modelData.mountable
                            active: part.modelData.mountpoint.length === 0 || !StorageSettings.isProtected(part.modelData)
                            onClicked: StorageSettings.act(part.modelData.mountpoint.length > 0 ? "unmount" : "mount", part.modelData.path)
                        }
                    }

                    Rectangle {
                        visible: part.modelData.mountpoint.length > 0 && part.modelData.size > 0
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: height / 2
                        color: Theme.popupBorder

                        Rectangle {
                            width: parent.width * Math.min(1, part.modelData.used / Math.max(1, part.modelData.used + part.modelData.avail))
                            height: parent.height
                            radius: height / 2
                            color: part.modelData.avail < part.modelData.size * 0.1 ? Theme.danger : Theme.accent
                        }
                    }
                }
            }

            KitButton {
                objectName: "diskEject" + disk.index
                visible: disk.modelData.removable
                label: UiState.tr("Безопасно извлечь", "Eject safely")
                onClicked: StorageSettings.eject(disk.modelData)
            }
        }
    }

    KitNote {
        visible: StorageSettings.loaded && StorageSettings.disks.length === 0
        text: UiState.tr("Накопители не найдены.", "No drives were found.")
    }

    KitNote {
        text: UiState.tr("Системные разделы (/, /boot, /home и подобные) отключить нельзя. Разметка и форматирование дисков здесь не делаются.",
                         "System partitions (/, /boot, /home and the like) cannot be unmounted. Partitioning and formatting are not done here.")
    }

    KitCard {
        objectName: "cameraCard"
        title: UiState.tr("Камеры", "Cameras")
        hint: CameraSettings.current ? CameraSettings.current.name : ""

        KitNote {
            visible: CameraSettings.loaded && CameraSettings.cameras.length === 0
            text: UiState.tr("Камеры не найдены.", "No cameras were found.")
        }

        KitNote {
            visible: CameraSettings.failed
            text: UiState.tr("Нужна программа v4l2-ctl (пакет v4l-utils).", "The program v4l2-ctl (package v4l-utils) is required.")
            color: Theme.danger
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: CameraSettings.cameras.length > 1

            Repeater {
                model: CameraSettings.cameras

                KitChip {
                    required property var modelData
                    required property int index

                    objectName: "camera" + index
                    label: modelData.name
                    picked: CameraSettings.current && CameraSettings.current.node === modelData.node
                    onClicked: CameraSettings.select(modelData.node)
                }
            }
        }

        KitNote {
            visible: page.cameraUsers.length > 0
            objectName: "cameraInUse"
            text: UiState.tr("Сейчас камеру используют: ", "The camera is in use by: ") + page.cameraUsers.join(", ")
            color: Theme.privacy
        }

        Repeater {
            model: CameraSettings.controls

            KitSwitchRow {
                id: boolControl

                required property var modelData

                visible: modelData.type === "bool"
                objectName: "cameraBool_" + modelData.name
                label: CameraSettings.label(modelData.name)
                checked: modelData.value !== 0
                active: !modelData.inactive
                onToggled: (value) => CameraSettings.setControl(modelData.name, value ? 1 : 0)
            }
        }

        Repeater {
            model: CameraSettings.controls

            KitSlider {
                id: intControl

                required property var modelData

                visible: modelData.type === "int"
                objectName: "cameraCtl_" + modelData.name
                label: CameraSettings.label(modelData.name)
                active: !modelData.inactive
                from: modelData.min
                to: modelData.max
                step: modelData.step
                value: modelData.value
                onMoved: (v) => CameraSettings.setControl(modelData.name, v)
            }
        }

        KitButton {
            objectName: "cameraReset"
            visible: CameraSettings.controls.length > 0
            label: UiState.tr("Вернуть настройки камеры по умолчанию", "Restore the camera defaults")
            onClicked: CameraSettings.resetControls()
        }

        KitNote {
            text: UiState.tr("Эти настройки хранит сама камера до её отключения от питания. Включить или выключить камеру здесь нельзя; о её использовании сообщает значок в панели.",
                             "The camera keeps these settings until it loses power. The camera cannot be switched on or off here; the bar icon shows when it is in use.")
        }
    }
}
