import QtQuick

Item {
    id: root

    required property SceneTheme theme
    property string dot: "right"

    implicitWidth: 52
    implicitHeight: 8

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.dot === "left" ? 4 : 0
        width: parent.width - (root.dot === "none" ? 0 : 4)
        height: 1.5
        color: Qt.rgba(root.theme.ink.r, root.theme.ink.g, root.theme.ink.b, 0.45)
    }

    Rectangle {
        visible: root.dot !== "none"
        x: root.dot === "left" ? 0 : parent.width - width
        width: 8
        height: 8
        radius: 4
        color: root.theme.accent
    }
}
