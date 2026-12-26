import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Item {
    id: box

    property var results: []
    property string searchText: ""
    readonly property bool searching: searchText.trim().length > 0
    property bool inResults: false

    signal searchEdited(string text)
    signal resultRequested(var result)

    function syncFocus() {
        let found = false
        for (let i = 0; i < resultRepeater.count; ++i) {
            const it = resultRepeater.itemAt(i)
            if (it && it.activeFocus)
                found = true
        }
        inResults = found
    }

    function focusSearch() {
        field.focusInput()
    }

    function leave() {
        box.forceActiveFocus()
    }

    function finish() {
        searchEdited("")
        leave()
    }

    function follow(item) {
        const top = item.y
        const low = item.y + item.height - resultFlick.height
        if (resultFlick.contentY > top)
            resultFlick.contentY = top
        else if (resultFlick.contentY < low)
            resultFlick.contentY = low
    }

    implicitHeight: 32

    Keys.onEscapePressed: (event) => {
        if (!box.searching && !box.inResults) {
            event.accepted = false
            return
        }
        box.finish()
        event.accepted = true
    }

    MouseArea {
        z: -1
        x: -10000
        y: -10000
        width: 20000
        height: 20000
        enabled: field.inputFocused || box.inResults
        acceptedButtons: Qt.AllButtons
        onPressed: (mouse) => {
            box.leave()
            mouse.accepted = false
        }
    }

    KitField {
        id: field

        objectName: "navSearch"
        anchors.fill: parent
        placeholder: UiState.tr("Найти настройку (Ctrl+K)", "Find a setting (Ctrl+K)")
        text: box.searchText
        onEdited: (value) => box.searchEdited(value)
        onAccepted: {
            if (box.searching && box.results.length > 0)
                box.resultRequested(box.results[0])
        }

        Keys.onDownPressed: (event) => {
            const first = resultRepeater.itemAt(0)
            if (first)
                first.forceActiveFocus()
            event.accepted = true
        }

        Keys.onEscapePressed: (event) => {
            if (box.searching) {
                box.searchEdited("")
                event.accepted = true
            } else {
                box.leave()
                event.accepted = true
            }
        }

        KitIconButton {
            objectName: "navSearchClear"
            visible: box.searching
            activeFocusOnTab: false
            width: 28
            height: 28
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            name: UiState.tr("Очистить", "Clear")
            glyph: "󰅖"
            onClicked: box.finish()
        }
    }

    Rectangle {
        id: panel

        visible: box.searching && (field.inputFocused || box.inResults)
        z: 30
        anchors.top: field.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.min(360, resultColumn.implicitHeight + 12)
        radius: Theme.radius(12)
        color: Theme.popupBg
        border.width: 1
        border.color: Theme.popupBorder
        clip: true

        Flickable {
            id: resultFlick

            anchors.fill: parent
            anchors.margins: 6
            clip: true
            contentWidth: width
            contentHeight: resultColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: resultColumn

                width: parent.width
                spacing: 2

                Repeater {
                    id: resultRepeater

                    model: box.searching ? box.results : []

                    delegate: SettingsNavItem {
                        id: resultRow

                        required property var modelData
                        required property int index

                        objectName: modelData.kind === "setting" ? "navSetting_" + index : "navResult_" + modelData.id
                        label: UiState.tr(modelData.ru, modelData.en)
                        subtitle: UiState.tr(modelData.sectionRu, modelData.sectionEn)
                        icon: modelData.icon
                        onActivated: box.resultRequested(modelData)
                        onActiveFocusChanged: {
                            box.syncFocus()
                            if (activeFocus)
                                box.follow(resultRow)
                        }
                    }
                }

                Text {
                    visible: box.searching && box.results.length === 0
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Layout.bottomMargin: 6
                    text: UiState.tr("Ничего не найдено", "Nothing found")
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }
            }
        }
    }
}
