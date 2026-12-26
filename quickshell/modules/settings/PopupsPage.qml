import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitPage {
    id: page

    readonly property var groups: [
        { id: "audio", title: UiState.tr("Звук", "Sound"), height: 312, choices: [
            { id: "rows", title: UiState.tr("Строки-ползунки", "Slider rows"), source: "../AudioViewRows.qml", values: { audio: audioDemo }, width: 362 },
            { id: "mixer", title: UiState.tr("Микшер", "Mixer"), source: "../AudioViewMixer.qml", values: { audio: audioDemo }, width: 362 },
            { id: "tabs", title: UiState.tr("Крупно и вкладки", "Large with tabs"), source: "../AudioViewTabs.qml", values: { audio: audioDemo }, width: 362 }
        ] },
        { id: "launcher", title: UiState.tr("Лаунчер", "Launcher"), height: 230, choices: [
            { id: "current", title: UiState.tr("Список с превью", "List with preview"), source: "../LauncherSketch.qml", values: { variant: "current" }, width: 330 },
            { id: "dense", title: UiState.tr("Две колонки, плотнее", "Two columns, dense"), source: "../LauncherSketch.qml", values: { variant: "dense" }, width: 330 },
            { id: "single", title: UiState.tr("Одна колонка", "One column"), source: "../LauncherSketch.qml", values: { variant: "single" }, width: 260 }
        ] },
        { id: "media", title: UiState.tr("Медиа", "Media"), height: 340, choices: [
            { id: "side", title: UiState.tr("Обложка слева", "Cover on the left"), source: "../MediaViewSide.qml", values: { media: mediaDemo }, width: 436 },
            { id: "cover", title: UiState.tr("Обложка крупно", "Large cover"), source: "../MediaViewCover.qml", values: { media: mediaDemo }, width: 246 },
            { id: "bar", title: UiState.tr("Тонкая полоса", "Thin bar"), source: "../MediaViewBar.qml", values: { media: mediaDemo }, width: 396 }
        ] },
        { id: "wifi", title: "Wi-Fi", height: 290, choices: [
            { id: "short", title: UiState.tr("Список", "List"), source: "../WifiView.qml", values: { wifi: wifiDemo, dense: false }, width: 316 },
            { id: "dense", title: UiState.tr("Плотный", "Dense"), source: "../WifiView.qml", values: { wifi: wifiDemo, dense: true }, width: 276 }
        ] },
        { id: "bluetooth", title: "Bluetooth", height: 320, choices: [
            { id: "list", title: UiState.tr("Список с зарядом", "List with battery"), source: "../BluetoothViewList.qml", values: { bt: btDemo }, width: 316 },
            { id: "circles", title: UiState.tr("Кружки", "Circles"), source: "../BluetoothViewCircles.qml", values: { bt: btDemo }, width: 316 }
        ] },
        { id: "brightness", title: UiState.tr("Яркость", "Brightness"), height: 110, choices: [
            { id: "scale", title: UiState.tr("Число и шкала", "Number and scale"), source: "../BrightnessViewScale.qml", values: { light: lightDemo }, width: 276 },
            { id: "line", title: UiState.tr("Одна строка", "One line"), source: "../BrightnessViewLine.qml", values: { light: lightDemo }, width: 276 }
        ] },
        { id: "power", title: UiState.tr("Режим питания", "Power profile"), height: 170, choices: [
            { id: "buttons", title: UiState.tr("Три кнопки", "Three buttons"), source: "../PowerViewButtons.qml", values: { power: powerDemo }, width: 306 },
            { id: "list", title: UiState.tr("Список", "List"), source: "../PowerViewList.qml", values: { power: powerDemo }, width: 236 }
        ] },
        { id: "calendar", title: UiState.tr("Календарь", "Calendar"), height: 260, choices: [
            { id: "month", title: UiState.tr("Дата и месяц", "Date and month"), source: "../CalendarViewMonth.qml", values: { calendar: calendarDemo }, width: 296 },
            { id: "wide", title: UiState.tr("Две колонки", "Two columns"), source: "../CalendarViewWide.qml", values: { calendar: calendarDemo }, width: 416 }
        ] },
        { id: "session", title: UiState.tr("Меню питания", "Power menu"), height: 220, choices: [
            { id: "list", title: UiState.tr("Список с клавишами", "List with keys"), source: "../SessionViewList.qml", values: {}, width: 210 },
            { id: "tiles", title: UiState.tr("Плитки", "Tiles"), source: "../SessionViewTiles.qml", values: {}, width: 210 }
        ] }
    ]

    title: UiState.tr("Всплывающие окна", "Popup windows")
    subtitle: UiState.tr("Как выглядят окна, которые открываются из панели.", "The look of the windows that open from the bar.")

    AudioSample {
        id: audioDemo
    }

    MediaSample {
        id: mediaDemo
    }

    WifiSample {
        id: wifiDemo
    }

    BluetoothSample {
        id: btDemo
    }

    BrightnessSample {
        id: lightDemo
    }

    PowerSample {
        id: powerDemo
    }

    CalendarModel {
        id: calendarDemo
    }

    Repeater {
        model: page.groups

        KitSection {
            id: section

            required property var modelData

            title: modelData.title

            Flow {
                Layout.fillWidth: true
                spacing: 16

                Repeater {
                    model: section.modelData.choices

                    PopupChoice {
                        required property var modelData

                        objectName: "popupView_" + section.modelData.id + "_" + modelData.id
                        title: modelData.title
                        source: modelData.source
                        values: modelData.values
                        viewWidth: modelData.width
                        previewHeight: section.modelData.height
                        picked: PopupStyle.view(section.modelData.id) === modelData.id
                        onChosen: PopupStyle.setView(section.modelData.id, modelData.id)
                    }
                }
            }
        }
    }
}
