pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var elysium
    required property var game
    property color accent: game?.accent ?? "#5ee09a"
    property int selectedRow: 0
    property bool logOpen: false

    signal closeRequested()
    signal playRequested()

    readonly property var info: elysium.gameInfoData
    readonly property bool lauraOn: elysium.lauraFor(game)

    function handlePad(b: string): void {
        if (logOpen) {
            if (b === "b" || b === "a" || b === "y") {
                logOpen = false;
                elysium.sfx("back");
            } else if (b === "up") {
                logList.contentY = Math.max(0, logList.contentY - 64);
            } else if (b === "down") {
                logList.contentY = Math.min(Math.max(0, logList.contentHeight - logList.height), logList.contentY + 64);
            }
            return;
        }
        if (b === "b" || b === "y") {
            closeRequested();
        } else if (b === "up") {
            selectedRow = (selectedRow + 4) % 5;
            elysium.sfx("move");
        } else if (b === "down") {
            selectedRow = (selectedRow + 1) % 5;
            elysium.sfx("move");
        } else if (b === "a") {
            executeRow(selectedRow);
        } else if (b === "x") {
            elysium.setLauraFor(game, !lauraOn);
            elysium.sfx(!lauraOn ? "toggle_on" : "toggle_off");
        }
    }

    function executeRow(idx: int): void {
        if (idx === 0) {
            elysium.sfx("dialog");
            elysium.hookshotCheck(true);
        } else if (idx === 1) {
            elysium.sfx("move");
            elysium.loadGameInfo(game);
        } else if (idx === 2) {
            elysium.setLauraFor(game, !lauraOn);
            elysium.sfx(!lauraOn ? "toggle_on" : "toggle_off");
        } else if (idx === 3) {
            elysium.sfx("dialog");
            logOpen = true;
        } else if (idx === 4) {
            elysium.sfx("move");
            elysium.loadGameInfo(game);
        }
    }

    onVisibleChanged: {
        if (visible) {
            selectedRow = 0;
            logOpen = false;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(4 / 255, 5 / 255, 11 / 255, 0.88)
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14) }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.08) }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 72
        anchors.rightMargin: 72
        anchors.topMargin: 100
        anchors.bottomMargin: 88
        spacing: 64

        ColumnLayout {
            Layout.preferredWidth: 380
            Layout.alignment: Qt.AlignVCenter
            spacing: 20

            Image {
                Layout.preferredWidth: 330
                Layout.preferredHeight: 165
                source: root.game?.logo ? `file://${root.game.logo}` : ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                asynchronous: true
                visible: status === Image.Ready
            }

            StyledText {
                Layout.fillWidth: true
                visible: !(root.game?.logo)
                text: root.game?.shortName ?? root.game?.name ?? ""
                color: "#f7f5fa"
                font.family: Tokens.font.display.large.family
                font.pixelSize: 48
                font.weight: Font.Medium
                wrapMode: Text.WordWrap
            }

            StyledText {
                Layout.fillWidth: true
                text: [root.game?.subtitle, root.game?.tag].filter(Boolean).join(" · ")
                color: "#c6c2ce"
                font.pixelSize: 16
                wrapMode: Text.WordWrap
            }

            Row {
                Layout.topMargin: 8
                spacing: 12

                Rectangle {
                    implicitWidth: playRow.implicitWidth + 36
                    implicitHeight: 46
                    radius: 23
                    color: root.accent
                    scale: playArea.pressed ? 0.96 : 1.0

                    Behavior on scale {
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }

                    Row {
                        id: playRow
                        anchors.centerIn: parent
                        spacing: 10

                        PadGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            letter: "A"
                            dark: true
                            size: 24
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Jugar")
                            color: "#070a08"
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: playArea
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.playRequested()
                    }
                }

                Rectangle {
                    implicitWidth: backRow.implicitWidth + 32
                    implicitHeight: 46
                    radius: 23
                    color: backArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.16)
                    scale: backArea.pressed ? 0.96 : 1.0

                    Behavior on scale {
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }

                    Row {
                        id: backRow
                        anchors.centerIn: parent
                        spacing: 10

                        PadGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            letter: "B"
                            size: 24
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Volver")
                            color: "#f7f5fa"
                            font.pixelSize: 14
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: backArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredWidth: 720
            Layout.minimumWidth: 520
            Layout.preferredHeight: rowsCol.implicitHeight + 20
            Layout.alignment: Qt.AlignVCenter
            radius: 28
            color: Qt.rgba(1, 1, 1, 0.045)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 28
                anchors.rightMargin: 28
                height: 1
                color: Qt.rgba(1, 1, 1, 0.22)
            }

            ColumnLayout {
                id: rowsCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 2

                InfoRow {
                    rowIdx: 0
                    iconName: "system_update_alt"
                    title: qsTr("Buscar actualización")
                    desc: root.elysium.hsChecking
                        ? qsTr("Comprobando versión…")
                        : (root.elysium.hsCheck?.update
                            ? qsTr("Nueva versión disponible: %1").arg(root.elysium.hsCheck.latest ?? "")
                            : qsTr("Al día · pulsa A para volver a comprobar"))
                    val: root.info.version || "—"
                }

                RowDivider {}

                InfoRow {
                    rowIdx: 1
                    iconName: "hard_drive"
                    title: qsTr("Espacio en disco")
                    desc: qsTr("romfs %1 · binario %2 · caché shaders %3")
                        .arg(root.info.romfsSize || "—")
                        .arg(root.info.binSize || "—")
                        .arg(root.info.cacheSize || "—")
                    val: root.info.totalSize || "—"
                    showDiskBar: true
                }

                RowDivider {}

                InfoRow {
                    rowIdx: 2
                    iconName: root.lauraOn ? "graphic_eq" : "voice_over_off"
                    title: qsTr("Laura IA en este juego")
                    desc: qsTr("Apagar libera gráfica (VRAM) mientras juegas")
                    val: root.lauraOn ? qsTr("Activa") : qsTr("Apagada")
                }

                RowDivider {}

                InfoRow {
                    rowIdx: 3
                    iconName: "bug_report"
                    title: qsTr("Diagnóstico y errores")
                    desc: root.info.logSummary || qsTr("Sin registros recientes")
                    val: qsTr("Ver log")
                }

                RowDivider {}

                InfoRow {
                    rowIdx: 4
                    iconName: "folder_open"
                    title: qsTr("Build e instalación")
                    desc: [root.info.source, root.game?.installPath].filter(Boolean).join(" · ")
                    val: root.info.lastRun || "—"
                }
            }
        }
    }

    Rectangle {
        visible: root.logOpen
        anchors.fill: parent
        color: Qt.rgba(4 / 255, 5 / 255, 11 / 255, 0.86)
        z: 10

        MouseArea {
            anchors.fill: parent
            onClicked: root.logOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 140, 1080)
            height: Math.min(parent.height - 180, 620)
            radius: 26
            color: Qt.rgba(14 / 255, 16 / 255, 24 / 255, 0.96)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 28
                spacing: 16

                RowLayout {
                    Layout.fillWidth: true

                    MaterialIcon {
                        text: "bug_report"
                        color: root.accent
                        fontStyle: Tokens.font.icon.size(18).build()
                        renderType: Text.CurveRendering
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: qsTr("Diagnóstico · %1").arg(root.info.logSummary || "longshot_log.txt")
                        color: "#f7f5fa"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        implicitWidth: closeLogRow.implicitWidth + 24
                        implicitHeight: 34
                        radius: 17
                        color: Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        Row {
                            id: closeLogRow
                            anchors.centerIn: parent
                            spacing: 6

                            PadGlyph { letter: "B"; size: 20 }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("Cerrar")
                                color: "#f7f5fa"
                                font.pixelSize: 13
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.logOpen = false
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.1)
                }

                ListView {
                    id: logList

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: root.info.logLines || []

                    delegate: StyledText {
                        required property string modelData

                        width: logList.width
                        text: modelData
                        color: /error|fatal|crash|exception/i.test(modelData) ? "#ff9ca6" : "#f5d08a"
                        font.family: Tokens.font.mono.family
                        font.pixelSize: 12
                        wrapMode: Text.WrapAnywhere
                    }
                }

                StyledText {
                    visible: (root.info.logLines || []).length === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: qsTr("No se encontraron avisos ni errores recientes en el registro.")
                    color: "#c6c2ce"
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

    component RowDivider: Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: 22
        Layout.rightMargin: 22
        height: 1
        color: Qt.rgba(1, 1, 1, 0.06)
    }

    component InfoRow: Rectangle {
        id: ir

        property int rowIdx
        property string iconName
        property string title
        property string desc
        property string val
        property bool showDiskBar: false
        readonly property bool selected: root.selectedRow === rowIdx

        Layout.fillWidth: true
        implicitHeight: Math.max(76, irRow.implicitHeight + 34)
        radius: 18
        color: selected
            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
            : (irArea.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
        border.width: 1.5
        border.color: selected ? root.accent : "transparent"

        Behavior on color {
            ColorAnimation { duration: 160 }
        }

        Behavior on border.color {
            ColorAnimation { duration: 160 }
        }

        RowLayout {
            id: irRow

            anchors.fill: parent
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 18

            MaterialIcon {
                text: ir.iconName
                color: root.accent
                fontStyle: Tokens.font.icon.size(18).build()
                renderType: Text.CurveRendering
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                StyledText {
                    Layout.fillWidth: true
                    text: ir.title
                    color: "#f7f5fa"
                    font.pixelSize: 18
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: ir.desc
                    color: "#c6c2ce"
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }

                Row {
                    visible: ir.showDiskBar
                    Layout.topMargin: 6
                    width: 180
                    height: 6
                    spacing: 2

                    Rectangle {
                        width: Math.max(6, Math.round(176 * (root.info.romfsFrac ?? 0.92)))
                        height: 6
                        radius: 3
                        color: root.accent
                    }
                    Rectangle {
                        width: Math.max(6, Math.round(176 * (root.info.binFrac ?? 0.05)))
                        height: 6
                        radius: 3
                        color: "#8ec5ff"
                    }
                    Rectangle {
                        width: Math.max(6, Math.round(176 * (root.info.cacheFrac ?? 0.03)))
                        height: 6
                        radius: 3
                        color: "#f5b963"
                    }
                }
            }

            StyledText {
                text: ir.val
                color: "#f7f5fa"
                font.family: Tokens.font.mono.family
                font.pixelSize: 14
                font.weight: Font.Medium
            }
        }

        MouseArea {
            id: irArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.selectedRow = ir.rowIdx
            onClicked: {
                root.selectedRow = ir.rowIdx;
                root.executeRow(ir.rowIdx);
            }
        }
    }
}
