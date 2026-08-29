using Toybox.Attention;
using Toybox.System;

// Three pitches. A block announces itself when it starts -- high for work, low
// for rest and prep -- and the last three seconds of every block beep at mid
// pitch. So prep -> work is mid, mid, mid, HIGH (a rise) and work -> rest is
// mid, mid, mid, LOW (a fall), without needing a swept tone.
//
// fenix 5 reports `Attention has :ToneProfile == false`, so the three pitches
// degrade to the fixed TONE_ALERT_LO / TONE_LOUD_BEEP / TONE_ALERT_HI
// constants. The ToneProfile path stays behind the `has` check so a newer
// device plays the real frequencies from the same build.

module Alerts {

    enum {
        PITCH_LOW  = 0,
        PITCH_MID  = 1,
        PITCH_HIGH = 2
    }

    const FREQ = [1500, 2600, 4200];   // Hz, only used where ToneProfile exists
    const TONE_MS = 220;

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

    function pitch(level) {
        if (!tonesAllowed()) { return; }

        if (Attention has :ToneProfile) {
            try {
                Attention.playTone({
                    :toneProfile => [new Attention.ToneProfile(FREQ[level], TONE_MS)],
                    :repeatCount => 1
                });
                return;
            } catch (e) { }
        }

        if (level == PITCH_HIGH)     { tone(Attention.TONE_ALERT_HI); }
        else if (level == PITCH_LOW) { tone(Attention.TONE_ALERT_LO); }
        else                         { tone(Attention.TONE_LOUD_BEEP); }
    }

    function vibe(profile) {
        if (!(Attention has :vibrate)) { return; }
        if (!vibeAllowed()) { return; }
        try { Attention.vibrate(profile); } catch (e) { }
    }

    // one mid beep + pulse per second over the last three seconds of a block
    function countdown() {
        pitch(PITCH_MID);
        vibe([new Attention.VibeProfile(50, 150)]);
    }

    // fired as a block begins; the pitch is what makes the transition read as
    // a rise or a fall
    function blockStart(type) {
        pitch(type == Model.TYPE_WORK ? PITCH_HIGH : PITCH_LOW);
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
