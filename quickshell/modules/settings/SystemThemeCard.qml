import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Rectangle {
    id: card

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + 24
    radius: Theme.radius(13)
    color: Theme.surfaceRow

    component Toggle: RowLayout {
        id: row

        property string label: ""
        property string description: ""
        property bool on: false

        signal toggled(bool value)

        Layout.fillWidth: true
        spacing: 10

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: row.label
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Theme.boldWeight
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: row.description.length > 0
                text: row.description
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
            color: row.on ? Theme.accent : Theme.surfaceRaised

            Rectangle {
                width: 16
                height: 16
                radius: width / 2
                y: 3
                x: row.on ? parent.width - width - 3 : 3
                color: row.on ? Theme.bg : Theme.fg
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: row.toggled(!row.on)
            }
        }
    }

    component Pick: ColumnLayout {
        id: pick

        property string label: ""
        property var options: []
        property string value: ""

        signal picked(string name)

        Layout.fillWidth: true
        spacing: 5

        Text {
            text: pick.label
            color: Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        KitDropdown {
            options: pick.options
            value: pick.value
            placeholder: UiState.tr("Нет доступных тем", "No themes found")
            onPicked: (name) => pick.picked(name)
        }
    }

    Component.onCompleted: SystemTheme.refresh()

    ColumnLayout {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: UiState.tr("Тема других приложений", "Theme of other applications")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Theme.boldWeight
            }

            Text {
                Layout.fillWidth: true
                text: SystemTheme.light ? UiState.tr("сейчас светлая", "now light") : UiState.tr("сейчас тёмная", "now dark")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }

        Toggle {
            label: UiState.tr("Менять светлую/тёмную тему системы вместе с Project A", "Switch the system light/dark theme together with Project A")
            description: UiState.tr("Задаёт color-scheme (gsettings): его читают GTK4/libadwaita, Firefox, Chromium и другие через портал настроек.",
                                    "Sets color-scheme (gsettings): GTK4/libadwaita, Firefox, Chromium and others read it through the settings portal.")
            on: SystemTheme.enabled
            onToggled: (value) => { SystemTheme.enabled = value }
        }

        Toggle {
            visible: SystemTheme.enabled
            label: UiState.tr("GTK3: менять тему по имени", "GTK3: switch the theme by name")
            description: UiState.tr("Для приложений, которые не читают color-scheme.", "For applications that do not read color-scheme.")
            on: SystemTheme.gtkEnabled
            onToggled: (value) => { SystemTheme.gtkEnabled = value }
        }

        Pick {
            visible: SystemTheme.enabled && SystemTheme.gtkEnabled
            label: UiState.tr("Светлая тема GTK", "Light GTK theme")
            options: SystemTheme.gtkThemes
            value: SystemTheme.gtkLight
            onPicked: (name) => { SystemTheme.gtkLight = name }
        }

        Pick {
            visible: SystemTheme.enabled && SystemTheme.gtkEnabled
            label: UiState.tr("Тёмная тема GTK", "Dark GTK theme")
            options: SystemTheme.gtkThemes
            value: SystemTheme.gtkDark
            onPicked: (name) => { SystemTheme.gtkDark = name }
        }

        Toggle {
            visible: SystemTheme.enabled
            label: UiState.tr("Qt: менять тему Kvantum", "Qt: switch the Kvantum theme")
            description: UiState.tr("Нужны kvantummanager и стиль kvantum в qt6ct.", "Needs kvantummanager and the kvantum style in qt6ct.")
            on: SystemTheme.qtEnabled
            onToggled: (value) => { SystemTheme.qtEnabled = value }
        }

        Pick {
            visible: SystemTheme.enabled && SystemTheme.qtEnabled
            label: UiState.tr("Светлая тема Kvantum", "Light Kvantum theme")
            options: SystemTheme.qtThemes
            value: SystemTheme.qtLight
            onPicked: (name) => { SystemTheme.qtLight = name }
        }

        Pick {
            visible: SystemTheme.enabled && SystemTheme.qtEnabled
            label: UiState.tr("Тёмная тема Kvantum", "Dark Kvantum theme")
            options: SystemTheme.qtThemes
            value: SystemTheme.qtDark
            onPicked: (name) => { SystemTheme.qtDark = name }
        }

        Text {
            Layout.fillWidth: true
            visible: SystemTheme.enabled && (SystemTheme.status.length > 0 || SystemTheme.error.length > 0)
            text: SystemTheme.error.length > 0 ? SystemTheme.error : SystemTheme.status
            color: SystemTheme.error.length > 0 ? Theme.danger : Theme.dim
            font.family: Theme.fontFamily
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Rectangle {
            visible: SystemTheme.enabled
            Layout.preferredHeight: 32
            Layout.preferredWidth: applyLabel.implicitWidth + 28
            radius: Theme.radius(10)
            color: applyMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised

            Text {
                id: applyLabel

                anchors.centerIn: parent
                text: UiState.tr("Применить сейчас", "Apply now")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Theme.boldWeight
            }

            MouseArea {
                id: applyMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: SystemTheme.apply(true)
            }
        }
    }
}
