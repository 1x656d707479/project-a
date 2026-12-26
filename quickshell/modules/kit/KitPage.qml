import QtQuick
import QtQuick.Layouts
import "../"

Flickable {
    id: page

    ScrollBoost {}

    property string title: ""
    property string subtitle: ""
    property var crumbs: []
    property bool canGoBack: false
    readonly property bool navigable: crumbs.length > 0 || canGoBack
    property real edge: 20
    property real stickyHeight: 0
    property real pad: 18
    property real maxContentWidth: 100000
    property bool showHeader: true
    default property alias content: column.data

    signal backRequested()
    signal crumbActivated(int index)

    clip: true
    interactive: false
    contentWidth: width
    contentHeight: column.implicitHeight + pad * 2
    boundsBehavior: Flickable.StopAtBounds

    readonly property var focusedItem: page.Window.activeFocusItem

    onFocusedItemChanged: followFocus()

    function followFocus() {
        const item = focusedItem
        if (!item || !visible || item.height > height * 0.8)
            return
        let node = item.parent
        while (node && node !== column)
            node = node.parent
        if (!node)
            return
        const at = item.mapToItem(page.contentItem, 0, 0).y
        const top = at - stickyHeight - 24
        const low = at + item.height + 24 - height
        if (contentY <= top + 24 && contentY >= low - 24)
            return
        revealMove.to = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY > top ? top : low))
        revealMove.restart()
    }

    onCanGoBackChanged: {
        if (canGoBack && visible)
            page.forceActiveFocus()
    }

    function matchesTarget(item, target) {
        const names = [item.title, item.label]
        for (let i = 0; i < names.length; ++i) {
            if (typeof names[i] === "string" && names[i].length > 0 && (names[i] === target.ru || names[i] === target.en))
                return true
        }
        return false
    }

    function findTarget(item, target) {
        const kids = item.children || []
        for (let i = 0; i < kids.length; ++i) {
            const kid = kids[i]
            if (kid === column)
                continue
            if ((kid.title !== undefined || kid.label !== undefined) && kid.width > 0 && matchesTarget(kid, target))
                return kid
            const deeper = findTarget(kid, target)
            if (deeper)
                return deeper
        }
        return null
    }

    function revealNow() {
        const target = UiState.settingsRevealTarget
        if (!target || !visible)
            return
        const item = findTarget(column, target)
        if (!item) {
            revealTries += 1
            if (revealTries > 15)
                UiState.settingsRevealTarget = null
            else
                revealTimer.restart()
            return
        }
        UiState.settingsRevealTarget = null
        revealTries = 0
        revealItem = item
        let node = item
        let opened = false
        while (node && node !== column) {
            if (node.foldable === true && node.open === false) {
                node.open = true
                opened = true
            }
            node = node.parent
        }
        revealSettle.interval = opened ? 320 : 30
        revealSettle.restart()
    }

    function revealScroll() {
        const item = revealItem
        if (!item)
            return
        const p = item.mapToItem(page.contentItem, 0, 0)
        const wanted = Math.max(0, Math.min(Math.max(0, contentHeight - height), p.y - Math.max(height * 0.3, stickyHeight + 24)))
        revealMove.to = wanted
        revealMove.restart()
        revealPulseTimer.interval = Math.abs(wanted - contentY) > 2 ? 300 : 10
        revealPulseTimer.restart()
    }

    function revealPulse() {
        const item = revealItem
        if (!item)
            return
        const p = item.mapToItem(page.contentItem, 0, 0)
        activePulse = pulseFactory.createObject(page.contentItem, { x: p.x - 6, y: p.y - 4, width: item.width + 12, height: item.height + 8 })
        revealItem = null
    }

    property int revealTries: 0
    property var revealItem: null
    property var activePulse: null

    function cancelReveal() {
        revealTimer.stop()
        revealSettle.stop()
        revealPulseTimer.stop()
        revealMove.stop()
        revealItem = null
        if (activePulse) {
            activePulse.destroy()
            activePulse = null
        }
    }

    Connections {
        target: UiState

        function onSettingsRevealSerialChanged() {
            page.cancelReveal()
            page.revealTries = 0
            revealTimer.restart()
        }
    }

    Component.onCompleted: {
        if (UiState.settingsRevealTarget)
            revealTimer.restart()
    }

    Timer {
        id: revealTimer

        interval: 140
        onTriggered: page.revealNow()
    }

    Timer {
        id: revealSettle

        onTriggered: page.revealScroll()
    }

    Timer {
        id: revealPulseTimer

        onTriggered: page.revealPulse()
    }

    NumberAnimation {
        id: revealMove

        target: page
        property: "contentY"
        duration: 280
        easing.type: Easing.InOutCubic
    }

    Component {
        id: pulseFactory

        KitPulse {}
    }

    Keys.onEscapePressed: (event) => {
        if (page.canGoBack) {
            page.backRequested()
            event.accepted = true
        } else {
            event.accepted = false
        }
    }

    ColumnLayout {
        id: column

        x: Math.max(page.edge, (page.width - page.maxContentWidth) / 2)
        y: page.pad
        width: Math.min(page.width - page.edge * 2, page.maxContentWidth)
        spacing: 12

        KitPageHeader {
            visible: page.showHeader && page.navigable
            title: page.title
            subtitle: page.subtitle
            crumbs: page.crumbs
            canGoBack: page.canGoBack
            onBackRequested: page.backRequested()
            onCrumbActivated: (index) => page.crumbActivated(index)
        }

        ColumnLayout {
            visible: page.showHeader && !page.navigable && page.title.length > 0
            Layout.fillWidth: true
            spacing: 4

            Text {
                textFormat: Text.PlainText
                text: page.title
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 20
                font.weight: Theme.boldWeight
            }

            Text {
                textFormat: Text.PlainText
                visible: page.subtitle.length > 0
                Layout.fillWidth: true
                text: page.subtitle
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.popupBorder
            }
        }
    }
}
