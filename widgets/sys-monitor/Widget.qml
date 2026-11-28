import QtQuick
import QtQuick.Layouts
import IslandKit 1.0

IslandCard {
    id: root
    padding: 12

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // 3 Circular Gauges: CPU / GPU / MEM
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            RingGauge {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                label: "CPU"
                value: sys.cpuPercent
                accentColor: Theme.accentBlue
                ringSize: 48
            }

            RingGauge {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                label: "GPU"
                value: sys.gpuPercent
                accentColor: Theme.accentPurple
                ringSize: 48
            }

            RingGauge {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                label: "MEM"
                value: sys.memPercent
                accentColor: Theme.accentAmber
                ringSize: 48
            }
        }

        // Disk Usage Section
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    width: 14; height: 11; radius: 3
                    color: "transparent"
                    border.width: 1.4
                    border.color: Theme.accentAmber
                    Rectangle {
                        width: 4; height: 2; radius: 1
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        color: Theme.accentAmber
                    }
                }

                Text {
                    text: "磁盘"
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: Math.round(sys.diskPercent) + "%"
                    color: Theme.textPrimary
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }

            // Gradient progress bar
            Rectangle {
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.14)
                clip: true

                Rectangle {
                    width: parent.width * Math.max(0.03, Math.min(1.0, sys.diskPercent / 100.0))
                    height: parent.height
                    radius: 3
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#F59E0B" }
                        GradientStop { position: 1.0; color: "#FB923C" }
                    }
                    Behavior on width {
                        NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "内存 " + sys.memUsedGb.toFixed(1) + "/" + sys.memTotalGb.toFixed(0) + "G"
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: sys.diskUsedGb.toFixed(0) + "G / " + sys.diskTotalGb.toFixed(0) + "G"
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                }
            }
        }
    }
}
