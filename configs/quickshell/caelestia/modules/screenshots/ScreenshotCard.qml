pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    required property var item
    property bool selected: false

    readonly property bool isSaved: Boolean(item && item.saved)
    readonly property bool justCopied: Boolean(item && Screenshots.lastCopiedId === item.id)
    readonly property string imagePath: Screenshots.effectivePath(item)
    readonly property color statusGreen: "#8cc49a"
    readonly property color statusAmber: "#d9b478"

    implicitHeight: col.implicitHeight

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 7

        // Clean photo frame — zero badges stamped on top
        StyledRect {
            id: frame

            Layout.fillWidth: true
            Layout.preferredHeight: 156
            radius: 12
            color: Colours.palette.m3surfaceContainerLowest
            border.width: root.justCopied || root.selected ? 1.5 : 1
            border.color: root.justCopied
                ? root.statusGreen
                : frameHover.hovered
                    ? Qt.alpha(Colours.palette.m3primary, 0.5)
                    : root.selected
                        ? Qt.alpha(Colours.palette.m3primary, 0.32)
                        : Qt.alpha(Colours.palette.m3outlineVariant, 0.55)

            Behavior on border.color {
                ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            HoverHandler {
                id: frameHover
            }

            StyledClippingRect {
                anchors.fill: parent
                anchors.margins: 7
                radius: 7
                color: Colours.palette.m3surfaceContainerLowest

                Image {
                    anchors.fill: parent
                    source: root.imagePath ? Qt.resolvedUrl("file://" + root.imagePath) : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    smooth: true
                }
            }

            // Click anywhere on frame -> copy immediately
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.item)
                        Screenshots.copyItem(root.item.id);
                }
            }

            // Clean "Copiada" pill at bottom center
            StyledRect {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                radius: 99
                color: root.statusGreen
                implicitWidth: copiedLbl.implicitWidth + 22
                implicitHeight: 24
                opacity: root.justCopied ? 1 : 0
                scale: root.justCopied ? 1 : 0.94

                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                StyledText {
                    id: copiedLbl
                    anchors.centerIn: parent
                    text: qsTr("Copiada")
                    font: Tokens.font.label.small
                    color: "#101912"
                }
            }

            // Hover-only micro-actions at bottom-right (never stuck on multiple cards)
            RowLayout {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 9
                spacing: 5
                opacity: frameHover.hovered && !root.justCopied ? 1 : 0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }

                // Guardar (only if temporary)
                StyledRect {
                    visible: !root.isSaved
                    implicitWidth: gSaveTxt.implicitWidth + 16
                    implicitHeight: 24
                    radius: 6
                    scale: gSaveArea.pressed ? 0.96 : 1
                    color: gSaveArea.containsMouse
                        ? Qt.lighter(Colours.palette.m3primary, 1.06)
                        : Colours.palette.m3primary

                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                    StyledText {
                        id: gSaveTxt
                        anchors.centerIn: parent
                        text: qsTr("Guardar")
                        font: Tokens.font.label.small
                        color: Colours.palette.m3onPrimary
                    }

                    MouseArea {
                        id: gSaveArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.item)
                                Screenshots.saveItem(root.item.id);
                        }
                    }
                }

                // Ampliar -> Quick Look
                StyledRect {
                    implicitWidth: gZoomTxt.implicitWidth + 16
                    implicitHeight: 24
                    radius: 6
                    scale: gZoomArea.pressed ? 0.96 : 1
                    color: gZoomArea.containsMouse
                        ? Colours.palette.m3surfaceContainerHighest
                        : Qt.alpha(Colours.palette.m3surfaceContainer, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)

                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                    StyledText {
                        id: gZoomTxt
                        anchors.centerIn: parent
                        text: qsTr("Ampliar")
                        font: Tokens.font.label.small
                        color: Colours.palette.m3onSurface
                    }

                    MouseArea {
                        id: gZoomArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.item)
                                Screenshots.openQuickLookById(root.item.id);
                        }
                    }
                }

                // Delete ×
                StyledRect {
                    width: 24
                    height: 24
                    radius: 6
                    scale: gDelArea.pressed ? 0.95 : 1
                    color: gDelArea.containsMouse
                        ? Colours.palette.m3errorContainer
                        : Qt.alpha(Colours.palette.m3surfaceContainer, 0.94)
                    border.width: 1
                    border.color: gDelArea.containsMouse
                        ? Qt.alpha(Colours.palette.m3error, 0.45)
                        : Qt.rgba(1, 1, 1, 0.14)

                    Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

                    StyledText {
                        anchors.centerIn: parent
                        text: "×"
                        font: Tokens.font.label.medium
                        color: gDelArea.containsMouse
                            ? Colours.palette.m3onErrorContainer
                            : Colours.palette.m3onSurfaceVariant
                    }

                    MouseArea {
                        id: gDelArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.item)
                                Screenshots.deleteItem(root.item.id);
                        }
                    }
                }
            }
        }

        // Single clean metadata line below the photo
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 2
            Layout.rightMargin: 2
            spacing: 6

            Rectangle {
                width: 6
                height: 6
                radius: 3
                color: root.isSaved ? root.statusGreen : root.statusAmber
            }

            StyledText {
                Layout.fillWidth: true
                text: root.isSaved
                    ? qsTr("Guardada · %1").arg(Screenshots.formatRelativeTime(root.item?.createdAt ?? 0))
                    : Screenshots.formatRelativeTime(root.item?.createdAt ?? 0)
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }

            StyledText {
                visible: Boolean(root.item && root.item.width > 0)
                text: root.item ? `${root.item.width}×${root.item.height}` : ""
                font: Tokens.font.label.small
                color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.65)
            }
        }
    }
}
