using Toybox.WatchUi;
using Toybox.Application;

module Menus {

    function buildMain() {
        var menu = new WatchUi.Menu2({:title => "Timers"});
        menu.addItem(new WatchUi.MenuItem("Quick timer", "single countdown", :quick, {}));

        var arr = Store.list();
        for (var i = 0; i < arr.size(); i += 1) {
            menu.addItem(new WatchUi.MenuItem(
                Model.clip(Store.nameOf(arr[i])),
                Model.summarize(arr[i]), i, {}));
        }
        return menu;
    }

    function buildActions(index) {
        var line = Store.at(index);
        var menu = new WatchUi.Menu2({:title => Model.clip(Store.nameOf(line))});
        menu.addItem(new WatchUi.MenuItem("Start", Model.summarize(line), :start, {}));
        menu.addItem(new WatchUi.MenuItem("Delete", null, :delete, {}));
        return menu;
    }

    // back to the countdown view underneath the menu stack
    function popToTimer(levels) {
        for (var i = 0; i < levels; i += 1) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        }
    }
}

class MainMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() { Menu2InputDelegate.initialize(); }

    function onSelect(item) {
        var id = item.getId();
        if (id == :quick) {
            WatchUi.pushView(new QuickTimerView(), new QuickTimerDelegate(), WatchUi.SLIDE_LEFT);
        } else {
            WatchUi.pushView(Menus.buildActions(id), new ActionMenuDelegate(id), WatchUi.SLIDE_LEFT);
        }
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class ActionMenuDelegate extends WatchUi.Menu2InputDelegate {

    var index;

    function initialize(i) {
        Menu2InputDelegate.initialize();
        index = i;
    }

    function onSelect(item) {
        if (item.getId() == :start) {
            Application.getApp().loadAndStart(index);
            Menus.popToTimer(2);
            return;
        }
        WatchUi.pushView(
            new WatchUi.Confirmation("Delete timer?"),
            new DeleteConfirmDelegate(index),
            WatchUi.SLIDE_UP);
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class DeleteConfirmDelegate extends WatchUi.ConfirmationDelegate {

    var index;

    function initialize(i) {
        ConfirmationDelegate.initialize();
        index = i;
    }

    function onResponse(value) {
        if (value != WatchUi.CONFIRM_YES) { return true; }

        Store.removeAt(index);
        // the deleted timer may have been the loaded one
        Application.getApp().loadTimer(Store.lastIndex());
        Menus.popToTimer(2);
        return true;
    }
}
