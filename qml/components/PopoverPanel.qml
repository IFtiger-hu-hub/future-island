import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property string mode: "" // "search" | "widgets" | "settings"
    property var appService: null
    property var widgetRegistry: null
    property var shellController: null

    signal closed()

    property string searchQuery: ""
    property var searchResults: []

    function handleModeActivation() {
        if (mode === "search") {
            searchQuery = ""
            refreshSearch()
            Qt.callLater(function() {
                if (searchInput.visible) {
                    searchInput.forceActiveFocus()
                }
            })
        } else if (mode === "settings" && shellController) {
            shellController.refreshMemoryStats()
        }
    }

    Component.onCompleted: handleModeActivation()
    onModeChanged: handleModeActivation()

    function refreshSearch() {
        if (appService) {
            searchResults = appService.searchApps(searchQuery, 12)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Header bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: mode === "search" ? "快速启动器"
                    : (mode === "widgets" ? "Widget 插件中心" : "工作台设置")
                color: Theme.textPrimary
                font.family: Theme.fontUi
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            Text {
                visible: mode === "widgets" && widgetRegistry !== null
                text: widgetRegistry ? ("自定义目录: " + widgetRegistry.userWidgetsDir) : ""
                color: Theme.textMuted
                font.family: Theme.fontMono
                font.pixelSize: 10
                Layout.fillWidth: true
                elide: Text.ElideMiddle
            }

            Item {
                visible: mode !== "widgets"
                Layout.fillWidth: true
            }

            GlassButton {
                visible: mode === "widgets"
                text: "全部热重载"
                fontSize: 11
                buttonSize: 26
                onClicked: if (widgetRegistry) widgetRegistry.reloadAll()
            }

            GlassButton {
                text: "返回"
                fontSize: 11
                buttonSize: 26
                onClicked: root.closed()
            }
        }

        // --- SEARCH MODE ---
        ColumnLayout {
            visible: root.mode === "search"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Rectangle {
                Layout.fillWidth: true
                height: 36
                radius: 10
                color: Qt.rgba(1, 1, 1, 0.09)
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.accentBlue : Theme.borderSubtle

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    clip: true
                    text: root.searchQuery

                    onActiveFocusChanged: {
                        if (root.shellController) {
                            root.shellController.setKeyboardFocusNeeded(activeFocus)
                        }
                    }
                    onTextChanged: {
                        root.searchQuery = text
                        root.refreshSearch()
                    }
                    Keys.onReturnPressed: {
                        if (root.searchResults.length > 0 && root.appService) {
                            const app = root.searchResults[0]
                            root.appService.launchApp(app.exec, app.terminal === true)
                            root.closed()
                            root.shellController.hide()
                        }
                    }
                    Keys.onEscapePressed: root.closed()

                    Text {
                        visible: searchInput.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: "输入应用名搜索，回车直接启动（支持固定到 Dock）..."
                        color: Theme.textMuted
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                    }
                }
            }

            GridView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                readonly property int cols: Math.max(2, Math.min(6, Math.floor(width / 210)))
                cellWidth: Math.floor(width / cols)
                cellHeight: 50
                clip: true
                model: root.searchResults

                delegate: Item {
                    required property var modelData
                    width: GridView.view.cellWidth
                    height: 46

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 10
                        color: itemMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 8

                            Image {
                                width: 24; height: 24
                                source: "image://theme/" + encodeURIComponent(modelData.icon || "")
                                sourceSize: Qt.size(40, 40)
                                asynchronous: false
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name || ""
                                color: Theme.textPrimary
                                font.family: Theme.fontUi
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                            Rectangle {
                                width: 22; height: 22; radius: 6
                                color: modelData.pinned ? Qt.rgba(0.38, 0.65, 0.98, 0.30) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.pinned ? "★" : "☆"
                                    color: modelData.pinned ? Theme.accentBlue : Theme.textMuted
                                    font.pixelSize: 12
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.appService) {
                                            root.appService.toggleDockPin(modelData.id)
                                            root.refreshSearch()
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            anchors.rightMargin: 32
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.appService) {
                                    root.appService.launchApp(modelData.exec, modelData.terminal === true)
                                    root.closed()
                                    if (root.shellController) root.shellController.hide()
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- WIDGETS MODE ---
        GridView {
            visible: root.mode === "widgets"
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property int cols: Math.max(2, Math.min(5, Math.floor(width / 280)))
            cellWidth: Math.floor(width / cols)
            cellHeight: 72
            clip: true
            model: root.widgetRegistry ? root.widgetRegistry.allWidgets : []

            delegate: Item {
                required property var modelData
                width: GridView.view.cellWidth
                height: 66

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 12
                    color: Qt.rgba(1, 1, 1, 0.07)
                    border.width: 1
                    border.color: modelData.enabled ? Qt.rgba(0.38, 0.65, 0.98, 0.35) : Theme.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                spacing: 6
                                Text {
                                    text: modelData.name || modelData.id
                                    color: Theme.textPrimary
                                    font.family: Theme.fontUi
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                Rectangle {
                                    radius: 4
                                    color: Qt.rgba(1, 1, 1, 0.12)
                                    width: pageBadge.implicitWidth + 8
                                    height: 16
                                    Text {
                                        id: pageBadge
                                        anchors.centerIn: parent
                                        text: modelData.page || "home"
                                        color: Theme.textSecondary
                                        font.family: Theme.fontMono
                                        font.pixelSize: 9
                                    }
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.description || modelData.id
                                color: Theme.textMuted
                                font.family: Theme.fontUi
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        // Custom toggle pill
                        Rectangle {
                            width: 38; height: 20; radius: 10
                            color: modelData.enabled ? Theme.accentBlue : Qt.rgba(1, 1, 1, 0.18)
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Rectangle {
                                width: 16; height: 16; radius: 8
                                y: 2
                                x: modelData.enabled ? 20 : 2
                                color: "#FFFFFF"
                                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.widgetRegistry) {
                                        root.widgetRegistry.setWidgetEnabled(modelData.id, !modelData.enabled)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- SETTINGS MODE ---
        Flickable {
            id: settingsFlick
            visible: root.mode === "settings"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: settingsFlick.width
            contentHeight: settingsGrid.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            GridLayout {
                id: settingsGrid
                width: settingsFlick.width
                height: Math.max(settingsFlick.height, implicitHeight)
                columns: width < 620 ? 1 : 2
                columnSpacing: 12
                rowSpacing: 10

                IslandCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: settingsGrid.columns === 2
                    Layout.minimumHeight: layoutCardCol.implicitHeight + padding * 2
                    Layout.preferredHeight: Math.max(152, layoutCardCol.implicitHeight + padding * 2)
                    padding: 10
                    hoverHighlight: false

                    ColumnLayout {
                        id: layoutCardCol
                        anchors.fill: parent
                        spacing: 7

                        Text {
                            text: "尺寸与布局"
                            color: Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        // 1. Display Size (UI Scale)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: "显示大小 (" + Math.round((root.shellController ? root.shellController.uiScale : 1.0) * 100) + "%)"
                                color: Theme.textSecondary
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Slider {
                                from: 0.75; to: 1.35; stepSize: 0.05
                                Layout.preferredWidth: 116
                                value: root.shellController ? root.shellController.uiScale : 1.0
                                onMoved: if (root.shellController) root.shellController.uiScale = value
                            }
                            GlassButton {
                                text: "100%"
                                fontSize: 10
                                buttonSize: 22
                                active: root.shellController && Math.abs(root.shellController.uiScale - 1.0) < 0.01
                                onClicked: if (root.shellController) root.shellController.uiScale = 1.0
                            }
                        }

                        // 2. Width Mode
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: "宽度模式"
                                color: Theme.textSecondary
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            GlassButton {
                                text: "占满"
                                fontSize: 11
                                buttonSize: 23
                                active: root.shellController && root.shellController.widthMode === "full"
                                onClicked: if (root.shellController) root.shellController.widthMode = "full"
                            }
                            GlassButton {
                                text: "自适应"
                                fontSize: 11
                                buttonSize: 23
                                active: root.shellController && root.shellController.widthMode === "auto"
                                onClicked: if (root.shellController) root.shellController.widthMode = "auto"
                            }
                            GlassButton {
                                text: "拖拽"
                                fontSize: 11
                                buttonSize: 23
                                active: root.shellController && root.shellController.widthMode === "custom"
                                onClicked: if (root.shellController) root.shellController.widthMode = "custom"
                            }
                        }

                        // 3. Width detail row (slider when custom, hint when full/auto)
                        RowLayout {
                            Layout.fillWidth: true
                            visible: root.shellController && root.shellController.widthMode === "custom"
                            spacing: 6
                            Text {
                                text: "宽度 (" + (root.shellController ? root.shellController.customWidth : 1040) + " px)"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                            Item { Layout.fillWidth: true }
                            Slider {
                                readonly property real minW: Math.round(460 * (root.shellController ? root.shellController.uiScale : 1.0))
                                readonly property real maxW: Math.max(640, (root.shellController ? root.shellController.screenWidth : 1920) - 20)
                                from: minW
                                to: maxW
                                stepSize: 10
                                Layout.preferredWidth: 146
                                value: root.shellController ? root.shellController.customWidth : 1040
                                onMoved: if (root.shellController) root.shellController.customWidth = Math.round(value)
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: !root.shellController || root.shellController.widthMode !== "custom"
                            text: (root.shellController && root.shellController.widthMode === "full")
                                  ? ("占满当前屏幕宽度 (" + Math.max(520, root.shellController.screenWidth - 20) + " px) · 拖拽边缘可切自定义")
                                  : "按当前页面内容自动伸缩 · 拖拽左右边缘可指定宽度"
                            color: Theme.textMuted
                            font.family: Theme.fontUi
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        // 4. Target Screen
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { text: "目标屏幕"; color: Theme.textSecondary; font.family: Theme.fontUi; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Repeater {
                                model: root.shellController ? root.shellController.availableScreens : []
                                GlassButton {
                                    required property string modelData
                                    text: modelData
                                    fontSize: 10
                                    buttonSize: 22
                                    active: root.shellController && root.shellController.screenName === modelData
                                    onClicked: if (root.shellController) root.shellController.selectScreen(modelData)
                                }
                            }
                        }
                    }
                }

                IslandCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: settingsGrid.columns === 2
                    Layout.minimumHeight: themeCardCol.implicitHeight + padding * 2
                    Layout.preferredHeight: Math.max(152, themeCardCol.implicitHeight + padding * 2)
                    padding: 10
                    hoverHighlight: false

                    ColumnLayout {
                        id: themeCardCol
                        anchors.fill: parent
                        spacing: 7

                        Text {
                            text: "触发、质感与内存"
                            color: Theme.textPrimary
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { text: "自动收起"; color: Theme.textSecondary; font.family: Theme.fontUi; font.pixelSize: 11 }
                            GlassButton {
                                text: (root.shellController && root.shellController.autoHide) ? "已开启" : "已关闭"
                                fontSize: 10
                                buttonSize: 22
                                active: root.shellController && root.shellController.autoHide
                                onClicked: if (root.shellController) root.shellController.autoHide = !root.shellController.autoHide
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "延迟 " + (root.shellController ? root.shellController.dwellMs : 70) + "ms"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                            }
                            Slider {
                                from: 0; to: 200; stepSize: 10
                                Layout.preferredWidth: 88
                                value: root.shellController ? root.shellController.dwellMs : 70
                                onMoved: if (root.shellController) root.shellController.dwellMs = Math.round(value)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "玻璃透明度 (" + Math.round((root.shellController ? root.shellController.glassOpacity : 0.62) * 100) + "%)"
                                color: Theme.textSecondary
                                font.family: Theme.fontUi
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Slider {
                                from: 0.35; to: 0.88; stepSize: 0.02
                                Layout.preferredWidth: 136
                                value: root.shellController ? root.shellController.glassOpacity : 0.62
                                onMoved: if (root.shellController) root.shellController.glassOpacity = value
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "KWin 合成器毛玻璃"; color: Theme.textSecondary; font.family: Theme.fontUi; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            GlassButton {
                                text: (root.shellController && root.shellController.blurEnabled) ? "开启" : "关闭"
                                fontSize: 11
                                buttonSize: 23
                                active: root.shellController && root.shellController.blurEnabled
                                onClicked: if (root.shellController) root.shellController.blurEnabled = !root.shellController.blurEnabled
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: root.shellController
                                      ? ("独占 " + root.shellController.privateMb.toFixed(1) + " MB · PSS " + root.shellController.pssMb.toFixed(1) + " MB")
                                      : "独占 0.0 MB"
                                color: Theme.accentGreen
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            GlassButton {
                                text: "立即 GC 释放"
                                fontSize: 11
                                buttonSize: 23
                                onClicked: if (root.shellController) root.shellController.trimMemory()
                            }
                        }
                    }
                }
            }
        }
    }
}
