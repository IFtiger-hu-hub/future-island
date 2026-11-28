import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import IslandKit 1.0

Window {
    id: root

    readonly property real uiScale: shell.uiScale

    width: Math.max(1140, shell.screenWidth)
    height: Math.min(shell.screenHeight, Math.ceil(424 * root.uiScale))
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint

    onWidthChanged: Qt.callLater(root.syncRegions)
    onHeightChanged: Qt.callLater(root.syncRegions)

    Binding {
        target: Theme
        property: "glassOpacity"
        value: shell.glassOpacity
    }

    // Shared quick focus timer state (used by BottomDockBar "▶ 开始" & compact island)
    property bool focusRunning: false
    property int focusRemainingSec: 25 * 60
    property string compactClockStr: ""

    property bool isEdgeDragging: false
    property real dragPreviewWidth: 1040

    readonly property real maxExpandedWidth: Math.max(520, root.width - 20)
    readonly property real minExpandedWidth: Math.min(maxExpandedWidth, Math.round(460 * root.uiScale))
    readonly property var currentPageWidgets: (widgets.allWidgets, widgets.widgetsForPage(shell.activePage))
    readonly property real autoContentWidth: {
        const list = currentPageWidgets || []
        let widgetsW = 480
        if (list.length > 0) {
            let sum = 32 + Math.max(0, list.length - 1) * 12
            for (let i = 0; i < list.length; ++i) {
                const w = list[i]
                const pref = Number(w.preferredWidth || 0)
                if (pref > 0) {
                    sum += pref
                } else {
                    sum += Math.max(165, Math.round(182 * (w.weight || 1.0)))
                }
            }
            widgetsW = sum
        }
        const dockCount = apps.dockApps ? apps.dockApps.length : 0
        const dockW = 210 + dockCount * 46
        const popoverW = shell.activePopover !== "" ? 780 : 0
        const unscaled = Math.max(widgetsW, dockW, popoverW, 480)
        return Math.max(minExpandedWidth, Math.min(maxExpandedWidth, Math.round(unscaled * root.uiScale)))
    }
    readonly property real expandedTargetWidth: {
        if (shell.widthMode === "full") {
            return maxExpandedWidth
        }
        if (shell.widthMode === "custom") {
            return Math.round(Math.max(minExpandedWidth, Math.min(maxExpandedWidth, shell.customWidth)))
        }
        return autoContentWidth
    }
    readonly property real expandedTargetHeight: Math.round(294 * root.uiScale)
    readonly property real expandedTargetY: Math.round(58 * root.uiScale)

    readonly property bool hasAmbientActivity: focusRunning || media.playing
    readonly property real compactWidth: Math.round((hasAmbientActivity ? 228 : 176) * root.uiScale)
    readonly property real toastProgressVal: (shell.toastData.progress !== undefined && shell.toastData.progress !== null)
                                             ? Number(shell.toastData.progress) : -1
    readonly property real toastTargetWidth: Math.round(Math.min(440, Math.max(256, toastRow.implicitWidth + 36)) * root.uiScale)
    readonly property real toastTargetHeight: Math.round((toastProgressVal >= 0 ? 52 : 42) * root.uiScale)

    function formatTime(sec) {
        const m = Math.floor(sec / 60)
        const s = sec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function updateCompactClock() {
        const now = new Date()
        const hh = now.getHours()
        const mm = now.getMinutes()
        compactClockStr = (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm
    }

    Timer {
        id: compactClockTimer
        interval: 15000
        repeat: true
        triggeredOnStart: true
        running: !shell.expanded && !shell.toastVisible
        onTriggered: root.updateCompactClock()
    }

    Timer {
        id: focusTickTimer
        interval: 1000
        repeat: true
        running: root.focusRunning
        onTriggered: {
            if (root.focusRemainingSec > 1) {
                root.focusRemainingSec -= 1
            } else {
                root.focusRunning = false
                root.focusRemainingSec = 25 * 60
                shell.pushToast({
                    title: "专注时间完成",
                    body: "已完成一个 25 分钟专注时段，休息一下吧",
                    icon: "✓",
                    ttl: 5000
                })
            }
        }
    }

    // Dual-axis staggered VSync-locked physics springs
    SpringValue {
        id: expandSpring
        target: shell.expanded ? 1.0 : 0.0
        stiffness: shell.expanded ? 320.0 : 420.0
        damping: shell.expanded ? 26.0 : 34.0
        onValueChanged: root.syncRegions()
        onAnimatingChanged: if (!animating) root.syncRegions()
    }

    SpringValue {
        id: widthSpring
        target: shell.expanded
                ? root.expandedTargetWidth
                : (shell.toastVisible ? root.toastTargetWidth
                                      : (hotzoneHover.hovered ? root.compactWidth + Math.round(24.0 * root.uiScale) : root.compactWidth))
        stiffness: shell.expanded ? 250.0 : 460.0
        damping: shell.expanded ? 22.5 : 36.0
        epsilon: 0.4
        velocityEpsilon: 1.5
        onValueChanged: root.syncRegions()
        onAnimatingChanged: if (!animating) root.syncRegions()
    }

    SpringValue {
        id: heightSpring
        target: shell.expanded
                ? root.expandedTargetHeight
                : (shell.toastVisible ? root.toastTargetHeight
                                      : Math.round((hotzoneHover.hovered ? 28.0 : 24.0) * root.uiScale))
        stiffness: shell.expanded ? 350.0 : 370.0
        damping: shell.expanded ? 26.0 : 32.0
        epsilon: 0.4
        velocityEpsilon: 1.5
        onValueChanged: root.syncRegions()
        onAnimatingChanged: if (!animating) root.syncRegions()
    }

    SpringValue {
        id: ySpring
        target: shell.expanded
                ? root.expandedTargetY
                : Math.round(((shell.toastVisible || hotzoneHover.hovered) ? 8.0 : 6.0) * root.uiScale)
        stiffness: 330.0
        damping: 27.0
        epsilon: 0.3
        velocityEpsilon: 1.2
        onValueChanged: root.syncRegions()
        onAnimatingChanged: if (!animating) root.syncRegions()
    }

    readonly property real expandP: expandSpring.value
    readonly property real expandClamped: Math.max(0.0, Math.min(1.0, expandP))
    readonly property bool isMorphing: widthSpring.animating || heightSpring.animating || expandSpring.animating

    // Hover dwell, expand grace & auto-collapse timers
    Timer {
        id: dwellTimer
        interval: shell.dwellMs
        repeat: false
        onTriggered: shell.show()
    }

    Timer {
        id: expandGraceTimer
        interval: 450
        repeat: false
        onTriggered: root.evaluateCollapse()
    }

    Timer {
        id: collapseTimer
        interval: shell.collapseDelayMs
        repeat: false
        onTriggered: {
            if (shell.expanded && shell.autoHide && !root.isEdgeDragging && !shell.keyboardFocusNeeded && !workbenchHover.hovered && !expandGraceTimer.running) {
                shell.hide()
            }
        }
    }

    function evaluateCollapse() {
        if (!shell.expanded || !shell.autoHide) {
            collapseTimer.stop()
            return
        }
        if (root.isEdgeDragging || workbenchHover.hovered || shell.keyboardFocusNeeded || expandGraceTimer.running) {
            collapseTimer.stop()
        } else {
            collapseTimer.restart()
        }
    }

    Connections {
        target: shell
        function onExpandedChanged() {
            if (shell.expanded) {
                dwellTimer.stop()
                collapseTimer.stop()
                expandGraceTimer.restart()
            } else {
                expandGraceTimer.stop()
            }
            root.syncRegions()
        }
        function onToastChanged() { Qt.callLater(root.syncRegions) }
        function onBlurEnabledChanged() { Qt.callLater(root.syncRegions) }
        function onUiScaleChanged() { Qt.callLater(root.syncRegions) }
        function onWidthModeChanged() { Qt.callLater(root.syncRegions) }
        function onCustomWidthChanged() { Qt.callLater(root.syncRegions) }
        function onScreenGeometryChanged() { Qt.callLater(root.syncRegions) }
        function onKeyboardFocusNeededChanged() { root.evaluateCollapse() }
        function onActivePopoverChanged() {
            if (shell.activePopover !== "search") {
                shell.setKeyboardFocusNeeded(false)
            }
            root.evaluateCollapse()
        }
    }

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(root.syncRegions)
        }
    }

    Component.onCompleted: {
        updateCompactClock()
        expandSpring.snap()
        widthSpring.snap()
        heightSpring.snap()
        ySpring.snap()
        Qt.callLater(root.syncRegions)
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (shell.activePopover !== "") {
                shell.activePopover = ""
                shell.setKeyboardFocusNeeded(false)
            } else if (shell.keyboardFocusNeeded) {
                shell.setKeyboardFocusNeeded(false)
            } else if (shell.expanded) {
                shell.hide()
            }
        }
    }

    function syncRegions() {
        if (!root.visible) {
            return
        }
        const hz = Qt.rect(hotzone.x, hotzone.y, hotzone.width, hotzone.height)
        const interactive = []
        const blur = []

        const shellSpec = {
            x: islandShell.x,
            y: islandShell.y,
            width: islandShell.width,
            height: islandShell.height,
            radius: islandShell.radius
        }
        blur.push(shellSpec)

        if (shell.expanded) {
            const padX = Math.max(0, islandShell.x - 8)
            interactive.push({
                x: padX,
                y: islandShell.y,
                width: Math.min(root.width - padX, islandShell.width + 16),
                height: islandShell.height
            })
        } else {
            interactive.push(shellSpec)
        }

        if (root.isEdgeDragging) {
            const dragY = Math.max(0, islandShell.y - 24)
            interactive.push({
                x: 0,
                y: dragY,
                width: root.width,
                height: Math.min(root.height - dragY, islandShell.height + 48)
            })
        }

        if (topBarLoader.item && topBarLoader.item.visible && root.expandClamped > 0.12) {
            const lp = topBarLoader.item.leftPillItem
            const rp = topBarLoader.item.rightPillItem
            const lpTL = lp.mapToItem(root.contentItem, 0, 0)
            const lpBR = lp.mapToItem(root.contentItem, lp.width, lp.height)
            const rpTL = rp.mapToItem(root.contentItem, 0, 0)
            const rpBR = rp.mapToItem(root.contentItem, rp.width, rp.height)

            const leftSpec = {
                x: lpTL.x,
                y: lpTL.y,
                width: Math.max(1, lpBR.x - lpTL.x),
                height: Math.max(1, lpBR.y - lpTL.y),
                radius: 18 * lp.scale * root.uiScale
            }
            const rightSpec = {
                x: rpTL.x,
                y: rpTL.y,
                width: Math.max(1, rpBR.x - rpTL.x),
                height: Math.max(1, rpBR.y - rpTL.y),
                radius: 18 * rp.scale * root.uiScale
            }
            interactive.push(leftSpec)
            interactive.push(rightSpec)
            blur.push(leftSpec)
            blur.push(rightSpec)
        }

        shell.updateGeometryRegions(hz, interactive, blur, shell.blurEnabled)
    }

    Item {
        id: workbenchContainer
        anchors.fill: parent

        HoverHandler {
            id: workbenchHover
            onHoveredChanged: root.evaluateCollapse()
        }

        // Top-edge trigger hotzone (wraps collapsed capsule & top edge; shrinks when expanded)
        Item {
            id: hotzone
            width: shell.expanded
                   ? Math.round(360 * root.uiScale)
                   : Math.max(Math.round(260 * root.uiScale), root.compactWidth + Math.round(64 * root.uiScale))
            height: Math.round((shell.expanded ? 10 : 34) * root.uiScale)
            y: 0
            anchors.horizontalCenter: parent.horizontalCenter
            z: 25

            HoverHandler {
                id: hotzoneHover
                onHoveredChanged: {
                    if (hovered && !shell.expanded) {
                        if (shell.dwellMs <= 0) {
                            shell.show()
                        } else {
                            dwellTimer.restart()
                        }
                    } else {
                        dwellTimer.stop()
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !shell.expanded
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                    if (shell.toastVisible && mouse.button === Qt.RightButton) {
                        shell.dismissToast()
                    } else {
                        shell.show()
                    }
                }
            }
        }

        // Top Floating Utility Pills (lazy-loaded only when expanded; zero idle cost)
        Loader {
            id: topBarLoader
            width: Math.max(420, (root.isEdgeDragging ? root.dragPreviewWidth : root.expandedTargetWidth) / root.uiScale)
            height: 36
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(14 * root.uiScale) - (1.0 - root.expandClamped) * Math.round(16 * root.uiScale)
            transformOrigin: Item.Top
            scale: root.uiScale
            z: 15
            active: root.expandClamped > 0.02 || shell.expanded
            sourceComponent: Component {
                TopUtilityBar {
                    anchors.fill: parent
                    visible: root.expandClamped > 0.06
                    opacity: Math.max(0.0, Math.min(1.0, (root.expandClamped - 0.14) / 0.72))
                    morphProgress: Math.max(0.0, Math.min(1.0, (root.expandClamped - 0.08) / 0.85))

                    pages: widgets.pages
                    activePage: shell.activePage
                    activePopover: shell.activePopover
                    hasBattery: sys.hasBattery
                    batteryPercent: sys.batteryPercent
                    batteryCharging: sys.batteryCharging
                    wifiConnected: sys.wifiConnected
                    wifiName: sys.wifiName

                    onPageSelected: function(pageId) {
                        shell.activePopover = ""
                        shell.activePage = pageId
                    }
                    onPopoverToggled: function(name) {
                        shell.activePopover = (shell.activePopover === name) ? "" : name
                    }
                }
            }
        }

        // Zero-FBO soft ambient shadow behind unified islandShell (only visible when expanded)
        Item {
            id: ambientShadow
            x: islandShell.x
            y: islandShell.y
            width: islandShell.width
            height: islandShell.height
            z: 5
            visible: root.expandClamped > 0.05
            opacity: Math.min(1.0, (root.expandClamped - 0.05) / 0.30)

            Rectangle {
                x: -14; y: -4
                width: parent.width + 28; height: parent.height + 26
                radius: islandShell.radius + 14
                color: Qt.rgba(0, 0, 0, 0.07)
            }
            Rectangle {
                x: -9; y: -1
                width: parent.width + 18; height: parent.height + 18
                radius: islandShell.radius + 9
                color: Qt.rgba(0, 0, 0, 0.11)
            }
            Rectangle {
                x: -5; y: 1
                width: parent.width + 10; height: parent.height + 12
                radius: islandShell.radius + 5
                color: Qt.rgba(0, 0, 0, 0.15)
            }
            Rectangle {
                x: -2; y: 2
                width: parent.width + 4; height: parent.height + 6
                radius: islandShell.radius + 2
                color: Qt.rgba(0, 0, 0, 0.18)
            }
        }

        // Unified Morphing Dynamic Island Container
        Rectangle {
            id: islandShell
            x: (root.width - width) / 2
            y: ySpring.value
            width: root.isEdgeDragging ? root.dragPreviewWidth : Math.max(120, widthSpring.value)
            height: Math.max(20, heightSpring.value)
            radius: Math.min(height / 2, Math.round((12 + 14 * root.expandClamped) * root.uiScale))
            z: 10

            color: Qt.tint(
                Theme.islandCollapsedBg,
                Qt.rgba(Theme.glassBase.r, Theme.glassBase.g, Theme.glassBase.b, root.expandClamped * Theme.glassBase.a)
            )
            border.width: 1
            border.color: (hotzoneHover.hovered && !shell.expanded)
                          ? Qt.rgba(1, 1, 1, 0.32)
                          : Theme.borderLight

            Behavior on border.color { ColorAnimation { duration: 150 } }

            // Outer 1px crisp dark rim for depth
            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                radius: parent.radius + 1
                color: "transparent"
                border.width: 1
                border.color: Theme.outerRimDark
                z: -1
            }

            // Glass vertical sheen gradient
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.glassSheenTop }
                    GradientStop { position: 0.45; color: Theme.glassSheenMid }
                    GradientStop { position: 1.0; color: Theme.glassSheenBottom }
                }
            }

            // Top specular highlight edge
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Math.min(24, parent.radius + 4)
                anchors.rightMargin: Math.min(24, parent.radius + 4)
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.22) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Click / right-click on collapsed or toast island
            MouseArea {
                anchors.fill: parent
                enabled: !shell.expanded
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                z: 30
                onClicked: function(mouse) {
                    if (shell.toastVisible && mouse.button === Qt.RightButton) {
                        shell.dismissToast()
                    } else {
                        shell.show()
                    }
                }
            }

            // --- 1. Compact Collapsed Ambient Pill Layer ---
            Item {
                id: compactLayer
                anchors.fill: parent
                opacity: Math.max(0.0, Math.min(1.0, 1.0 - root.expandClamped * 3.5)) * (shell.toastVisible && !shell.expanded ? 0.0 : 1.0)
                visible: opacity > 0.01

                Item {
                    anchors.centerIn: parent
                    width: Math.max(1, parent.width / root.uiScale)
                    height: Math.max(1, parent.height / root.uiScale)
                    scale: root.uiScale

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        // Left status dot / 3-bar music visualizer
                        Item {
                            width: 14; height: 12
                            Layout.alignment: Qt.AlignVCenter

                            Rectangle {
                                visible: !media.playing
                                width: 7; height: 7; radius: 3.5
                                anchors.centerIn: parent
                                color: root.focusRunning ? Theme.accentGreen : Theme.accentBlue
                            }

                            Row {
                                visible: media.playing
                                anchors.centerIn: parent
                                height: 10
                                spacing: 2
                                Rectangle { width: 2; height: 6; y: 4; radius: 1; color: Theme.accentCoral }
                                Rectangle { width: 2; height: 10; y: 0; radius: 1; color: Theme.accentPurple }
                                Rectangle { width: 2; height: 7; y: 3; radius: 1; color: Theme.accentBlue }
                            }
                        }

                        // Center tabular clock or live focus countdown
                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            text: root.focusRunning ? root.formatTime(root.focusRemainingSec) : root.compactClockStr
                            color: root.focusRunning ? Theme.accentGreen : Theme.textPrimary
                            font.family: Theme.fontMono
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        Item { Layout.fillWidth: true }

                        // Right compact badge: playing track or battery%
                        Text {
                            visible: media.playing && media.title !== ""
                            Layout.maximumWidth: 74
                            Layout.alignment: Qt.AlignVCenter
                            text: media.title
                            color: Theme.textSecondary
                            font.family: Theme.fontUi
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: !(media.playing && media.title !== "") && sys.hasBattery
                            Layout.alignment: Qt.AlignVCenter
                            text: sys.batteryPercent + "%"
                            color: sys.batteryCharging ? Theme.accentGreen : Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 10
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            // --- 2. Unified Toast Morph Layer ---
            Item {
                id: toastLayer
                anchors.fill: parent
                opacity: (shell.toastVisible && !shell.expanded) ? Math.max(0.0, 1.0 - root.expandClamped * 3.0) : 0.0
                visible: opacity > 0.01

                Item {
                    anchors.centerIn: parent
                    width: Math.max(1, parent.width / root.uiScale)
                    height: Math.max(1, parent.height / root.uiScale)
                    scale: root.uiScale

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 7
                        anchors.bottomMargin: 7
                        spacing: 4

                        RowLayout {
                            id: toastRow
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: 24; height: 24; radius: 12
                                color: Qt.rgba(0.38, 0.65, 0.98, 0.25)
                                Layout.alignment: Qt.AlignVCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: shell.toastData.icon || "✦"
                                    color: Theme.accentBlue
                                    font.pixelSize: 12
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: shell.toastData.title || "Future Island"
                                    color: Theme.textPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    visible: (shell.toastData.body || "") !== ""
                                    Layout.fillWidth: true
                                    text: shell.toastData.body || ""
                                    color: Theme.textSecondary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            Text {
                                visible: root.toastProgressVal >= 0
                                text: Math.round(Math.max(0, Math.min(1, root.toastProgressVal)) * 100) + "%"
                                color: Theme.accentGreen
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        Rectangle {
                            visible: root.toastProgressVal >= 0
                            Layout.fillWidth: true
                            height: 3
                            radius: 1.5
                            color: Qt.rgba(1, 1, 1, 0.14)

                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, root.toastProgressVal))
                                height: parent.height
                                radius: 1.5
                                color: Theme.accentGreen
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }

            // --- 3. Expanded Workbench Layer (uniformly scaled stage, adaptive width, zero FBO) ---
            Item {
                id: expandedStageHost
                anchors.fill: parent
                clip: true
                visible: root.expandClamped > 0.08

                Item {
                    id: expandedStage
                    width: Math.max(420, (root.isEdgeDragging ? root.dragPreviewWidth : root.expandedTargetWidth) / root.uiScale)
                    height: 294
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    transformOrigin: Item.Top
                    scale: root.uiScale

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 14
                        anchors.bottomMargin: 10
                        spacing: 10

                        // Content area: either Bento Widget Row or Popover Panel
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Bento Widget Row with center-outward staggered reveal
                            RowLayout {
                                id: bentoRow
                                anchors.fill: parent
                                spacing: 12
                                visible: shell.activePopover === ""
                                opacity: visible ? 1.0 : 0.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                }

                                Repeater {
                                    id: widgetRepeater
                                    model: (widgets.allWidgets, widgets.widgetsForPage(shell.activePage))

                                    delegate: Item {
                                        id: slotItem
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.preferredWidth: Math.round(100 * (modelData.weight || 1.0))

                                        readonly property real distFromCenter: Math.abs(index - Math.max(0, widgetRepeater.count - 1) / 2.0)
                                        readonly property real cardReveal: Math.max(0.0, Math.min(1.0, (root.expandClamped - 0.24 - distFromCenter * 0.055) / 0.55))

                                        opacity: cardReveal
                                        scale: 0.96 + 0.04 * cardReveal
                                        transform: Translate { y: (1.0 - slotItem.cardReveal) * 14 }

                                        Loader {
                                            id: widgetLoader
                                            anchors.fill: parent
                                            active: root.expandClamped > 0.02 || shell.expanded
                                            asynchronous: false
                                            source: active ? slotItem.modelData.sourceUrl : ""

                                            Connections {
                                                target: widgets
                                                function onReloadTokenChanged() {
                                                    if (widgetLoader.active) {
                                                        const url = slotItem.modelData.sourceUrl
                                                        widgetLoader.source = ""
                                                        widgetLoader.source = url
                                                    }
                                                }
                                            }
                                        }

                                        // Graceful inline error card if a custom user widget fails to parse
                                        IslandCard {
                                            anchors.fill: parent
                                            visible: widgetLoader.status === Loader.Error
                                            hoverHighlight: false

                                            ColumnLayout {
                                                anchors.fill: parent
                                                spacing: 6
                                                Text {
                                                    text: "Widget 加载失败: " + (slotItem.modelData.name || slotItem.modelData.id)
                                                    color: Theme.accentCoral
                                                    font.family: Theme.fontUi
                                                    font.pixelSize: 12
                                                    font.weight: Font.DemiBold
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    text: widgetLoader.sourceComponent ? widgetLoader.sourceComponent.errorString() : "QML 语法或导入错误"
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontMono
                                                    font.pixelSize: 10
                                                    wrapMode: Text.Wrap
                                                }
                                            }
                                        }
                                    }
                                }

                                // Empty state if user disables all widgets on a page
                                Item {
                                    visible: widgetRepeater.count === 0
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Text {
                                        anchors.centerIn: parent
                                        text: "当前页面暂无启用的 Widget，可点击右上角方格图标开启或前往 ~/.config/future-island/widgets 添加"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontUi
                                        font.pixelSize: 13
                                    }
                                }
                            }

                            // Inline Popover (Search / Widget Manager / Settings) — lazy-loaded on demand
                            Loader {
                                id: popoverLoader
                                anchors.fill: parent
                                active: shell.activePopover !== "" && (root.expandClamped > 0.02 || shell.expanded)
                                opacity: root.expandClamped
                                sourceComponent: Component {
                                    PopoverPanel {
                                        anchors.fill: parent
                                        mode: shell.activePopover
                                        appService: apps
                                        widgetRegistry: widgets
                                        shellController: shell
                                        onClosed: shell.activePopover = ""
                                    }
                                }
                            }
                        }

                        // Hairline divider above dock
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.08)
                            opacity: Math.max(0.0, Math.min(1.0, (root.expandClamped - 0.30) / 0.50))
                        }

                        // Bottom App Dock & Quick Actions (lazy-loaded only when expanded; zero idle icon/texture cost)
                        Loader {
                            id: bottomDockLoader
                            readonly property real dockReveal: Math.max(0.0, Math.min(1.0, (root.expandClamped - 0.30) / 0.52))
                            Layout.fillWidth: true
                            Layout.preferredHeight: 52
                            active: root.expandClamped > 0.02 || shell.expanded
                            opacity: dockReveal
                            transform: Translate { y: (1.0 - bottomDockLoader.dockReveal) * 10 }

                            sourceComponent: Component {
                                BottomDockBar {
                                    anchors.fill: parent
                                    dockApps: apps.dockApps
                                    focusRunning: root.focusRunning
                                    focusRemainingSec: root.focusRemainingSec

                                    onFocusClicked: {
                                        if (root.focusRunning) {
                                            root.focusRunning = false
                                        } else {
                                            if (root.focusRemainingSec <= 0) {
                                                root.focusRemainingSec = 25 * 60
                                            }
                                            root.focusRunning = true
                                        }
                                    }
                                    onAppLaunched: function(execLine, inTerminal) {
                                        apps.launchApp(execLine, inTerminal)
                                        shell.hide()
                                    }
                                    onPopoverRequested: function(name) {
                                        shell.activePopover = (shell.activePopover === name) ? "" : name
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Symmetric left & right edge-drag resize handles (auto-switches to "custom" width mode)
            component EdgeResizeHandle: MouseArea {
                id: handleRoot
                property bool isRight: false
                property real startGlobalX: 0
                property real startWidth: 1040

                x: isRight ? islandShell.width - 8 : -6
                y: 20
                width: 14
                height: Math.max(0, islandShell.height - 40)
                z: 35
                visible: shell.expanded && root.expandClamped > 0.75
                enabled: visible
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.SizeHorCursor

                function finishDrag() {
                    if (!root.isEdgeDragging) {
                        return
                    }
                    const finalW = Math.round(root.dragPreviewWidth)
                    shell.setCustomWidthMode(finalW)
                    widthSpring.value = finalW
                    widthSpring.velocity = 0.0
                    root.isEdgeDragging = false
                    root.syncRegions()
                    root.evaluateCollapse()
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: handleRoot.isRight ? 6 : 5
                    width: (handleRoot.pressed || handleRoot.containsMouse) ? 3.5 : 2.5
                    height: (handleRoot.pressed || handleRoot.containsMouse) ? 44 : 26
                    radius: width / 2
                    color: handleRoot.pressed
                           ? Theme.accentBlue
                           : (handleRoot.containsMouse ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.28))
                    opacity: (handleRoot.pressed || handleRoot.containsMouse)
                             ? 1.0
                             : (shell.widthMode === "custom" ? 0.55 : 0.22)
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                    Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }

                onPressed: function(mouse) {
                    startGlobalX = handleRoot.mapToItem(root.contentItem, mouse.x, 0).x
                    startWidth = islandShell.width
                    root.dragPreviewWidth = startWidth
                    root.isEdgeDragging = true
                    collapseTimer.stop()
                    root.syncRegions()
                }

                onPositionChanged: function(mouse) {
                    if (!pressed || !root.isEdgeDragging) {
                        return
                    }
                    const gx = handleRoot.mapToItem(root.contentItem, mouse.x, 0).x
                    const dx = gx - startGlobalX
                    const rawW = startWidth + (handleRoot.isRight ? 2.0 * dx : -2.0 * dx)
                    root.dragPreviewWidth = Math.round(Math.max(root.minExpandedWidth, Math.min(root.maxExpandedWidth, rawW)))
                    root.syncRegions()
                }

                onReleased: finishDrag()
                onCanceled: finishDrag()
            }

            EdgeResizeHandle { isRight: false }
            EdgeResizeHandle { isRight: true }

            // Live pixel width HUD during edge drag
            Rectangle {
                visible: root.isEdgeDragging
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                width: dragHudLabel.implicitWidth + 20
                height: 24
                radius: 12
                color: Qt.rgba(0.06, 0.08, 0.11, 0.90)
                border.width: 1
                border.color: Theme.accentBlue
                z: 40

                Text {
                    id: dragHudLabel
                    anchors.centerIn: parent
                    text: "自定义宽度 · " + Math.round(root.dragPreviewWidth) + " px"
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
