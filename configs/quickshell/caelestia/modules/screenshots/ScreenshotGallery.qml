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
    property int focusedIndex: 0
    property string activeHint: ""

    readonly property var filteredItems: {
        const list = Screenshots.items || [];
        if (filterMode === "temp")
            return list.filter(it => !it.saved);
        if (filterMode === "saved")
            return list.filter(it => Boolean(it.saved));
        return list;
    }

    onFilterModeChanged: focusedIndex = 0
    onShownChanged: {
        if (shown) {
            focusedIndex = 0;
            activeHint = "";
            unloadTimer.stop();
            loader.activeAsync = true;
        } else {
            unloadTimer.restart();
        }
    }

    Timer {
        id: unloadTimer
        interval: 170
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
                    color: Qt.rgba(0.03, 0.03, 0.03, 0.58)
                    opacity: scope.shown ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 130
                            easing.type: Easing.OutCubic
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Screenshots.closeGallery()
                    }
                }

                // Main centered Contact Sheet dialog
                StyledRect {
                    id: dialog

                    anchors.centerIn: parent
                    visible: win.isTargetMonitor

                    width: Math.min(880, win.width - 80)
                    height: Math.min(620, win.height - 100)
                    radius: 18
                    clip: true
                    color: Colours.palette.m3surfaceContainer
                    border.width: 1
                    border.color: Colours.palette.m3outlineVariant

                    opacity: scope.shown ? 1 : 0
                    scale: scope.shown ? 1 : 0.97

                    Behavior on opacity {
                        NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                    }

                    Behavior on scale {
                        NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                    }

                    focus: true
                    Component.onCompleted: forceActiveFocus()
                    Connections {
                        target: scope
                        function onShownChanged(): void {
                            if (scope.shown)
                                dialog.forceActiveFocus();
                        }
                    }

                    Keys.onEscapePressed: Screenshots.closeGallery()
                    Keys.onLeftPressed: {
                        if (scope.filteredItems.length > 0)
                            scope.focusedIndex = Math.max(0, scope.focusedIndex - 1);
                    }
                    Keys.onRightPressed: {
                        if (scope.filteredItems.length > 0)
                            scope.focusedIndex = Math.min(scope.filteredItems.length - 1, scope.focusedIndex + 1);
                    }
                    Keys.onUpPressed: {
                        if (scope.filteredItems.length > 0)
                            scope.focusedIndex = Math.max(0, scope.focusedIndex - 3);
                    }
                    Keys.onDownPressed: {
                        if (scope.filteredItems.length > 0)
                            scope.focusedIndex = Math.min(scope.filteredItems.length - 1, scope.focusedIndex + 3);
                    }
                    Keys.onReturnPressed: {
                        const it = scope.filteredItems[scope.focusedIndex];
                        if (it)
                            Screenshots.copyItem(it.id);
                    }
                    Keys.onPressed: event => {
                        const it = scope.filteredItems[scope.focusedIndex];
                        if (!it)
                            return;
                        if (event.key === Qt.Key_Space) {
                            Screenshots.openQuickLookById(it.id);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_S) {
                            Screenshots.saveItem(it.id);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_C) {
                            Screenshots.copyItem(it.id);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                            Screenshots.deleteItem(it.id);
                            event.accepted = true;
                        }
                    }

                    // Swallow clicks inside dialog
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        // ── SINGLE UNIFIED TOP BAR (Title · Segmented Filter · Uniform Icon Cluster) ──
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 58

                            // Left: clean title (zero redundant subtitle)
                            StyledText {
                                anchors.left: parent.left
                                anchors.leftMargin: 24
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("Capturas")
                                font: Tokens.font.title.medium
                                color: Colours.palette.m3onSurface
                            }

                            // Center: single segmented control (no duplicate counters)
                            StyledRect {
                                anchors.centerIn: parent
                                implicitWidth: segRow.implicitWidth + 6
                                implicitHeight: 32
                                radius: 10
                                color: Colours.palette.m3surfaceContainerLowest
                                border.width: 1
                                border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.6)

                                RowLayout {
                                    id: segRow
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Repeater {
                                        model: [
                                            { key: "all", label: qsTr("Todas"), count: Screenshots.items.length },
                                            { key: "temp", label: qsTr("Temporales"), count: Screenshots.tempCount },
                                            { key: "saved", label: qsTr("Guardadas"), count: Screenshots.savedCount }
                                        ]

                                        delegate: StyledRect {
                                            required property var modelData
                                            readonly property bool active: scope.filterMode === modelData.key

                                            implicitWidth: tabInner.implicitWidth + 20
                                            implicitHeight: 26
                                            radius: 7
                                            color: active
                                                ? Colours.palette.m3surfaceContainerHighest
                                                : tabMouse.containsMouse
                                                    ? Qt.alpha(Colours.palette.m3onSurface, 0.05)
                                                    : "transparent"

                                            Behavior on color {
                                                ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                            }

                                            RowLayout {
                                                id: tabInner
                                                anchors.centerIn: parent
                                                spacing: 5

                                                StyledText {
                                                    text: modelData.label
                                                    font: Tokens.font.label.medium
                                                    color: active
                                                        ? Colours.palette.m3onSurface
                                                        : Colours.palette.m3onSurfaceVariant
                                                }

                                                StyledText {
                                                    text: String(modelData.count)
                                                    font: Tokens.font.label.small
                                                    color: active
                                                        ? Colours.palette.m3onSurfaceVariant
                                                        : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.55)
                                                }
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
                                }
                            }

                            // Right: uniform 30×30 icon-only cluster (clean order, zero 2-word buttons)
                            RowLayout {
                                anchors.right: parent.right
                                anchors.rightMargin: 20
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                // Folder icon
                                StyledRect {
                                    width: 30
                                    height: 30
                                    radius: 8
                                    scale: openDirMouse.pressed ? 0.94 : 1
                                    color: openDirMouse.containsMouse
                                        ? Qt.alpha(Colours.palette.m3onSurface, 0.09)
                                        : "transparent"

                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "folder_open"
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: openDirMouse.containsMouse
                                            ? Colours.palette.m3onSurface
                                            : Colours.palette.m3onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: openDirMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: scope.activeHint = qsTr("Abrir carpeta Imágenes/Capturas")
                                        onExited: scope.activeHint = ""
                                        onClicked: Screenshots.openFolder("")
                                    }
                                }

                                // Clear temporary icon
                                StyledRect {
                                    visible: Screenshots.tempCount > 0
                                    width: 30
                                    height: 30
                                    radius: 8
                                    scale: clearMouse.pressed ? 0.94 : 1
                                    color: clearMouse.containsMouse
                                        ? Qt.alpha(Colours.palette.m3error, 0.14)
                                        : "transparent"

                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "delete_sweep"
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: clearMouse.containsMouse
                                            ? Colours.palette.m3error
                                            : Colours.palette.m3onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: clearMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: scope.activeHint = qsTr("Vaciar todas las capturas temporales")
                                        onExited: scope.activeHint = ""
                                        onClicked: Screenshots.clearTemporary()
                                    }
                                }

                                // 1px divider
                                Rectangle {
                                    Layout.leftMargin: 3
                                    Layout.rightMargin: 3
                                    width: 1
                                    height: 16
                                    color: Qt.alpha(Colours.palette.m3outlineVariant, 0.7)
                                }

                                // Close icon
                                StyledRect {
                                    width: 30
                                    height: 30
                                    radius: 8
                                    scale: closeBtnMouse.pressed ? 0.94 : 1
                                    color: closeBtnMouse.containsMouse
                                        ? Qt.alpha(Colours.palette.m3onSurface, 0.09)
                                        : "transparent"

                                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "close"
                                        fontStyle: Tokens.font.icon.builders.small.build()
                                        color: closeBtnMouse.containsMouse
                                            ? Colours.palette.m3onSurface
                                            : Colours.palette.m3onSurfaceVariant
                                    }

                                    MouseArea {
                                        id: closeBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: scope.activeHint = qsTr("Cerrar (Esc)")
                                        onExited: scope.activeHint = ""
                                        onClicked: Screenshots.closeGallery()
                                    }
                                }
                            }

                            // Bottom hairline separator
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: Qt.alpha(Colours.palette.m3outlineVariant, 0.55)
                            }
                        }

                        // ── MAIN STAGE: PURE CONTACT SHEET ──
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Quiet empty state
                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: scope.filteredItems.length === 0
                                spacing: 6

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
                                    text: qsTr("Super + Shift + S para capturar y copiar al instante")
                                    font: Tokens.font.body.small
                                    color: Colours.palette.m3onSurfaceVariant
                                }
                            }

                            Flickable {
                                id: flick
                                anchors.fill: parent
                                anchors.leftMargin: 24
                                anchors.rightMargin: 24
                                anchors.topMargin: 20
                                anchors.bottomMargin: 16
                                visible: scope.filteredItems.length > 0
                                clip: true
                                contentWidth: width
                                contentHeight: grid.implicitHeight + 6
                                boundsBehavior: Flickable.StopAtBounds

                                Grid {
                                    id: grid
                                    width: flick.width
                                    columns: 3
                                    columnSpacing: 16
                                    rowSpacing: 18

                                    readonly property real cardWidth: Math.floor((flick.width - columnSpacing * 2) / 3)

                                    Repeater {
                                        model: scope.filteredItems

                                        delegate: ScreenshotCard {
                                            required property var modelData
                                            required property int index
                                            item: modelData
                                            selected: index === scope.focusedIndex
                                            width: grid.cardWidth
                                        }
                                    }
                                }
                            }
                        }

                        // ── QUIET FOOTER STRIP (Status/Tooltip on left · Structured Keycaps on right) ──
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 1
                                color: Qt.alpha(Colours.palette.m3outlineVariant, 0.45)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 24
                                anchors.rightMargin: 24
                                spacing: 14

                                StyledText {
                                    Layout.fillWidth: true
                                    text: scope.activeHint.length > 0
                                        ? scope.activeHint
                                        : qsTr("Las temporales caducan a las 72 h (máx. 30)")
                                    font: Tokens.font.label.small
                                    color: scope.activeHint.length > 0
                                        ? Colours.palette.m3onSurface
                                        : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.72)
                                    elide: Text.ElideRight
                                }

                                // Clean structured keycaps
                                RowLayout {
                                    spacing: 12

                                    Repeater {
                                        model: [
                                            { key: "Clic", label: qsTr("copiar") },
                                            { key: "Space", label: qsTr("ampliar") },
                                            { key: "S", label: qsTr("guardar") }
                                        ]

                                        delegate: RowLayout {
                                            required property var modelData
                                            spacing: 5

                                            StyledRect {
                                                implicitWidth: kTxt.implicitWidth + 10
                                                implicitHeight: 18
                                                radius: 4
                                                color: Qt.alpha(Colours.palette.m3onSurface, 0.07)
                                                border.width: 1
                                                border.color: Qt.alpha(Colours.palette.m3onSurface, 0.1)

                                                StyledText {
                                                    id: kTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.key
                                                    font: Tokens.font.label.small
                                                    color: Colours.palette.m3onSurfaceVariant
                                                }
                                            }

                                            StyledText {
                                                text: modelData.label
                                                font: Tokens.font.label.small
                                                color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.72)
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
}
