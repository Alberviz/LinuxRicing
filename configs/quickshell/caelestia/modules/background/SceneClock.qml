import QtQuick
import QtQuick.Effects
import qs.services

Row {
    id: root

    required property SceneTheme theme
    property int size: 148
    property string family: theme.display
    property int weight: Font.Medium
    property real tracking: -0.04
    property color color: theme.ink
    property bool blink: true
    property bool lit: true
    property color glow: "transparent"
    property real glowBlur: 1
    property real glowOpacity: 0.85

    padding: glow.a > 0 ? size * 0.15 : 0
    layer.enabled: glow.a > 0
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: root.glow
        shadowBlur: root.glowBlur
        shadowOpacity: root.glowOpacity
        blurMax: 64
    }

    component Part: Text {
        color: root.color
        font.family: root.family
        font.pixelSize: root.size
        font.weight: root.weight
        font.letterSpacing: root.size * root.tracking
        font.features: ({
                "tnum": 1
            })
    }

    Part {
        text: Qt.formatTime(DesktopData.now, "HH")
    }

    Part {
        text: ":"
        opacity: root.lit ? 1 : 0.25
    }

    Part {
        text: Qt.formatTime(DesktopData.now, "mm")
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.blink && root.visible
        onTriggered: root.lit = !root.lit
    }
}
