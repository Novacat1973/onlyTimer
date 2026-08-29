using Toybox.Application;
using Toybox.WatchUi;

class IntervalTimerApp extends Application.AppBase {

    var session;
    var view;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        Store.importInbox();
    }

    function onStop(state) {
        if (session != null && session.isRecording()) {
            // Killed without going through the exit prompt: keep the data.
            session.finish(true);
        }
    }

    function getInitialView() {
        buildSession(Store.lastIndex());
        view = new TimerView(session);
        return [view, new TimerDelegate()];
    }

    // Phone pushed a new config string.
    function onSettingsChanged() {
        var added = Store.importInbox();
        if (added > 0) {
            WatchUi.requestUpdate();
        }
    }

    function buildSession(index) {
        var line = Store.at(index);
        if (line == null) { line = Store.DEFAULT_TIMERS[0]; }

        var def = Model.build(line);
        if (def.isEmpty()) {
            def = Model.build(Store.DEFAULT_TIMERS[0]);
        }
        session = new Session(def);
        Store.setLastIndex(index);
    }

    // Used by the quick timer and the menu Start item: in both places the
    // user already pressed a button that means "go".
    function loadAndStart(index) {
        loadTimer(index);
        session.start();
        if (view != null) { view.restartTimer(); }
    }

    function loadTimer(index) {
        if (session != null && session.isRecording()) {
            session.finish(true);
        }
        buildSession(index);
        if (view != null) {
            view.setSession(session);
            view.restartTimer();
        }
    }
}
