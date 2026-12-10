import QtQuick
import qs.services

Row {
    id: root

    required property SceneTheme theme
    property int size: 22
    property int valueSize: 28
    property int gap: 34

    spacing: root.gap

    Repeater {
        model: DesktopData.devices

        Row {
            id: dev

            required property var modelData
            readonly property bool low: modelData.on && modelData.value < 20

            spacing: 8

            Text {
                anchors.baseline: val.baseline
                text: dev.modelData.name
                color: root.theme.dim
                font.family: root.theme.sans
                font.pixelSize: root.size
                font.weight: Font.Medium
            }

            Text {
                id: val

                text: dev.modelData.on ? Math.round(dev.modelData.value) + "%" : "—"
                color: !dev.modelData.on ? root.theme.faint : dev.low ? root.theme.hot : root.theme.ink
                font.family: root.theme.sans
                font.pixelSize: root.valueSize
                font.weight: Font.Bold
            }
        }
    }
}
