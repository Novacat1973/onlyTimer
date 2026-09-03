using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Timer;
using Toybox.Lang;
using Toybox.Activity;
using Toybox.ActivityMonitor;
using Toybox.SensorHistory;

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

    // Both clocks sit outermost -- watch time at the top, session remaining at
    // the bottom -- with the sensor row between the digits and the total.
    const Y_CLOCK   = 42;
    const Y_HEADER  = 66;
    const Y_DIGITS  = 120;
    const Y_SENSORS = 174;
    // Fixed gap between the two sensor blocks rather than a fixed outer span.
    // The gap then never changes, so nothing shifts when bpm goes from two
    // digits to three -- only the outer edges move.
    const SENSOR_GAP = 26;
    const Y_TOTAL   = 198;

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
        if (!simple) { drawSensors(dc); }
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

    // No track is drawn behind the arc: on a MIP panel in poor light a grey
    // remainder is hard to tell apart from the lit portion, so the spent part
    // of each ring is simply background.
    function arc(dc, radius, pen, color, frac) {
        if (frac <= 0.002) { return; }
        dc.setPenWidth(pen);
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
        // Always 24h, regardless of the device setting.
        var now = System.getClockTime();
        dc.setColor(COLOR_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, px(Y_CLOCK), Graphics.FONT_XTINY,
            Lang.format("$1$:$2$", [now.hour.format("%02d"), now.min.format("%02d")]),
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
        var gap = (wc > 0 && wn > 0) ? px(7) : 0;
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

    // Heart rate and temperature on one row. The heart used to blink in time
    // with the pulse; bpm gives you a rate but no beat phase, so the blink
    // never lined up with anything real and it is gone.
    function drawSensors(dc) {
        var y = px(Y_SENSORS);
        var bpm = session.def.showHr ? currentHr() : null;
        var temp = session.def.showTemp ? currentTemp() : null;

        var heartW = px(15);
        var thermoW = px(11);
        var bpmLabel = (bpm == null) ? null : bpm.toString();

        var hrBlock = 0;
        if (bpmLabel != null) {
            hrBlock = heartW + px(5) + dc.getTextWidthInPixels(bpmLabel, Graphics.FONT_XTINY);
        }
        var tBlock = 0;
        if (temp != null) {
            tBlock = thermoW + px(4) + dc.getTextWidthInPixels(temp, Graphics.FONT_XTINY);
        }
        if (hrBlock == 0 && tBlock == 0) { return; }

        // Both on: heart to the left of centre, thermometer to the right, with
        // a fixed gap between them. Only one on: centred.
        var both = (hrBlock > 0 && tBlock > 0);
        var half = px(SENSOR_GAP) / 2;

        if (hrBlock > 0) {
            var hx = both ? (cx - half - hrBlock) : (cx - hrBlock / 2);
            drawHeart(dc, hx, y, heartW);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(hx + heartW + px(5), y, Graphics.FONT_XTINY, bpmLabel,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        if (tBlock > 0) {
            var tx = both ? (cx + half) : (cx - tBlock / 2);
            drawThermo(dc, tx, y, thermoW, px(17));
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(tx + thermoW + px(4), y, Graphics.FONT_XTINY, temp,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // White glass tube, blue fluid: a column up the tube plus a wider bulb at
    // the bottom. Proportions are integer ratios of w so the icon survives a
    // different display size; a bulb only slightly wider than the stem just
    // reads as a rounded bar, hence 4:5 rather than something subtler.
    function drawThermo(dc, x, y, w, h) {
        var r = (w * 4) / 11;           // bulb radius
        var stem = (w * 5) / 11;        // glass tube width
        var fluid = (w * 3) / 11;       // fluid column width
        if (stem < 3) { stem = 3; }
        if (fluid < 1) { fluid = 1; }
        if (r < 2) { r = 2; }

        var bulbY = y + h / 2 - r;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x + (w - stem) / 2, y - h / 2, stem, h - r, stem / 2);

        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x + w / 2, bulbY, r);
        var top = y - h / 4;
        dc.fillRectangle(x + (w - fluid) / 2, top, fluid, bulbY - top);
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

    // Celsius from the watch's own thermometer, converted per the device's
    // temperature units setting -- no app setting needed, DeviceSettings
    // already carries the user's choice.
    function currentTemp() {
        if (!(Toybox has :SensorHistory)) { return null; }
        if (!(SensorHistory has :getTemperatureHistory)) { return null; }

        var it = SensorHistory.getTemperatureHistory({:period => 1});
        if (it == null) { return null; }
        var sample = it.next();
        if (sample == null || sample.data == null) { return null; }

        var settings = System.getDeviceSettings();
        var statute = (settings has :temperatureUnits) &&
                      (settings.temperatureUnits == System.UNIT_STATUTE);

        var v = sample.data.toFloat();
        if (statute) { v = v * 9.0 / 5.0 + 32.0; }
        return v.toNumber().toString() + (statute ? "°F" : "°C");
    }
}
