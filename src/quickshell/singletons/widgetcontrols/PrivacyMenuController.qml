pragma Singleton
import QtQuick
import "../../"

HoverMenuController {
    id: controller

    property string activeItemId: ""
    property real barSpanStart: 0
    property real barSpanEnd: 0

    function itemEntered(itemId, scr, posX, posY, isRight, isBottom, isSide, spanStart, spanEnd) {
        hoveredItems++;
        TrayMenuController.hide();
        controller.barSpanStart = spanStart;
        controller.barSpanEnd = spanEnd;
        place(scr, posX, posY, isRight, isBottom, isSide);
        controller.activeItemId = itemId;
        controller.isVisible = true;
    }

    function hide() {
        resetHover();
        controller.isVisible = false;
    }
}
