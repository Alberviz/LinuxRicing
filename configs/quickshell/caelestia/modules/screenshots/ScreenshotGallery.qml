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

    property bool shown: Screenshots.galleryOpen
    property string filterMode: "all" // "all" | "temp" | "saved"
    property int focusedIndex: 0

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

                // Main centered Contact Sheet dialog (< 130ms Raycast-snappy open, zero bounce)
                StyledRect {
                    id: dialog

                    anchors.centerIn: parent
                    visible: win.isTargetMonitor

                    width: Math.min(880, win.width - 80)
                    height: Math.min(640, win.height - 100)
                    radius: 20
                    color: Colours.palette.m3surfaceContainer
                    border.width: 1
                    border.color: Colours.palette.m3outlineVariant

                    opacity: scope.shown ? 1 : 0
                    scale: scope.shown ? 1 : 0.97

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 130
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: 130
                            easing.type: Easing.OutCubic
                        }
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
                        anchors.leftMargin: 28
                        anchors.rightMargin: 28
                        anchors.topMargin: 26
                        anchors.bottomMargin: 22
                        spacing: 18

                        // Pure typographic header — zero boxed icons
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                StyledText {
                                    Layout.fillWidth: true
                                    text: qsTr("Capturas")
                                    font: Tokens.font.title.large
                                    color: Colours.palette.m3onSurface
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: qsTr("%1 temporales · %2 guardadas · limpieza automática a las 72 h")
                                        .arg(Screenshots.tempCount)
                                        .arg(Screenshots.savedCount)
                                    font: Tokens.font.body.small
                                    color: Colours.palette.m3onSurfaceVariant
                                    elide: Text.ElideRight
                                }
                            }

                            // Open Capturas folder
                            StyledRect {
                                implicitWidth: openDirTxt.implicitWidth + 20
                                implicitHeight: 30
                                radius: 8
                                scale: openDirMouse.pressed ? 0.97 : 1
                                color: openDirMouse.containsMouse
                                    ? Qt.alpha(Colours.palette.m3onSurface, 0.08)
                                    : Qt.alpha(Colours.palette.m3onSurface, 0.03)
                                border.width: 1
                                border.color: openDirMouse.containsMouse
                                    ? Colours.palette.m3outlineVariant
                                    : Qt.alpha(Colours.palette.m3outlineVariant, 0.65)

                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                StyledText {
                                    id: openDirTxt
                                    anchors.centerIn: parent
                                    text: qsTr("Abrir carpeta")
                                    font: Tokens.font.label.medium
                                    color: openDirMouse.containsMouse
                                        ? Colours.palette.m3onSurface
                                        : Colours.palette.m3onSurfaceVariant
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
                                implicitWidth: clearTxt.implicitWidth + 20
                                implicitHeight: 30
                                radius: 8
                                scale: clearMouse.pressed ? 0.97 : 1
                                color: clearMouse.containsMouse
                                    ? Qt.alpha(Colours.palette.m3error, 0.14)
                                    : "transparent"
                                border.width: 1
                                border.color: clearMouse.containsMouse
                                    ? Qt.alpha(Colours.palette.m3error, 0.35)
                                    : "transparent"

                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                                StyledText {
                                    id: clearTxt
                                    anchors.centerIn: parent
                                    text: qsTr("Vaciar temporales")
                                    font: Tokens.font.label.medium
                                    color: clearMouse.containsMouse
                                        ? Colours.palette.m3error
                                        : Colours.palette.m3onSurfaceVariant
                                }

                                MouseArea {
                                    id: clearMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Screenshots.clearTemporary()
                                }
                            }

                            // Discreet close ×
                            StyledRect {
                                width: 28
                                height: 28
                                radius: 8
                                color: closeBtnMouse.containsMouse
                                    ? Qt.alpha(Colours.palette.m3onSurface, 0.08)
                                    : "transparent"

                                StyledText {
                                    anchors.centerIn: parent
                                    text: "×"
                                    font: Tokens.font.title.small
                                    color: closeBtnMouse.containsMouse
                                        ? Colours.palette.m3onSurface
                                        : Colours.palette.m3onSurfaceVariant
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

                        // Underline filter tabs + quiet keyboard hints
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 1
                                color: Qt.alpha(Colours.palette.m3outlineVariant, 0.65)
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: 20

                                Repeater {
                                    model: [
                                        { key: "all", label: qsTr("Todas"), count: Screenshots.items.length },
                                        { key: "temp", label: qsTr("Temporales"), count: Screenshots.tempCount },
                                        { key: "saved", label: qsTr("Guardadas"), count: Screenshots.savedCount }
                                    ]

                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool active: scope.filterMode === modelData.key

                                        Layout.fillHeight: true
                                        implicitWidth: tabRow.implicitWidth

                                        RowLayout {
                                            id: tabRow
                                            anchors.top: parent.top
                                            spacing: 5

                                            StyledText {
                                                text: modelData.label
                                                font: Tokens.font.label.large
                                                color: active
                                                    ? Colours.palette.m3onSurface
                                                    : tabMouse.containsMouse
                                                        ? Colours.palette.m3onSurfaceVariant
                                                        : Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.65)
                                            }

                                            StyledText {
                                                text: String(modelData.count)
                                                font: Tokens.font.label.small
                                                color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.6)
                                            }
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: 2
                                            radius: 1
                                            color: Colours.palette.m3primary
                                            opacity: active ? 1 : 0

                                            Behavior on opacity {
                                                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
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

                                Item { Layout.fillWidth: true }

                                StyledText {
                                    text: qsTr("Clic copiar · Space ampliar · S guardar")
                                    font: Tokens.font.label.small
                                    color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.65)
                                }
                            }
                        }

                        // Contact Sheet 3-column grid or clean empty state
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Quiet typographic empty state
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
                                    text: qsTr("Pulsa Super + Shift + S para capturar y copiar al instante")
                                    font: Tokens.font.body.small
                                    color: Colours.palette.m3onSurfaceVariant
                                }
                            }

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
                    }
                }
            }
        }
    }
}
