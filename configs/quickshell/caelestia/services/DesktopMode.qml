pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    readonly property var modes: ["cosmos", "escritorio", "limpio"]

    readonly property var widgetKinds: [
        { key: "clock", label: "Reloj", icon: "schedule" },
        { key: "ring", label: "Aro del día", icon: "radio_button_unchecked" },
        { key: "date", label: "Fecha", icon: "calendar_today" },
        { key: "next", label: "Lo siguiente", icon: "event_upcoming" },
        { key: "day", label: "Hoy", icon: "today" },
        { key: "focus", label: "Foco", icon: "target" },
        { key: "music", label: "Música", icon: "music_note" },
        { key: "battery", label: "Periféricos", icon: "battery_horiz_075" },
        { key: "devices", label: "Batería en fila", icon: "devices" },
        { key: "ai", label: "Cuentas IA", icon: "smart_toy" },
        { key: "dress", label: "Qué ponerse", icon: "checkroom" },
        { key: "inbox", label: "Esperan respuesta", icon: "reply" },
        { key: "leds", label: "Luces", icon: "lightbulb" }
    ]

    property string mode: "cosmos"
    property var hidden: []

    readonly property bool saving: PowerSaving.active
    readonly property bool suspended: saving || GameMode.enabled

    readonly property bool cosmosActive: mode === "cosmos" && !suspended
    readonly property bool widgetsActive: mode === "escritorio" && !suspended
    readonly property bool clockActive: mode !== "limpio" && !suspended

    function shows(key: string): bool {
        return root.hidden.indexOf(key) < 0;
    }

    function save(): void {
        stateView.setText(JSON.stringify({ mode: root.mode, hidden: root.hidden }, null, 2) + "\n");
    }

    function setMode(m: string): void {
        if (root.modes.indexOf(m) < 0 || m === root.mode)
            return;
        root.mode = m;
        root.save();
    }

    function setWidget(key: string, on: bool): bool {
        if (!root.widgetKinds.some(w => w.key === key))
            return false;
        if (on === root.shows(key))
            return true;
        root.hidden = on ? root.hidden.filter(k => k !== key) : root.hidden.concat([key]);
        root.save();
        return true;
    }

    function cycle(): string {
        root.setMode(root.modes[(root.modes.indexOf(root.mode) + 1) % root.modes.length]);
        return root.mode;
    }

    FileView {
        id: stateView

        path: `${Quickshell.env("HOME")}/.config/caelestia/desktop-mode.json`
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (root.modes.indexOf(d.mode) >= 0)
                    root.mode = d.mode;
                root.hidden = Array.isArray(d.hidden) ? d.hidden : [];
            } catch (e) {
                console.warn("DesktopMode: desktop-mode.json inválido:", e);
            }
        }
    }

    IpcHandler {
        target: "desktop"

        function getMode(): string {
            return root.mode;
        }

        function setMode(m: string): void {
            root.setMode(m);
        }

        function cycle(): string {
            return root.cycle();
        }

        function getHidden(): string {
            return root.hidden.join(" ");
        }

        function setWidget(key: string, state: string): string {
            return root.setWidget(key, state === "on") ? "ok" : "desconocido: " + root.widgetKinds.map(w => w.key).join(" ");
        }

        function toggleWidget(key: string): string {
            return root.setWidget(key, !root.shows(key)) ? (root.shows(key) ? "on" : "off") : "desconocido: " + root.widgetKinds.map(w => w.key).join(" ");
        }
    }
}
