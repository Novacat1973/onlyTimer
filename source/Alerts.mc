using Toybox.Attention;
using Toybox.System;

// fenix 5 almost certainly reports `Attention has :ToneProfile == false`, so the
// ascending / descending end-of-block tones fall back to the fixed TONE_ALERT_HI
// and TONE_ALERT_LO constants. The ToneProfile path is kept behind the `has`
// check so a 6X Pro or newer gets the real swept tone from the same build.

module Alerts {

    var force = false;   // set per timer: alert even when the device is muted

    function tonesAllowed() {
        if (force) { return true; }
        var s = System.getDeviceSettings();
        return (s has :tonesOn) ? s.tonesOn : true;
    }

    function vibeAllowed() {
        if (force) { return true; }
        var s = System.getDeviceSettings();
        return (s has :vibrateOn) ? s.vibrateOn : true;
    }

    function tone(t) {
        if (!(Attention has :playTone)) { return; }
        if (!tonesAllowed()) { return; }
        try { Attention.playTone(t); } catch (e) { }
    }

    function sweep(rising) {
        if (!tonesAllowed()) { return; }
        if (Attention has :ToneProfile) {
            var p = rising
                ? [new Attention.ToneProfile(2000, 120),
                   new Attention.ToneProfile(3000, 120),
                   new Attention.ToneProfile(4500, 220)]
                : [new Attention.ToneProfile(4500, 120),
                   new Attention.ToneProfile(3000, 120),
                   new Attention.ToneProfile(2000, 220)];
            try {
                Attention.playTone({:toneProfile => p, :repeatCount => 1});
                return;
            } catch (e) { }
        }
        tone(rising ? Attention.TONE_ALERT_HI : Attention.TONE_ALERT_LO);
    }

    function vibe(profile) {
        if (!(Attention has :vibrate)) { return; }
        if (!vibeAllowed()) { return; }
        try { Attention.vibrate(profile); } catch (e) { }
    }

    // one beep + pulse per second over the last three seconds
    function countdown() {
        tone(Attention.TONE_LOUD_BEEP);
        vibe([new Attention.VibeProfile(50, 150)]);
    }

    // zero: a longer "ring", direction set by the block that just finished
    function blockEnd(wasRest) {
        sweep(wasRest);                 // rest ends -> ascending, work ends -> descending
        vibe([new Attention.VibeProfile(100, 350),
              new Attention.VibeProfile(0, 120),
              new Attention.VibeProfile(100, 350)]);
        backlight();
    }

    function sessionEnd() {
        tone(Attention.TONE_INTERVAL_ALERT);
        vibe([new Attention.VibeProfile(100, 500),
              new Attention.VibeProfile(0, 150),
              new Attention.VibeProfile(100, 500),
              new Attention.VibeProfile(0, 150),
              new Attention.VibeProfile(100, 800)]);
        backlight();
    }

    function click() {
        tone(Attention.TONE_KEY);
    }

    function backlight() {
        if (Attention has :backlight) {
            try { Attention.backlight(true); } catch (e) { }
        }
    }
}
