//@ pragma Env QS_CRASHREPORT_URL=https://github.com/caelestia-dots/shell/issues/new?template=crash.yml
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QS_DROP_EXPENSIVE_FONTS=1
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DefaultEnv QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import "modules"
import "modules/drawers"
import "modules/background"
import "modules/background/solarsystem"
import "modules/areapicker"
import "modules/screenshots"
import "modules/portals"
import "modules/whitehole"
import "modules/rgbcontrol"
import "modules/rebootdialog"
import "modules/projectdialog"
import "modules/escaparate"
import "modules/assistant"
import "modules/holo"
import "modules/hookshot"
import "modules/elysium"
import "modules/lock"
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    id: root

    settings.watchFiles: false

    Binding {
        target: ShellState
        property: "shellRoot"
        value: root
    }

    GSFLoader {}
    ServiceLoader {}

    SolarSystemLayer {}
    Background {}
    Drawers {}
    AreaPicker {}
    ScreenshotsOverlay {}
    Portals {}
    WhiteHole {}
    RgbControl {}
    RebootDialog {}
    ProjectDialog {}
    TeleHotplugDialog {}
    EscaparateDialog {}
    Assistant {}
    HoloOverlay {}
    HookshotWarmup {}
    Elysium {}
    Lock {
        id: lock
    }

    ConfigToasts {}
    Shortcuts {}
    BatteryMonitor {}
    IdleMonitors {
        lock: lock
    }
}
