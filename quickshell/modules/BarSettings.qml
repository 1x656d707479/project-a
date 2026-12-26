pragma Singleton
import QtQuick
import "AppSettings.qml"

Item {
    id: root

    readonly property int minHeight: 28
    readonly property int maxHeight: 96
    readonly property int defaultHeight: 44
    readonly property var heightPresets: [32, 36, 40, 44, 48]
    readonly property var rightStyles: ["groups", "one", "flat"]
    readonly property var powerPositions: ["left", "right", "none"]

    property int barHeight: defaultHeight
    property string rightStyle: "groups"
    property string powerPosition: "left"

    readonly property int groupHeight: barHeight - 12
    readonly property int buttonSize: barHeight - 20
    readonly property int groupRadius: 8
    readonly property int buttonRadius: 6
    readonly property int groupPadding: 4
    readonly property int groupGap: 2
    readonly property int titleMaxWidth: 280

    function clampHeight(value) {
        const n = Math.round(Number(value))
        if (!isFinite(n))
            return defaultHeight
        return Math.max(minHeight, Math.min(maxHeight, n))
    }

    function setBarHeight(value) {
        barHeight = clampHeight(value)
        save()
    }

    function setRightStyle(value) {
        if (rightStyles.indexOf(value) < 0)
            return
        rightStyle = value
        save()
    }

    function setPowerPosition(value) {
        if (powerPositions.indexOf(value) < 0)
            return
        powerPosition = value
        save()
    }

    function save() {
        AppSettings.set("bar", { barHeight: barHeight, rightStyle: rightStyle, powerPosition: powerPosition })
    }

    function restore() {
        const stored = AppSettings.get("bar", null)
        if (!stored || typeof stored !== "object")
            return
        if (stored.barHeight !== undefined)
            barHeight = clampHeight(stored.barHeight)
        if (rightStyles.indexOf(stored.rightStyle) >= 0)
            rightStyle = stored.rightStyle
        if (powerPositions.indexOf(stored.powerPosition) >= 0)
            powerPosition = stored.powerPosition
    }

    Connections {
        target: AppSettings

        function onLoadedChanged() {
            root.restore()
        }
    }

    Component.onCompleted: {
        if (AppSettings.loaded)
            restore()
    }
}
