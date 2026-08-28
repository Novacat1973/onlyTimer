using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Timer;
using Toybox.Lang;
using Toybox.Activity;
using Toybox.ActivityMonitor;

// All geometry is expressed against a 240 px reference and scaled by the actual
// dc width, so fenix 5 and 5X share one layout and a 5S port is a constant away.

class TimerView extends WatchUi.View {

    // Reference geometry (240 px). Both rings share a pen width and sit 2 px
    // apart, which frees ~4 px of radius over the old layout — that is what
    // lets every text band move inward.
    const R_OUTER_INSET = 6;    // ring centre-line inset from the bezel
    const PEN_OUTER     = 7;
    const R_INNER_INSET = 15;   // 2 px of black between the rings
    const PEN_INNER     = 7;

    // Symmetric about the centre: clock/HR at +-84, header/total at +-54.
    const Y_CLOCK   = 36;
    const Y_HEADER  = 66;
    const Y_DIGITS  = 120;
    const Y_TOTAL   = 174;
    const Y_HR      = 204;

    const COLOR_TRACK   = Graphics.COLOR_DK_GRAY;
    const COLOR_DIM     = Graphics.COLOR_LT_GRAY;
    const COLOR_SESSION = Graphics.COLOR_BLUE;

    var session as Session;
    var fontBig;
    var fontMid;
    var uiTimer;
    var w, h, cx, cy, scale;

    function initialize(s) {
        View.initialize();
        session = s;
    }

    function setSession(s) {
        session = s;
        WatchUi.requestUpdate();
    }

    function onLayout(dc) {
        w = dc.getWidth();
        h = dc.getHeight();
        cx = w / 2;
        cy = h / 2;
        scale = w / 240.0;
    }

    function onShow() {
        if (fontBig == null) { fontBig = WatchUi.loadResource(Rez.Fonts.FontBig); }
        if (fontMid == null) { fontMid = WatchUi.loadResource(Rez.Fonts.FontMid); }
        restartTimer();
    }

    function onHide() {
        stopTimer();
        // release the atlases; fenix 5 has no headroom to keep them while a
        // menu view is on top
        fontBig = null;
        fontMid = null;
    }

    function restartTimer() {
        stopTimer();
        uiTimer = new Timer.Timer();
        uiTimer.start(method(:onTick), session.isRunning() ? 200 : 1000, true);
    }

    function stopTimer() {
        if (uiTimer != null) {
            uiTimer.stop();
            uiTimer = null;
        }
    }

    function onTick() as Void {
        var wasRunning = session.isRunning();
        session.tick();
        if (wasRunning != session.isRunning()) { restartTimer(); }
        WatchUi.requestUpdate();
    }

    function px(v) { return (v * scale).toNumber(); }

    // -- drawing -------------------------------------------------------------

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var b = session.block();
        var accent = Graphics.COLOR_WHITE;
        if (b != null) { accent = Model.colorOf(b[Model.B_COLOR]); }

        // A one-block timer has no round counter and no session total distinct
        // from the block, so it drops to a single ring and a centred name.
        var simple = session.def.isSimple();

        drawRings(dc, accent, simple);
        drawClock(dc);
        drawHeader(dc, b, accent, simple);
        drawDigits(dc);
        drawTotal(dc, simple);
        if (session.def.showHr) { drawHeartRate(dc); }
    }

    function drawRings(dc, accent, simple) {
        var rOuter = cx - px(R_OUTER_INSET);
        if (simple) {
            // single ring, in the block colour
            arc(dc, rOuter, px(PEN_OUTER), accent, session.totalFraction());
            return;
        }
        var rInner = cx - px(R_INNER_INSET);
        arc(dc, rOuter, px(PEN_OUTER), COLOR_SESSION, session.totalFraction());
        arc(dc, rInner, px(PEN_INNER), accent, session.blockFraction());
    }

    function arc(dc, radius, pen, color, frac) {
        dc.setPenWidth(pen);
        dc.setColor(COLOR_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, radius);

        if (frac <= 0.002) { return; }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (frac >= 0.998) {
            dc.drawCircle(cx, cy, radius);
            return;
        }
        // 0 deg is 3 o'clock and angles grow counter-clockwise, so a clockwise
        // sweep from 12 o'clock ends at 90 - 360*fraction
        var end = 90.0 - 360.0 * frac;
        while (end < 0) { end += 360.0; }
        dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 90, end.toNumber());
    }

    function drawClock(dc) {
        var now = System.getClockTime();
        var hour = now.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(Y_CLOCK), Graphics.FONT_XTINY,
            Lang.format("$1$:$2$", [hour, now.min.format("%02d")]),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // counter and block name share one line — five stacked zones will not fit
    // inside the rings on a 240 px round screen
    function drawHeader(dc, b as Lang.Array or Null, accent, simple) {
        var y = px(Y_HEADER);
        var name = "";
        if (b != null) { name = b[Model.B_NAME]; }

        if (simple) {
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y, Graphics.FONT_SMALL, name,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var ctr = session.counterText();
        var wc = dc.getTextWidthInPixels(ctr, Graphics.FONT_XTINY);
        var wn = (name.length() == 0)
            ? 0 : dc.getTextWidthInPixels(name, Graphics.FONT_SMALL);
        var gap = (wn > 0) ? px(7) : 0;
        var x = cx - (wc + gap + wn) / 2;

        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Graphics.FONT_XTINY, ctr,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        if (wn > 0) {
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + wc + gap, y, Graphics.FONT_SMALL, name,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Under a minute the native 80 px face fits two digits with room to spare;
    // past that it has to drop to the 50 px cut or it will not clear the rings.
    function drawDigits(dc) {
        var ms = session.blockRemainingMs();
        var secs = (ms + 999) / 1000;

        var text;
        var font;
        if (secs < 60) {
            text = secs.toString();
            font = fontBig;
        } else if (secs < 3600) {
            text = Lang.format("$1$:$2$", [(secs / 60).format("%02d"), (secs % 60).format("%02d")]);
            font = fontMid;
        } else {
            text = Model.fmtClock(secs);
            font = Graphics.FONT_NUMBER_MEDIUM;   // beyond the custom cuts
        }
        if (font == null) { font = Graphics.FONT_NUMBER_HOT; }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(Y_DIGITS), font, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // The overall line doubles as the pause indicator — there is no spare band
    // for a dedicated one.
    function drawTotal(dc, simple) {
        var text;
        var color = COLOR_DIM;

        if (session.isDone()) {
            text = "DONE";
            color = Graphics.COLOR_GREEN;
        } else if (session.state == ST_PAUSED && blink(1000)) {
            text = "PAUSED";
            color = Graphics.COLOR_YELLOW;
        } else if (simple) {
            // no session total worth showing, but the band stays reserved so
            // pause and done still have somewhere to appear
            return;
        } else {
            text = Model.fmtClock((session.totalRemainingMs() + 999) / 1000);
        }

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(Y_TOTAL), Graphics.FONT_XTINY, text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawHeartRate(dc) {
        var bpm = currentHr();
        if (bpm == null) { return; }

        var y = px(Y_HR);
        var label = bpm.toString();
        var wt = dc.getTextWidthInPixels(label, Graphics.FONT_XTINY);
        var iconW = px(15);
        var gap = px(5);
        var x = cx - (iconW + gap + wt) / 2;

        // blink in time with the pulse, capped at 2 Hz so the redraw cost and
        // the flicker stay sane at high rates
        var half = 30000 / bpm;
        if (half < 250) { half = 250; }
        if (!session.isRunning() || blink(half)) {
            drawHeart(dc, x, y, iconW);
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + iconW + gap, y, Graphics.FONT_XTINY, label,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawHeart(dc, x, y, size) {
        var r = size / 4;
        var top = y - size / 4;
        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x + r, top, r);
        dc.fillCircle(x + size - r, top, r);
        dc.fillPolygon([[x, top], [x + size, top], [x + size / 2, y + size / 2]]);
    }

    function blink(halfPeriodMs) {
        return ((System.getTimer() / halfPeriodMs) % 2) == 0;
    }

    function currentHr() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        // works with no sensor session running, unlike Activity info
        if (ActivityMonitor has :getHeartRateHistory) {
            var it = ActivityMonitor.getHeartRateHistory(1, true);
            if (it != null) {
                var s = it.next();
                if (s != null && s.heartRate != null &&
                    s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                    return s.heartRate;
                }
            }
        }
        return null;
    }
}
