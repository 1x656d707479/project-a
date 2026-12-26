import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Rectangle {
    id: bar

    property var sections: []
    property string currentSection: ""
    property string currentPage: ""
    readonly property var mainSections: sections.filter(s => s.bottom !== true)
    readonly property var bottomSections: sections.filter(s => s.bottom === true)

    signal sectionRequested(string id)
    signal pageRequested(string id)

    width: 270
    color: Theme.surfaceInput

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ScrollBoost {}
            interactive: false
            clip: true
            contentWidth: width
            contentHeight: navColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: navColumn

                width: parent.width
                spacing: 2

                Repeater {
                    model: bar.mainSections

                    delegate: SettingsNavItem {
                        required property var modelData

                        objectName: "navSection_" + modelData.id
                        label: UiState.tr(modelData.ru, modelData.en)
                        icon: modelData.icon
                        current: bar.currentSection === modelData.id
                        onActivated: bar.sectionRequested(modelData.id)
                    }
                }
            }
        }

        Repeater {
            model: bar.bottomSections

            delegate: SettingsNavItem {
                required property var modelData

                objectName: "navSection_" + modelData.id
                label: UiState.tr(modelData.ru, modelData.en)
                icon: modelData.icon
                current: bar.currentSection === modelData.id
                onActivated: bar.sectionRequested(modelData.id)
            }
        }
    }
}
