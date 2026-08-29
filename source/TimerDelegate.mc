using Toybox.WatchUi;
using Toybox.Application;
using Toybox.System;
using Toybox.Lang;

// fenix 5 mapping:
//   START/STOP  -> onSelect()        start / pause
//   BACK/LAP    -> onBack()          first press resets, second press exits
//   UP long     -> onMenu()          timer list
//   DOWN / UP   -> next / previous block

class TimerDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function app() { return Application.getApp(); }

    function onSelect() {
        var s = app().session;
        s.toggle();
        Alerts.click();
        app().view.restartTimer();
        WatchUi.requestUpdate();
        return true;
    }

    // First press winds the timer back to the start, from running, paused or
    // done. Only once it is sitting at the start does a press leave the app.
    function onBack() {
        var s = app().session;

        if (s.isStarted()) {
            // The one thing worth interrupting for: a reset would otherwise
            // throw away a recording with no way to get it back.
            if (s.isRecording()) {
                WatchUi.pushView(
                    new WatchUi.Confirmation("Save activity?"),
                    new SaveConfirmDelegate(),
                    WatchUi.SLIDE_UP);
                return true;
            }
            Actions.doReset();
            return true;
        }

        Actions.exitApp();
        return true;
    }

    function onMenu() {
        WatchUi.pushView(Menus.buildMain(), new MainMenuDelegate(), WatchUi.SLIDE_UP);
        return true;
    }

    function onNextPage() {
        app().session.jump(1);
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() {
        app().session.jump(-1);
        WatchUi.requestUpdate();
        return true;
    }

}

module Actions {

    function doReset() {
        var a = Application.getApp();
        a.session.pause();
        a.session.reset();
        a.view.restartTimer();
        WatchUi.requestUpdate();
    }

    function exitApp() {
        var s = Application.getApp().session;
        // A reset always closes the recording first, so this is belt and
        // braces rather than the normal path.
        if (s.isRecording()) { s.finish(true); }
        System.exit();
    }
}

class SaveConfirmDelegate extends WatchUi.ConfirmationDelegate {
    function initialize() { ConfirmationDelegate.initialize(); }
    function onResponse(value) as Lang.Boolean {
        // Either way the recording is closed out, then the reset proceeds.
        Application.getApp().session.finish(value == WatchUi.CONFIRM_YES);
        Actions.doReset();
        return true;
    }
}
