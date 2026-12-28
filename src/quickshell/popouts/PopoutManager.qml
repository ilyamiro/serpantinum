import QtQuick
import Quickshell
import "../reusables"
import "../"

Scope {
    id: root

    IdleLazyLoader {
        wanted: OsdController.isVisible
        Osd {}
    }
    IdleLazyLoader {
        wanted: TrayMenuController.isVisible
        TrayBase {}
    }
    IdleLazyLoader {
        wanted: PrivacyMenuController.isVisible
        PrivacyPopout {}
    }
    IdleLazyLoader {
        wanted: SideMusicController.isVisible
        SideMusicPopout {}
    }
    IdleLazyLoader {
        wanted: PrayerController.isVisible
        PrayerPopover {}
    }
    IdleLazyLoader {
        wanted: DesktopMenuController.isVisible
        DesktopMenu {}
    }
    IdleLazyLoader {
        wanted: DockAppMenuController.isVisible
        DockAppMenu {}
    }
}
