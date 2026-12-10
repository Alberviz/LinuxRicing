import QtQuick
import qs.services

Text {
    id: root

    required property SceneTheme theme
    property int size: 21
    property real tracking: 0.22
    property bool weather: true
    property bool upper: true
    property string format: "ddd d MMM"

    readonly property string raw: DesktopData.now.toLocaleDateString(Qt.locale("es_ES"), root.format).replace(/\./g, "") + (root.weather && DesktopData.weatherLine ? " · " + DesktopData.weatherLine : "")

    text: root.upper ? root.raw.toUpperCase() : root.raw
    color: root.theme.dim
    font.family: root.theme.mono
    font.pixelSize: root.size
    font.weight: Font.Medium
    font.letterSpacing: root.size * root.tracking
}
