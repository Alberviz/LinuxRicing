pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.assistant
import qs.modules.nexus

Item {
    id: root

    required property ScreenState screenState

    readonly property real nonAnimHeight: col.implicitHeight
    property bool ledsOn: false

    implicitHeight: col.implicitHeight

    Component.onCompleted: ledStatusProc.running = true

    Process {
        id: ledStatusProc

        command: [`${Quickshell.env("HOME")}/.local/bin/magichome-control`, "--status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d && d.power !== undefined)
                        root.ledsOn = !!d.power;
                } catch (e) {
                    const t = text.trim().toLowerCase();
                    if (t === "on" || t === "true")
                        root.ledsOn = true;
                    else if (t === "off" || t === "false")
                        root.ledsOn = false;
                }
            }
        }
    }

    Process {
        id: ledToggleProc

        command: [`${Quickshell.env("HOME")}/.local/bin/magichome-control`, "--toggle"]
        onExited: root.ledsOn = !root.ledsOn
    }

    ColumnLayout {
        id: col

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 10

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            HeroPill {
                icon: "wifi"
                title: Tr.tr("Wi-Fi")
                subtitle: Nmcli.wifiEnabled ? (Nmcli.active?.ssid || Tr.tr("Conectado")) : Tr.tr("Apagado")
                checked: Nmcli.wifiEnabled
                onClicked: Nmcli.toggleWifi()
            }

            HeroPill {
                icon: "bluetooth"
                title: Tr.tr("Bluetooth")
                subtitle: (Bluetooth.defaultAdapter?.enabled ?? false) ? Tr.tr("Activo") : Tr.tr("Apagado") // qmllint disable unresolved-type
                checked: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                onClicked: {
                    const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
                    if (adapter)
                        adapter.enabled = !adapter.enabled;
                }
            }

            HeroPill {
                icon: LauraService.busy ? "hourglass_top" : "auto_awesome"
                title: "Laura"
                subtitle: LauraService.on ? Tr.tr("Activa") : (LauraService.state === "starting" ? Tr.tr("Iniciando…") : Tr.tr("En espera"))
                checked: LauraService.on || LauraService.state === "starting"
                onClicked: LauraService.toggle()
            }

            HeroPill {
                icon: Audio.sourceMuted ? "mic_off" : "mic"
                title: Tr.tr("Micrófono")
                subtitle: Audio.sourceMuted ? Tr.tr("Silenciado") : Tr.tr("Activo")
                checked: !Audio.sourceMuted
                onClicked: {
                    const audio = Audio.source?.audio;
                    if (audio)
                        audio.muted = !audio.muted;
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            MorphIconToggle {
                icon: "gamepad"
                checked: GameMode.enabled
                onClicked: GameMode.enabled = !GameMode.enabled
            }

            MorphIconToggle {
                icon: "vpn_key"
                checked: VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                enabled: !VPN.connecting && !VPN.disconnecting
                onClicked: VPN.toggle()
            }

            MorphIconToggle {
                icon: "notifications_off"
                checked: Notifs.dnd
                onClicked: Notifs.dnd = !Notifs.dnd
            }

            MorphIconToggle {
                icon: "lightbulb"
                checked: root.ledsOn
                onClicked: if (!ledToggleProc.running)
                    ledToggleProc.running = true
            }

            MorphIconToggle {
                icon: "settings"
                checked: false
                isToggle: false
                onClicked: {
                    root.screenState.utilities = false;
                    WindowFactory.create();
                }
            }
        }
    }

    component HeroPill: StyledRect {
        id: pill

        required property string icon
        required property string title
        required property string subtitle
        property bool checked: false

        signal clicked

        Layout.fillWidth: true
        implicitHeight: 68
        radius: pill.checked ? Tokens.rounding.medium : Tokens.rounding.large + 8
        color: pill.checked ? Colours.palette.m3primary : Colours.tPalette.m3surfaceContainer

        Behavior on radius {
            Anim {
                duration: PowerSaving.active ? 0 : Tokens.anim.durations.expressiveFastSpatial
            }
        }

        StateLayer {
            radius: pill.radius
            color: pill.checked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            onClicked: pill.clicked()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            MaterialIcon {
                text: pill.icon
                fontStyle: Tokens.font.icon.medium
                fill: pill.checked ? 1 : 0
                color: pill.checked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: pill.title
                    font: Tokens.font.label.large
                    color: pill.checked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: pill.subtitle
                    font: Tokens.font.label.small
                    color: pill.checked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                    opacity: pill.checked ? 0.85 : 1
                    elide: Text.ElideRight
                }
            }
        }
    }

    component MorphIconToggle: IconButton {
        Layout.fillWidth: true
        implicitHeight: 48
        inactiveColour: Colours.tPalette.m3surfaceContainer
        inactiveOnColour: Colours.palette.m3onSurfaceVariant
        type: IconButton.Tonal
        isToggle: true
        isRound: true
        shapeMorph: true
    }
}
