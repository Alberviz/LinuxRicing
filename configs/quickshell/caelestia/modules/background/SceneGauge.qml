import QtQuick

Item {
    id: root

    required property SceneTheme theme
    property string name
    property real value: 0
    property bool on: true
    property string offText: "apagado"
    property string sub
    property bool subHighlight: false
    property int lowAt: 20
    property int size: 24
    property int nameWidth: 150
    property int valueWidth: 92
    property int barHeight: 22

    readonly property bool low: on && value < lowAt

    implicitHeight: Math.max(barHeight, nameText.implicitHeight) + (sub ? subText.implicitHeight + 2 : 0)

    Text {
        id: nameText

        anchors.verticalCenter: bar.verticalCenter
        text: root.name
        color: root.on ? root.theme.ink : root.theme.faint
        font.family: root.theme.sans
        font.pixelSize: root.size
        font.weight: Font.Medium
    }

    SceneSegments {
        id: bar

        y: Math.max(0, (nameText.implicitHeight - root.barHeight) / 2)
        x: root.nameWidth + 18
        width: root.width - root.nameWidth - root.valueWidth - 36
        height: root.barHeight
        theme: root.theme
        fill: root.low ? root.theme.hot : root.theme.ink
        filled: root.on ? Math.round(root.value / 10) : 0
    }

    Text {
        anchors.right: parent.right
        anchors.verticalCenter: bar.verticalCenter
        text: root.on ? Math.round(root.value) + "%" : root.offText
        color: !root.on ? root.theme.faint : root.low ? root.theme.hot : root.theme.ink
        font.family: root.theme.mono
        font.pixelSize: root.on ? root.size + 2 : root.size - 5
        font.weight: Font.Medium
    }

    Text {
        id: subText

        visible: !!root.sub
        anchors.top: bar.bottom
        anchors.topMargin: 2
        text: root.sub
        color: root.subHighlight ? root.theme.accent : root.theme.faint
        font.family: root.theme.mono
        font.pixelSize: 16
        font.letterSpacing: 1
    }
}
