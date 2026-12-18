pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.assistant
import qs.modules.nexus
import qs.modules.bar.popouts as BarPopouts

StyledRect {
    id: root

    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts

    readonly property var quickToggles: {
        const seenIds = new Set();

        return Config.utilities.quickToggles.values.filter(item => {
            if (!item.enabled)
                return false;

            if (seenIds.has(item.id)) {
                return false;
            }

            if (item.id === "vpn") {
                return GlobalConfig.utilities.vpn.selectedProvider.length > 0;
            }

            seenIds.add(item.id);
            return true;
        });
    }
    // Con más de 6 se parten en dos filas. La de abajo mide lo justo para que sus
    // botones tengan el mismo ancho que los de arriba, y va centrada.
    readonly property bool needExtraRow: quickToggles.length > 6
    readonly property int splitIndex: Math.ceil(quickToggles.length / 2)
    readonly property real cellWidth: (layout.width - (splitIndex - 1) * Tokens.spacing.small) / splitIndex

    implicitHeight: layout.implicitHeight + Tokens.padding.extraLargeIncreased

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        StyledText {
            text: Tr.tr("Quick toggles")
            font: Tokens.font.body.medium
        }

        QuickToggleRow {
            model: root.needExtraRow ? root.quickToggles.slice(0, root.splitIndex) : root.quickToggles
        }

        QuickToggleRow {
            readonly property int count: root.quickToggles.length - root.splitIndex

            visible: root.needExtraRow
            model: root.needExtraRow ? root.quickToggles.slice(root.splitIndex) : []
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: count * root.cellWidth + (count - 1) * Tokens.spacing.small
        }
    }

    component QuickToggleRow: ButtonRow {
        property alias model: repeater.model

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Repeater {
            id: repeater

            delegate: DelegateChooser {
                role: "id"

                DelegateChoice {
                    roleValue: "wifi"
                    delegate: Toggle {
                        icon: "wifi"
                        checked: Nmcli.wifiEnabled
                        onClicked: Nmcli.toggleWifi()
                    }
                }
                DelegateChoice {
                    roleValue: "bluetooth"
                    delegate: Toggle {
                        icon: "bluetooth"
                        checked: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                        onClicked: {
                            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
                            if (adapter)
                                adapter.enabled = !adapter.enabled;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "mic"
                    delegate: Toggle {
                        icon: "mic"
                        checked: !Audio.sourceMuted
                        onClicked: {
                            const audio = Audio.source?.audio;
                            if (audio)
                                audio.muted = !audio.muted;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "settings"
                    delegate: Toggle {
                        icon: "settings"
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        isToggle: false
                        onClicked: {
                            root.screenState.utilities = false;
                            WindowFactory.create();
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "gameMode"
                    delegate: Toggle {
                        icon: "gamepad"
                        checked: GameMode.enabled
                        onClicked: GameMode.enabled = !GameMode.enabled
                    }
                }
                DelegateChoice {
                    roleValue: "laura"
                    delegate: Toggle {
                        // Encendida o arrancando; el progreso se ve en los avisos de LauraService.
                        icon: LauraService.busy ? "hourglass_top" : "auto_awesome"
                        checked: LauraService.on || LauraService.state === "starting"
                        onClicked: LauraService.toggle()
                    }
                }
                DelegateChoice {
                    roleValue: "dnd"
                    delegate: Toggle {
                        icon: "notifications_off"
                        checked: Notifs.dnd
                        onClicked: Notifs.dnd = !Notifs.dnd
                    }
                }
                DelegateChoice {
                    roleValue: "tabletDisplay"
                    delegate: Toggle {
                        icon: "tablet_android"
                        checked: TabletDisplay.active
                        onClicked: TabletDisplay.toggle()
                    }
                }
                DelegateChoice {
                    roleValue: "vpn"
                    delegate: Toggle {
                        icon: "vpn_key"
                        checked: VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        enabled: !VPN.connecting && !VPN.disconnecting
                        isToggle: VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        onClicked: VPN.toggle()
                    }
                }
            }
        }
    }

    component Toggle: IconButton {
        inactiveColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        fillWidth: true
        isToggle: true
        isRound: true
        shapeMorph: true
    }

    // Botón de "mantener pulsado para confirmar": el anillo se rellena mientras
    // se mantiene pulsado (~1 s) y al completarse emite held(). Un toque suelto no
    // hace nada. Pensado para acciones peligrosas como entrar en modo servidor.
    component HoldToggle: IconButton {
        id: hold

        property real progress: 0
        property int holdDuration: 1000
        signal held

        inactiveColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        fillWidth: true
        isToggle: false
        isRound: true
        shapeMorph: true

        onPressedChanged: {
            if (pressed) {
                resetAnim.stop();
                progress = 0;
                fillAnim.restart();
            } else {
                fillAnim.stop();
                resetAnim.restart();
            }
        }
        onClicked: {} // requiere mantener pulsado; un toque suelto se ignora

        NumberAnimation {
            id: fillAnim

            target: hold
            property: "progress"
            to: 1
            duration: hold.holdDuration
            easing.type: Easing.Linear
            onFinished: hold.held()
        }

        NumberAnimation {
            id: resetAnim

            target: hold
            property: "progress"
            to: 0
            duration: PowerSaving.active ? 0 : 220
            easing.type: Easing.OutCubic
        }

        CircularProgress {
            anchors.centerIn: parent
            implicitSize: parent.height - Tokens.padding.small
            z: 1
            visible: hold.progress > 0.001
            value: hold.progress
            strokeWidth: Math.round(Tokens.padding.small / 1.5)
            startAngle: -90
            sweepAngle: 360
            fgColour: Colours.palette.m3error
            bgColour: "transparent"
            hasEndIndicator: false
        }
    }
}
