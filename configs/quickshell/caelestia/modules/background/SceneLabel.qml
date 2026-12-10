import QtQuick

Item {
    id: root

    required property SceneTheme theme
    property string text
    property color color: theme.accent
    property bool rule: true

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Text {
        id: label

        text: root.text.toUpperCase()
        color: root.color
        font.family: root.theme.mono
        font.pixelSize: 17
        font.weight: Font.DemiBold
        font.letterSpacing: 5.4
    }

    Rectangle {
        visible: root.rule
        anchors.left: label.right
        anchors.leftMargin: 9
        anchors.right: parent.right
        anchors.verticalCenter: label.verticalCenter
        height: 1
        color: root.theme.faint
    }
}
