import QtQuick
import QtQuick.Shapes
import qs.services

Item {
    id: root

    required property SceneTheme theme
    property real r: 355
    property real fromHour: 7
    property real toHour: 24
    property real startAngle: 147
    property real endAngle: 394
    property color core: "#fff6fb"
    property color glow: theme.accent
    property color markFill: "#2a1160"
    property color markEdge: "#ffd2ea"
    property color labelAccent: theme.accent
    property real lineWidth: 5
    property int labelSize: 22
    property int nextSize: 34
    property int labelGap: 34
    property int pulsePeriod: 2200
    property int pulseInterval: 100
    property real phase: 0

    readonly property real hour: DesktopData.now.getHours() + DesktopData.now.getMinutes() / 60
    readonly property real nowAngle: root.angleOf(root.hour)
    readonly property var groups: {
        const gs = [];
        for (const e of DesktopData.events) {
            const g = gs.find(x => x.start.getTime() === e.start.getTime());
            if (g)
                g.names.push(e.title);
            else
                gs.push({
                    start: e.start,
                    end: e.end,
                    names: [e.title]
                });
        }
        return gs;
    }

    implicitWidth: 2 * r
    implicitHeight: 2 * r

    function angleOf(h: real): real {
        const c = Math.min(root.toHour, Math.max(root.fromHour, h));
        return root.startAngle + (c - root.fromHour) / (root.toHour - root.fromHour) * (root.endAngle - root.startAngle);
    }

    function pointAt(a: real, rad: real): point {
        const t = a * Math.PI / 180;
        return Qt.point(root.r + rad * Math.cos(t), root.r + rad * Math.sin(t));
    }

    function etaText(ms: real): string {
        const m = Math.max(0, Math.round(ms / 60000));
        const h = Math.floor(m / 60);
        return "en " + (h ? h + " h " + String(m % 60).padStart(2, "0") : m + " min");
    }

    component Stroke: ShapePath {
        required property real w
        required property real alpha
        required property color tint

        strokeColor: Qt.alpha(tint, alpha)
        strokeWidth: w
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap

        PathAngleArc {
            centerX: root.r
            centerY: root.r
            radiusX: root.r
            radiusY: root.r
            startAngle: root.startAngle
            sweepAngle: Math.max(0.01, root.nowAngle - root.startAngle)
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Stroke {
            w: root.lineWidth * 5
            alpha: 0.05
            tint: root.glow
        }

        Stroke {
            w: root.lineWidth * 2.8
            alpha: 0.11
            tint: root.glow
        }

        Stroke {
            w: root.lineWidth * 1.6
            alpha: 0.3
            tint: root.glow
        }

        Stroke {
            w: root.lineWidth
            alpha: 0.95
            tint: root.core
        }
    }

    Repeater {
        model: root.groups

        Item {
            id: ev

            required property var modelData

            readonly property real angle: root.angleOf(modelData.start.getHours() + modelData.start.getMinutes() / 60)
            readonly property bool done: modelData.end <= DesktopData.now
            readonly property bool isNext: DesktopData.next !== null && DesktopData.next.start.getTime() === modelData.start.getTime()
            readonly property bool onLeft: Math.cos(angle * Math.PI / 180) < -0.05
            readonly property real dot: isNext ? 11 : 8
            readonly property point mark: root.pointAt(angle, root.r)
            readonly property point anchorPt: root.pointAt(angle, root.r + root.labelGap)

            Rectangle {
                visible: !ev.done
                x: ev.mark.x - width / 2
                y: ev.mark.y - height / 2
                width: ev.dot * 2 + 16
                height: width
                radius: width / 2
                color: Qt.alpha(root.glow, 0.28)
            }

            Rectangle {
                x: ev.mark.x - width / 2
                y: ev.mark.y - height / 2
                width: ev.dot * 2
                height: width
                radius: width / 2
                color: ev.done ? root.core : root.markFill
                border.color: root.markEdge
                border.width: 3
            }

            Item {
                id: label

                x: ev.onLeft ? ev.anchorPt.x - width : ev.anchorPt.x
                y: ev.anchorPt.y - height / 2
                width: Math.max(line.width, eta.visible ? eta.implicitWidth : 0)
                height: line.height + (eta.visible ? eta.implicitHeight + 2 : 0)

                Row {
                    id: line

                    x: ev.onLeft ? label.width - width : 0
                    spacing: 10
                    layoutDirection: ev.onLeft ? Qt.RightToLeft : Qt.LeftToRight

                    Text {
                        text: Qt.formatTime(ev.modelData.start, "HH:mm")
                        color: ev.done ? root.theme.faint : ev.isNext ? root.labelAccent : root.theme.dim
                        font.family: root.theme.mono
                        font.pixelSize: ev.isNext ? 22 : 18
                        font.weight: Font.Medium
                        topPadding: ev.isNext ? 9 : 4
                    }

                    Text {
                        width: Math.min(implicitWidth, ev.isNext ? 420 : 330)
                        elide: Text.ElideRight
                        text: ev.modelData.names.join(" · ")
                        color: ev.done ? root.theme.faint : ev.isNext ? "#ffffff" : root.theme.ink
                        font.family: root.theme.sans
                        font.pixelSize: ev.isNext ? root.nextSize : root.labelSize
                        font.weight: ev.isNext ? Font.Bold : Font.DemiBold
                    }
                }

                Text {
                    id: eta

                    visible: ev.isNext
                    x: ev.onLeft ? label.width - width : 0
                    y: line.height + 2
                    text: ev.modelData.start <= DesktopData.now ? "ahora" : root.etaText(ev.modelData.start - DesktopData.now)
                    color: root.labelAccent
                    font.family: root.theme.sans
                    font.pixelSize: 24
                    font.weight: 650
                }

                SceneLink {
                    id: link

                    anchors.fill: parent
                    onClicked: DesktopData.openAgenda()
                }
            }
        }
    }

    Rectangle {
        id: nowDot

        readonly property point p: root.pointAt(root.nowAngle, root.r)

        x: p.x - width / 2
        y: p.y - height / 2
        width: 22
        height: 22
        radius: 11
        color: "#ffffff"
        opacity: 0.775 + 0.225 * Math.sin(root.phase * 2 * Math.PI - Math.PI / 2)
        scale: 1.175 + 0.175 * Math.sin(root.phase * 2 * Math.PI - Math.PI / 2)

        Rectangle {
            anchors.centerIn: parent
            width: parent.width + 14
            height: width
            radius: width / 2
            color: Qt.alpha(root.glow, 0.22)
            z: -1
        }

        Timer {
            interval: root.pulseInterval
            repeat: true
            running: root.visible && DesktopData.active
            onTriggered: root.phase = (root.phase + root.pulseInterval / root.pulsePeriod) % 1
        }
    }
}
