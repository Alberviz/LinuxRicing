pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

RowLayout {
    id: root

    readonly property real nonAnimHeight: Math.max(atmoCard.implicitHeight, boostCard.implicitHeight)

    spacing: 10

    FileView {
        id: boostState

        path: `${Quickshell.env("HOME")}/.cache/lenovo-battery/boost_state.json`
        printErrors: false
        watchChanges: true

        property bool active: false

        onFileChanged: reload()
        onLoaded: active = true
        onLoadFailed: active = false
    }

    StyledRect {
        id: atmoCard

        Layout.fillWidth: true
        implicitHeight: 64
        radius: Tokens.rounding.large + 6
        color: Colours.tPalette.m3surfaceContainer

        RowLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 6

            AtmoBtn {
                modeKey: "cosmos"
                icon: "blur_on"
                label: "Cosmos"
            }

            AtmoBtn {
                modeKey: "escritorio"
                icon: "dashboard"
                label: "Widgets"
            }

            AtmoBtn {
                modeKey: "limpio"
                icon: "wallpaper"
                label: "Limpio"
            }
        }
    }

    StyledRect {
        id: boostCard

        Layout.preferredWidth: 96
        implicitHeight: 64
        radius: boostState.active ? Tokens.rounding.medium : Tokens.rounding.large + 6
        color: boostState.active ? Colours.palette.m3tertiaryContainer : Colours.tPalette.m3surfaceContainer

        Behavior on radius {
            Anim {
                duration: PowerSaving.active ? 0 : Tokens.anim.durations.expressiveFastSpatial
            }
        }

        StateLayer {
            radius: boostCard.radius
            color: boostState.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface
            onClicked: Quickshell.execDetached([`${Quickshell.env("HOME")}/.local/bin/lenovo-battery-control`, boostState.active ? "--cancel" : "--boost"])
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 3

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: boostState.active ? "stop_circle" : "battery_android_bolt"
                fontStyle: Tokens.font.icon.medium
                fill: boostState.active ? 1 : 0
                color: boostState.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: boostState.active ? "100%" : "80%"
                font: Tokens.font.label.small
                color: boostState.active ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSurface
            }
        }
    }

    component AtmoBtn: StyledRect {
        id: btn

        required property string modeKey
        required property string icon
        required property string label

        readonly property bool selected: DesktopMode.mode === modeKey

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: btn.selected ? Tokens.rounding.medium : Tokens.rounding.large
        color: btn.selected ? Colours.palette.m3primaryContainer : "transparent"

        Behavior on radius {
            Anim {
                duration: PowerSaving.active ? 0 : Tokens.anim.durations.expressiveFastSpatial
            }
        }

        StateLayer {
            radius: btn.radius
            color: btn.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            onClicked: DesktopMode.setMode(btn.modeKey)
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 3

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: btn.icon
                fontStyle: Tokens.font.icon.medium
                fill: btn.selected ? 1 : 0
                color: btn.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: btn.label
                font: Tokens.font.label.small
                color: btn.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
            }
        }
    }
}
