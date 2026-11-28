import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property var pages: []
    property string activePage: "home"
    property string activePopover: ""
    property bool hasBattery: true
    property int batteryPercent: 100
    property bool batteryCharging: false
    property bool wifiConnected: true
    property string wifiName: ""
    property real morphProgress: 1.0

    readonly property alias leftPillItem: leftPill
    readonly property alias rightPillItem: rightPill

    readonly property int activePageIndex: {
        for (let i = 0; i < pages.length; ++i) {
            if ((pages[i].id || "") === activePage) {
                return i
            }
        }
        return -1
    }

    signal pageSelected(string pageId)
    signal popoverToggled(string name)

    implicitHeight: 36

    // Top-left page switcher pill (splits smoothly outward from center island)
    Rectangle {
        id: leftPill
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        height: 36
        width: leftRow.implicitWidth + 12
        radius: 18
        color: Theme.pillBase
        border.width: 1
        border.color: Theme.borderLight
        scale: 0.80 + 0.20 * root.morphProgress
        transformOrigin: Item.Right
        transform: Translate { x: (1.0 - root.morphProgress) * 52 }

        // Outer crisp 1px dark rim
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: parent.radius + 1
            color: "transparent"
            border.width: 1
            border.color: Theme.outerRimDark
            z: -1
        }

        // Top glass sheen gradient
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.glassSheenTop }
                GradientStop { position: 0.45; color: Theme.glassSheenMid }
                GradientStop { position: 1.0; color: Theme.glassSheenBottom }
            }
        }

        Item {
            id: leftTrack
            anchors.centerIn: parent
            width: leftRow.implicitWidth
            height: 28

            // Sliding active indicator pill
            Rectangle {
                id: activeIndicator
                width: 28
                height: 28
                radius: 14
                x: Math.max(0, root.activePageIndex) * 32
                opacity: (root.activePopover === "" && root.activePageIndex >= 0) ? 1.0 : 0.0
                color: Qt.rgba(1, 1, 1, 0.24)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.16)

                Behavior on x {
                    NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }
            }

            Row {
                id: leftRow
                anchors.fill: parent
                spacing: 4

                Repeater {
                    model: root.pages
                    delegate: Rectangle {
                        required property var modelData
                        readonly property string pid: modelData.id || ""
                        readonly property bool isActive: root.activePage === pid && root.activePopover === ""

                        width: 28
                        height: 28
                        radius: 14
                        color: (!isActive && tabMouse.containsMouse) ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                        scale: tabMouse.pressed ? 0.90 : 1.0

                        Behavior on color { ColorAnimation { duration: 130 } }
                        Behavior on scale { NumberAnimation { duration: 110 } }

                        // Built-in icons for home / focus, glyph fallback for custom pages
                        Grid {
                            visible: pid === "home"
                            anchors.centerIn: parent
                            columns: 2
                            spacing: 2.5
                            Repeater {
                                model: 4
                                Rectangle {
                                    width: 5; height: 5; radius: 1.5
                                    color: isActive ? Theme.textPrimary : Theme.textSecondary
                                }
                            }
                        }

                        Item {
                            visible: pid === "focus"
                            anchors.centerIn: parent
                            width: 13; height: 13
                            Rectangle {
                                anchors.fill: parent
                                radius: 6.5
                                color: "transparent"
                                border.width: 1.6
                                border.color: isActive ? Theme.textPrimary : Theme.textSecondary
                            }
                            Rectangle {
                                width: 1.5; height: 4; radius: 0.75
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.verticalCenter
                                color: isActive ? Theme.textPrimary : Theme.textSecondary
                            }
                            Rectangle {
                                width: 3.5; height: 1.5; radius: 0.75
                                anchors.left: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                color: isActive ? Theme.textPrimary : Theme.textSecondary
                            }
                        }

                        Text {
                            visible: pid !== "home" && pid !== "focus"
                            anchors.centerIn: parent
                            text: modelData.glyph || pid.slice(0, 1).toUpperCase()
                            color: isActive ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.fontUi
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pageSelected(pid)
                        }
                    }
                }
            }
        }
    }

    // Top-right system status & quick utility pill
    Rectangle {
        id: rightPill
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 36
        width: rightRow.implicitWidth + 20
        radius: 18
        color: Theme.pillBase
        border.width: 1
        border.color: Theme.borderLight
        scale: 0.80 + 0.20 * root.morphProgress
        transformOrigin: Item.Left
        transform: Translate { x: -(1.0 - root.morphProgress) * 52 }

        // Outer crisp 1px dark rim
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: parent.radius + 1
            color: "transparent"
            border.width: 1
            border.color: Theme.outerRimDark
            z: -1
        }

        // Top glass sheen gradient
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.glassSheenTop }
                GradientStop { position: 0.45; color: Theme.glassSheenMid }
                GradientStop { position: 1.0; color: Theme.glassSheenBottom }
            }
        }

        RowLayout {
            id: rightRow
            anchors.centerIn: parent
            spacing: 10

            // Battery indicator
            RowLayout {
                visible: root.hasBattery
                spacing: 5
                Layout.alignment: Qt.AlignVCenter

                Item {
                    width: 20; height: 11
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        id: batBody
                        width: 18; height: 11; radius: 3
                        color: "transparent"
                        border.width: 1.3
                        border.color: Qt.rgba(1, 1, 1, 0.65)

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 2
                            width: Math.max(2, (parent.width - 4) * Math.max(0, Math.min(100, root.batteryPercent)) / 100)
                            radius: 1.5
                            color: root.batteryCharging
                                   ? Theme.accentGreen
                                   : (root.batteryPercent <= 20 ? Theme.accentCoral : Theme.textPrimary)
                        }
                    }
                    Rectangle {
                        width: 2; height: 5; radius: 1
                        anchors.left: batBody.right
                        anchors.leftMargin: 0.5
                        anchors.verticalCenter: batBody.verticalCenter
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.batteryPercent + "%"
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            // Wi-Fi bars
            Row {
                height: 10
                spacing: 2
                Layout.alignment: Qt.AlignVCenter
                Repeater {
                    model: [4, 7, 10]
                    Rectangle {
                        required property int modelData
                        width: 2.5
                        height: modelData
                        y: 10 - modelData
                        radius: 1.25
                        color: root.wifiConnected ? Theme.textPrimary : Theme.textMuted
                    }
                }
            }

            Rectangle {
                width: 1; height: 14
                color: Theme.borderSubtle
                Layout.alignment: Qt.AlignVCenter
            }

            // Search button
            Rectangle {
                width: 26; height: 26; radius: 13
                color: root.activePopover === "search" ? Qt.rgba(1, 1, 1, 0.24)
                                                       : (searchHover.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
                scale: searchHover.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 100 } }

                Item {
                    anchors.centerIn: parent
                    width: 12; height: 12
                    Rectangle {
                        width: 9; height: 9; radius: 4.5
                        color: "transparent"
                        border.width: 1.6
                        border.color: Theme.textPrimary
                    }
                    Rectangle {
                        width: 4.5; height: 1.6; radius: 0.8
                        x: 7.5; y: 9.0
                        rotation: 45
                        color: Theme.textPrimary
                    }
                }
                Rectangle {
                    opacity: searchHover.containsMouse ? 1.0 : 0.0
                    anchors.top: parent.bottom
                    anchors.topMargin: 6 - (1 - opacity) * 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: searchTip.implicitWidth + 10
                    height: 18
                    radius: 5
                    color: Qt.rgba(0.08, 0.09, 0.11, 0.92)
                    border.width: 1
                    border.color: Theme.borderSubtle
                    Behavior on opacity { NumberAnimation { duration: 110 } }
                    Text { id: searchTip; anchors.centerIn: parent; text: "搜索"; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: 10 }
                }
                MouseArea {
                    id: searchHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.popoverToggled("search")
                }
            }

            // Widget manager button
            Rectangle {
                width: 26; height: 26; radius: 13
                color: root.activePopover === "widgets" ? Qt.rgba(1, 1, 1, 0.24)
                                                        : (widgetsHover.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
                scale: widgetsHover.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 100 } }

                Grid {
                    anchors.centerIn: parent
                    columns: 2
                    spacing: 2
                    Repeater {
                        model: 4
                        Rectangle {
                            width: 4.5; height: 4.5; radius: 1.3
                            color: Theme.textPrimary
                        }
                    }
                }
                Rectangle {
                    opacity: widgetsHover.containsMouse ? 1.0 : 0.0
                    anchors.top: parent.bottom
                    anchors.topMargin: 6 - (1 - opacity) * 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: widgetsTip.implicitWidth + 10
                    height: 18
                    radius: 5
                    color: Qt.rgba(0.08, 0.09, 0.11, 0.92)
                    border.width: 1
                    border.color: Theme.borderSubtle
                    Behavior on opacity { NumberAnimation { duration: 110 } }
                    Text { id: widgetsTip; anchors.centerIn: parent; text: "插件中心"; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: 10 }
                }
                MouseArea {
                    id: widgetsHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.popoverToggled("widgets")
                }
            }

            // Settings button
            Rectangle {
                width: 26; height: 26; radius: 13
                color: root.activePopover === "settings" ? Qt.rgba(1, 1, 1, 0.24)
                                                         : (settingsHover.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent")
                scale: settingsHover.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 100 } }

                Column {
                    anchors.centerIn: parent
                    spacing: 3.5
                    Item {
                        width: 12; height: 4
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 1.5; radius: 0.75; color: Theme.textPrimary }
                        Rectangle { x: 2; width: 4; height: 4; radius: 2; color: Theme.textPrimary }
                    }
                    Item {
                        width: 12; height: 4
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 1.5; radius: 0.75; color: Theme.textPrimary }
                        Rectangle { x: 6; width: 4; height: 4; radius: 2; color: Theme.textPrimary }
                    }
                }
                Rectangle {
                    opacity: settingsHover.containsMouse ? 1.0 : 0.0
                    anchors.top: parent.bottom
                    anchors.topMargin: 6 - (1 - opacity) * 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: settingsTip.implicitWidth + 10
                    height: 18
                    radius: 5
                    color: Qt.rgba(0.08, 0.09, 0.11, 0.92)
                    border.width: 1
                    border.color: Theme.borderSubtle
                    Behavior on opacity { NumberAnimation { duration: 110 } }
                    Text { id: settingsTip; anchors.centerIn: parent; text: "设置"; color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: 10 }
                }
                MouseArea {
                    id: settingsHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.popoverToggled("settings")
                }
            }
        }
    }
}
