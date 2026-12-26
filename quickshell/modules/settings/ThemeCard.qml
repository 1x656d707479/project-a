import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

Rectangle {
    id: card

    property string name: ""
    property var variants: ({})
    readonly property var halves: ["dark", "light"].filter(b => variants[b] !== undefined)
    readonly property var accentColors: halves.length > 0 ? variants[halves[0]] : ({})
    property bool builtIn: false
    property bool current: false
    property string suffix: ""

    signal useRequested()
    signal moreRequested()

    function tone(map, key) {
        return map && Theme.validColor(map[key]) ? map[key] : Theme.surfaceStrong
    }

    Layout.fillWidth: true
    Layout.alignment: Qt.AlignTop
    implicitHeight: info.y + info.implicitHeight + 12
    radius: Theme.radius(14)
    color: "transparent"
    border.width: current ? 2 : 0
    border.color: Theme.accent

    Item {
        id: preview

        objectName: "themePreview_" + card.suffix
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 1
        height: 86

        Row {
            anchors.fill: parent

            Repeater {
                model: card.halves

                delegate: Item {
                    id: half

                    required property string modelData
                    required property int index
                    readonly property var map: card.variants[modelData]

                    objectName: "themeHalf_" + card.suffix + "_" + modelData
                    width: preview.width / Math.max(1, card.halves.length)
                    height: preview.height

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius(13)
                        color: card.tone(half.map, "bg")
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Theme.radius(13) + 1
                        color: card.tone(half.map, "bg")
                    }

                    Rectangle {
                        visible: half.index > 0
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Theme.radius(13) + 1
                        color: card.tone(half.map, "bg")
                    }

                    Rectangle {
                        visible: half.index < card.halves.length - 1
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Theme.radius(13) + 1
                        color: card.tone(half.map, "bg")
                    }

                    Rectangle {
                        x: 6
                        y: 6
                        width: parent.width - 12
                        height: 14
                        radius: Theme.radius(8)
                        color: card.tone(half.map, "barBg")
                        border.width: 1
                        border.color: card.tone(half.map, "popupBorder")
                    }

                    Rectangle {
                        x: 10
                        y: 26
                        width: parent.width - 20
                        height: 40
                        radius: Theme.radius(8)
                        color: card.tone(half.map, "popupBg")
                        border.width: 1
                        border.color: card.tone(half.map, "popupBorder")

                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.5
                            height: 10
                            radius: height / 2
                            color: card.tone(half.map, "surfaceSelected")
                        }
                    }

                    Rectangle {
                        x: 14
                        y: parent.height - 14
                        width: 40
                        height: 6
                        radius: height / 2
                        color: card.tone(half.map, "accent")
                    }
                }
            }
        }

    }

    ColumnLayout {
        id: info

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        y: preview.height + 12
        spacing: 6

        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: card.current || card.builtIn

            Rectangle {
                visible: card.current
                width: currentLabel.implicitWidth + 16
                height: 22
                radius: height / 2
                color: Theme.accent

                Text {
                    id: currentLabel

                    anchors.centerIn: parent
                    text: UiState.tr("Выбрана", "In use")
                    color: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }

            Rectangle {
                visible: card.builtIn
                width: builtLabel.implicitWidth + 16
                height: 22
                radius: height / 2
                color: Theme.surfaceRaised

                Text {
                    id: builtLabel

                    anchors.centerIn: parent
                    text: UiState.tr("Встроенная", "Built in")
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }

        Text {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: card.name
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Theme.boldWeight
            elide: Text.ElideRight
        }

        Row {
            spacing: 4

            Text {
                text: (card.halves.length > 1 ? UiState.tr("Тёмная и светлая", "Dark and light") : (card.halves[0] === "light" ? UiState.tr("Только светлая", "Light only") : UiState.tr("Только тёмная", "Dark only"))) + UiState.tr(" · акцент ", " · accent ")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Text {
                text: "●"
                color: card.tone(card.accentColors, "accent")
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            KitButton {
                objectName: "themeUse_" + card.suffix
                label: card.current ? UiState.tr("Выбрана", "In use") : UiState.tr("Выбрать", "Use")
                primary: !card.current
                active: !card.current
                onClicked: card.useRequested()
            }

            KitButton {
                objectName: "themeMore_" + card.suffix
                label: "⋯"
                onClicked: card.moreRequested()
            }

            Item {
                Layout.fillWidth: true
            }
        }
    }
}
