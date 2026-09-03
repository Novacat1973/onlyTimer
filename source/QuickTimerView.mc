using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Application;
using Toybox.Lang;

// UP / DOWN change the highlighted field, START moves on and finally starts,
// BACK steps back a field then cancels. No touch screen to fall back on.

module Quick {
    var mins = 5;
    var secs = 0;
    var field = 0;             // 0 = minutes, 1 = seconds

    function step(delta) {
        if (field == 0) {
            mins = (mins + delta + 100) % 100;
        } else {
            secs = (secs + delta * 5 + 60) % 60;
        }
    }

    function totalSeconds() { return mins * 60 + secs; }
}

class QuickTimerView extends WatchUi.View {

    // Hint sits 29 px below the digits, matching the 29 px above them.
    const Y_LABEL = 56;
    const Y_HINT  = 184;

    var font;
    var w, h, cx, cy, scale;

    function initialize() {
        View.initialize();
    }

    function onLayout(dc) {
        w = dc.getWidth();
        h = dc.getHeight();
        cx = w / 2;
        cy = h / 2;
        scale = w / 240.0;
    }

    function onShow() {
        if (font == null) { font = WatchUi.loadResource(Rez.Fonts.FontMid); }
    }

    function onHide() {
        font = null;
    }

    function px(v) { return (v * scale).toNumber(); }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(Y_LABEL), Graphics.FONT_XTINY, "QUICK TIMER",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var text = Lang.format("$1$:$2$", [Quick.mins.format("%02d"), Quick.secs.format("%02d")]);
        var f = (font == null) ? Graphics.FONT_NUMBER_HOT : font;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, f, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // underline the field UP/DOWN will change
        var tw = dc.getTextWidthInPixels(text, f);
        var half = tw / 2;
        var y = cy + px(32);
        var x1 = (Quick.field == 0) ? cx - half : cx + px(4);
        var x2 = (Quick.field == 0) ? cx - px(4) : cx + half;

        dc.setPenWidth(px(3));
        dc.setColor(Graphics.COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x1, y, x2, y);

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(Y_HINT), Graphics.FONT_XTINY,
            (Quick.field == 0) ? "START = SECONDS" : "START = GO",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

}

class QuickTimerDelegate extends WatchUi.BehaviorDelegate {

    function initialize() { BehaviorDelegate.initialize(); }

    function onPreviousPage() {
        Quick.step(1);
        WatchUi.requestUpdate();
        return true;
    }

    function onNextPage() {
        Quick.step(-1);
        WatchUi.requestUpdate();
        return true;
    }

    function onSelect() {
        if (Quick.field == 0) {
            Quick.field = 1;
            WatchUi.requestUpdate();
            return true;
        }
        var total = Quick.totalSeconds();
        if (total < 1) { return true; }

        // Stored under a reserved name so it replaces itself instead of piling
        // up, and so "load the last used timer" picks it up on next launch.
        var line = "QUICK||W:TIMER:" + total.toString() + ":4";
        var index = Store.add(line);
        Application.getApp().loadAndStart(index);

        Quick.field = 0;
        Menus.popToTimer(2);
        return true;
    }

    function onBack() {
        if (Quick.field == 1) {
            Quick.field = 0;
            WatchUi.requestUpdate();
            return true;
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
