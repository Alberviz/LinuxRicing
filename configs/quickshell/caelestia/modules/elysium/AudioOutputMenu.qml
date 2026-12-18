pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var elysium
    readonly property bool shown: elysium.audioMenuOpen
    readonly property color accent: "#9ebaff"
    readonly property var sinks: elysium.audioSinks ?? []
    property int index: 0

    function syncIndexToCurrent(): void {
        const cur = elysium.currentSink;
        const i = sinks.findIndex(s => s.name === cur);
        index = i >= 0 ? i : 0;
    }

    onShownChanged: {
        if (shown) {
            elysium.refreshAudioSinks();
            syncIndexToCurrent();
        }
    }
    onSinksChanged: {
        if (index >= sinks.length)
            index = Math.max(0, sinks.length - 1);
        else if (shown && index === 0)
            syncIndexToCurrent();
    }

    function pad(b: string): void {
        const E = elysium;
        if (b === "b" || b === "home") {
            E.audioMenuOpen = false;
            E.sfx("back");
            return;
        }
        if (b === "up" || b === "down") {
            if (sinks.length === 0)
                return;
            const next = Math.max(0, Math.min(sinks.length - 1, index + (b === "up" ? -1 : 1)));
            if (next !== index) {
                index = next;
                E.sfx("move");
            }
            return;
        }
        if (b === "a" || b === "start") {
            const s = sinks[index];
            if (s && s.name) {
                E.selectAudioSink(s.name);
                E.audioMenuOpen = false;
                E.sfx("select");
            }
            return;
        }
        if (b === "x") {
            E.refreshAudioSinks();
            E.sfx("move");
            return;
        }
    }

    visible: opacity > 0.01
    opacity: shown ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: PowerSaving.active ? 0 : 180
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(4 / 255, 5 / 255, 11 / 255, 0.72)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.elysium.audioMenuOpen = false;
            root.elysium.sfx("back");
        }
    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 560)
        height: Math.min(parent.height - 180, contentCol.implicitHeight + 52)
        radius: 26
        color: Qt.rgba(12 / 255, 14 / 255, 22 / 255, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        scale: root.shown ? 1 : 0.95

        Behavior on scale {
            NumberAnimation {
                duration: PowerSaving.active ? 0 : 220
                easing.type: Easing.OutCubic
            }
        }

        // Línea especular superior *Liquid Glass*
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 26
            anchors.rightMargin: 26
            height: 1
            color: Qt.rgba(1, 1, 1, 0.24)
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: contentCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 26
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                MaterialIcon {
                    text: "headphones"
                    color: root.accent
                    fill: 1
                    renderType: Text.CurveRendering
                    fontStyle: Tokens.font.icon.size(20).build()
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        text: qsTr("Salida de audio")
                        color: "#f7f5fa"
                        font.family: Tokens.font.display.small.family
                        font.pixelSize: 22
                        font.weight: Font.Medium
                        renderType: Text.CurveRendering
                    }

                    StyledText {
                        text: qsTr("Se recuerda entre sesiones y no cambia sola al entrar")
                        color: "#c6c2ce"
                        font.pixelSize: 13
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            StyledText {
                visible: root.sinks.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 14
                Layout.bottomMargin: 14
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("No se encontraron salidas de audio en PipeWire")
                color: "#c6c2ce"
                font.pixelSize: 14
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: root.sinks.length > 0

                Repeater {
                    model: root.sinks

                    Rectangle {
                        id: row

                        required property var modelData
                        required property int index
                        readonly property bool sel: index === root.index
                        readonly property bool isCurrent: modelData.name === root.elysium.currentSink
                        readonly property bool isPreferred: root.elysium.preferredSink.length > 0 && modelData.name === root.elysium.preferredSink

                        Layout.fillWidth: true
                        implicitHeight: 68
                        radius: 18
                        color: sel
                            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                            : (isCurrent ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.03))
                        border.width: 1.5
                        border.color: sel
                            ? root.accent
                            : (isCurrent ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.36) : Qt.rgba(1, 1, 1, 0.08))
                        scale: rowMouse.pressed ? 0.985 : 1

                        Behavior on scale {
                            NumberAnimation {
                                duration: PowerSaving.active ? 0 : 120
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }

                        Behavior on border.color {
                            ColorAnimation { duration: 150 }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            spacing: 14

                            MaterialIcon {
                                text: row.modelData.icon ?? "volume_up"
                                color: (row.sel || row.isCurrent) ? root.accent : "#c6c2ce"
                                fill: (row.sel || row.isCurrent) ? 1 : 0
                                renderType: Text.CurveRendering
                                fontStyle: Tokens.font.icon.size(20).build()
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    text: row.modelData.label ?? row.modelData.description ?? row.modelData.name
                                    color: "#f7f5fa"
                                    font.pixelSize: 15
                                    font.weight: (row.sel || row.isCurrent) ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: {
                                        const parts = [row.modelData.kindLabel ?? ""];
                                        if (row.isCurrent)
                                            parts.push(qsTr("Activa"));
                                        if (row.isPreferred && !row.isCurrent)
                                            parts.push(qsTr("Preferida"));
                                        return parts.filter(Boolean).join(" · ");
                                    }
                                    color: row.isCurrent ? root.accent : "#c6c2ce"
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                visible: row.isCurrent
                                width: 9
                                height: 9
                                radius: 4.5
                                color: root.accent
                            }
                        }

                        MouseArea {
                            id: rowMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.index = row.index
                            onClicked: {
                                root.index = row.index;
                                root.pad("a");
                            }
                        }
                    }
                }
            }
        }
    }
}
