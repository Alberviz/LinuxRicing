import QtQuick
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

    component Part: Text {
        color: root.color
        font.family: root.family
        font.pixelSize: root.size
        font.weight: root.weight
        font.letterSpacing: root.size * root.tracking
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
