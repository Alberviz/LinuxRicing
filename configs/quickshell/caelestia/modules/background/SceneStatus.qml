import QtQuick
import qs.services

Row {
    id: root

    required property SceneTheme theme

    visible: DesktopData.stale
    spacing: 12

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 11
        height: 11
        radius: 6
        color: root.theme.hot
    }

    Text {
        text: !DesktopData.hasData ? "Olimpo sin conexión" : DesktopData.offline ? "Olimpo sin conexión · datos de hace " + DesktopData.staleMinutes + " min" : "datos de hace " + DesktopData.staleMinutes + " min"
        color: root.theme.dim
        font.family: root.theme.mono
        font.pixelSize: 18
    }
}
