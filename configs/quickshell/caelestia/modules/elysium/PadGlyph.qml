import QtQuick
import qs.components
import qs.services

Rectangle {
    id: g

    property string letter
    property color tone: "#f7f5fa"
    property bool dark: false
    property bool keyCap: letter.length > 1 || letter === "↑↓"
    property bool arrows: letter === "<>" || letter === "←→"
    property int size: 24

    implicitWidth: arrows
        ? Math.max(size + 14, 38)
        : Math.max(size, Math.ceil(lbl.implicitWidth) + (keyCap ? 14 : 10))
    implicitHeight: size
    width: implicitWidth
    height: implicitHeight
    radius: keyCap && !arrows ? 7 : size / 2
    color: dark
        ? Qt.rgba(0.03, 0.04, 0.04, 0.22)
        : (keyCap && !arrows ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.16))
    border.width: 0
    antialiasing: true

    StyledText {
        id: lbl

        anchors.centerIn: parent
        visible: !g.arrows
        text: g.letter
        color: g.dark ? "#070a08" : g.tone
        renderType: Text.CurveRendering
        font.family: Tokens.font.label.small.family
        font.pixelSize: g.size <= 22 ? 11 : (g.letter.length > 2 ? 11 : 12)
        font.weight: Font.Bold
        font.letterSpacing: 0
    }

    Row {
        anchors.centerIn: parent
        visible: g.arrows
        spacing: 4

        MaterialIcon {
            text: "chevron_left"
            color: g.dark ? "#070a08" : g.tone
            fontStyle: Tokens.font.icon.size(Math.max(10, Math.round((Math.round(g.size * 0.72)) * 0.75))).build()
            renderType: Text.CurveRendering
        }

        MaterialIcon {
            text: "chevron_right"
            color: g.dark ? "#070a08" : g.tone
            fontStyle: Tokens.font.icon.size(Math.max(10, Math.round((Math.round(g.size * 0.72)) * 0.75))).build()
            renderType: Text.CurveRendering
        }
    }
}
