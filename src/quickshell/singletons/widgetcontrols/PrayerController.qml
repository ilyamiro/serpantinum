pragma Singleton
import QtQuick
import Quickshell
import "../../"

HoverMenuController {
    id: controller

    function _resolveScreen(scr) {
        let resolved = null;
        try {
            if (typeof Compositor !== "undefined" && Compositor && typeof Compositor.resolveTargetScreen === "function") {
                resolved = Compositor.resolveTargetScreen(scr);
            }
        } catch (e) {}
        if (!resolved && scr && typeof scr === "object") resolved = scr;
        if (!resolved) {
            try {
                if (typeof Compositor !== "undefined" && Compositor && typeof Compositor.focusedScreen === "function") {
                    resolved = Compositor.focusedScreen();
                }
            } catch (e) {}
        }
        if (!resolved) {
            try {
                if (typeof Quickshell !== "undefined" && Quickshell.screens && Quickshell.screens.length > 0) {
                    resolved = Quickshell.screens[0];
                }
            } catch (e) {}
        }
        return resolved;
    }

    function _fallbackPlacement(scr) {
        let target = controller._resolveScreen(scr);
        let width = (target && Number(target.width) > 0) ? Number(target.width) : 1920;
        let height = (target && Number(target.height) > 0) ? Number(target.height) : 1080;
        let barPos = "top";
        let barHeight = 40;
        let origin = Qt.point(0, 0);
        let baseY = 0;
        let span = null;
        let barWin = null;
        try {
            if (typeof SurfaceRegistry !== "undefined" && SurfaceRegistry) {
                barPos = SurfaceRegistry.barPosition ? String(SurfaceRegistry.barPosition) : "top";
                let raw = SurfaceRegistry.barRawHeight !== undefined ? Number(SurfaceRegistry.barRawHeight) : 40;
                if (isFinite(raw) && raw > 0) barHeight = raw;
                if (typeof Scaler !== "undefined" && Scaler && typeof Scaler.s === "function") {
                    barHeight = Number(Scaler.s(barHeight));
                }
                let name = (target && target.name) ? String(target.name) : "";
                if (name !== "" && typeof SurfaceRegistry.windowOf === "function") {
                    barWin = SurfaceRegistry.windowOf("bars", name);
                }
                if (barWin) {
                    if (typeof SurfaceRegistry.windowOrigin === "function") {
                        let o = SurfaceRegistry.windowOrigin(barWin, target);
                        if (o && isFinite(Number(o.x)) && isFinite(Number(o.y))) origin = Qt.point(Number(o.x), Number(o.y));
                    }
                    if (typeof SurfaceRegistry.barSpanOn === "function") span = SurfaceRegistry.barSpanOn(name);
                    if (barWin.barHeight !== undefined && isFinite(Number(barWin.barHeight)) && Number(barWin.barHeight) > 0) {
                        barHeight = Number(barWin.barHeight);
                    }
                    if (barWin.baseOffsetY !== undefined && barWin.baseOffsetY !== null && isFinite(Number(barWin.baseOffsetY))) {
                        baseY = Number(barWin.baseOffsetY);
                    }
                }
            }
        } catch (e) {}
        if (!isFinite(barHeight) || barHeight <= 0) barHeight = 40;

        let isSide = barPos === "left" || barPos === "right";
        let isRight = barPos === "right";
        let isBottom = barPos === "bottom";
        let hasSpan = !!(span && span.valid);
        let axisCenter = isSide ? (height / 2) : (width / 2);
        if (hasSpan) {
            let start = isSide ? Number(span.minY) : Number(span.minX);
            let end = isSide ? Number(span.maxY) : Number(span.maxX);
            if (isFinite(start) && isFinite(end) && end > start) axisCenter = (start + end) / 2;
        }
        let posX = 0;
        let posY = 0;
        if (isSide) {
            let winW = (barWin && barWin.width !== undefined && isFinite(Number(barWin.width))) ? Number(barWin.width) : barHeight;
            if (isRight) {
                posX = origin.x + Math.max(0, winW - barHeight);
            } else {
                posX = origin.x + barHeight;
            }
            posY = axisCenter;
        } else {
            posX = axisCenter;
            if (isBottom) {
                posY = origin.y + baseY;
            } else {
                posY = origin.y + baseY + barHeight;
            }
        }
        return {
            "screen": target,
            "x": posX,
            "y": posY,
            "isRight": isRight,
            "isBottom": isBottom,
            "isSide": isSide
        };
    }

    function _closeExclusivePopovers() {
        try {
            if (typeof ShellRouter !== "undefined" && ShellRouter && typeof ShellRouter.closeGroup === "function") {
                ShellRouter.closeGroup("popover", "prayer");
            }
        } catch (e) {}
    }

    readonly property bool prayerEnabled: Prayer.prayerEnabled
    onPrayerEnabledChanged: if (!prayerEnabled) controller.hide()

    function itemEntered(scr, posX, posY, isRight, isBottom, isSide) {
        hoveredItems++;
        cancelHide();
        if (!Prayer.openOnHover || (controller.isVisible && controller.pinned)) return;
        controller._open(scr, posX, posY, isRight, isBottom, isSide);
    }

    // A click on the bar face pins a hover-opened popover; a second click closes it.
    function click(scr, posX, posY, isRight, isBottom, isSide) {
        if (controller.isVisible && controller.pinned) {
            controller.hide();
        } else {
            controller.show(scr, posX, posY, isRight, isBottom, isSide);
        }
    }

    function show(scr, posX, posY, isRight, isBottom, isSide) {
        if (!controller.prayerEnabled) return;
        controller._open(scr, posX, posY, isRight, isBottom, isSide);
        controller.pinned = true;
    }

    function _open(scr, posX, posY, isRight, isBottom, isSide) {
        if (!controller.prayerEnabled) return;
        controller._closeExclusivePopovers();
        let hasCoords = posX !== undefined && posX !== null && posY !== undefined && posY !== null
            && isFinite(Number(posX)) && isFinite(Number(posY));
        if (hasCoords) {
            let target = controller._resolveScreen(scr);
            place(target, Number(posX), Number(posY), Boolean(isRight), Boolean(isBottom), Boolean(isSide));
        } else {
            let fallback = controller._fallbackPlacement(scr);
            place(fallback.screen, fallback.x, fallback.y, fallback.isRight, fallback.isBottom, fallback.isSide);
        }
        controller.isVisible = true;
    }

    function hide() {
        resetHover();
        controller.pinned = false;
        controller.menuHovered = false;
        controller.isVisible = false;
    }

    function toggle(scr, posX, posY, isRight, isBottom, isSide) {
        if (controller.isVisible) {
            controller.hide();
        } else {
            controller.show(scr, posX, posY, isRight, isBottom, isSide);
        }
    }
}
