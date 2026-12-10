import QtQuick
import qs.services

Column {
    id: root

    required property SceneTheme theme
    property string kind: "battery"
    property string label: kind === "ai" ? "IA · lo que queda" : "Batería"
    property bool showSub: true
    property int size: 24
    property int nameWidth: 150
    property int valueWidth: 92
    property int barHeight: 22

    spacing: 22

    SceneLabel {
        visible: root.label !== ""
        width: root.width
        theme: root.theme
        text: root.label
    }

    Repeater {
        model: root.kind === "ai" ? DesktopData.accounts : DesktopData.devices

        SceneGauge {
            required property var modelData

            width: root.width
            theme: root.theme
            name: modelData.name
            on: modelData.on ?? true
            value: root.kind === "ai" ? modelData.left : modelData.value
            lowAt: root.kind === "ai" ? 16 : 20
            sub: root.kind === "ai" && root.showSub ? (modelData.weekly ? "límite semanal" : "límite de 5 h") : ""
            size: root.size
            nameWidth: root.nameWidth
            valueWidth: root.valueWidth
            barHeight: root.barHeight
        }
    }
}
