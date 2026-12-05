pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property var item

    readonly property bool isSaved: Boolean(item && item.saved)
    readonly property bool justCopied: Boolean(item && Screenshots.lastCopiedId === item.id)
    readonly property string imagePath: {
        if (!item)
            return "";
        if (item.saved && item.savedPath)
            return item.savedPath;
        return item.path || "";
    }

    implicitHeight: cardCol.implicitHeight + Tokens.padding.small * 2
    radius: Tokens.rounding.large
    color: Colours.palette.m3surfaceContainerHigh
    border.width: justCopied || cardHover.hovered ? 1.5 : 1
    border.color: justCopied
        ? Colours.palette.m3primary
        : cardHover.hovered
            ? Qt.alpha(Colours.palette.m3primary, 0.55)
            : Qt.alpha(Colours.palette.m3outlineVariant, 0.65)

    Behavior on border.color {
        CAnim {}
    }

    HoverHandler {
        id: cardHover
    }

    ColumnLayout {
        id: cardCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.padding.small
        spacing: Tokens.spacing.small

        // Clickable thumbnail area -> copies to clipboard
        StyledClippingRect {
            id: thumbBox

            Layout.fillWidth: true
            Layout.preferredHeight: 138
            radius: Tokens.rounding.medium
            color: Colours.palette.m3surfaceContainerLowest

            // Subtle ambient fill
            Image {
                anchors.fill: parent
                source: root.imagePath ? Qt.resolvedUrl("file://" + root.imagePath) : ""
                fillMode: Image.PreserveAspectCrop
                opacity: 0.12
                asynchronous: true
                cache: false
            }

            // Sharp preview
            Image {
                anchors.fill: parent
                anchors.topMargin: 32
                anchors.bottomMargin: 8
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                source: root.imagePath ? Qt.resolvedUrl("file://" + root.imagePath) : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: true
                scale: thumbMouse.containsMouse ? 1.03 : 1.0

                Behavior on scale {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // Status pill (top-left)
            StyledRect {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 7
                radius: Tokens.rounding.full
                color: root.isSaved
                    ? Qt.alpha(Colours.palette.m3primaryContainer, 0.94)
                    : Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.88)
                border.width: 1
                border.color: root.isSaved
                    ? Qt.alpha(Colours.palette.m3primary, 0.45)
                    : Qt.alpha(Colours.palette.m3outlineVariant, 0.5)
                implicitWidth: badgeRow.implicitWidth + 12
                implicitHeight: 22

                RowLayout {
                    id: badgeRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialIcon {
                        text: root.isSaved ? "bookmark_added" : "schedule"
                        fill: root.isSaved ? 1 : 0
                        fontStyle: Tokens.font.icon.builders.small.scale(0.9).build()
                        color: root.isSaved ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        text: root.isSaved
                            ? qsTr("Guardada")
                            : qsTr("Temporal · %1").arg(Screenshots.formatRemainingTemp(root.item?.createdAt ?? 0))
                        font: Tokens.font.label.small
                        color: root.isSaved ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                    }
                }
            }

            // Resolution chip (top-right)
            StyledRect {
                visible: Boolean(root.item && root.item.width > 0 && root.item.height > 0)
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 7
                radius: Tokens.rounding.full
                color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.85)
                implicitWidth: resTxt.implicitWidth + 10
                implicitHeight: 20

                StyledText {
                    id: resTxt
                    anchors.centerIn: parent
                    text: root.item ? `${root.item.width}×${root.item.height}` : ""
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            // Hover hint or Copied confirmation overlay
            Rectangle {
                anchors.fill: parent
                color: root.justCopied
                    ? Qt.alpha(Colours.palette.m3primaryContainer, 0.72)
                    : Qt.alpha(Colours.palette.m3scrim ?? "#000000", thumbMouse.containsMouse ? 0.28 : 0)

                Behavior on color {
                    CAnim {}
                }

                StyledRect {
                    anchors.centerIn: parent
                    visible: root.justCopied || thumbMouse.containsMouse
                    radius: Tokens.rounding.full
                    color: root.justCopied
                        ? Colours.palette.m3primary
                        : Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.94)
                    implicitWidth: hintRow.implicitWidth + 18
                    implicitHeight: 30

                    RowLayout {
                        id: hintRow
                        anchors.centerIn: parent
                        spacing: 5

                        MaterialIcon {
                            text: root.justCopied ? "check_circle" : "content_copy"
                            fill: root.justCopied ? 1 : 0
                            fontStyle: Tokens.font.icon.builders.small.build()
                            color: root.justCopied ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                        }

                        StyledText {
                            text: root.justCopied ? qsTr("¡Copiada!") : qsTr("Copiar")
                            font: Tokens.font.label.medium
                            color: root.justCopied ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                        }
                    }
                }
            }

            MouseArea {
                id: thumbMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.item)
                        Screenshots.copyItem(root.item.id);
                }
            }
        }

        // Bottom metadata + actions row
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                text: Screenshots.formatRelativeTime(root.item?.createdAt ?? 0)
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }

            // Save permanently (or Open Folder if already saved)
            StyledRect {
                implicitWidth: saveBtnRow.implicitWidth + 14
                implicitHeight: 28
                radius: Tokens.rounding.full
                color: root.isSaved
                    ? (saveBtnMouse.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainer)
                    : (saveBtnMouse.containsMouse ? Qt.lighter(Colours.palette.m3primary, 1.08) : Colours.palette.m3primary)

                Behavior on color {
                    CAnim {}
                }

                RowLayout {
                    id: saveBtnRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialIcon {
                        text: root.isSaved ? "folder_open" : "bookmark_add"
                        fill: root.isSaved ? 0 : 1
                        fontStyle: Tokens.font.icon.builders.small.scale(0.92).build()
                        color: root.isSaved ? Colours.palette.m3onSurface : Colours.palette.m3onPrimary
                    }

                    StyledText {
                        text: root.isSaved ? qsTr("Abrir") : qsTr("Guardar")
                        font: Tokens.font.label.small
                        color: root.isSaved ? Colours.palette.m3onSurface : Colours.palette.m3onPrimary
                    }
                }

                MouseArea {
                    id: saveBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.item)
                            return;
                        if (root.isSaved)
                            Screenshots.openFolder(root.item.id);
                        else
                            Screenshots.saveItem(root.item.id);
                    }
                }
            }

            // Edit in swappy
            StyledRect {
                width: 28
                height: 28
                radius: Tokens.rounding.full
                color: editBtnMouse.containsMouse
                    ? Colours.palette.m3secondary
                    : Colours.palette.m3secondaryContainer

                Behavior on color {
                    CAnim {}
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "edit"
                    fontStyle: Tokens.font.icon.builders.small.scale(0.92).build()
                    color: editBtnMouse.containsMouse
                        ? Colours.palette.m3onSecondary
                        : Colours.palette.m3onSecondaryContainer
                }

                MouseArea {
                    id: editBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.item)
                            Screenshots.editItem(root.item.id);
                    }
                }
            }

            // Delete from history/temp
            StyledRect {
                width: 28
                height: 28
                radius: Tokens.rounding.full
                color: delBtnMouse.containsMouse
                    ? Colours.palette.m3errorContainer
                    : Colours.palette.m3surfaceContainer

                Behavior on color {
                    CAnim {}
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "delete_outline"
                    fontStyle: Tokens.font.icon.builders.small.scale(0.92).build()
                    color: delBtnMouse.containsMouse
                        ? Colours.palette.m3onErrorContainer
                        : Colours.palette.m3onSurfaceVariant
                }

                MouseArea {
                    id: delBtnMouse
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
}
