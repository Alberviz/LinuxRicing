pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.controls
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
        interval: 280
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
                margins.top: (GlobalConfig.border?.thickness ?? 8) + 22
                margins.right: (GlobalConfig.border?.thickness ?? 8) + 22

                implicitWidth: 344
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

                    width: 340
                    implicitHeight: contentCol.implicitHeight + Tokens.padding.medium * 2
                    anchors.right: parent.right
                    anchors.top: parent.top

                    radius: Tokens.rounding.extraLarge
                    color: Colours.tPalette.m3surfaceContainer
                    border.width: 1
                    border.color: isSaved
                        ? Qt.alpha(Colours.palette.m3primary, 0.7)
                        : Qt.alpha(Colours.palette.m3outlineVariant, 0.9)

                    opacity: scope.shown ? 1 : 0
                    scale: scope.shown ? 1 : 0.94
                    transform: Translate {
                        x: scope.shown ? 0 : 28
                        Behavior on x {
                            NumberAnimation {
                                duration: 240
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: 240
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.1
                        }
                    }

                    Behavior on border.color {
                        CAnim {}
                    }

                    function restartCountdown(): void {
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
                        interval: 30
                        repeat: true
                        running: scope.shown && !card.hovered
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
                        interval: 1050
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
                        anchors.margins: Tokens.padding.medium
                        spacing: Tokens.spacing.small + 2

                        // Clean dedicated header row above preview
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledRect {
                                radius: Tokens.rounding.full
                                color: card.isSaved
                                    ? Colours.palette.m3primaryContainer
                                    : Qt.alpha(Colours.palette.m3primary, 0.14)
                                border.width: 1
                                border.color: Qt.alpha(Colours.palette.m3primary, 0.4)
                                implicitWidth: statusRow.implicitWidth + 14
                                implicitHeight: 24

                                RowLayout {
                                    id: statusRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    MaterialIcon {
                                        text: card.isSaved ? "bookmark_added" : "content_paste_go"
                                        fill: 1
                                        fontStyle: Tokens.font.icon.builders.small.scale(0.92).build()
                                        color: card.isSaved ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                                    }

                                    StyledText {
                                        text: card.isSaved ? qsTr("Guardada en Capturas") : qsTr("En el portapapeles")
                                        font: Tokens.font.label.small
                                        color: card.isSaved ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                visible: Boolean(card.entry && card.entry.width > 0 && card.entry.height > 0)
                                text: card.entry ? `${card.entry.width}×${card.entry.height}` : ""
                                font: Tokens.font.label.small
                                color: Colours.palette.m3onSurfaceVariant
                            }

                            StyledRect {
                                width: 24
                                height: 24
                                radius: Tokens.rounding.full
                                color: closeArea.containsMouse
                                    ? Colours.palette.m3surfaceContainerHighest
                                    : Colours.palette.m3surfaceContainerHigh

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "close"
                                    fontStyle: Tokens.font.icon.builders.small.scale(0.92).build()
                                    color: Colours.palette.m3onSurfaceVariant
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

                        // Hero preview stage ("Contacto Fotográfico") — 100% unobstructed
                        StyledClippingRect {
                            id: previewStage

                            Layout.fillWidth: true
                            Layout.preferredHeight: 168
                            radius: Tokens.rounding.large
                            color: Colours.palette.m3surfaceContainerLowest

                            // Subtle ambient backdrop of the capture itself
                            Image {
                                anchors.fill: parent
                                source: card.entry?.path ? Qt.resolvedUrl("file://" + card.entry.path) : ""
                                fillMode: Image.PreserveAspectCrop
                                opacity: 0.14
                                asynchronous: true
                                cache: false
                            }

                            // Crisp full screenshot preview
                            Image {
                                id: thumbImg
                                anchors.fill: parent
                                anchors.margins: 8
                                source: card.entry?.path ? Qt.resolvedUrl("file://" + card.entry.path) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                                smooth: true
                            }

                            // Luminous countdown bar integrated at bottom of preview
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 3
                                color: Qt.alpha(Colours.palette.m3outlineVariant, 0.25)

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * Math.max(0, Math.min(1, card.remainingMs / card.durationMs))
                                    radius: 2
                                    color: card.hovered
                                        ? Colours.palette.m3tertiary
                                        : Colours.palette.m3primary

                                    Behavior on color {
                                        CAnim {}
                                    }
                                }
                            }

                            // Subtle inner border
                            Rectangle {
                                anchors.fill: parent
                                radius: previewStage.radius
                                color: "transparent"
                                border.width: 1
                                border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.45)
                            }
                        }

                        // Action bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small

                            // Primary action: Guardar
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: Tokens.rounding.full
                                color: card.isSaved
                                    ? Colours.palette.m3primaryContainer
                                    : saveArea.containsMouse
                                        ? Qt.lighter(Colours.palette.m3primary, 1.08)
                                        : Colours.palette.m3primary

                                Behavior on color {
                                    CAnim {}
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialIcon {
                                        text: card.isSaved ? "check" : "bookmark_add"
                                        fill: 1
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: card.isSaved ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onPrimary
                                    }

                                    StyledText {
                                        text: card.isSaved ? qsTr("Guardada") : qsTr("Guardar")
                                        font: Tokens.font.label.medium
                                        color: card.isSaved ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onPrimary
                                    }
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

                            // Tonal action: Editar (swappy)
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: Tokens.rounding.full
                                color: editArea.containsMouse
                                    ? Colours.palette.m3secondary
                                    : Colours.palette.m3secondaryContainer

                                Behavior on color {
                                    CAnim {}
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialIcon {
                                        text: "edit"
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: editArea.containsMouse
                                            ? Colours.palette.m3onSecondary
                                            : Colours.palette.m3onSecondaryContainer
                                    }

                                    StyledText {
                                        text: qsTr("Editar")
                                        font: Tokens.font.label.medium
                                        color: editArea.containsMouse
                                            ? Colours.palette.m3onSecondary
                                            : Colours.palette.m3onSecondaryContainer
                                    }
                                }

                                MouseArea {
                                    id: editArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (card.entry)
                                            Screenshots.editItem(card.entry.id);
                                    }
                                }
                            }

                            // Compact icon button: Bandeja de recientes
                            StyledRect {
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                radius: Tokens.rounding.full
                                color: galleryArea.containsMouse
                                    ? Colours.palette.m3surfaceContainerHighest
                                    : Colours.palette.m3surfaceContainerHigh
                                border.width: 1
                                border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.7)

                                Behavior on color {
                                    CAnim {}
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "photo_library"
                                    fontStyle: Tokens.font.icon.builders.small.build()
                                    color: Colours.palette.m3onSurface
                                }

                                MouseArea {
                                    id: galleryArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Screenshots.openGallery()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
