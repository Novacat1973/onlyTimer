using Toybox.WatchUi;
using Toybox.Application;
using Toybox.System;
using Toybox.Lang;

// fenix 5 mapping:
//   START/STOP  -> onSelect()        start / pause
//   BACK/LAP    -> onBack()          reset while running, exit while paused
//   UP long     -> onMenu()          timer list
//   DOWN / UP   -> next / previous block

class TimerDelegate extends WatchUi.BehaviorDelegate {

    const RESET_CONFIRM_MS = 5000;   // below this, a reset is obviously a misfire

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

    function onBack() {
        var s = app().session;

        if (s.isRunning()) {
            // Destructive and the button is shared with LAP, so anything past a
            // few seconds of real work asks first.
            if (s.elapsedMs() + s.priorSecs * 1000 > RESET_CONFIRM_MS) {
                WatchUi.pushView(
                    new WatchUi.Confirmation("Reset timer?"),
                    new ResetConfirmDelegate(),
                    WatchUi.SLIDE_UP);
            } else {
                Actions.doReset();
            }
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
        if (s.isRecording()) {
            WatchUi.pushView(
                new WatchUi.Confirmation("Save activity?"),
                new SaveConfirmDelegate(),
                WatchUi.SLIDE_UP);
            return;
        }
        System.exit();
    }
}

class ResetConfirmDelegate extends WatchUi.ConfirmationDelegate {
    function initialize() { ConfirmationDelegate.initialize(); }
    function onResponse(value) as Lang.Boolean {
        if (value == WatchUi.CONFIRM_YES) { Actions.doReset(); }
        return true;
    }
}

class SaveConfirmDelegate extends WatchUi.ConfirmationDelegate {
    function initialize() { ConfirmationDelegate.initialize(); }
    function onResponse(value) as Lang.Boolean {
        Application.getApp().session.finish(value == WatchUi.CONFIRM_YES);
        System.exit();   // never returns, so no trailing return here
    }
}
