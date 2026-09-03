using Toybox.Graphics;
using Toybox.Lang;

// ---------------------------------------------------------------------------
// Timer definition language (one line per timer, '~' separates timers)
//
//   <name>|<flags>|<item>;<item>;...
//
//   flags : a = record FIT activity, h = show heart rate,
//           t = show temperature,
//           o = alert even when device tones/vibe are muted
//   item  : <block>                        a single block
//         | <n>*[<block>;<block>;...]      a repeat group, n rounds
//   block : <type>:<name>:<seconds>:<colorIndex>
//   type  : W work | R rest | P prep (warm-up / cool-down, never repeated)
//
// Example:
//   Tabata|ah|P:WARM UP:300:6;8*[W:WORK:20:3;R:REST:10:1];P:COOL:180:6
//
// Repeat groups are explicit, so prep blocks outside the brackets are left
// alone no matter how many rounds the group runs.
// ---------------------------------------------------------------------------

module Model {

    enum {
        TYPE_WORK = 0,
        TYPE_REST = 1,
        TYPE_PREP = 2
    }

    // Expanded block layout. Arrays instead of objects: fenix 5 is tight.
    enum {
        B_TYPE   = 0,
        B_NAME   = 1,
        B_SECS   = 2,
        B_COLOR  = 3,
        B_ROUND  = 4,   // 1-based round inside a repeat group, 0 if standalone
        B_ROUNDS = 5    // total rounds of that group, 0 if standalone
    }

    const NAME_MAX = 10;

    // Eight MIP-legible colours. Index is what the config string carries.
    const PALETTE as Lang.Array<Graphics.ColorType> = [
        Graphics.COLOR_WHITE,
        Graphics.COLOR_RED,
        Graphics.COLOR_ORANGE,
        Graphics.COLOR_YELLOW,
        Graphics.COLOR_GREEN,
        Graphics.COLOR_BLUE,
        Graphics.COLOR_PURPLE,
        Graphics.COLOR_PINK
    ];

    function colorOf(idx as Lang.Number or Null) as Graphics.ColorType {
        if (idx == null || idx < 0 || idx >= PALETTE.size()) {
            return Graphics.COLOR_WHITE;
        }
        return PALETTE[idx];
    }

    // -- small string helpers (no regex in Monkey C) -------------------------

    // Deliberately does not use Lang.String.find: it has no start-offset
    // overload, and scanning with substring comparison keeps every search in
    // this file on one code path. Separators here are single characters and the
    // config string is parsed once at load, so the cost is irrelevant.
    function indexOf(str as Lang.String, needle as Lang.String,
                     from as Lang.Number) as Lang.Number or Null {
        var n = needle.length();
        var last = str.length() - n;
        var i = (from < 0) ? 0 : from;
        for (; i <= last; i += 1) {
            var slice = str.substring(i, i + n);
            if (slice != null && slice.equals(needle)) { return i; }
        }
        return null;
    }

    function contains(str as Lang.String, needle as Lang.String) as Lang.Boolean {
        return indexOf(str, needle, 0) != null;
    }

    function split(str as Lang.String, sep as Lang.String) as Lang.Array<Lang.String> {
        var out = [];
        var start = 0;
        while (true) {
            var at = indexOf(str, sep, start);
            if (at == null) {
                out.add(str.substring(start, str.length()));
                break;
            }
            out.add(str.substring(start, at));
            start = at + sep.length();
        }
        return out;
    }

    function toInt(str as Lang.String or Null, fallback as Lang.Number) as Lang.Number {
        if (str == null) { return fallback; }
        var n = str.toNumber();
        return (n == null) ? fallback : n;
    }

    function clip(name as Lang.String or Null) as Lang.String {
        if (name == null) { return ""; }
        name = name.toUpper();
        if (name.length() > NAME_MAX) {
            name = name.substring(0, NAME_MAX);
        }
        return name;
    }

    // -- definition ----------------------------------------------------------

    class Def {
        var name;
        var record;     // record a FIT activity
        var showHr;
        var showTemp;
        var forceAlert; // alert even when the device is muted
        var blocks as Lang.Array<Lang.Array>;   // repeat groups already expanded
        var totalSecs;

        function initialize(line) {
            name = "TIMER";
            record = false;
            showHr = false;
            showTemp = false;
            forceAlert = false;
            blocks = [];
            totalSecs = 0;
            parse(line);
        }

        function parse(line) {
            if (line == null) { return; }
            var parts = split(line, "|");
            if (parts.size() < 3) { return; }

            name = clip(parts[0]);
            var flags = parts[1];
            record = contains(flags, "a");
            showHr = contains(flags, "h");
            showTemp = contains(flags, "t");
            forceAlert = contains(flags, "o");

            expand(parts[2]);
            for (var i = 0; i < blocks.size(); i += 1) {
                totalSecs += blocks[i][B_SECS];
            }
        }

        // Walks the item list, unrolling n*[ ... ] groups in place.
        function expand(body) {
            var i = 0;
            var len = body.length();
            while (i < len) {
                var open = indexOf(body, "[", i);
                var star = (open == null) ? null : indexOf(body, "*", i);

                if (open == null || star == null || star > open) {
                    addPlain(body.substring(i, len));
                    return;
                }
                // the round count is the digit run immediately before the '*'
                var d = star;
                while (d > i && body.substring(d - 1, d).toNumber() != null) {
                    d -= 1;
                }
                addPlain(body.substring(i, d));

                var close = indexOf(body, "]", open);
                if (close == null) { close = len; }

                var rounds = toInt(body.substring(d, star), 1);
                if (rounds < 1) { rounds = 1; }
                var group = split(body.substring(open + 1, close), ";");

                for (var r = 1; r <= rounds; r += 1) {
                    for (var g = 0; g < group.size(); g += 1) {
                        addBlock(group[g], r, rounds);
                    }
                }
                i = close + 1;
            }
        }

        function addPlain(chunk) {
            var items = split(chunk, ";");
            for (var k = 0; k < items.size(); k += 1) {
                addBlock(items[k], 0, 0);
            }
        }

        function addBlock(spec, round, rounds) {
            if (spec == null) { return; }
            // tolerate the separators left over from slicing
            while (spec.length() > 0 &&
                   (spec.substring(0, 1).equals(";") || spec.substring(0, 1).equals(" "))) {
                spec = spec.substring(1, spec.length());
            }
            if (spec.length() == 0) { return; }

            var f = split(spec, ":");
            if (f.size() < 3) { return; }

            var type = TYPE_WORK;
            var t = f[0].toUpper();
            if (t.equals("R")) { type = TYPE_REST; }
            else if (t.equals("P")) { type = TYPE_PREP; }

            var secs = toInt(f[2], 0);
            if (secs < 1) { return; }

            blocks.add([type, clip(f[1]), secs,
                        (f.size() > 3) ? toInt(f[3], 0) : 0,
                        round, rounds]);
        }

        function isEmpty() as Lang.Boolean { return blocks.size() == 0; }

        // One block means the counter reads 1/1 and the session total equals
        // the block total — both redundant, so the view drops them.
        function isSimple() as Lang.Boolean { return blocks.size() <= 1; }
    }

    // "300/8[20/10]/180" -- the shape of a timer at a glance. Read off the raw
    // config string rather than the expanded block list, because expansion is
    // exactly what discards the structure this needs. Also means the menu can
    // label a list of timers without building a Def for each one.
    function summarize(line as Lang.String) as Lang.String {
        var parts = split(line, "|");
        if (parts.size() < 3) { return ""; }

        var body = parts[2];
        var out = "";
        var i = 0;
        var len = body.length();

        while (i < len) {
            var open = indexOf(body, "[", i);
            var star = (open == null) ? null : indexOf(body, "*", i);

            if (open == null || star == null || star > open) {
                return addSecs(out, body.substring(i, len));
            }

            var d = star;
            while (d > i && body.substring(d - 1, d).toNumber() != null) {
                d -= 1;
            }
            out = addSecs(out, body.substring(i, d));

            var close = indexOf(body, "]", open);
            if (close == null) { close = len; }

            var inner = addSecs("", body.substring(open + 1, close));
            out = slash(out, toInt(body.substring(d, star), 1).toString() +
                             "[" + inner + "]");
            i = close + 1;
        }
        return out;
    }

    function slash(acc as Lang.String, part as Lang.String) as Lang.String {
        return (acc.length() == 0) ? part : acc + "/" + part;
    }

    function addSecs(acc as Lang.String, chunk as Lang.String) as Lang.String {
        var items = split(chunk, ";");
        for (var k = 0; k < items.size(); k += 1) {
            var f = split(items[k], ":");
            if (f.size() < 3) { continue; }
            var secs = toInt(f[2], 0);
            if (secs < 1) { continue; }
            acc = slash(acc, secs.toString());
        }
        return acc;
    }

    // mm:ss, or h:mm:ss past an hour
    function fmtClock(secs as Lang.Number) as Lang.String {
        if (secs < 0) { secs = 0; }
        var h = secs / 3600;
        var m = (secs % 3600) / 60;
        var s = secs % 60;
        if (h > 0) {
            return Lang.format("$1$:$2$:$3$",
                [h, m.format("%02d"), s.format("%02d")]);
        }
        return Lang.format("$1$:$2$", [m.format("%02d"), s.format("%02d")]);
    }

    function build(line) { return new Def(line); }
}
