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
        const sw = arrangeStage.width > 0 ? arrangeStage.width : 424;
        const sh = arrangeStage.height > 0 ? arrangeStage.height : 204;
        return Math.min((sw - 28) / (laptopW + maxMonW * 2), (sh - 28) / (laptopH + maxMonH * 2), 0.062);
    }

    property bool wifiTuningOpen: false
    property string qualityChoice: "auto"
    property string draggingDest: ""
    property var dragPreviewSnap: null
    readonly property bool anyDragging: draggingDest.length > 0

    visible: isOpen
    implicitWidth: 468
    implicitHeight: col.implicitHeight + 44
    radius: Tokens.rounding.extraLarge
    color: Colours.palette.m3surface
    border.width: 1
    border.color: Qt.alpha(Colours.palette.m3onSurface, 0.08)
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

    function sideName(side: string): string {
        if (side === "left")
            return qsTr("Izquierda");
        if (side === "right")
            return qsTr("Derecha");
        if (side === "top")
            return qsTr("Arriba");
        return qsTr("Abajo");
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

    function destTitle(): string {
        if (root.selectedKey === "tablet")
            return qsTr("Tablet");
        if (root.selectedKey === "hdmi")
            return root.curDest?.label || qsTr("HDMI");
        return root.dests?.wifi?.device_name || qsTr("Wi-Fi");
    }

    function destMeta(): string {
        const dim = root.dimsOf(root.curDest);
        if (root.anyDragging && root.dragPreviewSnap)
            return `${root.sideName(root.dragPreviewSnap.side)} · ${root.dragPreviewSnap.x}, ${root.dragPreviewSnap.y}`;
        return `${root.sideLabel(root.curDest)} · ${dim.w}×${dim.h}`;
    }

    function visualGapOffset(d, dim): point {
        const x = d?.x ?? 0;
        const y = d?.y ?? 0;
        const gap = 3;
        if (x + dim.w <= 20)
            return Qt.point(-gap, 0);
        if (x >= laptopW - 20)
            return Qt.point(gap, 0);
        if (y + dim.h <= 20)
            return Qt.point(0, -gap);
        return Qt.point(0, gap);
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
        anchors.margins: 22
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    text: qsTr("Pantallas")
                    font: Tokens.font.title.medium
                    color: Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.anyDragging ? qsTr("Suelta para acoplar al borde") : qsTr("Arrastra un monitor para ubicarlo")
                    font: Tokens.font.label.small
                    color: root.anyDragging ? Colours.palette.m3primaryContainer : Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }

            RoundIconAction {
                icon: "center_focus_strong"
                onClicked: ScreensCenter.centerLayout(root.selectedKey)
            }

            RoundIconAction {
                icon: "close"
                onClicked: {
                    if (root.props)
                        root.props.screensWingOpen = false;
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            StyledRect {
                id: arrangeStage

                readonly property real laptopPxW: Math.round(root.laptopW * root.stageScale)
                readonly property real laptopPxH: Math.round(root.laptopH * root.stageScale)
                readonly property real laptopPxX: Math.round((width - laptopPxW) / 2)
                readonly property real laptopPxY: Math.round((height - laptopPxH) / 2)

                Layout.fillWidth: true
                implicitHeight: 204
                radius: Tokens.rounding.large + 2
                color: Colours.palette.m3surfaceContainerLowest
                clip: true

                Canvas {
                    id: stageGrid

                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.fillStyle = Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.14);
                        const step = 18;
                        for (let gx = step; gx < width; gx += step) {
                            for (let gy = step; gy < height; gy += step) {
                                ctx.beginPath();
                                ctx.arc(gx, gy, 1, 0, Math.PI * 2);
                                ctx.fill();
                            }
                        }
                    }
                }

                StyledRect {
                    id: snapGhost

                    readonly property bool showGhost: root.anyDragging && root.dragPreviewSnap !== null
                    readonly property var dragDim: root.dimsOf(root.dests?.[root.draggingDest] ?? ({}))
                    readonly property real targetW: Math.max(48, Math.round(dragDim.w * root.stageScale))
                    readonly property real targetH: Math.max(38, Math.round(dragDim.h * root.stageScale))
                    readonly property point gapOff: showGhost ? root.visualGapOffset(root.dragPreviewSnap, dragDim) : Qt.point(0, 0)

                    visible: showGhost
                    x: showGhost ? (arrangeStage.laptopPxX + Math.round(root.dragPreviewSnap.x * root.stageScale) + gapOff.x) : 0
                    y: showGhost ? (arrangeStage.laptopPxY + Math.round(root.dragPreviewSnap.y * root.stageScale) + gapOff.y) : 0
                    width: targetW
                    height: targetH
                    radius: 10
                    color: Qt.alpha(Colours.palette.m3primaryContainer, 0.16)
                    border.width: 1.5
                    border.color: Qt.alpha(Colours.palette.m3primaryContainer, 0.72)
                    z: 1

                    Behavior on x {
                        enabled: !PowerSaving.active
                        Anim {
                            duration: 120
                        }
                    }

                    Behavior on y {
                        enabled: !PowerSaving.active
                        Anim {
                            duration: 120
                        }
                    }
                }

                StyledRect {
                    id: laptopNode

                    x: arrangeStage.laptopPxX
                    y: arrangeStage.laptopPxY
                    width: arrangeStage.laptopPxW
                    height: arrangeStage.laptopPxH
                    radius: 10
                    color: Colours.palette.m3surfaceContainerHigh
                    z: 2

                    StyledRect {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        width: Math.min(28, parent.width * 0.3)
                        height: 2.5
                        radius: 2
                        color: Qt.alpha(Colours.palette.m3onSurfaceVariant, 0.45)
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        width: Math.max(0, parent.width - 8)
                        spacing: 1

                        MaterialIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: "laptop_mac"
                            fontStyle: Tokens.font.icon.small
                            color: Colours.palette.m3onSurface
                        }

                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: qsTr("Portátil")
                            font: Tokens.font.label.small
                            color: Colours.palette.m3onSurfaceVariant
                            elide: Text.ElideRight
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
                spacing: 10

                StyledRect {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: Tokens.rounding.full
                    color: Colours.palette.m3surfaceContainerLowest

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 3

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

                StyledText {
                    text: root.destMeta()
                    font: Tokens.font.label.small
                    color: root.anyDragging ? Colours.palette.m3primaryContainer : Colours.palette.m3onSurfaceVariant
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Qt.alpha(Colours.palette.m3outlineVariant, 0.45)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                StyledRect {
                    implicitWidth: 7
                    implicitHeight: 7
                    radius: Tokens.rounding.full
                    color: (root.curDest?.active || (root.selectedKey === "wifi" && root.castAct)) ? Colours.palette.m3primaryContainer : Colours.palette.m3outline
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.destTitle()
                    font: Tokens.font.title.small
                    color: Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledRect {
                    id: offBtn

                    visible: Boolean(root.curDest?.active || (root.selectedKey === "wifi" && root.castAct))
                    implicitWidth: offRow.implicitWidth + 22
                    implicitHeight: 30
                    radius: Tokens.rounding.full
                    color: Qt.alpha(Colours.palette.m3error, 0.14)
                    scale: offArea.pressed ? 0.96 : 1

                    Behavior on scale {
                        Anim {
                            duration: PowerSaving.active ? 0 : 120
                        }
                    }

                    StateLayer {
                        id: offArea

                        radius: offBtn.radius
                        color: Colours.palette.m3error
                        onClicked: {
                            ScreensCenter.setMode(root.selectedKey, "off", false);
                            if (root.selectedKey === "wifi" && root.castAct)
                                Cast.stop();
                        }
                    }

                    RowLayout {
                        id: offRow

                        anchors.centerIn: parent
                        spacing: 5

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
                spacing: 8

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
                spacing: 8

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
                        label: qsTr("Enlace")
                        onClicked: root.pickLink()
                    }

                    ActionChip {
                        Layout.fillWidth: true
                        icon: "folder"
                        label: qsTr("Archivo")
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
                    implicitHeight: tuningRow.implicitHeight + 16
                    radius: Tokens.rounding.medium
                    color: Colours.palette.m3surfaceContainerLowest

                    RowLayout {
                        id: tuningRow

                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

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

    component RoundIconAction: StyledRect {
        id: ria

        required property string icon

        signal clicked

        implicitWidth: 34
        implicitHeight: 34
        radius: Tokens.rounding.full
        color: Colours.palette.m3surfaceContainerHigh
        scale: riaArea.pressed ? 0.94 : 1

        Behavior on scale {
            Anim {
                duration: PowerSaving.active ? 0 : 120
            }
        }

        StateLayer {
            id: riaArea

            radius: ria.radius
            color: Colours.palette.m3onSurface
            onClicked: ria.clicked()
        }

        MaterialIcon {
            anchors.centerIn: parent
            text: ria.icon
            fontStyle: Tokens.font.icon.small
            color: Colours.palette.m3onSurfaceVariant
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
        readonly property point gapOff: root.visualGapOffset(d, dim)

        property real dragPxX: 0
        property real dragPxY: 0

        x: dragging ? dragPxX : (arrangeStage.laptopPxX + Math.round((d?.x ?? 0) * root.stageScale) + gapOff.x)
        y: dragging ? dragPxY : (arrangeStage.laptopPxY + Math.round((d?.y ?? 0) * root.stageScale) + gapOff.y)
        width: Math.max(48, Math.round(dim.w * root.stageScale))
        height: Math.max(38, Math.round(dim.h * root.stageScale))
        radius: 10
        color: isSelected ? Colours.palette.m3primaryContainer : (isLive ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh)
        border.width: (!isSelected && isLive) ? 1.5 : 0
        border.color: Colours.palette.m3primaryContainer
        scale: dragging ? 1.04 : 1
        z: dragging ? 10 : (isSelected ? 4 : 3)

        Behavior on x {
            enabled: !mnode.dragging && !PowerSaving.active
            Anim {
                duration: Tokens.anim.durations.expressiveFastSpatial
            }
        }

        Behavior on y {
            enabled: !mnode.dragging && !PowerSaving.active
            Anim {
                duration: Tokens.anim.durations.expressiveFastSpatial
            }
        }

        Behavior on scale {
            Anim {
                duration: PowerSaving.active ? 0 : 120
            }
        }

        StyledRect {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 6
            implicitWidth: 6
            implicitHeight: 6
            radius: Tokens.rounding.full
            color: mnode.isSelected ? Colours.palette.m3onPrimaryFixed : (mnode.isLive ? Colours.palette.m3primaryContainer : Qt.alpha(Colours.palette.m3outline, 0.7))
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 8)
            spacing: 1

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: mnode.icon
                fontStyle: Tokens.font.icon.small
                color: mnode.isSelected ? Colours.palette.m3onPrimaryFixed : (mnode.isLive ? Colours.palette.m3primaryContainer : Colours.palette.m3onSurfaceVariant)
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: mnode.label
                font: Tokens.font.label.small
                color: mnode.isSelected ? Colours.palette.m3onPrimaryFixed : Colours.palette.m3onSurface
                elide: Text.ElideRight
            }
        }

        Component.onDestruction: {
            if (root.draggingDest === mnode.destKey) {
                root.draggingDest = "";
                root.dragPreviewSnap = null;
            }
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
                    const rawX = (mnode.dragPxX - arrangeStage.laptopPxX) / root.stageScale;
                    const rawY = (mnode.dragPxY - arrangeStage.laptopPxY) / root.stageScale;
                    root.dragPreviewSnap = root.snapToPerimeter(rawX, rawY, mnode.dim.w, mnode.dim.h);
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
                root.dragPreviewSnap = null;
                ScreensCenter.setLayout(mnode.destKey, snapped.x, snapped.y, mnode.d?.transform ?? 0);
            }

            onCanceled: {
                if (root.draggingDest === mnode.destKey) {
                    root.draggingDest = "";
                    root.dragPreviewSnap = null;
                }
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
        color: dtab.selected ? Colours.palette.m3surfaceContainerHighest : "transparent"

        StateLayer {
            radius: dtab.radius
            onClicked: ScreensCenter.selectedDest = dtab.destKey
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 5

            StyledRect {
                implicitWidth: 5
                implicitHeight: 5
                radius: Tokens.rounding.full
                color: dtab.isLive ? Colours.palette.m3primaryContainer : Colours.palette.m3outline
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
        color: mtile.selected ? Colours.palette.m3primary : Colours.palette.m3surfaceContainerHigh
        scale: mtileArea.pressed ? 0.97 : 1

        Behavior on radius {
            Anim {
                duration: PowerSaving.active ? 0 : Tokens.anim.durations.expressiveFastSpatial
            }
        }

        Behavior on scale {
            Anim {
                duration: PowerSaving.active ? 0 : 120
            }
        }

        StateLayer {
            id: mtileArea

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
                spacing: 6

                MaterialIcon {
                    text: mtile.icon
                    fontStyle: Tokens.font.icon.small
                    fill: mtile.selected ? 1 : 0
                    color: mtile.selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurfaceVariant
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

        implicitWidth: achipRow.implicitWidth + 24
        implicitHeight: 36
        radius: achip.active ? Tokens.rounding.medium : Tokens.rounding.full
        color: achip.active ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHigh
        scale: achipArea.pressed ? 0.97 : 1

        Behavior on radius {
            Anim {
                duration: PowerSaving.active ? 0 : Tokens.anim.durations.expressiveFastSpatial
            }
        }

        Behavior on scale {
            Anim {
                duration: PowerSaving.active ? 0 : 120
            }
        }

        StateLayer {
            id: achipArea

            radius: achip.radius
            color: achip.active ? Colours.palette.m3onPrimaryFixed : Colours.palette.m3onSurface
            onClicked: achip.clicked()
        }

        RowLayout {
            id: achipRow

            anchors.centerIn: parent
            spacing: 6

            MaterialIcon {
                visible: achip.icon.length > 0
                text: achip.icon
                fontStyle: Tokens.font.icon.small
                color: achip.active ? Colours.palette.m3onPrimaryFixed : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                visible: achip.label.length > 0
                text: achip.label
                font: Tokens.font.label.small
                color: achip.active ? Colours.palette.m3onPrimaryFixed : Colours.palette.m3onSurface
            }
        }
    }
}
