pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services

Scope {
    id: scope

    property bool shown: Screenshots.quickLookOpen && Screenshots.currentQuickLookItem !== null

    onShownChanged: {
        if (shown) {
            unloadTimer.stop();
            loader.activeAsync = true;
        } else {
            unloadTimer.restart();
        }
    }

    Timer {
        id: unloadTimer
        interval: 220
        onTriggered: {
            if (!scope.shown)
                loader.activeAsync = false;
        }
    }

    LazyLoader {
        id: loader

        Variants {
            model: Screens.screens

            StyledWindow {
                id: win

                required property ShellScreen modelData

                readonly property bool isTargetMonitor: {
                    const mon = Hypr.monitorFor(win.modelData);
                    return mon === Hypr.focusedMonitor || (!Hypr.focusedMonitor && win.modelData.name.startsWith("eDP"));
                }

                readonly property var entry: Screenshots.currentQuickLookItem
                readonly property bool isSaved: Boolean(entry && entry.saved)
                readonly property bool justCopied: Boolean(entry && Screenshots.lastCopiedId === entry.id)
                readonly property string imgPath: Screenshots.effectivePath(entry)
                readonly property color statusGreen: "#8cc49a"
                readonly property color statusAmber: "#d9b478"

                screen: modelData
                name: "screenshot-quicklook"

                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: scope.shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                mask: scope.shown ? null : emptyMask

                anchors.top: true
                anchors.bottom: true
                anchors.left: true
                anchors.right: true

                Region {
                    id: emptyMask
                }

                // Scrim backdrop — click outside closes
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0.03, 0.03, 0.03, 0.78)
                    opacity: scope.shown ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: scope.shown ? 180 : 150
                            easing.type: Easing.OutCubic
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Screenshots.closeQuickLook()
                    }
                }

                // Keyboard focus root
                Item {
                    id: rootItem
                    anchors.fill: parent
                    visible: win.isTargetMonitor
                    focus: true

                    Component.onCompleted: forceActiveFocus()
                    Connections {
                        target: scope
                        function onShownChanged(): void {
                            if (scope.shown)
                                rootItem.forceActiveFocus();
                        }
                    }

                    Keys.onEscapePressed: Screenshots.closeQuickLook()
                    Keys.onLeftPressed: Screenshots.prevQuickLook()
                    Keys.onRightPressed: Screenshots.nextQuickLook()
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Space) {
                            Screenshots.closeQuickLook();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_S && win.entry) {
                            Screenshots.saveItem(win.entry.id);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_C && win.entry) {
                            Screenshots.copyItem(win.entry.id);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_E && win.entry) {
                            Screenshots.editItem(win.entry.id);
                            event.accepted = true;
                        }
                    }

                    // Quiet top metadata line
                    RowLayout {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 24
                        anchors.leftMargin: 32
                        anchors.rightMargin: 32
                        opacity: scope.shown ? 0.72 : 0

                        Behavior on opacity {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }

                        StyledText {
                            text: qsTr("Quick Look · Preview rápida")
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: qsTr("%1 / %2 · Esc para cerrar")
                                .arg(Screenshots.quickLookIndex + 1)
                                .arg(Math.max(1, Screenshots.items.length))
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }

                    // Left arrow
                    StyledRect {
                        visible: Screenshots.items.length > 1
                        anchors.left: parent.left
                        anchors.leftMargin: 28
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        radius: 20
                        color: prevArea.containsMouse
                            ? Colours.palette.m3surfaceContainerHigh
                            : Qt.alpha(Colours.palette.m3surfaceContainer, 0.84)
                        border.width: 1
                        border.color: Colours.palette.m3outlineVariant
                        opacity: scope.shown ? 1 : 0
                        scale: prevArea.pressed ? 0.94 : 1

                        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                        StyledText {
                            anchors.centerIn: parent
                            text: "←"
                            font: Tokens.font.title.small
                            color: prevArea.containsMouse ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                        }

                        MouseArea {
                            id: prevArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Screenshots.prevQuickLook()
                        }
                    }

                    // Right arrow
                    StyledRect {
                        visible: Screenshots.items.length > 1
                        anchors.right: parent.right
                        anchors.rightMargin: 28
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        radius: 20
                        color: nextArea.containsMouse
                            ? Colours.palette.m3surfaceContainerHigh
                            : Qt.alpha(Colours.palette.m3surfaceContainer, 0.84)
                        border.width: 1
                        border.color: Colours.palette.m3outlineVariant
                        opacity: scope.shown ? 1 : 0
                        scale: nextArea.pressed ? 0.94 : 1

                        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                        StyledText {
                            anchors.centerIn: parent
                            text: "→"
                            font: Tokens.font.title.small
                            color: nextArea.containsMouse ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                        }

                        MouseArea {
                            id: nextArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Screenshots.nextQuickLook()
                        }
                    }

                    // Hero full-size capture stage (origin anchored top-right for smooth expansion from corner toast)
                    StyledClippingRect {
                        id: heroFrame

                        readonly property real maxW: win.width * 0.8
                        readonly property real maxH: win.height * 0.74
                        readonly property real imgW: win.entry?.width > 0 ? win.entry.width : maxW
                        readonly property real imgH: win.entry?.height > 0 ? win.entry.height : maxH
                        readonly property real fitScale: Math.min(1.0, Math.min(maxW / imgW, maxH / imgH))

                        width: Math.max(360, Math.min(maxW, Math.round(imgW * fitScale) + 2))
                        height: Math.max(220, Math.min(maxH, Math.round(imgH * fitScale) + 2))
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -22

                        radius: 14
                        color: Colours.palette.m3surfaceContainerLowest
                        transformOrigin: Item.TopRight
                        opacity: scope.shown ? 1 : 0
                        scale: scope.shown ? 1 : 0.93

                        Behavior on opacity {
                            NumberAnimation {
                                duration: scope.shown ? 190 : 140
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: scope.shown ? 210 : 150
                                easing.type: Easing.OutCubic
                            }
                        }

                        // Swallow clicks on the image itself
                        MouseArea {
                            anchors.fill: parent
                        }

                        Image {
                            anchors.fill: parent
                            source: win.imgPath ? Qt.resolvedUrl("file://" + win.imgPath) : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            smooth: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 0.97, 0.94, 0.16)
                        }
                    }

                    // Minimal floating HUD capsule at bottom
                    StyledRect {
                        id: hudBar

                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 28

                        implicitWidth: hudRow.implicitWidth + 24
                        implicitHeight: 46
                        radius: 13
                        color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.94)
                        border.width: 1
                        border.color: Colours.palette.m3outlineVariant

                        opacity: scope.shown ? 1 : 0
                        transform: Translate {
                            y: scope.shown ? 0 : 8
                            Behavior on y {
                                NumberAnimation { duration: 190; easing.type: Easing.OutCubic }
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                        }

                        MouseArea {
                            anchors.fill: parent
                        }

                        RowLayout {
                            id: hudRow
                            anchors.centerIn: parent
                            spacing: 16

                            // Status + dimensions + age
                            RowLayout {
                                spacing: 8

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: win.isSaved ? win.statusGreen : win.statusAmber
                                }

                                StyledText {
                                    text: win.isSaved ? qsTr("Guardada") : qsTr("Temporal")
                                    font: Tokens.font.label.medium
                                    color: Colours.palette.m3onSurface
                                }

                                StyledText {
                                    visible: Boolean(win.entry && win.entry.width > 0)
                                    text: win.entry ? `${win.entry.width} × ${win.entry.height}` : ""
                                    font: Tokens.font.label.small
                                    color: Colours.palette.m3onSurfaceVariant
                                }

                                StyledText {
                                    text: "·"
                                    font: Tokens.font.label.small
                                    color: Colours.palette.m3onSurfaceVariant
                                }

                                StyledText {
                                    text: Screenshots.formatRelativeTime(win.entry?.createdAt ?? 0)
                                    font: Tokens.font.label.small
                                    color: Colours.palette.m3onSurfaceVariant
                                }
                            }

                            // 1px vertical separator
                            Rectangle {
                                width: 1
                                height: 16
                                color: Colours.palette.m3outlineVariant
                            }

                            // Actions with subtle keycaps
                            RowLayout {
                                spacing: 6

                                // Guardar [S]
                                StyledRect {
                                    implicitWidth: qlSaveRow.implicitWidth + 20
                                    implicitHeight: 30
                                    radius: 8
                                    scale: qlSaveArea.pressed ? 0.97 : 1
                                    color: win.isSaved
                                        ? Qt.alpha(win.statusGreen, 0.16)
                                        : qlSaveArea.containsMouse
                                            ? Qt.lighter(Colours.palette.m3primary, 1.06)
                                            : Colours.palette.m3primary

                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    RowLayout {
                                        id: qlSaveRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        StyledText {
                                            text: win.isSaved ? qsTr("✓ Guardada") : qsTr("Guardar")
                                            font: Tokens.font.label.medium
                                            color: win.isSaved ? win.statusGreen : Colours.palette.m3onPrimary
                                        }

                                        StyledRect {
                                            visible: !win.isSaved
                                            implicitWidth: 18
                                            implicitHeight: 16
                                            radius: 4
                                            color: Qt.rgba(0, 0, 0, 0.14)

                                            StyledText {
                                                anchors.centerIn: parent
                                                text: "S"
                                                font: Tokens.font.label.small
                                                color: Colours.palette.m3onPrimary
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: qlSaveArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (win.entry && !win.isSaved)
                                                Screenshots.saveItem(win.entry.id);
                                        }
                                    }
                                }

                                // Copiar [C]
                                StyledRect {
                                    implicitWidth: qlCopyRow.implicitWidth + 20
                                    implicitHeight: 30
                                    radius: 8
                                    scale: qlCopyArea.pressed ? 0.97 : 1
                                    color: win.justCopied
                                        ? Qt.alpha(win.statusGreen, 0.16)
                                        : qlCopyArea.containsMouse
                                            ? Qt.alpha(Colours.palette.m3onSurface, 0.12)
                                            : Qt.alpha(Colours.palette.m3onSurface, 0.06)

                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    RowLayout {
                                        id: qlCopyRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        StyledText {
                                            text: win.justCopied ? qsTr("✓ Copiada") : qsTr("Copiar")
                                            font: Tokens.font.label.medium
                                            color: win.justCopied ? win.statusGreen : Colours.palette.m3onSurface
                                        }

                                        StyledRect {
                                            visible: !win.justCopied
                                            implicitWidth: 18
                                            implicitHeight: 16
                                            radius: 4
                                            color: Qt.alpha(Colours.palette.m3onSurface, 0.08)

                                            StyledText {
                                                anchors.centerIn: parent
                                                text: "C"
                                                font: Tokens.font.label.small
                                                color: Colours.palette.m3onSurfaceVariant
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: qlCopyArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (win.entry)
                                                Screenshots.copyItem(win.entry.id);
                                        }
                                    }
                                }

                                // Anotar [E] — discreet tertiary action to open Swappy
                                StyledRect {
                                    implicitWidth: qlEditRow.implicitWidth + 18
                                    implicitHeight: 30
                                    radius: 8
                                    scale: qlEditArea.pressed ? 0.97 : 1
                                    color: qlEditArea.containsMouse
                                        ? Qt.alpha(Colours.palette.m3onSurface, 0.08)
                                        : "transparent"

                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                    RowLayout {
                                        id: qlEditRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        StyledText {
                                            text: qsTr("Anotar")
                                            font: Tokens.font.label.medium
                                            color: qlEditArea.containsMouse
                                                ? Colours.palette.m3onSurface
                                                : Colours.palette.m3onSurfaceVariant
                                        }

                                        StyledRect {
                                            implicitWidth: 18
                                            implicitHeight: 16
                                            radius: 4
                                            color: Qt.alpha(Colours.palette.m3onSurface, 0.08)

                                            StyledText {
                                                anchors.centerIn: parent
                                                text: "E"
                                                font: Tokens.font.label.small
                                                color: Colours.palette.m3onSurfaceVariant
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: qlEditArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (win.entry)
                                                Screenshots.editItem(win.entry.id);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
