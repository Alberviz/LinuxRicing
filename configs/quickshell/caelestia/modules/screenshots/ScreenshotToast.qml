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

    property bool shown: Screenshots.toastVisible && Screenshots.activeToast !== null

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
        interval: 240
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

                screen: modelData
                name: "screenshot-toast"

                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                anchors.top: true
                anchors.right: true
                margins.top: (GlobalConfig.border?.thickness ?? 8) + 20
                margins.right: (GlobalConfig.border?.thickness ?? 8) + 20

                implicitWidth: 328
                implicitHeight: card.implicitHeight + 8

                visible: isTargetMonitor

                Region {
                    id: emptyMask
                }
                mask: scope.shown ? null : emptyMask

                StyledRect {
                    id: card

                    readonly property var entry: Screenshots.activeToast
                    readonly property bool isSaved: Boolean(entry && entry.saved)
                    readonly property int durationMs: 3200
                    property real remainingMs: durationMs
                    property bool hovered: cardHover.hovered
                    property real dragOffset: 0
                    property bool dragging: false

                    readonly property color statusGreen: "#8cc49a"
                    readonly property color statusAmber: "#d9b478"

                    width: 316
                    implicitHeight: contentCol.implicitHeight
                    anchors.right: parent.right
                    anchors.top: parent.top

                    radius: 15
                    clip: true
                    color: Qt.alpha(Colours.palette.m3surfaceContainer, 0.96)
                    border.width: 1
                    border.color: isSaved
                        ? Qt.alpha(statusGreen, 0.5)
                        : Qt.alpha(Colours.palette.m3outlineVariant, 0.9)

                    opacity: {
                        if (!scope.shown)
                            return 0;
                        if (dragOffset > 0)
                            return Math.max(0.2, 1 - dragOffset / 240);
                        return 1;
                    }
                    scale: scope.shown ? 1 : 0.97

                    transform: Translate {
                        x: scope.shown ? card.dragOffset : 26
                        Behavior on x {
                            enabled: !card.dragging
                            NumberAnimation {
                                duration: scope.shown ? 220 : 170
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Behavior on opacity {
                        enabled: !card.dragging
                        NumberAnimation {
                            duration: scope.shown ? 180 : 160
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on border.color {
                        CAnim {}
                    }

                    function restartCountdown(): void {
                        dragOffset = 0;
                        dragging = false;
                        remainingMs = durationMs;
                    }

                    Connections {
                        target: Screenshots
                        function onToastSeqChanged(): void {
                            card.restartCountdown();
                        }
                        function onToastVisibleChanged(): void {
                            if (Screenshots.toastVisible)
                                card.restartCountdown();
                        }
                    }

                    HoverHandler {
                        id: cardHover
                    }

                    Timer {
                        id: countdownTimer
                        interval: 16
                        repeat: true
                        running: scope.shown && !card.hovered && !card.dragging
                        onTriggered: {
                            card.remainingMs -= interval;
                            if (card.remainingMs <= 0) {
                                card.remainingMs = 0;
                                Screenshots.dismissToast();
                            }
                        }
                    }

                    Timer {
                        id: savedCloseTimer
                        interval: 900
                        onTriggered: {
                            if (!card.hovered)
                                Screenshots.dismissToast();
                        }
                    }

                    ColumnLayout {
                        id: contentCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        spacing: 0

                        // Unobstructed photo stage — click opens Quick Look, drag right dismisses
                        Item {
                            id: stageWrap

                            Layout.fillWidth: true
                            Layout.preferredHeight: 164

                            Rectangle {
                                anchors.fill: parent
                                color: Colours.palette.m3surfaceContainerLowest
                            }

                            StyledClippingRect {
                                anchors.fill: parent
                                anchors.margins: 8
                                radius: 9
                                color: Colours.palette.m3surfaceContainerLowest

                                Image {
                                    anchors.fill: parent
                                    source: card.entry?.path ? Qt.resolvedUrl("file://" + card.entry.path) : ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                    smooth: true
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 9
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.06)
                                }
                            }

                            // Subtle hover affordance: "Ampliar"
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0.05, 0.045, 0.04, thumbDrag.containsMouse && !card.dragging ? 0.34 : 0)

                                Behavior on color {
                                    ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                                }

                                StyledRect {
                                    anchors.centerIn: parent
                                    radius: 99
                                    color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.92)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.16)
                                    implicitWidth: zoomLabel.implicitWidth + 24
                                    implicitHeight: 28
                                    opacity: thumbDrag.containsMouse && !card.dragging ? 1 : 0
                                    scale: thumbDrag.containsMouse && !card.dragging ? 1 : 0.96

                                    Behavior on opacity {
                                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on scale {
                                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                    }

                                    StyledText {
                                        id: zoomLabel
                                        anchors.centerIn: parent
                                        text: qsTr("Ampliar")
                                        font: Tokens.font.label.medium
                                        color: Colours.palette.m3onSurface
                                    }
                                }
                            }

                            // 2px luminous countdown hairline at bottom of photo
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 2
                                color: Qt.rgba(1, 1, 1, 0.07)

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: card.isSaved
                                        ? parent.width
                                        : parent.width * Math.max(0, Math.min(1, card.remainingMs / card.durationMs))
                                    color: card.isSaved
                                        ? card.statusGreen
                                        : card.hovered
                                            ? card.statusAmber
                                            : Colours.palette.m3primary

                                    Behavior on color {
                                        ColorAnimation { duration: 140 }
                                    }
                                }
                            }

                            // 1:1 swipe-right gesture + click to open Quick Look
                            MouseArea {
                                id: thumbDrag

                                property real startX: 0
                                property real lastX: 0
                                property double lastT: 0
                                property real velX: 0
                                property bool moved: false

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                onPressed: event => {
                                    startX = event.x;
                                    lastX = event.x;
                                    lastT = Date.now();
                                    velX = 0;
                                    moved = false;
                                }

                                onPositionChanged: event => {
                                    if (!pressed)
                                        return;
                                    const dx = event.x - startX;
                                    if (!moved && Math.abs(dx) > 6) {
                                        moved = true;
                                        card.dragging = true;
                                    }
                                    if (!moved)
                                        return;
                                    const now = Date.now();
                                    const dt = Math.max(1, now - lastT);
                                    velX = ((event.x - lastX) / dt) * 1000;
                                    lastX = event.x;
                                    lastT = now;
                                    // Rubber-band left, 1:1 right
                                    card.dragOffset = dx > 0 ? dx : dx * 0.2;
                                }

                                onReleased: {
                                    if (moved) {
                                        card.dragging = false;
                                        const projected = card.dragOffset + velX * 0.14;
                                        if (projected > 100) {
                                            Screenshots.dismissToast();
                                        } else {
                                            card.dragOffset = 0;
                                        }
                                    } else if (card.entry) {
                                        Screenshots.openQuickLookById(card.entry.id);
                                    }
                                    moved = false;
                                }
                            }
                        }

                        // Quiet typographic footer — zero Material icons
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 12
                            Layout.rightMargin: 10
                            Layout.topMargin: 10
                            Layout.bottomMargin: 10
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 6

                                    Rectangle {
                                        width: 6
                                        height: 6
                                        radius: 3
                                        color: card.statusGreen
                                    }

                                    StyledText {
                                        text: card.isSaved ? qsTr("Guardada") : qsTr("Copiada")
                                        font: Tokens.font.label.medium
                                        color: card.isSaved ? card.statusGreen : Colours.palette.m3onSurface
                                    }
                                }

                                StyledText {
                                    text: card.isSaved
                                        ? qsTr("Imágenes/Capturas")
                                        : (card.entry && card.entry.width > 0 ? `${card.entry.width} × ${card.entry.height}` : "")
                                    font: Tokens.font.label.small
                                    color: Colours.palette.m3onSurfaceVariant
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Clean Guardar button (instant press scale 0.97)
                            StyledRect {
                                implicitWidth: saveTxt.implicitWidth + 22
                                implicitHeight: 28
                                radius: 8
                                scale: saveArea.pressed ? 0.97 : 1
                                color: card.isSaved
                                    ? Qt.alpha(card.statusGreen, 0.14)
                                    : (card.hovered || saveArea.containsMouse)
                                        ? Colours.palette.m3primary
                                        : Qt.alpha(Colours.palette.m3onSurface, 0.09)
                                border.width: 1
                                border.color: card.isSaved
                                    ? Qt.alpha(card.statusGreen, 0.34)
                                    : (card.hovered || saveArea.containsMouse)
                                        ? "transparent"
                                        : Qt.alpha(Colours.palette.m3onSurface, 0.14)

                                Behavior on scale {
                                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                                }

                                StyledText {
                                    id: saveTxt
                                    anchors.centerIn: parent
                                    text: card.isSaved ? qsTr("✓ Lista") : qsTr("Guardar")
                                    font: Tokens.font.label.medium
                                    color: card.isSaved
                                        ? card.statusGreen
                                        : (card.hovered || saveArea.containsMouse)
                                            ? Colours.palette.m3onPrimary
                                            : Colours.palette.m3onSurface
                                }

                                MouseArea {
                                    id: saveArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (card.entry && !card.isSaved) {
                                            Screenshots.saveItem(card.entry.id);
                                            savedCloseTimer.restart();
                                        }
                                    }
                                }
                            }

                            // Discreet close ×
                            StyledRect {
                                visible: !card.isSaved
                                width: 24
                                height: 24
                                radius: 7
                                color: closeArea.containsMouse
                                    ? Qt.alpha(Colours.palette.m3onSurface, 0.09)
                                    : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "×"
                                    font: Tokens.font.title.small
                                    color: closeArea.containsMouse
                                        ? Colours.palette.m3onSurface
                                        : Colours.palette.m3onSurfaceVariant
                                }

                                MouseArea {
                                    id: closeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Screenshots.dismissToast()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
