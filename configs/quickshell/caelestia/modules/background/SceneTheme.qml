import QtQuick

QtObject {
    property color ink: "#f3ecc8"
    property color accent: "#86cbc4"
    property color hot: "#ee8462"
    property color dim: Qt.rgba(ink.r, ink.g, ink.b, 0.62)
    property color faint: Qt.rgba(ink.r, ink.g, ink.b, 0.32)
    property string sans: "Geist"
    property string mono: "Geist Mono"
    property string display: "Geist Mono"
    property string icons: "Material Symbols Rounded"
    property real skew: -0.325
}
