pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.misc
import qs.services

StyledRect {
    id: root

    required property var props
    required property ScreenState screenState

    readonly property real nonAnimHeight: col.implicitHeight + 28
    readonly property var modeDefs: [
        { label: "Pantalla", flags: [] },
        { label: "Región", flags: ["-r"] },
        { label: "Con audio", flags: ["-s"] }
    ]
    property int modeIndex: 0
    property bool historyOpen: false

    implicitHeight: nonAnimHeight
    radius: Tokens.rounding.large + 4
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    Ref {
        service: Recorder
    }

    Behavior on implicitHeight {
        Anim {
            duration: PowerSaving.active ? 0 : Tokens.anim.durations.expressiveDefaultSpatial
        }
    }

    function formatElapsed(elapsed: real): string {
        const mins = Math.floor(elapsed / 60);
        const secs = Math.floor(elapsed % 60).toString().padStart(2, "0");
        return `${mins.toString().padStart(2, "0")}:${secs}`;
    }

    ColumnLayout {
        id: col

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 14
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            StyledRect {
                visible: Recorder.running
                implicitWidth: 8
                implicitHeight: 8
                radius: Tokens.rounding.full
                color: Recorder.paused ? Colours.palette.m3tertiary : Colours.palette.m3error
            }

            MaterialIcon {
                visible: !Recorder.running
                text: "screen_record"
                fontStyle: Tokens.font.icon.medium
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.fillWidth: true
                text: Recorder.running ? root.formatElapsed(Recorder.elapsed) : Tr.tr("Grabar")
                font: Recorder.running ? Tokens.font.mono.medium : Tokens.font.label.large
                color: Colours.palette.m3onSurface
                elide: Text.ElideRight
            }

            StyledRect {
                visible: !Recorder.running
                implicitWidth: modeChipText.implicitWidth + 24
                implicitHeight: 34
                radius: Tokens.rounding.full
                color: Colours.tPalette.m3surfaceContainerHigh

                StateLayer {
                    radius: parent.radius
                    onClicked: root.modeIndex = (root.modeIndex + 1) % root.modeDefs.length
                }

                StyledText {
                    id: modeChipText

                    anchors.centerIn: parent
                    text: root.modeDefs[root.modeIndex].label
                    font: Tokens.font.label.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            StyledRect {
                visible: !Recorder.running
                implicitWidth: 34
                implicitHeight: 34
                radius: Tokens.rounding.full
                color: root.historyOpen ? Colours.palette.m3primaryContainer : Colours.tPalette.m3surfaceContainerHigh

                StateLayer {
                    radius: parent.radius
                    onClicked: root.historyOpen = !root.historyOpen
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "list"
                    fontStyle: Tokens.font.icon.small
                    color: root.historyOpen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                }
            }

            StyledRect {
                visible: Recorder.running
                implicitWidth: 34
                implicitHeight: 34
                radius: Tokens.rounding.full
                color: Colours.tPalette.m3surfaceContainerHigh

                StateLayer {
                    radius: parent.radius
                    onClicked: Recorder.togglePause()
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: Recorder.paused ? "play_arrow" : "pause"
                    fontStyle: Tokens.font.icon.small
                    color: Colours.palette.m3onSurface
                }
            }

            StyledRect {
                implicitWidth: recCtaText.implicitWidth + 32
                implicitHeight: 34
                radius: Recorder.running ? Tokens.rounding.small : Tokens.rounding.full
                color: Recorder.running ? Colours.palette.m3error : Colours.palette.m3primary

                StateLayer {
                    radius: parent.radius
                    color: Recorder.running ? Colours.palette.m3onError : Colours.palette.m3onPrimary
                    onClicked: {
                        if (Recorder.running) {
                            Recorder.stop();
                        } else {
                            root.historyOpen = false;
                            Recorder.start(root.modeDefs[root.modeIndex].flags);
                        }
                    }
                }

                StyledText {
                    id: recCtaText

                    anchors.centerIn: parent
                    text: Recorder.running ? Tr.tr("Parar") : "REC"
                    font: Tokens.font.label.medium
                    color: Recorder.running ? Colours.palette.m3onError : Colours.palette.m3onPrimary
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root.historyOpen && !Recorder.running
            visible: active
            sourceComponent: RecordingList {
                props: root.props
                screenState: root.screenState
            }
        }
    }
}
