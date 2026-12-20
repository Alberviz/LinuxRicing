pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property var props

    readonly property var dests: ScreensCenter.destinations
    readonly property var castAct: Cast.active
    readonly property bool anyLive: ScreensCenter.anyActive || castAct !== null
    readonly property real nonAnimHeight: col.implicitHeight + 36

    implicitHeight: nonAnimHeight
    radius: Tokens.rounding.large + 4
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    function destStatus(key: string): string {
        const d = dests?.[key];
        if (key === "wifi" && root.castAct)
            return qsTr("Vídeo activo");
        if (d?.mode) {
            const labels = {
                personal: "Personal",
                agents: "Agentes",
                gaming: "Juegos",
                escaparate: "Escaparate"
            };
            return labels[d.mode] ?? d.mode;
        }
        if (key === "tablet")
            return qsTr("Apagada");
        if (key === "hdmi")
            return d?.available ? qsTr("Listo") : qsTr("Sin cable");
        return d?.device_name || "Comedor";
    }

    function summaryText(): string {
        const parts = [];
        if (dests?.tablet?.active)
            parts.push(`Tablet · ${destStatus("tablet")}`);
        if (dests?.hdmi?.active)
            parts.push(`HDMI · ${destStatus("hdmi")}`);
        if (dests?.wifi?.active || root.castAct)
            parts.push(`${dests?.wifi?.device_name || "Tele"} · ${destStatus("wifi")}`);
        if (parts.length > 0)
            return parts.join(" + ");
        if (ScreensCenter.powerSaving || ScreensCenter.onBattery)
            return qsTr("Modo ahorro");
        return qsTr("Todo listo");
    }

    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list", "text/plain"]
        onDropped: drop => {
            if (drop.hasUrls && drop.urls.length > 0) {
                Cast.castSelected(Cast.normalizeTarget(drop.urls[0].toString()));
            } else if (drop.hasText) {
                const t = Cast.normalizeTarget(drop.text);
                if (t.startsWith("http://") || t.startsWith("https://") || t.startsWith("magnet:") || t.startsWith("/"))
                    Cast.castSelected(t);
            }
        }
    }

    ColumnLayout {
        id: col

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 18
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            StyledRect {
                implicitWidth: 42
                implicitHeight: 42
                radius: root.anyLive ? Tokens.rounding.medium : Tokens.rounding.full
                color: root.anyLive ? Colours.palette.m3primary : Colours.palette.m3secondaryContainer

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.castAct ? "cast_connected" : "tv"
                    fontStyle: Tokens.font.icon.medium
                    color: root.anyLive ? Colours.palette.m3onPrimary : Colours.palette.m3onSecondaryContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Pantallas")
                    font: Tokens.font.title.small
                    color: Colours.palette.m3onSurface
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.summaryText()
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }

            StyledRect {
                implicitWidth: 34
                implicitHeight: 34
                radius: Tokens.rounding.full
                color: Colours.tPalette.m3surfaceContainerHigh

                StateLayer {
                    radius: parent.radius
                    disabled: ScreensCenter.scanning
                    onClicked: {
                        ScreensCenter.scan();
                        Cast.scan();
                    }
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: ScreensCenter.scanning ? "hourglass_top" : "refresh"
                    fontStyle: Tokens.font.icon.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            StyledRect {
                implicitWidth: wingBtnRow.implicitWidth + 20
                implicitHeight: 34
                radius: root.props.screensWingOpen ? Tokens.rounding.small : Tokens.rounding.full
                color: root.props.screensWingOpen ? Colours.palette.m3primary : Colours.palette.m3primaryContainer

                StateLayer {
                    radius: parent.radius
                    color: root.props.screensWingOpen ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                    onClicked: root.props.screensWingOpen = !root.props.screensWingOpen
                }

                RowLayout {
                    id: wingBtnRow

                    anchors.centerIn: parent
                    spacing: 4

                    MaterialIcon {
                        text: root.props.screensWingOpen ? "chevron_right" : "chevron_left"
                        fontStyle: Tokens.font.icon.small
                        color: root.props.screensWingOpen ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                    }

                    StyledText {
                        text: root.props.screensWingOpen ? qsTr("Ocultar") : qsTr("Abrir centro")
                        font: Tokens.font.label.small
                        color: root.props.screensWingOpen ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            DestPill {
                destKey: "tablet"
                title: "Tablet"
                icon: "tablet_android"
            }

            DestPill {
                destKey: "hdmi"
                title: "HDMI"
                icon: "settings_input_hdmi"
            }

            DestPill {
                destKey: "wifi"
                title: "Wi-Fi"
                icon: "cast"
            }
        }

        StyledRect {
            visible: root.castAct !== null
            Layout.fillWidth: true
            implicitHeight: playerCol.implicitHeight + 28
            radius: Tokens.rounding.medium
            color: Colours.tPalette.m3surfaceContainerHigh

            ColumnLayout {
                id: playerCol

                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: root.castAct?.title || root.castAct?.media_title || qsTr("Reproduciendo")
                            font: Tokens.font.label.medium
                            color: Colours.palette.m3onSurface
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: `${root.dests?.wifi?.device_name || "Tele"} · ${root.castAct?.state || ""}`
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
                        }
                    }

                    IconButton {
                        icon: (root.castAct?.state === "PLAYING" || root.castAct?.state === "BUFFERING") ? "pause" : "play_arrow"
                        type: IconButton.Tonal
                        isRound: true
                        onClicked: Cast.toggle()
                    }

                    IconButton {
                        icon: "stop"
                        inactiveColour: Colours.tPalette.m3surfaceContainerHighest
                        inactiveOnColour: Colours.palette.m3error
                        isRound: true
                        onClicked: Cast.stop()
                    }
                }

                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 5
                    radius: Tokens.rounding.full
                    color: Colours.tPalette.m3surfaceContainer

                    StyledRect {
                        readonly property real ratio: (root.castAct?.duration ?? 0) > 0 ? Math.min(1, Math.max(0, (root.castAct?.position ?? 0) / root.castAct.duration)) : 0

                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * ratio
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3primary
                    }
                }
            }
        }
    }

    component DestPill: StyledRect {
        id: pill

        required property string destKey
        required property string title
        required property string icon

        readonly property bool isLive: Boolean(root.dests?.[destKey]?.active || (destKey === "wifi" && root.castAct))

        Layout.fillWidth: true
        implicitHeight: Math.max(82, pillCol.implicitHeight + 24)
        radius: pill.isLive ? Tokens.rounding.medium : Tokens.rounding.large
        color: pill.isLive ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh
        clip: true

        StateLayer {
            radius: pill.radius
            color: pill.isLive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            onClicked: {
                ScreensCenter.selectedDest = pill.destKey;
                const d = root.dests?.[pill.destKey];
                if (pill.destKey === "wifi") {
                    root.props.screensWingOpen = true;
                } else if (d?.active) {
                    ScreensCenter.setMode(pill.destKey, "off", false);
                } else {
                    ScreensCenter.setMode(pill.destKey, "personal", false);
                }
            }
        }

        ColumnLayout {
            id: pillCol

            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true

                MaterialIcon {
                    text: pill.icon
                    fontStyle: Tokens.font.icon.small
                    color: pill.isLive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                }

                Item {
                    Layout.fillWidth: true
                }

                StyledRect {
                    implicitWidth: 6
                    implicitHeight: 6
                    radius: Tokens.rounding.full
                    color: pill.isLive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3outline
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: pill.title
                    font: Tokens.font.label.medium
                    color: pill.isLive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.destStatus(pill.destKey)
                    font: Tokens.font.label.small
                    color: pill.isLive ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }
        }
    }
}
