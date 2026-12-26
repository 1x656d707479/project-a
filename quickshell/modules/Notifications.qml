import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

import "."
import "system"
import "kit"
import "BarPlace.qml"

Item {
    id: root

    property var anchorWindow

    readonly property bool popupOpen: UiState.notificationsOpen

    readonly property var popupWindow: notificationPopup

    readonly property bool focusSuppressed: NotificationSettings.suppressed

    readonly property bool popupsEnabled: NotificationSettings.popupsEnabled
    readonly property int notificationCount: notificationServer.trackedNotifications.values.length

    readonly property int toastCap: 30
    readonly property int toastDrop: NotificationSettings.atTop && !NotificationSettings.atLeft && UiState.rightPopupHeight > 0
        ? UiState.rightPopupHeight + Theme.toastEdge
        : 0
    readonly property int screenHeight: root.anchorWindow && root.anchorWindow.screen ? root.anchorWindow.screen.height : 1080
    property int frontCardHeight: Theme.toastCardHeight
    property bool stackExpanded: false
    readonly property int toastAvail: Math.max(160, root.screenHeight - BarSettings.barHeight - Theme.toastEdge - Theme.toastInset)
    readonly property int toastViewMax: Math.max(120, root.toastAvail - root.toastDrop)
    readonly property int toastCount: toastModel.count
    readonly property int naturalToastHeight: toastModel.count > 0 ? (toastModel.count - 1) * (Theme.toastCardHeight + Theme.toastGap) + root.frontCardHeight : 0
    readonly property bool toastOverflow: root.naturalToastHeight > root.toastViewMax
    readonly property bool toastThreshold: NotificationSettings.collapseAt > 0 && toastModel.count > NotificationSettings.collapseAt
    readonly property bool stackNeeded: toastModel.count > 1 && (root.toastOverflow || root.toastThreshold)
    readonly property bool compressed: root.stackNeeded && !root.stackExpanded
    readonly property int toastStrip: toastModel.count > 1
        ? Math.round(Math.max(28, Math.min(44, (root.toastViewMax - root.frontCardHeight) / (toastModel.count - 1))))
        : Theme.toastCardHeight
    readonly property double startMs: Date.now()
    property var arrivals: ({})
    property int arrivalRevision: 0
    property double nowMs: Date.now()
    property var openGroups: ({})

    function toggleGroup(app) {
        const next = Object.assign({}, openGroups)
        if (next[app])
            delete next[app]
        else
            next[app] = true
        openGroups = next
    }
    readonly property int trackedCap: 200
    readonly property var groups: notificationPopup.visible ? root.buildGroups(notificationServer.trackedNotifications.values, root.arrivalRevision) : []

    property int nextToastId: 1
    property int expandedToastId: 0
    property var toastObjects: ({})
    property var toastHide: ({})

    ListModel {
        id: toastModel

        onCountChanged: {
            NotificationSettings.liveToasts = count
            if (count === 0)
                root.frontCardHeight = Theme.toastCardHeight
        }
    }

    onNotificationCountChanged: NotificationSettings.trackedCount = root.notificationCount

    implicitWidth: notificationButton.implicitWidth
    implicitHeight: notificationButton.implicitHeight

    function openCenter() {
        const wasOpen = UiState.notificationsOpen
        UiState.closePopups()
        UiState.notificationsOpen = !wasOpen
    }

    function closeCenter() {
        UiState.notificationsOpen = false
    }

    function safeImageSource(raw) {
        const value = String(raw || "")
        if (value.length === 0 || value.length > 1024)
            return ""

        if (value.startsWith("image://"))
            return value.startsWith("image://qsimage/") || value.startsWith("image://icon/") ? value : ""

        const hasScheme = /^[A-Za-z][A-Za-z0-9+.-]*:/.test(value)
        if (value.startsWith("file://") || value.startsWith("/")) {
            const path = value.startsWith("file://") ? value.slice(7) : value
            if (!path.startsWith("/") || path.indexOf("..") >= 0 || /[?#\u0000-\u001f]/.test(path))
                return ""
            return /\.(png|jpe?g|svg|svgz|webp|gif|bmp|xpm|ico)$/i.test(path) ? "file://" + path : ""
        }

        if (hasScheme || value.length > 120)
            return ""

        return Quickshell.iconPath(value, true)
    }

    function iconSourceFor(name) {
        return root.safeImageSource(name)
    }

    function notificationIconSource(notification) {
        if (!notification)
            return ""

        const names = [String(notification.appIcon || "")]

        const desktopId = String(notification.desktopEntry || "")
        const appName = String(notification.appName || "")

        let entry = null
        try {
            if (desktopId.length > 0)
                entry = DesktopEntries.byId(desktopId) || DesktopEntries.heuristicLookup(desktopId)
            if (!entry && appName.length > 0)
                entry = DesktopEntries.heuristicLookup(appName)
        } catch (e) {
            entry = null
        }

        if (entry)
            names.push(String(entry.icon || ""))

        names.push(desktopId)
        names.push(appName.toLowerCase())
        names.push(appName.toLowerCase().replace(/\s+/g, "-"))

        for (const name of names) {
            const source = root.iconSourceFor(name)
            if (source.length > 0)
                return source
        }

        return ""
    }

    function notificationImageSource(notification) {
        if (!notification)
            return ""

        return root.safeImageSource(notification.image)
    }

    function toastIndex(tid) {
        for (let i = 0; i < toastModel.count; ++i) {
            if (toastModel.get(i).tid === tid)
                return i
        }
        return -1
    }

    function liveToastCount() {
        let count = 0
        for (let i = 0; i < toastModel.count; ++i) {
            if (!toastModel.get(i).closing)
                ++count
        }
        return count
    }

    function toastIdFor(notification) {
        if (!notification)
            return 0

        for (let i = 0; i < toastModel.count; ++i) {
            const item = toastModel.get(i)
            if (!item.closing && root.toastObjects[item.tid] === notification)
                return item.tid
        }
        return 0
    }

    function urgencyName(notification) {
        if (notification.urgency === NotificationUrgency.Critical)
            return "critical"
        return notification.urgency === NotificationUrgency.Low ? "low" : "normal"
    }

    function closeOldestToast() {
        for (let i = 0; i < toastModel.count; ++i) {
            if (!toastModel.get(i).closing) {
                toastModel.setProperty(i, "closing", true)
                return true
            }
        }
        return false
    }

    function arrivalOf(notification) {
        const t = root.arrivals[notification.id]
        return t === undefined ? root.startMs : t
    }

    function noteArrival(notification) {
        const ids = notificationServer.trackedNotifications.values.map(n => String(n.id))
        const next = {}
        ids.forEach(id => {
            if (root.arrivals[id] !== undefined)
                next[id] = root.arrivals[id]
        })
        next[String(notification.id)] = Date.now()
        root.arrivals = next
        root.arrivalRevision += 1
    }

    function buildGroups(values, revision) {
        const groups = []
        for (let i = 0; i < values.length; ++i) {
            const n = values[i]
            const app = String(n.appName || "")
            let g = groups.find(x => x.app === app)
            if (!g) {
                g = { app: app, items: [], newest: 0 }
                groups.push(g)
            }
            const t = root.arrivalOf(n)
            g.items.push({ notif: n, arrived: t })
            if (t > g.newest)
                g.newest = t
        }
        groups.forEach(g => g.items.sort((a, b) => b.arrived - a.arrived))
        groups.sort((a, b) => b.newest - a.newest)
        return groups
    }

    function trimTracked() {
        const values = notificationServer.trackedNotifications.values
        if (values.length <= root.trackedCap)
            return
        const list = values.slice().sort((a, b) => root.arrivalOf(a) - root.arrivalOf(b))
        for (let i = 0; i < list.length - root.trackedCap; ++i) {
            try {
                list[i].dismiss()
            } catch (e) {
            }
        }
    }

    function clearGroup(items) {
        const list = items.slice()
        list.forEach(item => root.dismissNotification(item.notif))
    }

    function enqueueToast(notification, decision) {
        if (!notification)
            return

        if (notification.lastGeneration)
            return

        if (!decision || !decision.show)
            return

        if (UiState.notificationsOpen)
            return

        if (root.toastIdFor(notification) !== 0)
            return

        while (root.liveToastCount() >= root.toastCap) {
            if (!root.closeOldestToast())
                break
        }

        const tid = root.nextToastId++
        root.toastObjects[tid] = notification
        root.toastHide[tid] = decision.hideBody === true

        toastModel.append({ tid: tid, closing: false })

        if (decision.sound)
            NotificationSettings.playSound()
    }

    function closeToast(tid) {
        const i = root.toastIndex(tid)
        if (i >= 0 && !toastModel.get(i).closing)
            toastModel.setProperty(i, "closing", true)

        if (root.expandedToastId === tid)
            root.expandedToastId = 0
    }

    function removeToast(tid) {
        const i = root.toastIndex(tid)
        if (i >= 0)
            toastModel.remove(i)

        delete root.toastObjects[tid]
        delete root.toastHide[tid]
    }

    onPopupsEnabledChanged: {
        if (!root.popupsEnabled)
            root.hideAllToasts(true)
    }

    onStackNeededChanged: {
        if (!root.stackNeeded)
            root.stackExpanded = false
    }

    function expandStack() {
        if (!root.stackNeeded)
            return
        root.stackExpanded = true
        Qt.callLater(() => {
            toastView.contentY = Math.max(0, toastView.contentHeight - toastView.height)
        })
    }

    function collapseStack() {
        root.stackExpanded = false
        root.expandedToastId = 0
    }

    function togglePopups() {
        if (root.focusSuppressed)
            return
        NotificationSettings.set("popupsEnabled", !NotificationSettings.popupsEnabled)
        if (!NotificationSettings.popupsEnabled)
            root.hideAllToasts(true)
    }

    function hideAllToasts(immediate) {
        root.expandedToastId = 0
        root.stackExpanded = false

        if (immediate) {
            toastModel.clear()
            root.toastObjects = ({})
            root.toastHide = ({})
            return
        }

        for (let i = 0; i < toastModel.count; ++i)
            toastModel.setProperty(i, "closing", true)
    }

    function toggleToastExpanded(tid) {
        root.expandedToastId = root.expandedToastId === tid ? 0 : tid
    }

    function dismissNotification(notification) {
        if (!notification)
            return

        const tid = root.toastIdFor(notification)
        if (tid !== 0)
            root.closeToast(tid)

        try {
            notification.dismiss()
        } catch (e) {
        }
    }

    function clearAll() {
        root.hideAllToasts(true)

        const values = notificationServer.trackedNotifications.values
        const list = []
        for (let i = 0; i < values.length; ++i)
            list.push(values[i])

        for (const notification of list) {
            try {
                notification.dismiss()
            } catch (e) {
            }
        }
    }

    function defaultAction(notification) {
        if (!notification || !notification.actions)
            return null

        const list = notification.actions
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && String(list[i].identifier) === "default")
                return list[i]
        }
        return null
    }

    function focusApplication(notification) {
        Quickshell.execDetached([
            PaBin.path,
            "notification-open",
            String(notification.appName || ""),
            String(notification.desktopEntry || "")
        ])
    }

    function openNotification(notification) {
        if (!notification)
            return

        const action = root.defaultAction(notification)
        if (action) {
            try {
                action.invoke()
            } catch (e) {
            }
        }

        root.focusApplication(notification)
        root.dismissNotification(notification)
        UiState.notificationsOpen = false
    }

    NotificationServer {
        id: notificationServer

        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false

        imageSupported: true
        bodyImagesSupported: false
        actionIconsSupported: false

        actionsSupported: true
        inlineReplySupported: false

        persistenceSupported: true
        keepOnReload: false

        onNotification: notification => {
            root.noteArrival(notification)
            notification.tracked = true
            root.trimTracked()
            const appName = String(notification.appName || "")
            const decision = NotificationSettings.decide(appName, root.urgencyName(notification))
            NotificationSettings.noteApp(appName)
            if (decision.block) {
                try {
                    notification.dismiss()
                } catch (e) {
                }
                return
            }
            root.enqueueToast(notification, decision)
        }
    }

    Connections {
        target: UiState

        function onNotificationsOpenChanged() {
            if (UiState.notificationsOpen)
                root.hideAllToasts(false)
        }
    }

    onFocusSuppressedChanged: {
        if (focusSuppressed)
            hideAllToasts(true)
    }

    Item {
        id: notificationButton

        implicitWidth: notificationIcon.implicitWidth
        implicitHeight: notificationIcon.implicitHeight

        readonly property bool muted: root.focusSuppressed || !root.popupsEnabled

        Text {
            id: notificationIcon

            textFormat: Text.PlainText
            text: {
                if (root.focusSuppressed)
                    return "󰂛"

                if (!root.popupsEnabled)
                    return "󰪑"

                if (root.notificationCount > 0)
                    return "󰂞"

                return "󰂜"
            }

            color: {
                if (UiState.notificationsOpen)
                    return Theme.accent

                if (root.focusSuppressed)
                    return Theme.warn

                if (!root.popupsEnabled)
                    return root.notificationCount > 0 ? Theme.fg : Theme.dim

                return Theme.fg
            }

            font.family: Theme.fontFamily
            font.pixelSize: Theme.iconSize
        }

        Rectangle {
            visible: root.notificationCount > 0

            width: Math.max(16, notificationCount.implicitWidth + 8)
            height: 16
            radius: Theme.radius(8)
            z: 2

            color: notificationButton.muted ? Theme.warn : Theme.accent
            border.width: 2
            border.color: Theme.popupBg

            anchors.right: notificationIcon.right
            anchors.top: notificationIcon.top
            anchors.rightMargin: -7
            anchors.topMargin: -7

            Text {
                id: notificationCount

                textFormat: Text.PlainText
                anchors.centerIn: parent

                text: root.notificationCount > 9 ? "9+" : String(root.notificationCount)

                color: Theme.bg
                font.family: Theme.fontFamily
                font.pixelSize: 8
                font.weight: Theme.boldWeight
            }
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            onClicked: root.openCenter()
        }
    }

    Timer {
        interval: 30000
        running: notificationPopup.visible
        repeat: true
        onTriggered: root.nowMs = Date.now()
    }

    PopupWindow {
        id: notificationPopup

        readonly property bool filled: root.notificationCount > 0
        readonly property int emptyHeight: 98
        readonly property int fullHeight: Math.max(emptyHeight, root.screenHeight - BarPlace.below(root.anchorWindow) - (Theme.screenBorderEnabled && !BarPlace.coveredBy(root.anchorWindow) ? Theme.screenBorderWidth : 0))

        visible: frame.open || frame.progress > 0.001
        grabFocus: false

        anchor.window: root.anchorWindow
        anchor.rect.x: root.anchorWindow
            ? root.anchorWindow.width - 1 + BarPlace.bleed(root.anchorWindow)
            : 0
        anchor.rect.y: BarPlace.below(root.anchorWindow) - 1
        anchor.rect.width: 1
        anchor.rect.height: 1
        anchor.edges: Edges.Bottom | Edges.Right
        anchor.gravity: Edges.Bottom | Edges.Left
        anchor.adjustment: PopupAdjustment.None

        readonly property int wantedHeight: filledBody.headHeight + notificationList.contentHeight + 42
        readonly property bool reachesBottom: filled && wantedHeight >= fullHeight

        implicitWidth: 360 + Theme.fillet
        implicitHeight: filled ? Math.min(fullHeight, wantedHeight + Theme.fillet) : emptyHeight + Theme.fillet
        color: "transparent"

        onVisibleChanged: if (visible) root.nowMs = Date.now()

        PopupFrame {
            id: frame

            anchors.fill: parent
            rightSide: true
            slide: notificationPopup.reachesBottom
            toBottom: notificationPopup.reachesBottom
            cornerRadius: notificationPopup.reachesBottom && Theme.screenBorderEnabled && !BarPlace.coveredBy(root.anchorWindow) ? Theme.screenCornerRadius : 0
            open: UiState.notificationsOpen

            ColumnLayout {
                visible: !notificationPopup.filled
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 14
                height: notificationPopup.emptyHeight - 28
                spacing: 8

                Text {
                    objectName: "notifEmpty"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.focusSuppressed
                        ? UiState.tr("Уведомления подавлены режимом концентрации", "Notifications are suppressed by Focus mode")
                        : UiState.tr("Нет уведомлений", "No notifications")
                    color: Theme.dim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                KitButton {
                    objectName: "notifEmptyToggle"
                    Layout.alignment: Qt.AlignHCenter
                    visible: !root.focusSuppressed
                    label: root.popupsEnabled ? UiState.tr("Отключить уведомления", "Turn notifications off") : UiState.tr("Включить уведомления", "Turn notifications on")
                    onClicked: root.togglePopups()
                }
            }

            ColumnLayout {
                id: filledBody

                readonly property int headHeight: 35 + (focusBanner.visible ? 37 : 0)

                visible: notificationPopup.filled
                anchors.fill: parent
                anchors.margins: 14
                anchors.rightMargin: Math.max(14, frame.cornerRadius)
                anchors.bottomMargin: notificationPopup.reachesBottom ? Math.max(14, frame.cornerRadius) : 14 + Theme.fillet
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 35
                    spacing: 8

                    ColumnLayout {
                        spacing: 0

                        Text {
                            textFormat: Text.PlainText
                            text: UiState.tr("Уведомления", "Notifications")
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.weight: Theme.boldWeight
                        }

                        Text {
                            textFormat: Text.PlainText
                            text: root.notificationCount + " " + UiState.tr("в списке", "in list")
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    KitButton {
                        objectName: "notifClearAll"
                        danger: true
                        label: UiState.tr("Очистить всё", "Clear all")
                        onClicked: root.clearAll()
                    }

                    Rectangle {
                        id: popupsToggle

                        objectName: "notifPopupsToggle"
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 26
                        radius: Theme.radius(8)
                        activeFocusOnTab: !root.focusSuppressed
                        border.width: activeFocus ? 2 : 0
                        border.color: Theme.accent
                        Accessible.role: Accessible.Button
                        Accessible.name: UiState.tr("Всплывающие уведомления", "Toast notifications")

                        function toggle() {
                            root.togglePopups()
                        }

                        Keys.onReturnPressed: popupsToggle.toggle()
                        Keys.onEnterPressed: popupsToggle.toggle()
                        Keys.onSpacePressed: popupsToggle.toggle()

                        color: root.focusSuppressed
                            ? Theme.surfaceRaised
                            : (root.popupsEnabled ? Theme.accent : Theme.surfaceRaised)

                        opacity: root.focusSuppressed ? 0.72 : 1.0

                        Text {
                            textFormat: Text.PlainText
                            anchors.centerIn: parent
                            text: root.focusSuppressed
                                ? UiState.tr("Фокус", "Focus")
                                : (root.popupsEnabled ? UiState.tr("Вкл", "On") : UiState.tr("Выкл", "Off"))
                            color: root.popupsEnabled && !root.focusSuppressed
                                ? Theme.bg
                                : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.weight: Theme.boldWeight
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.focusSuppressed

                            onClicked: popupsToggle.toggle()
                        }
                    }
                }

                Rectangle {
                    id: focusBanner

                    visible: root.focusSuppressed || !root.popupsEnabled
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? 29 : 0
                    radius: Theme.radius(8)
                    color: root.focusSuppressed ? Theme.surfaceDanger : Theme.surface

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        spacing: 7

                        Text {
                            textFormat: Text.PlainText
                            text: root.focusSuppressed ? "󰒲" : "󰪑"
                            color: root.focusSuppressed ? Theme.warn : Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            textFormat: Text.PlainText
                            Layout.fillWidth: true
                            text: root.focusSuppressed
                                ? UiState.tr("Концентрация активна · всплывающие уведомления подавлены", "Focus mode is active · toast notifications are suppressed")
                                : UiState.tr("Всплывающие окна выключены · уведомления сохраняются в списке", "Toast notifications are disabled · notifications stay in the list")
                            color: root.focusSuppressed ? Theme.warn : Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }

                ListView {
                    id: notificationList

                    objectName: "notifList"

                    ScrollBoost {}

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 12
                    model: root.groups
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height

                    delegate: NotificationGroup {
                        required property var modelData

                        width: ListView.view ? ListView.view.width : 0
                        height: implicitHeight
                        appName: modelData.app
                        items: modelData.items
                        expanded: root.openGroups[modelData.app] === true
                        onToggleRequested: root.toggleGroup(modelData.app)
                        iconSource: {
                            const first = modelData.items[0].notif
                            const icon = root.notificationIconSource(first)
                            return icon !== "" ? icon : root.notificationImageSource(first)
                        }
                        nowMs: root.nowMs
                        onOpenRequested: notif => root.openNotification(notif)
                        onDismissRequested: notif => {
                            root.dismissNotification(notif)
                            notificationList.forceActiveFocus()
                        }
                        onClearRequested: root.clearGroup(modelData.items)
                        onRowFocused: item => {
                            const top = item.mapToItem(notificationList.contentItem, 0, 0).y
                            const bottom = top + item.height
                            if (top < notificationList.contentY)
                                notificationList.contentY = Math.max(0, top - 4)
                            else if (bottom > notificationList.contentY + notificationList.height)
                                notificationList.contentY = Math.min(Math.max(0, notificationList.contentHeight - notificationList.height), bottom - notificationList.height + 4)
                        }
                    }
                }
            }
        }
    }

    PanelWindow {
        id: toastPopup

        screen: root.anchorWindow ? root.anchorWindow.screen : null
        visible: toastModel.count > 0 && root.popupsEnabled

        anchors {
            top: NotificationSettings.atTop
            bottom: !NotificationSettings.atTop
            left: NotificationSettings.atLeft
            right: !NotificationSettings.atLeft
        }

        margins {
            top: NotificationSettings.atTop ? BarPlace.barBottom(screen ? screen.name : "", BarSettings.barHeight) + Theme.toastEdge : 0
            bottom: NotificationSettings.atTop ? 0 : Theme.toastInset
            left: NotificationSettings.atLeft ? Theme.toastInset : 0
            right: NotificationSettings.atLeft ? 0 : Theme.toastInset
        }

        exclusionMode: ExclusionMode.Ignore
        focusable: root.stackExpanded
        aboveWindows: true
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell:notification-toasts"
        WlrLayershell.keyboardFocus: root.stackExpanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        implicitWidth: Theme.toastWidth
        implicitHeight: toastModel.count > 0 ? root.toastAvail : 1

        mask: Region { item: toastView }

        Item {
            id: toastKeys

            objectName: "toastKeys"
            anchors.fill: parent
            focus: root.stackExpanded
            Keys.onEscapePressed: root.collapseStack()
        }

        Timer {
            id: stackIdle

            interval: viewHover.hovered ? 120000 : 20000
            running: root.stackExpanded
            repeat: false
            onTriggered: root.collapseStack()
        }

        Flickable {
            id: toastView

            objectName: "toastView"

            ScrollBoost {}

            width: Theme.toastWidth
            height: Math.min(toastColumn.height, root.toastViewMax)
            y: NotificationSettings.atTop ? root.toastDrop : toastPopup.height - height
            contentWidth: width
            contentHeight: toastColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: root.stackExpanded && contentHeight > height

            onContentYChanged: stackIdle.restart()

            onContentHeightChanged: {
                if (!root.stackExpanded)
                    contentY = Math.max(0, contentHeight - height)
            }

            HoverHandler {
                id: viewHover

                onHoveredChanged: stackIdle.restart()
            }

            Column {
                id: toastColumn

                width: Theme.toastWidth
                spacing: root.compressed ? root.toastStrip - Theme.toastCardHeight : Theme.toastGap

                Behavior on spacing {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                Repeater {
                    model: toastModel

                    delegate: NotificationToast {
                        required property int index

                        depth: toastModel.count - 1 - index
                        held: root.stackExpanded
                        notif: root.toastObjects[tid]
                        expanded: root.expandedToastId === tid && (depth === 0 || root.stackExpanded)
                        hideBody: root.toastHide[tid] === true
                        iconSource: root.notificationIconSource(notif)
                        imageSource: root.notificationImageSource(notif)

                        onTimeout: root.closeToast(tid)
                        onDismissRequested: root.dismissNotification(notif)
                        onOpenRequested: root.openNotification(notif)
                        onToggleRequested: {
                            if (root.compressed && depth > 0)
                                root.expandStack()
                            else
                                root.toggleToastExpanded(tid)
                        }
                        onCardHeightChanged: {
                            if (depth === 0) {
                                NotificationSettings.cardHeight = cardHeight
                                root.frontCardHeight = cardHeight
                            }
                        }
                        onDepthChanged: {
                            if (depth === 0)
                                root.frontCardHeight = cardHeight
                            else if (root.expandedToastId === tid && !root.stackExpanded)
                                root.expandedToastId = 0
                        }
                        onRemoved: root.removeToast(tid)
                    }
                }
            }
        }
    }
}
