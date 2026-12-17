pragma ComponentBehavior: Bound

import "cards"
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.modules.bar.popouts as BarPopouts

Item {
    id: root

    required property var props
    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts
    required property matrix4x4 deformMatrix

    readonly property real nonAnimHeight: ((toggles.item as MorphToggles)?.nonAnimHeight ?? 0) + ((screens.item as ScreensCard)?.nonAnimHeight ?? 0) + ((atmoEnergy.item as AtmoEnergyRow)?.nonAnimHeight ?? 0) + ((recordDock.item as RecordDock)?.nonAnimHeight ?? 0) + layout.spacing * 3

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        anchors.fill: parent
        spacing: 14

        Loader {
            id: toggles

            Layout.fillWidth: true
            active: Config.utilities.cards.quickToggles
            visible: active

            sourceComponent: MorphToggles {
                objectName: "utilitiesQuickToggles"
                screenState: root.screenState
            }
        }

        Loader {
            id: screens

            Layout.fillWidth: true
            active: true
            visible: active

            sourceComponent: ScreensCard {
                objectName: "utilitiesScreens"
                props: root.props
            }
        }

        Loader {
            id: atmoEnergy

            Layout.fillWidth: true
            active: true
            visible: active

            sourceComponent: AtmoEnergyRow {
                objectName: "utilitiesAtmoEnergy"
            }
        }

        Loader {
            id: recordDock

            Layout.fillWidth: true
            active: Config.utilities.cards.recorder
            visible: active

            sourceComponent: RecordDock {
                objectName: "utilitiesScreenRecorder"
                props: root.props
                screenState: root.screenState
            }
        }
    }

    RecordingDeleteModal {
        props: root.props
        deformMatrix: root.deformMatrix
    }
}
