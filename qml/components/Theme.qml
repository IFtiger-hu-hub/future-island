pragma Singleton
import QtQuick

QtObject {
    id: root

    property real glassOpacity: 0.62

    readonly property color glassBase: Qt.rgba(0.11, 0.13, 0.15, glassOpacity)
    readonly property color islandCollapsedBg: Qt.rgba(0.07, 0.09, 0.11, 0.82)
    readonly property color pillBase: Qt.rgba(0.11, 0.13, 0.15, Math.min(0.84, glassOpacity + 0.10))
    readonly property color glassSheenTop: Qt.rgba(1, 1, 1, 0.11)
    readonly property color glassSheenMid: Qt.rgba(1, 1, 1, 0.02)
    readonly property color glassSheenBottom: Qt.rgba(0, 0, 0, 0.08)
    readonly property color outerRimDark: Qt.rgba(0, 0, 0, 0.36)
    readonly property color shadowAmbient: Qt.rgba(0, 0, 0, 0.42)
    readonly property color cardSurface: Qt.rgba(1, 1, 1, 0.085)
    readonly property color cardSurfaceHover: Qt.rgba(1, 1, 1, 0.13)
    readonly property color borderLight: Qt.rgba(1, 1, 1, 0.22)
    readonly property color borderSubtle: Qt.rgba(1, 1, 1, 0.11)

    readonly property color textPrimary: "#F5F7FA"
    readonly property color textSecondary: Qt.rgba(0.92, 0.94, 0.97, 0.72)
    readonly property color textMuted: Qt.rgba(0.92, 0.94, 0.97, 0.45)

    readonly property color accentBlue: "#60A5FA"
    readonly property color accentPurple: "#A78BFA"
    readonly property color accentAmber: "#FBBF24"
    readonly property color accentCoral: "#E86F68"
    readonly property color accentGreen: "#4ADE80"

    readonly property color noteBg: "#DCE6BF"
    readonly property color noteHeaderBg: "#8B9673"
    readonly property color noteText: "#1E2419"

    readonly property int radiusPanel: 24
    readonly property int radiusCard: 18
    readonly property int radiusPill: 18

    readonly property string fontUi: "Source Han Sans CN"
    readonly property string fontMono: "JetBrainsMono NF"
}
