import QtQuick
import QtQuick.Layouts
import IslandKit 1.0

IslandCard {
    id: root
    padding: 16

    property int totalSeconds: 25 * 60
    property int remainingSeconds: 25 * 60
    property bool running: false

    function formatClock(sec) {
        const m = Math.floor(sec / 60)
        const s = sec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function applyPreset(minutes) {
        running = false
        totalSeconds = minutes * 60
        remainingSeconds = totalSeconds
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.running
        onTriggered: {
            if (root.remainingSeconds > 1) {
                root.remainingSeconds -= 1
            } else {
                root.running = false
                root.remainingSeconds = root.totalSeconds
                shell.pushToast({
                    title: "番茄专注结束",
                    body: "已完成 " + Math.round(root.totalSeconds / 60) + " 分钟专注",
                    icon: "✓",
                    ttl: 5000
                })
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 24

        // Left Ring Countdown
        Item {
            Layout.preferredWidth: 120
            Layout.preferredHeight: 120
            Layout.alignment: Qt.AlignVCenter

            RingGauge {
                anchors.centerIn: parent
                ringSize: 112
                lineWidth: 7
                value: root.totalSeconds > 0 ? (root.remainingSeconds * 100.0 / root.totalSeconds) : 0
                accentColor: root.running ? Theme.accentGreen : Theme.accentBlue
            }

            // Overlay formatted MM:SS cleanly over center percentage
            Rectangle {
                anchors.centerIn: parent
                width: 82; height: 34; radius: 10
                color: Qt.rgba(0.11, 0.13, 0.15, 0.92)
                Text {
                    anchors.centerIn: parent
                    text: root.formatClock(root.remainingSeconds)
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 19
                    font.weight: Font.Bold
                }
            }
        }

        // Right Controls & Presets
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            ColumnLayout {
                spacing: 3
                Text {
                    text: "沉浸番茄工作法"
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                Text {
                    text: root.running ? "正在专注中 · 收起工作台后后台继续计时" : "选择专注时长，完成后将在顶部灵动岛弹出提醒"
                    color: Theme.textSecondary
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                }
            }

            RowLayout {
                spacing: 8

                GlassButton {
                    text: "25 分钟"
                    fontSize: 12
                    buttonSize: 30
                    active: root.totalSeconds === 25 * 60
                    onClicked: root.applyPreset(25)
                }
                GlassButton {
                    text: "15 分钟"
                    fontSize: 12
                    buttonSize: 30
                    active: root.totalSeconds === 15 * 60
                    onClicked: root.applyPreset(15)
                }
                GlassButton {
                    text: "5 分钟休息"
                    fontSize: 12
                    buttonSize: 30
                    active: root.totalSeconds === 5 * 60
                    onClicked: root.applyPreset(5)
                }
            }

            RowLayout {
                spacing: 10

                Rectangle {
                    width: 112; height: 34; radius: 17
                    color: root.running ? Theme.accentCoral : Theme.accentGreen
                    scale: startMouse.pressed ? 0.94 : 1.0
                    Behavior on scale { NumberAnimation { duration: 100 } }

                    Text {
                        anchors.centerIn: parent
                        text: root.running ? "暂停" : "开始专注"
                        color: "#111618"
                        font.family: Theme.fontUi
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: startMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.running = !root.running
                    }
                }

                GlassButton {
                    text: "重置"
                    fontSize: 12
                    buttonSize: 34
                    onClicked: {
                        root.running = false
                        root.remainingSeconds = root.totalSeconds
                    }
                }
            }
        }
    }
}
