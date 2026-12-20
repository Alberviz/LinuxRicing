pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property ScreenState screenState
    required property var utilitiesWrapper

    readonly property var props: utilitiesWrapper?.props ?? null
    readonly property bool isOpen: Boolean(props?.screensWingOpen) && Boolean(utilitiesWrapper?.shouldBeActive)
    readonly property string selectedKey: ScreensCenter.selectedDest
    readonly property var dests: ScreensCenter.destinations
    readonly property var curDest: dests?.[selectedKey] ?? ({})
    readonly property var castAct: Cast.active
    readonly property int laptopW: ScreensCenter.laptop?.w ?? 1920
    readonly property int laptopH: ScreensCenter.laptop?.h ?? 1080
    readonly property real maxMonW: Math.max(1920, dimsOf(dests?.tablet).w, dimsOf(dests?.hdmi).w, dimsOf(dests?.wifi).w)
    readonly property real maxMonH: Math.max(1080, dimsOf(dests?.tablet).h, dimsOf(dests?.hdmi).h, dimsOf(dests?.wifi).h)
    readonly property real stageScale: {
        const sw = arrangeStage.width > 0 ? arrangeStage.width : 400;
        const sh = arrangeStage.height > 0 ? arrangeStage.height : 224;
        return Math.min((sw - 24) / (laptopW + maxMonW * 2), (sh - 24) / (laptopH + maxMonH * 2), 0.062);
    }

    property bool wifiTuningOpen: false
    property string qualityChoice: "auto"
    property string draggingDest: ""
    readonly property bool anyDragging: draggingDest.length > 0

    visible: isOpen
    implicitWidth: 468
    implicitHeight: col.implicitHeight + 40
    radius: Tokens.rounding.extraLarge
    color: Colours.palette.m3surface
    border.width: 1
    border.color: Colours.palette.m3outlineVariant
    clip: true

    function dimsOf(d): var {
        const w = d?.w ?? 1920;
        const h = d?.h ?? 1080;
        const tr = d?.transform ?? 0;
        return (tr === 1 || tr === 3) ? ({ w: h, h: w }) : ({ w: w, h: h });
    }

    function snapToPerimeter(rawX: real, rawY: real, w: real, h: real): var {
        const cx = rawX + w / 2;
        const cy = rawY + h / 2;
        const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
        const candidates = [
            { side: "left", x: -w, y: clamp(rawY, -h + 240, laptopH - 240) },
            { side: "right", x: laptopW, y: clamp(rawY, -h + 240, laptopH - 240) },
            { side: "top", x: clamp(rawX, -w + 360, laptopW - 360), y: -h },
            { side: "bottom", x: clamp(rawX, -w + 360, laptopW - 360), y: laptopH }
        ];
        let best = candidates[0];
        let bestDist = Infinity;
        for (const c of candidates) {
            const dx = (c.x + w / 2) - cx;
            const dy = (c.y + h / 2) - cy;
            const dist = dx * dx + dy * dy;
            if (dist < bestDist) {
                bestDist = dist;
                best = c;
            }
        }
        const thresh = 150;
        if (best.side === "left" || best.side === "right") {
            for (const t of [0, Math.round((laptopH - h) / 2), laptopH - h]) {
                if (Math.abs(best.y - t) < thresh) {
                    best.y = t;
                    break;
                }
            }
        } else {
            for (const t of [0, Math.round((laptopW - w) / 2), laptopW - w]) {
                if (Math.abs(best.x - t) < thresh) {
                    best.x = t;
                    break;
                }
            }
        }
        best.x = Math.round(best.x / 20) * 20;
        best.y = Math.round(best.y / 20) * 20;
        return best;
    }

    function sideLabel(d): string {
        const dim = dimsOf(d);
        const x = d?.x ?? 0;
        const y = d?.y ?? 0;
        if (x + dim.w <= 20)
            return qsTr("Izquierda");
        if (x >= laptopW - 20)
            return qsTr("Derecha");
        if (y + dim.h <= 20)
            return qsTr("Arriba");
        return qsTr("Abajo");
    }

    function pickFile(): void {
        if (zenityFileProc.running)
            return;
        Cast.picking = true;
        zenityFileProc.running = true;
    }

    function pickLink(): void {
        if (zenityLinkProc.running)
            return;
        Cast.picking = true;
        zenityLinkProc.running = true;
    }

    Process {
        id: zenityFileProc

        command: [
            "zenity",
            "--file-selection",
            "--title=Elegir vídeo para Chromecast",
            "--file-filter=Vídeos, torrents y música (*.mp4, *.mkv, *.torrent, ...) | *.mp4 *.m4v *.mkv *.webm *.avi *.mov *.ts *.torrent *.mp3 *.flac *.wav *.ogg *.m4a",
            "--file-filter=Todos los archivos | *"
        ]
        stdout: StdioCollector {
            id: zenityFileOut
        }
        onExited: code => {
            Cast.picking = false;
            if (code === 0) {
                const p = zenityFileOut.text.trim().split("\n")[0].trim();
                if (p)
                    Cast.castSelected(Cast.normalizeTarget(p));
            }
        }
    }

    Process {
        id: zenityLinkProc

        command: [
            "sh", "-c",
            "clip=$(wl-paste -n 2>/dev/null | head -n1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'); case \"$clip\" in magnet:*|http://*|https://*) ;; *) clip='' ;; esac; exec zenity --entry --title='Enviar enlace o magnet a Chromecast' --text='Pega un enlace magnet:, URL o ruta:' --entry-text=\"$clip\""
        ]
        stdout: StdioCollector {
            id: zenityLinkOut
        }
        onExited: code => {
            Cast.picking = false;
            if (code === 0) {
                const p = zenityLinkOut.text.trim().split("\n")[0].trim();
                if (p)
                    Cast.castSelected(Cast.normalizeTarget(p));
            }
        }
    }

    ColumnLayout {
        id: col

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 20
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    text: qsTr("Centro de Pantallas")
                    font: Tokens.font.title.small
                    color: Colours.palette.m3onSurface
                }

                StyledText {
                    text: qsTr("Arrastra un monitor para colocarlo donde quieras")
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            StyledRect {
                implicitWidth: closeTxt.implicitWidth + Tokens.padding.medium * 2
                implicitHeight: 30
                radius: Tokens.rounding.full
                color: Colours.tPalette.m3surfaceContainerHigh

                StateLayer {
                    radius: parent.radius
                    onClicked: if (root.props)
                        root.props.screensWingOpen = false
                }

                StyledText {
                    id: closeTxt

                    anchors.centerIn: parent
                    text: qsTr("Cerrar")
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurface
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: arrangeCol.implicitHeight + 28
            radius: Tokens.rounding.large + 2
            color: Colours.tPalette.m3surfaceContainer

            ColumnLayout {
                id: arrangeCol

                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: `${root.curDest?.label ?? root.selectedKey} · ${root.sideLabel(root.curDest)}`
                        font: Tokens.font.label.small
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    StyledRect {
                        implicitWidth: coordText.implicitWidth + Tokens.padding.small * 2
                        implicitHeight: 22
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surface

                        StyledText {
                            id: coordText

                            anchors.centerIn: parent
                            text: {
                                const dim = root.dimsOf(root.curDest);
                                return `${root.curDest?.x ?? 0}x${root.curDest?.y ?? 0} · ${dim.w}×${dim.h}`;
                            }
                            font: Tokens.font.mono.small
                            color: Colours.palette.m3primary
                        }
                    }
                }

                StyledRect {
                    id: arrangeStage

                    readonly property real laptopPxW: Math.round(root.laptopW * root.stageScale)
                    readonly property real laptopPxH: Math.round(root.laptopH * root.stageScale)
                    readonly property real laptopPxX: Math.round((width - laptopPxW) / 2)
                    readonly property real laptopPxY: Math.round((height - laptopPxH) / 2)

                    Layout.fillWidth: true
                    implicitHeight: 224
                    radius: Tokens.rounding.large
                    color: Colours.palette.m3surface
                    border.width: 1
                    border.color: Colours.palette.m3outlineVariant
                    clip: true

                    StyledRect {
                        id: laptopNode

                        x: arrangeStage.laptopPxX
                        y: arrangeStage.laptopPxY
                        width: arrangeStage.laptopPxW
                        height: arrangeStage.laptopPxH
                        radius: 10
                        color: Colours.tPalette.m3surfaceContainerHigh
                        border.width: 1.5
                        border.color: Colours.palette.m3outline

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1

                            MaterialIcon {
                                Layout.alignment: Qt.AlignHCenter
                                text: "laptop_mac"
                                fontStyle: Tokens.font.icon.small
                                color: Colours.palette.m3onSurface
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: qsTr("Portátil")
                                font: Tokens.font.label.small
                                color: Colours.palette.m3onSurface
                            }
                        }
                    }

                    MonitorNode {
                        destKey: "tablet"
                        icon: "tablet_android"
                        label: "Tablet"
                    }

                    MonitorNode {
                        destKey: "hdmi"
                        icon: "settings_input_hdmi"
                        label: "HDMI"
                    }

                    MonitorNode {
                        destKey: "wifi"
                        icon: "cast"
                        label: root.dests?.wifi?.device_name || "Wi-Fi"
                        visible: Boolean(root.dests?.wifi?.active || root.selectedKey === "wifi")
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    StyledRect {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3surface

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 4

                            DestTab {
                                destKey: "tablet"
                                label: "Tablet"
                            }
                            DestTab {
                                destKey: "hdmi"
                                label: "HDMI"
                            }
                            DestTab {
                                destKey: "wifi"
                                label: "Wi-Fi"
                            }
                        }
                    }

                    StyledRect {
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: Tokens.rounding.full
                        color: Colours.tPalette.m3surfaceContainerHigh

                        StateLayer {
                            radius: parent.radius
                            onClicked: ScreensCenter.centerLayout(root.selectedKey)
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "center_focus_strong"
                            fontStyle: Tokens.font.icon.small
                            color: Colours.palette.m3onSurface
                        }
                    }
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: modeCol.implicitHeight + 36
            radius: Tokens.rounding.large + 2
            color: Colours.tPalette.m3surfaceContainer

            ColumnLayout {
                id: modeCol

                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    StyledRect {
                        implicitWidth: 7
                        implicitHeight: 7
                        radius: Tokens.rounding.full
                        color: (root.curDest?.active || (root.selectedKey === "wifi" && root.castAct)) ? Colours.palette.m3primary : Colours.palette.m3outline
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: root.selectedKey === "tablet" ? "Tablet" : (root.selectedKey === "hdmi" ? `HDMI · ${root.curDest?.label || "Monitor"}` : `Wi-Fi · ${root.curDest?.device_name || "Comedor"}`)
                        font: Tokens.font.title.small
                        color: Colours.palette.m3onSurface
                    }

                    StyledRect {
                        visible: Boolean(root.curDest?.active || (root.selectedKey === "wifi" && root.castAct))
                        implicitWidth: offRow.implicitWidth + Tokens.padding.medium * 2
                        implicitHeight: 28
                        radius: Tokens.rounding.full
                        color: Colours.tPalette.m3surfaceContainerHigh

                        StateLayer {
                            radius: parent.radius
                            onClicked: {
                                ScreensCenter.setMode(root.selectedKey, "off", false);
                                if (root.selectedKey === "wifi" && root.castAct)
                                    Cast.stop();
                            }
                        }

                        RowLayout {
                            id: offRow

                            anchors.centerIn: parent
                            spacing: 4

                            MaterialIcon {
                                text: "power_settings_new"
                                fontStyle: Tokens.font.icon.small
                                color: Colours.palette.m3error
                            }

                            StyledText {
                                text: qsTr("Apagar")
                                font: Tokens.font.label.small
                                color: Colours.palette.m3error
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 10

                    ModeTile {
                        modeKey: "personal"
                        icon: "desktop_windows"
                        title: qsTr("Personal")
                        desc: qsTr("Monitor extendido")
                    }

                    ModeTile {
                        modeKey: "agents"
                        icon: "smart_toy"
                        title: qsTr("Agentes")
                        desc: qsTr("Pruebas de agentes")
                    }

                    ModeTile {
                        modeKey: "gaming"
                        icon: "sports_esports"
                        title: qsTr("Juegos")
                        desc: qsTr("Elysium / sofá")
                    }

                    ModeTile {
                        modeKey: "escaparate"
                        icon: "slideshow"
                        title: qsTr("Escaparate")
                        desc: qsTr("Reloj, Olimpo o loop")
                    }
                }

                RowLayout {
                    visible: root.selectedKey === "tablet"
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    ActionChip {
                        Layout.fillWidth: true
                        icon: "screen_rotation"
                        label: ((root.curDest?.transform ?? 0) % 2 === 1) ? qsTr("Vertical") : qsTr("Horizontal")
                        active: (root.curDest?.transform ?? 0) % 2 === 1
                        onClicked: {
                            const curTr = root.curDest?.transform ?? 0;
                            const nextTr = (curTr === 1 || curTr === 3) ? 0 : 1;
                            const nextW = nextTr === 1 ? (root.curDest?.h ?? 960) : (root.curDest?.w ?? 1440);
                            const nextH = nextTr === 1 ? (root.curDest?.w ?? 1440) : (root.curDest?.h ?? 960);
                            const snapped = root.snapToPerimeter(root.curDest?.x ?? -1440, root.curDest?.y ?? 60, nextW, nextH);
                            ScreensCenter.setLayout("tablet", snapped.x, snapped.y, nextTr);
                        }
                    }

                    ActionChip {
                        visible: root.curDest?.mode === "agents"
                        Layout.fillWidth: true
                        icon: ScreensCenter.interacting ? "keyboard_return" : "touch_app"
                        label: ScreensCenter.interacting ? qsTr("Devolver") : qsTr("Interactuar")
                        active: ScreensCenter.interacting
                        onClicked: ScreensCenter.toggleInteract()
                    }
                }

                RowLayout {
                    visible: root.selectedKey === "hdmi"
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    ActionChip {
                        Layout.fillWidth: true
                        icon: "open_in_new"
                        label: qsTr("Mandar ventana")
                        onClicked: ScreensCenter.sendWindow("hdmi")
                    }

                    ActionChip {
                        visible: root.curDest?.mode === "agents"
                        Layout.fillWidth: true
                        icon: ScreensCenter.interacting ? "keyboard_return" : "touch_app"
                        label: ScreensCenter.interacting ? qsTr("Devolver") : qsTr("Interactuar")
                        active: ScreensCenter.interacting
                        onClicked: ScreensCenter.toggleInteract()
                    }
                }

                ColumnLayout {
                    visible: root.selectedKey === "wifi"
                    Layout.fillWidth: true
                    spacing: 10

                    Flow {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: (root.dests?.wifi?.devices?.length ?? 0) > 0 ? root.dests.wifi.devices : [
                                { name: "Comedor", uuid: "Comedor" },
                                { name: "Family room TV", uuid: "Family room TV" }
                            ]

                            ActionChip {
                                required property var modelData

                                visible: modelData.online !== false
                                label: modelData.name === "Family room TV" ? "Family" : modelData.name
                                active: (root.dests?.wifi?.device_name ?? "") === modelData.name
                                onClicked: ScreensCenter.selectWifi(modelData.uuid || modelData.name)
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        ActionChip {
                            Layout.fillWidth: true
                            icon: "link"
                            label: qsTr("Pegar enlace")
                            onClicked: root.pickLink()
                        }

                        ActionChip {
                            Layout.fillWidth: true
                            icon: "folder"
                            label: qsTr("Elegir archivo")
                            onClicked: root.pickFile()
                        }

                        ActionChip {
                            icon: "tune"
                            label: qsTr("Calidad")
                            active: root.wifiTuningOpen
                            onClicked: root.wifiTuningOpen = !root.wifiTuningOpen
                        }
                    }

                    StyledRect {
                        visible: root.wifiTuningOpen
                        Layout.fillWidth: true
                        implicitHeight: tuningRow.implicitHeight + Tokens.padding.small * 2
                        radius: Tokens.rounding.medium
                        color: Colours.palette.m3surface

                        RowLayout {
                            id: tuningRow

                            anchors.fill: parent
                            anchors.margins: Tokens.padding.small
                            spacing: Tokens.spacing.extraSmall

                            StyledText {
                                Layout.fillWidth: true
                                text: qsTr("Calidad espejo")
                                font: Tokens.font.label.small
                                color: Colours.palette.m3onSurfaceVariant
                            }

                            Repeater {
                                model: ["auto", "1080p", "720p"]

                                ActionChip {
                                    required property string modelData

                                    label: modelData === "auto" ? "Auto" : modelData
                                    active: root.qualityChoice === modelData
                                    onClicked: {
                                        root.qualityChoice = modelData;
                                        Cast.mirrorSet({ quality: modelData });
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component MonitorNode: StyledRect {
        id: mnode

        required property string destKey
        required property string icon
        required property string label

        readonly property var d: root.dests?.[destKey] ?? ({})
        readonly property var dim: root.dimsOf(d)
        readonly property bool isLive: Boolean(d?.active || (destKey === "wifi" && root.castAct))
        readonly property bool isSelected: root.selectedKey === destKey

        readonly property bool dragging: root.draggingDest === destKey
        property real dragPxX: 0
        property real dragPxY: 0

        x: dragging ? dragPxX : (arrangeStage.laptopPxX + Math.round((d?.x ?? 0) * root.stageScale))
        y: dragging ? dragPxY : (arrangeStage.laptopPxY + Math.round((d?.y ?? 0) * root.stageScale))
        width: Math.max(48, Math.round(dim.w * root.stageScale))
        height: Math.max(38, Math.round(dim.h * root.stageScale))
        radius: 10
        color: isLive ? Qt.alpha(Colours.palette.m3primary, 0.2) : Colours.tPalette.m3surfaceContainerHigh
        border.width: isSelected ? 2 : 1.5
        border.color: isSelected ? Colours.palette.m3primary : (isLive ? Colours.palette.m3primary : Colours.palette.m3outline)
        z: dragging ? 10 : (isSelected ? 4 : 2)

        StyledRect {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 4
            implicitWidth: 6
            implicitHeight: 6
            radius: Tokens.rounding.full
            color: mnode.isLive ? Colours.palette.m3primary : Colours.palette.m3outline
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 6)
            spacing: 0

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: mnode.icon
                fontStyle: Tokens.font.icon.small
                color: mnode.isLive ? Colours.palette.m3primary : Colours.palette.m3onSurface
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: mnode.label
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
            }
        }

        Component.onDestruction: {
            if (root.draggingDest === mnode.destKey)
                root.draggingDest = "";
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: mnode.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            preventStealing: true

            property point pressOrigin
            property real startNodeX
            property real startNodeY

            onPressed: mouse => {
                const pt = mapToItem(arrangeStage, mouse.x, mouse.y);
                pressOrigin = pt;
                startNodeX = mnode.x;
                startNodeY = mnode.y;
                mnode.dragPxX = mnode.x;
                mnode.dragPxY = mnode.y;
            }

            onPositionChanged: mouse => {
                if (!pressed)
                    return;
                const pt = mapToItem(arrangeStage, mouse.x, mouse.y);
                const dx = pt.x - pressOrigin.x;
                const dy = pt.y - pressOrigin.y;
                if (!mnode.dragging && Math.hypot(dx, dy) > 5) {
                    root.draggingDest = mnode.destKey;
                    ScreensCenter.selectedDest = mnode.destKey;
                }
                if (mnode.dragging) {
                    mnode.dragPxX = Math.max(4, Math.min(arrangeStage.width - mnode.width - 4, startNodeX + dx));
                    mnode.dragPxY = Math.max(4, Math.min(arrangeStage.height - mnode.height - 4, startNodeY + dy));
                }
            }

            onReleased: {
                if (!mnode.dragging) {
                    ScreensCenter.selectedDest = mnode.destKey;
                    return;
                }
                const rawX = (mnode.dragPxX - arrangeStage.laptopPxX) / root.stageScale;
                const rawY = (mnode.dragPxY - arrangeStage.laptopPxY) / root.stageScale;
                const snapped = root.snapToPerimeter(rawX, rawY, mnode.dim.w, mnode.dim.h);
                root.draggingDest = "";
                ScreensCenter.setLayout(mnode.destKey, snapped.x, snapped.y, mnode.d?.transform ?? 0);
            }

            onCanceled: {
                if (root.draggingDest === mnode.destKey)
                    root.draggingDest = "";
            }
        }
    }

    component DestTab: StyledRect {
        id: dtab

        required property string destKey
        required property string label

        readonly property bool selected: root.selectedKey === destKey
        readonly property bool isLive: Boolean(root.dests?.[destKey]?.active || (destKey === "wifi" && root.castAct))

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Tokens.rounding.full
        color: dtab.selected ? Colours.tPalette.m3surfaceContainerHighest : "transparent"

        StateLayer {
            radius: dtab.radius
            onClicked: ScreensCenter.selectedDest = dtab.destKey
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 4

            StyledRect {
                implicitWidth: 6
                implicitHeight: 6
                radius: Tokens.rounding.full
                color: dtab.isLive ? Colours.palette.m3primary : Colours.palette.m3outline
            }

            StyledText {
                text: dtab.label
                font: Tokens.font.label.small
                color: dtab.selected ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
        }
    }

    component ModeTile: StyledRect {
        id: mtile

        required property string modeKey
        required property string icon
        required property string title
        required property string desc

        readonly property bool selected: root.curDest?.mode === modeKey

        Layout.fillWidth: true
        implicitHeight: mtileCol.implicitHeight + 28
        radius: mtile.selected ? Tokens.rounding.medium : Tokens.rounding.large
        color: mtile.selected ? Colours.palette.m3primary : Colours.tPalette.m3surfaceContainerHigh

        StateLayer {
            radius: mtile.radius
            color: mtile.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
            onClicked: {
                if (mtile.modeKey === "gaming" && root.selectedKey !== "tablet") {
                    Quickshell.execDetached(["qs", "-c", "caelestia", "ipc", "call", "elysium", "enter"]);
                } else {
                    const nextMode = mtile.selected ? "off" : mtile.modeKey;
                    ScreensCenter.setMode(root.selectedKey, nextMode, root.selectedKey === "wifi");
                }
            }
        }

        ColumnLayout {
            id: mtileCol

            anchors.fill: parent
            anchors.margins: 14
            spacing: 4

            RowLayout {
                spacing: 5

                MaterialIcon {
                    text: mtile.icon
                    fontStyle: Tokens.font.icon.small
                    color: mtile.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                }

                StyledText {
                    text: mtile.title
                    font: Tokens.font.label.medium
                    color: mtile.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: mtile.desc
                font: Tokens.font.label.small
                color: mtile.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
                opacity: mtile.selected ? 0.85 : 1
                elide: Text.ElideRight
            }
        }
    }

    component ActionChip: StyledRect {
        id: achip

        property string icon: ""
        property string label: ""
        property bool active: false

        signal clicked

        implicitWidth: achipRow.implicitWidth + 22
        implicitHeight: 34
        radius: achip.active ? Tokens.rounding.small : Tokens.rounding.full
        color: achip.active ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh

        StateLayer {
            radius: achip.radius
            color: achip.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            onClicked: achip.clicked()
        }

        RowLayout {
            id: achipRow

            anchors.centerIn: parent
            spacing: 4

            MaterialIcon {
                visible: achip.icon.length > 0
                text: achip.icon
                fontStyle: Tokens.font.icon.small
                color: achip.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                visible: achip.label.length > 0
                text: achip.label
                font: Tokens.font.label.small
                color: achip.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
            }
        }
    }
}
