import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import IslandKit 1.0

IslandCard {
    id: root
    padding: 12

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        // Album Cover + Metadata
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Item {
                width: 48
                height: 48

                Rectangle {
                    id: coverFallback
                    anchors.fill: parent
                    radius: 12
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#7C6CE0" }
                        GradientStop { position: 1.0; color: "#3B4A6B" }
                    }
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.16)

                    Text {
                        anchors.centerIn: parent
                        text: "♫"
                        color: Qt.rgba(1, 1, 1, 0.85)
                        font.pixelSize: 20
                    }
                }

                Rectangle {
                    id: coverMask
                    anchors.fill: parent
                    radius: 12
                    visible: false
                    layer.enabled: media.artUrl !== "" && artImage.status === Image.Ready
                }

                Image {
                    id: artImage
                    anchors.fill: parent
                    visible: false
                    source: media.artUrl
                    sourceSize: Qt.size(128, 128)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                MultiEffect {
                    anchors.fill: parent
                    visible: media.artUrl !== "" && artImage.status === Image.Ready
                    source: artImage
                    maskEnabled: true
                    maskSource: coverMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: media.hasPlayer && media.title !== "" ? media.title : "暂无媒体播放"
                    color: Theme.textPrimary
                    font.family: Theme.fontUi
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Row {
                        visible: media.playing
                        height: 9
                        spacing: 1.5
                        Layout.alignment: Qt.AlignVCenter
                        Rectangle { width: 2; height: 5; y: 4; radius: 1; color: Theme.accentCoral }
                        Rectangle { width: 2; height: 9; y: 0; radius: 1; color: Theme.accentCoral }
                        Rectangle { width: 2; height: 6; y: 3; radius: 1; color: Theme.accentCoral }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (!media.hasPlayer) return "打开播放器后自动联动"
                            if (media.artist !== "") return media.artist
                            return media.playerName !== "" ? media.playerName : "MPRIS2 已连接"
                        }
                        color: Theme.textSecondary
                        font.family: Theme.fontUi
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Playback Controls
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Item { Layout.fillWidth: true }

            // Previous
            Rectangle {
                width: 34; height: 34; radius: 17
                color: prevMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                scale: prevMouse.pressed ? 0.88 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }

                Text {
                    anchors.centerIn: parent
                    text: "⏮"
                    color: media.hasPlayer ? Theme.textPrimary : Theme.textMuted
                    font.pixelSize: 14
                }
                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: media.hasPlayer
                    cursorShape: Qt.PointingHandCursor
                    onClicked: media.previous()
                }
            }

            // Prominent Coral Play/Pause Circle with active glow halo
            Item {
                width: 44; height: 44

                Rectangle {
                    anchors.centerIn: parent
                    width: 50; height: 50; radius: 25
                    color: Theme.accentCoral
                    opacity: media.playing ? 0.24 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 220 } }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 42; height: 42; radius: 21
                    color: Theme.accentCoral
                    opacity: media.hasPlayer ? (playMouse.containsMouse ? 1.0 : 0.92) : 0.45
                    scale: playMouse.pressed ? 0.90 : (playMouse.containsMouse ? 1.06 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutBack } }

                    // Crisp vector Pause / Play icon
                    Row {
                        visible: media.playing
                        anchors.centerIn: parent
                        spacing: 4
                        Rectangle { width: 3.5; height: 13; radius: 1.5; color: "#FFFFFF" }
                        Rectangle { width: 3.5; height: 13; radius: 1.5; color: "#FFFFFF" }
                    }
                    Text {
                        visible: !media.playing
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 1
                        text: "▶"
                        color: "#FFFFFF"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: media.hasPlayer
                        cursorShape: Qt.PointingHandCursor
                        onClicked: media.playPause()
                    }
                }
            }

            // Next
            Rectangle {
                width: 34; height: 34; radius: 17
                color: nextMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                scale: nextMouse.pressed ? 0.88 : 1.0
                Behavior on scale { NumberAnimation { duration: 100 } }

                Text {
                    anchors.centerIn: parent
                    text: "⏭"
                    color: media.hasPlayer ? Theme.textPrimary : Theme.textMuted
                    font.pixelSize: 14
                }
                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: media.hasPlayer
                    cursorShape: Qt.PointingHandCursor
                    onClicked: media.next()
                }
            }

            Item { Layout.fillWidth: true }
        }
    }
}
