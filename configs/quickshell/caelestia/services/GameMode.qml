pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.services

Singleton {
    id: root

    property alias enabled: props.enabled

    function setDynamicConfs(): void {
        Hypr.extras.applyOptions({
            "animations:enabled": 0,
            "decoration:shadow:enabled": 0,
            "decoration:blur:enabled": 0,
            "general:gaps_in": 0,
            "general:gaps_out": 0,
            "general:border_size": 1,
            "decoration:rounding": 0,
            "general:allow_tearing": 1
        });
    }

    Process {
        id: modoJuegoProc
    }

    onEnabledChanged: {
        if (enabled) {
            setDynamicConfs();
            modoJuegoProc.exec(["/home/alberviz/.local/bin/modo-juego", "on_from_qs"]);
            if (GlobalConfig.utilities.toasts.gameModeChanged)
                Toaster.toast(Tr.tr("Game mode enabled"), Tr.tr("Disabled Hyprland animations, blur, gaps and shadows"), "gamepad");
        } else {
            Hypr.extras.message("reload");
            modoJuegoProc.exec(["/home/alberviz/.local/bin/modo-juego", "off_from_qs"]);
            if (PowerProfiles.profile === PowerProfile.Performance)
                PowerProfiles.profile = PowerProfile.Balanced;
            if (GlobalConfig.utilities.toasts.gameModeChanged)
                Toaster.toast(Tr.tr("Game mode disabled"), Tr.tr("Hyprland settings restored"), "gamepad");
        }
    }

    PersistentProperties {
        id: props

        property bool enabled: Hypr.options["animations:enabled"] === 0 // qmllint disable missing-property

        reloadableId: "gameMode"
    }

    Connections {
        function onConfigReloaded(): void {
            if (props.enabled)
                root.setDynamicConfs();
        }

        target: Hypr
    }

    IpcHandler {
        function isEnabled(): bool {
            return props.enabled;
        }

        function toggle(): void {
            props.enabled = !props.enabled;
        }

        function enable(): void {
            props.enabled = true;
        }

        function disable(): void {
            if (props.enabled) {
                props.enabled = false;
            } else if (Hypr.options["decoration:rounding"] === 0) {
                Hypr.extras.message("reload");
                if (PowerProfiles.profile === PowerProfile.Performance)
                    PowerProfiles.profile = PowerProfile.Balanced;
            }
        }

        target: "gameMode"
    }
}
