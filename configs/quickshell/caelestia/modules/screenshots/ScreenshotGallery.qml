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

    property bool shown: Screenshots.galleryOpen
    property string filterMode: "all" // "all" | "temp" | "saved"

    readonly property var filteredItems: {
        const list = Screenshots.items || [];
        if (filterMode === "temp")
            return list.filter(it => !it.saved);
        if (filterMode === "saved")
            return list.filter(it => Boolean(it.saved));
        return list;
    }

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
                name: "screenshot-gallery"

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

                // Dimmed backdrop
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.55)
                    opacity: scope.shown ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Screenshots.closeGallery()
                    }
                }

                // Main centered dialog
                StyledRect {
                    id: dialog

                    anchors.centerIn: parent
                    visible: win.isTargetMonitor

                    width: Math.min(860, win.width - 80)
                    height: Math.min(640, win.height - 100)
                    radius: Tokens.rounding.extraLarge
                    color: Colours.palette.m3surfaceContainer
                    border.width: 1
                    border.color: Colours.palette.m3outlineVariant

                    opacity: scope.shown ? 1 : 0
                    scale: scope.shown ? 1 : 0.94

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.08
                        }
                    }

                    focus: true
                    Keys.onEscapePressed: Screenshots.closeGallery()

                    // Swallow clicks inside dialog
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.large
                        spacing: Tokens.spacing.medium

                        // Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.medium

                            StyledRect {
                                Layout.preferredWidth: 44
                                Layout.preferredHeight: 44
                                radius: Tokens.rounding.medium
                                color: Qt.alpha(Colours.palette.m3primary, 0.18)
                                border.width: 1.5
                                border.color: Colours.palette.m3primary

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "photo_library"
                                    fontStyle: Tokens.font.icon.builders.medium.scale(1.15).weight(Font.Bold).build()
                                    color: Colours.palette.m3primary
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    text: qsTr("Capturas recientes")
                                    font: Tokens.font.title.medium
                                    color: Colours.palette.m3onSurface
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: qsTr("%1 temporales · %2 guardadas · caducan a las 72 h")
                                        .arg(Screenshots.tempCount)
                                        .arg(Screenshots.savedCount)
                                    font: Tokens.font.body.small
                                    color: Colours.palette.m3onSurfaceVariant
                                    elide: Text.ElideRight
                                }
                            }

                            // Open Capturas folder
                            StyledRect {
                                implicitWidth: openDirRow.implicitWidth + 18
                                implicitHeight: 34
                                radius: Tokens.rounding.full
                                color: openDirMouse.containsMouse
                                    ? Colours.palette.m3surfaceContainerHighest
                                    : Colours.palette.m3surfaceContainerHigh
                                border.width: 1
                                border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.7)

                                RowLayout {
                                    id: openDirRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialIcon {
                                        text: "folder_open"
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: Colours.palette.m3onSurface
                                    }

                                    StyledText {
                                        text: qsTr("Carpeta")
                                        font: Tokens.font.label.medium
                                        color: Colours.palette.m3onSurface
                                    }
                                }

                                MouseArea {
                                    id: openDirMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Screenshots.openFolder("")
                                }
                            }

                            // Clear temporary captures
                            StyledRect {
                                visible: Screenshots.tempCount > 0
                                implicitWidth: clearRow.implicitWidth + 18
                                implicitHeight: 34
                                radius: Tokens.rounding.full
                                color: clearMouse.containsMouse
                                    ? Colours.palette.m3errorContainer
                                    : Colours.palette.m3surfaceContainerHigh
                                border.width: 1
                                border.color: clearMouse.containsMouse
                                    ? Qt.alpha(Colours.palette.m3error, 0.5)
                                    : Qt.alpha(Colours.palette.m3outlineVariant, 0.7)

                                Behavior on color {
                                    CAnim {}
                                }

                                RowLayout {
                                    id: clearRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialIcon {
                                        text: "delete_sweep"
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: clearMouse.containsMouse
                                            ? Colours.palette.m3onErrorContainer
                                            : Colours.palette.m3onSurfaceVariant
                                    }

                                    StyledText {
                                        text: qsTr("Vaciar temporales")
                                        font: Tokens.font.label.medium
                                        color: clearMouse.containsMouse
                                            ? Colours.palette.m3onErrorContainer
                                            : Colours.palette.m3onSurfaceVariant
                                    }
                                }

                                MouseArea {
                                    id: clearMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Screenshots.clearTemporary()
                                }
                            }

                            // Close button
                            StyledRect {
                                width: 34
                                height: 34
                                radius: Tokens.rounding.full
                                color: closeBtnMouse.containsMouse
                                    ? Colours.palette.m3surfaceContainerHighest
                                    : Colours.palette.m3surfaceContainerHigh

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "close"
                                    fontStyle: Tokens.font.icon.builders.small.build()
                                    color: Colours.palette.m3onSurfaceVariant
                                }

                                MouseArea {
                                    id: closeBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Screenshots.closeGallery()
                                }
                            }
                        }

                        // Filter tabs + quick tip
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.small

                            Repeater {
                                model: [
                                    { key: "all", label: qsTr("Todas (%1)").arg(Screenshots.items.length) },
                                    { key: "temp", label: qsTr("Temporales (%1)").arg(Screenshots.tempCount) },
                                    { key: "saved", label: qsTr("Guardadas (%1)").arg(Screenshots.savedCount) }
                                ]

                                delegate: StyledRect {
                                    required property var modelData
                                    readonly property bool active: scope.filterMode === modelData.key

                                    implicitWidth: tabTxt.implicitWidth + 24
                                    implicitHeight: 32
                                    radius: Tokens.rounding.full
                                    color: active
                                        ? Colours.palette.m3primaryContainer
                                        : tabMouse.containsMouse
                                            ? Colours.palette.m3surfaceContainerHighest
                                            : Colours.palette.m3surfaceContainerHigh
                                    border.width: active ? 1 : 0
                                    border.color: Qt.alpha(Colours.palette.m3primary, 0.5)

                                    Behavior on color {
                                        CAnim {}
                                    }

                                    StyledText {
                                        id: tabTxt
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font: Tokens.font.label.medium
                                        color: active
                                            ? Colours.palette.m3onPrimaryContainer
                                            : Colours.palette.m3onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: tabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: scope.filterMode = modelData.key
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            StyledText {
                                text: qsTr("Clic en una captura para copiarla al portapapeles")
                                font: Tokens.font.label.small
                                color: Colours.palette.m3onSurfaceVariant
                            }
                        }

                        // Grid or Empty state
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Empty state
                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: scope.filteredItems.length === 0
                                spacing: Tokens.spacing.small

                                StyledRect {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 64
                                    height: 64
                                    radius: Tokens.rounding.extraLarge
                                    color: Colours.palette.m3surfaceContainerHigh

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "screenshot_region"
                                        fontStyle: Tokens.font.icon.builders.large.scale(1.1).build()
                                        color: Colours.palette.m3onSurfaceVariant
                                    }
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: scope.filterMode === "saved"
                                        ? qsTr("Aún no has guardado ninguna captura")
                                        : qsTr("No hay capturas recientes")
                                    font: Tokens.font.title.small
                                    color: Colours.palette.m3onSurface
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: qsTr("Pulsa Super + Shift + S para capturar una zona y copiarla al instante")
                                    font: Tokens.font.body.small
                                    color: Colours.palette.m3onSurfaceVariant
                                }
                            }

                            // Scrollable 3-column grid
                            Flickable {
                                id: flick
                                anchors.fill: parent
                                visible: scope.filteredItems.length > 0
                                clip: true
                                contentWidth: width
                                contentHeight: grid.implicitHeight + 8
                                boundsBehavior: Flickable.StopAtBounds

                                Grid {
                                    id: grid
                                    width: flick.width
                                    columns: 3
                                    columnSpacing: Tokens.spacing.medium
                                    rowSpacing: Tokens.spacing.medium

                                    readonly property real cardWidth: Math.floor((flick.width - columnSpacing * 2) / 3)

                                    Repeater {
                                        model: scope.filteredItems

                                        delegate: ScreenshotCard {
                                            required property var modelData
                                            item: modelData
                                            width: grid.cardWidth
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
