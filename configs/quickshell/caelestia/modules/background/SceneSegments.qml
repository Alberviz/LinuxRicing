import QtQuick

Row {
    id: root

    required property SceneTheme theme
    property int count: 10
    property int filled: 0
    property int pulseAt: -1
    property color fill: theme.ink
    property color track: theme.faint
    property real trackOpacity: 0.45
    property real pulse: 1

    spacing: 5

    SequentialAnimation on pulse {
        running: root.pulseAt >= 0 && root.visible
        loops: Animation.Infinite

        NumberAnimation {
            from: 1
            to: 0.25
            duration: 1000
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            from: 0.25
            to: 1
            duration: 1000
            easing.type: Easing.InOutSine
        }
    }

    Repeater {
        model: root.count

        Rectangle {
            required property int index

            width: (root.width - (root.count - 1) * root.spacing) / root.count
            height: root.height
            color: index < root.filled || index === root.pulseAt ? root.fill : root.track
            opacity: index < root.filled ? 1 : index === root.pulseAt ? root.pulse : root.trackOpacity
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, root.theme.skew, 0, -root.theme.skew * root.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }
        }
    }
}
