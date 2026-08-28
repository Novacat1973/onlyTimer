using Toybox.System;
using Toybox.ActivityRecording;
using Toybox.Activity;
using Toybox.Lang;

// Timing is derived from System.getTimer() deltas rather than counted ticks, so
// a slow redraw or a missed timer callback cannot make the session drift.

// File-scope so views can compare against them without a class qualifier.
enum {
    ST_READY   = 0,
    ST_RUNNING = 1,
    ST_PAUSED  = 2,
    ST_DONE    = 3
}

class Session {

    var def as Model.Def;
    var state;
    var index;          // current block
    var blockElapsed;   // ms burned in the current block, frozen while paused
    var startMs;        // getTimer() at the moment the block last resumed
    var priorSecs;      // sum of all completed blocks

    var lastBeepSec;    // debounces the 3-2-1 countdown
    var fit;            // ActivityRecording.Session or null

    function initialize(definition) {
        def = definition;
        reset();
    }

    // -- queries -------------------------------------------------------------

    function block() as Lang.Array or Null {
        if (index < 0 || index >= def.blocks.size()) { return null; }
        return def.blocks[index];
    }

    function blockSecs() {
        var b = block();
        return (b == null) ? 0 : b[Model.B_SECS];
    }

    function elapsedMs() {
        if (state == ST_RUNNING) {
            return blockElapsed + (System.getTimer() - startMs);
        }
        return blockElapsed;
    }

    function blockRemainingMs() {
        var r = blockSecs() * 1000 - elapsedMs();
        return (r < 0) ? 0 : r;
    }

    function totalRemainingMs() {
        var r = (def.totalSecs - priorSecs) * 1000 - elapsedMs();
        return (r < 0) ? 0 : r;
    }

    // 0.0 .. 1.0 remaining, for the two progress rings
    function blockFraction() {
        var t = blockSecs() * 1000;
        return (t <= 0) ? 0.0 : blockRemainingMs().toFloat() / t;
    }

    function totalFraction() {
        var t = def.totalSecs * 1000;
        return (t <= 0) ? 0.0 : totalRemainingMs().toFloat() / t;
    }

    // "3/8" inside a repeat group, otherwise block position in the whole timer
    function counterText() {
        var b = block();
        if (b == null) { return ""; }
        if (b[Model.B_ROUNDS] > 0) {
            return b[Model.B_ROUND].toString() + "/" + b[Model.B_ROUNDS].toString();
        }
        return (index + 1).toString() + "/" + def.blocks.size().toString();
    }

    function isRunning()  { return state == ST_RUNNING; }
    function isDone()     { return state == ST_DONE; }
    function isStarted()  { return state != ST_READY; }

    // -- transitions ---------------------------------------------------------

    function reset() {
        state = ST_READY;
        index = 0;
        blockElapsed = 0;
        priorSecs = 0;
        startMs = 0;
        lastBeepSec = -1;
        Alerts.force = def.forceAlert;
    }

    function start() {
        if (def.isEmpty() || state == ST_DONE) { return; }
        if (state == ST_READY && def.record) { fitStart(); }
        else if (fit != null) { fitResume(); }
        startMs = System.getTimer();
        state = ST_RUNNING;
    }

    function pause() {
        if (state != ST_RUNNING) { return; }
        blockElapsed = elapsedMs();
        state = ST_PAUSED;
        fitPause();
    }

    function toggle() {
        if (state == ST_RUNNING) { pause(); } else { start(); }
    }

    function jump(delta) {
        var next = index + delta;
        if (next < 0 || next >= def.blocks.size()) { return; }
        // recompute the completed total rather than accumulating it
        priorSecs = 0;
        for (var i = 0; i < next; i += 1) {
            priorSecs += def.blocks[i][Model.B_SECS];
        }
        index = next;
        blockElapsed = 0;
        startMs = System.getTimer();
        lastBeepSec = -1;
        fitLap();
    }

    // Called from the view timer. Returns true when something changed enough
    // that the screen must be redrawn.
    function tick() {
        if (state != ST_RUNNING) { return false; }

        var remain = blockRemainingMs();
        var secsLeft = (remain + 999) / 1000;

        if (secsLeft <= 3 && secsLeft >= 1 && secsLeft != lastBeepSec) {
            lastBeepSec = secsLeft;
            Alerts.countdown();
        }

        if (remain <= 0) {
            advance();
        }
        return true;
    }

    function advance() {
        var finished = block();
        var wasRest = (finished != null) && (finished[Model.B_TYPE] == Model.TYPE_REST);

        priorSecs += blockSecs();
        index += 1;
        blockElapsed = 0;
        startMs = System.getTimer();
        lastBeepSec = -1;

        if (index >= def.blocks.size()) {
            index = def.blocks.size() - 1;
            blockElapsed = blockSecs() * 1000;
            state = ST_DONE;
            Alerts.sessionEnd();
            fitStop();
            return;
        }
        Alerts.blockEnd(wasRest);
        fitLap();
    }

    // -- FIT recording -------------------------------------------------------

    function fitStart() {
        if (!(Toybox has :ActivityRecording)) { return; }
        // The sport constants moved from ActivityRecording to Activity in a
        // later API level. fenix 5 only carries the old ones, so Activity.*
        // compiles but throws Symbol Not Found at runtime. Probe at runtime and
        // fall back; the deprecation warning on the middle branch is deliberate.
        var opts;
        if (Activity has :SPORT_GENERIC) {
            opts = {
                :name     => def.name,
                :sport    => Activity.SPORT_GENERIC,
                :subSport => Activity.SUB_SPORT_GENERIC
            };
        } else if (ActivityRecording has :SPORT_GENERIC) {
            opts = {
                :name     => def.name,
                :sport    => ActivityRecording.SPORT_GENERIC,
                :subSport => ActivityRecording.SUB_SPORT_GENERIC
            };
        } else {
            opts = {:name => def.name};   // createSession defaults to generic
        }

        try {
            fit = ActivityRecording.createSession(opts);
            fit.start();
        } catch (e) {
            fit = null;
        }
    }

    function fitResume() {
        if (fit != null && !fit.isRecording()) {
            try { fit.start(); } catch (e) { }
        }
    }

    function fitPause() {
        if (fit != null && fit.isRecording()) {
            try { fit.stop(); } catch (e) { }
        }
    }

    function fitLap() {
        if (fit != null && fit.isRecording() && fit has :addLap) {
            try { fit.addLap(); } catch (e) { }
        }
    }

    function fitStop() {
        if (fit != null && fit.isRecording()) {
            try { fit.stop(); } catch (e) { }
        }
    }

    function isRecording() {
        return fit != null;
    }

    function finish(save) {
        if (fit == null) { return; }
        try {
            fitStop();
            if (save) { fit.save(); } else { fit.discard(); }
        } catch (e) { }
        fit = null;
    }
}
