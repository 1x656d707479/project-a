import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Item {
    id: tabs

    property var pages: []
    property string current: ""

    signal picked(string id)

    visible: pages.length > 1
    implicitHeight: visible ? 46 : 0

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.popupBorder
    }

    RowLayout {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        x: 20
        spacing: 4

        Repeater {
            model: tabs.pages

            delegate: KitTab {
                required property var modelData

                objectName: "navTab_" + modelData.id
                Layout.topMargin: 6
                label: UiState.tr(modelData.ru, modelData.en)
                picked: tabs.current === modelData.id
                onClicked: tabs.picked(modelData.id)
            }
        }
    }
}
