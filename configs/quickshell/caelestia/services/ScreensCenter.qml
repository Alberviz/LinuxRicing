pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string helper: `${Quickshell.env("HOME")}/.local/bin/screens-ctl`
    readonly property string statePath: `${Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/" + Quickshell.env("UID")}/screens-center/state.json`

    property var laptop: ({ name: "eDP-2", w: 1920, h: 1080, rate: 144, scale: 1 })
    property bool powerSaving: false
    property bool onBattery: false
    property bool scanning: false
    property bool interacting: false
    property bool busy: false
    property string selectedDest: "tablet"
    property var destinations: ({
        tablet: { available: true, active: false, hypr_name: "Tablet", label: "Tablet", mode: null, w: 1440, h: 960, x: -1440, y: 60, transform: 0 },
        hdmi: { available: false, active: false, hypr_name: "HDMI-A-1", label: "HDMI", mode: null, w: 1920, h: 1080, x: 1920, y: 0, transform: 0 },
        wifi: { available: false, active: false, device_name: "Comedor", device_uuid: "", devices: [], mode: null, casting: false, w: 1920, h: 1080, x: 0, y: -1080, transform: 0 }
    })

    readonly property bool anyActive: Boolean(destinations.tablet?.active || destinations.hdmi?.active || destinations.wifi?.active || destinations.wifi?.casting)

    function applyState(d): void {
        if (!d)
            return;
        if (d.laptop)
            laptop = d.laptop;
        if (d.power_saving !== undefined)
            powerSaving = !!d.power_saving;
        if (d.on_battery !== undefined)
            onBattery = !!d.on_battery;
        if (d.scanning !== undefined)
            scanning = !!d.scanning;
        if (d.interacting !== undefined)
            interacting = !!d.interacting;
        if (d.destinations)
            destinations = d.destinations;
    }

    function run(args: var, onDone: var): void {
        busy = true;
        const p = procComp.createObject(root, {
            command: [root.helper, ...args]
        });
        p.done = onDone ?? null;
        p.running = true;
    }

    function refresh(): void {
        if (!statusProc.running)
            statusProc.running = true;
    }

    function scan(): void {
        scanning = true;
        run(["scan"], () => {
            scanning = false;
        });
    }

    function setMode(dest: string, mode: string, wifiFallback: bool): void {
        const a = ["mode", dest, mode];
        if (wifiFallback)
            a.push("--wifi");
        run(a);
    }

    function setLayout(dest: string, x: int, y: int, transform: int): void {
        run(["layout", "set", dest, String(Math.round(x)), String(Math.round(y)), "--transform", String(transform ?? 0)]);
    }

    function centerLayout(dest: string): void {
        run(["layout", "center", dest]);
    }

    function toggleInteract(): void {
        run(["interact", "toggle"]);
    }

    function sendWindow(dest: string): void {
        run(["send-window", dest]);
    }

    function selectWifi(nameOrUuid: string): void {
        if (!nameOrUuid)
            return;
        run(["wifi", "select", nameOrUuid]);
    }

    Component.onCompleted: refresh()

    FileView {
        id: stateView

        path: root.statePath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.applyState(JSON.parse(text()));
            } catch (e) {}
        }
    }

    Process {
        id: statusProc

        command: [root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyState(JSON.parse(text));
                } catch (e) {}
            }
        }
    }

    Component {
        id: procComp

        Process {
            id: p

            property var done: null

            stdout: StdioCollector {
                onStreamFinished: {
                    root.busy = false;
                    let parsed = null;
                    try {
                        parsed = JSON.parse(text);
                        if (parsed && parsed.destinations)
                            root.applyState(parsed);
                    } catch (e) {}
                    if (p.done)
                        p.done(parsed);
                }
            }
            onExited: (code, status) => {
                root.busy = false;
                p.destroy();
            }
        }
    }
}
