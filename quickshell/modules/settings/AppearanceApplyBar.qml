import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

Rectangle {
    id: bar

    signal saveAsRequested()

    readonly property bool themeSaved: Theme.savedByName(Theme.themeName) !== null

    implicitHeight: Math.max(52, row.implicitHeight + 20)
    color: Theme.barBg
    z: 6

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Theme.popupBorder
    }

    Flow {
        id: row

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 10

        Column {
            width: Math.max(200, row.width - buttons.width - 10)
            spacing: 2

            Text {
                width: parent.width
                text: UiState.tr("Есть неприменённые изменения", "There are unapplied changes")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
            }

            Text {
                objectName: "colorsDirty"
                width: parent.width
                text: AppearanceDraft.adaptiveWanted
                    ? UiState.tr("Цвета будут подбираться по обоям после «Применить».", "Colors will follow the wallpaper after Apply.")
                    : UiState.tr("«Применить» включает изменения в системе; файл темы не меняется.", "Apply puts the changes into the system; the theme file is not changed.")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Row {
            id: buttons

            spacing: 8

            KitButton {
                objectName: "colorsUpdateTheme"
                visible: bar.themeSaved
                label: UiState.tr("Обновить тему", "Update the theme")
                onClicked: {
                    const name = Theme.themeName
                    if (Theme.updateSaved(name, AppearanceDraft.themeObject(name)))
                        AppearanceDraft.apply()
                }
            }

            KitButton {
                objectName: "colorsSaveAs"
                label: UiState.tr("Сохранить как новую…", "Save as new…")
                onClicked: bar.saveAsRequested()
            }

            KitButton {
                objectName: "colorsDiscard"
                label: UiState.tr("Отменить", "Discard")
                onClicked: AppearanceDraft.discard()
            }

            KitButton {
                objectName: "colorsApply"
                label: UiState.tr("Применить", "Apply")
                primary: true
                onClicked: AppearanceDraft.apply()
            }
        }
    }
}
