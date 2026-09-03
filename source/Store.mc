using Toybox.Application;
using Toybox.Lang;
using Toybox.Application.Storage;
using Toybox.Application.Properties;
using Toybox.System;

// Timers live in Storage as raw config strings — compact, and they survive a
// model change without a migration. The settings property is an *inbox*: it is
// merged into the list and then cleared, so anything created on the watch is
// never wiped by a phone sync.

module Store {

    const KEY_TIMERS = "t";
    const KEY_LAST   = "l";

    const DEFAULT_TIMERS as Lang.Array<Lang.String> = [
        "TABATA|aht|P:WARM UP:300:6;8*[W:WORK:20:3;R:REST:10:1];P:COOL:180:5",
        "EMOM 10|a|10*[W:WORK:60:4]"
    ];

    function list() as Lang.Array<Lang.String> {
        var v = Storage.getValue(KEY_TIMERS);
        if (v == null || !(v instanceof Lang.Array) || v.size() == 0) {
            return DEFAULT_TIMERS;
        }
        return v;
    }

    function put(arr) {
        Storage.setValue(KEY_TIMERS, arr);
    }

    function lastIndex() {
        var i = Storage.getValue(KEY_LAST);
        if (i == null) { return 0; }
        if (i < 0 || i >= list().size()) { return 0; }
        return i;
    }

    function setLastIndex(i) {
        Storage.setValue(KEY_LAST, i);
    }

    function at(i) {
        var arr = list();
        if (i < 0 || i >= arr.size()) { return null; }
        return arr[i];
    }

    function add(line) {
        var arr = list();
        var name = nameOf(line);
        // same name replaces, so re-sending a corrected config does not duplicate
        for (var i = 0; i < arr.size(); i += 1) {
            if (nameOf(arr[i]).equals(name)) {
                arr[i] = line;
                put(arr);
                return i;
            }
        }
        arr.add(line);
        put(arr);
        return arr.size() - 1;
    }

    function removeAt(i) {
        var arr = list();
        if (i < 0 || i >= arr.size()) { return; }
        var out = [];
        for (var k = 0; k < arr.size(); k += 1) {
            if (k != i) { out.add(arr[k]); }
        }
        if (out.size() == 0) { out = DEFAULT_TIMERS; }
        put(out);
        if (lastIndex() >= out.size()) { setLastIndex(0); }
    }

    function nameOf(line as Lang.String) as Lang.String {
        var bar = Model.indexOf(line, "|", 0);
        return (bar == null) ? line : line.substring(0, bar);
    }

    // Called from onSettingsChanged and once at startup.
    function importInbox() {
        var raw = null;
        try {
            raw = Properties.getValue("cfg");
        } catch (e) {
            return 0;
        }
        if (raw == null || raw.length() < 5) { return 0; }

        var added = 0;
        var lines = Model.split(raw, "~");
        for (var i = 0; i < lines.size(); i += 1) {
            var line = lines[i];
            if (line.length() < 5) { continue; }
            var def = Model.build(line);
            if (!def.isEmpty()) {
                add(line);
                added += 1;
            }
        }
        if (added > 0) {
            try {
                Properties.setValue("cfg", "");
            } catch (e) {
                // Not fatal: a re-import just replaces the same names again.
            }
        }
        return added;
    }
}
