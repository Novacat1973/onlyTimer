# Interval — Connect IQ watch app for fenix 5

Interval timer with a session ring, a per-block ring, adaptive custom digits,
FIT recording, and phone-side configuration.

## Build

```
monkeyc -f monkey.jungle -d fenix5 -o Interval.prg -y developer_key.der
monkeydo Interval.prg fenix5
```

Requires SDK 3.x or later with the fenix 5 device bundle installed via the
Connect IQ SDK Manager. `minApiLevel` is 3.0.0 because of `Menu2`.

## Layout

Everything is scaled from a 240 px reference by `dc.getWidth()`, so fenix 5 and
5X share one build. A 5S port needs only the reference constants in
`TimerView.mc` re-derived for 218 px, plus a third font cut.

| Band | y (240 px) | Content |
|---|---|---|
| Clock | 42 | `HH:MM`, always 24h regardless of the device setting |
| Header | 66 | round counter plus the block name, one line, in the block colour |
| Digits | 120 | remaining time, custom font |
| Total | 174 | session remaining — doubles as the blinking `PAUSED` indicator |
| Heart rate | 198 | blinking heart plus bpm |

The bands are symmetric about the centre: clock and heart rate at ±78, header
and total at ±54.

Rings: session ring blue at r = 114, block ring in the block colour at r = 105,
both pen 7, leaving 2 px of black between them. Both deplete clockwise from
twelve o'clock. Usable radius is ~99.5 px, which is what sets the font sizes.

No track is drawn behind either arc — the spent portion is background, because
a grey remainder is hard to distinguish from the lit portion on a MIP panel in
poor light.

### Round counter

Prep blocks never show a counter, and they are excluded from the count for
standalone blocks, so an eight-round Tabata with a warm-up and a cool-down reads
`1/8` rather than `1/18`. A block inside a repeat group shows its round; a
standalone work or rest block shows its position among the other standalone
non-prep blocks, and nothing at all if it is the only one.

### Simple layout

A timer with one block (`Def.isSimple()`) drops the round counter, the session
total, and the inner ring — all three are redundant when there is nothing to
count. The name centres, and the single remaining ring takes the block colour.
The total band stays reserved so `PAUSED` and `DONE` still have somewhere to
appear. The on-watch quick timer creates `QUICK||W:TIMER:<secs>:4`, which is why
it comes up green with no heart rate.

The counter and the block name share one line on purpose. Five stacked bands
plus two rings do not fit inside a 240 px circle at legible sizes.

## Fonts

`tools/make_fonts.py` turns your `PenStation_100` BMFont into the two cuts the
app uses. Re-run it if you change the source font:

```
python3 tools/make_fonts.py /path/to/source resources/fonts
```

| Resource | Size | Glyphs | Widest string |
|---|---|---|---|
| `FontBig` | 64 px | `0-9` | `59` = 104 px |
| `FontMid` | 50 px | `0-9:` | `59:59` = 184 px |

Under a minute the view uses the 64 px cut for the two-digit seconds; past a
minute it drops to the 50 px cut so `MM:SS` clears the rings. Past an hour it
falls back to `FONT_NUMBER_MEDIUM`.

The big cut is 64 px rather than the source font's native 80 px because 80 px
digits leave only 1 px above and 4 px below against the header and total bands.
At 64 px those gaps are 9 px and 12 px, against 16 px and 19 px for `MM:SS`.
Change the scale in `make_fonts.py` if you want a different balance — 0.625
would make both cuts the same size and drop the adaptive mode entirely.

Both cuts get symmetric side bearings. The source font puts a 55 px glyph at
`xoffset=-1` inside a 65 px advance, which renders a lone digit 6 px left of
centre under `TEXT_JUSTIFY_CENTER`; `make_fonts.py` re-centres the ink in its
own advance, which fixes single-digit strings without changing multi-digit
widths.

The source font has no colon. `make_fonts.py` synthesises one by stacking two
mirrored copies of the `.` wedge, which preserves the hatched look. If you can
re-export from the original TrueType with `:` included, drop the new `.fnt` and
`.png` into `tools/` and re-run the script — it will use the real glyph.

Both resources declare `filter="0123456789:"` so the compiler strips everything
else out of the atlas, and `antialias="true"` to keep the grayscale coverage.
Keep the PNG background black; a transparent background disables smoothing.

## Config string

```
<name>|<flags>|<item>;<item>;...

flags   a = record FIT   h = show heart rate   o = alert even when muted
item    <block>  |  <n>*[<block>;<block>;...]
block   <type>:<name>:<seconds>:<colourIndex>
type    W work   R rest   P prep (warm-up / cool-down)
```

```
TABATA|ah|P:WARM UP:300:6;8*[W:WORK:20:3;R:REST:10:1];P:COOL:180:5
```

Repeat groups are explicit brackets, so prep blocks outside them run once no
matter how many rounds the group has. Colour index is 0–7 into the palette in
`Model.mc`. Names are upper-cased and clipped to 10 characters — about what fits
next to the counter at `FONT_SMALL`.

Separate several timers with `~` in one paste.

Open `tools/timer-builder.html` in any browser to build the string visually. It
is a single file with no dependencies, so it works offline or on GitHub Pages.
Editing a field only updates the model — press **Generate string** to rebuild
the preview and the output, or just hit Copy, which generates first if there are
pending edits.

The settings property behaves as an inbox: it is parsed, merged into the stored
list, then cleared. A timer whose name already exists is replaced rather than
duplicated, so timers created on the watch survive a phone sync.

## Buttons

| Button | Action |
|---|---|
| START/STOP | start / pause |
| BACK/LAP | first press resets, second press exits |
| UP long | timer list |
| DOWN / UP | next / previous block |

BACK is a two-press exit. From running, paused or done it winds the timer back
to the start; only from the start does it leave the app. If a recording is open
when the reset happens, a save/discard prompt appears first — that is the one
case where data would otherwise be destroyed with no way back. Being killed by
the system saves.

Selecting **Start** in the timer menu, or confirming the quick timer, begins
counting immediately. Both come from a button press that already meant "go". The FIT is written as a generic "Other" activity.

## Alerts

Three pitches, no swept tones:

| Event | Pitch |
|---|---|
| last 3 s of any block, one per second | mid |
| a **work** block starts | high |
| a **rest** or **prep** block starts | low |

So prep → work plays mid, mid, mid, **high** — a rise — and work → rest plays
mid, mid, mid, **low** — a fall. The opening block announces itself when START
is first pressed, and skipping with UP/DOWN announces the block you land on.
Blocks shorter than three seconds simply get fewer countdown beeps.

Pitch comes from the block **type**, not the name — the app cannot know that
"SPRINT" means work. Set `W`/`R`/`P` correctly in the config.

`Attention.ToneProfile` is a fēnix 6X Pro-generation API that fenix 5 reports
missing, so the three pitches degrade to `TONE_ALERT_LO` / `TONE_LOUD_BEEP` /
`TONE_ALERT_HI`. The ToneProfile path stays in the build so newer devices play
the real frequencies (1500 / 2600 / 4200 Hz) from the same source.

## Things to verify in the simulator first

1. **Memory.** Two antialiased bitmap font atlases on a device this old is the
   real risk. The view drops both references in `onHide()`, so they are not
   resident while a menu is open. If the peak still overflows, the first lever
   is regenerating `PenStation_80` without antialiasing, then dropping to a
   single 50 px cut and losing the adaptive mode.
2. **Launcher icon.** `resources/drawables/launcher_icon.png` is 40×40, matching the fenix 5 device bundle. If a different target
   resource compiler complains, regenerate at the size the fenix 5 device bundle
   expects.
3. **`Menu2`.** Requires API 3.0. fenix 5 shipped on 2.x and reached 3.x by
   firmware update; confirm the target part number in the device `compiler.json`.
4. **`System.getTimer()`** wraps after about 24.8 days of uptime. A session
   crossing that boundary will misbehave. Not worth fixing unless you plan very
   long sessions.

## Not implemented

Deliberately out of scope for this pass: count-up stopwatch, 3-2-1 lead-in
(model it as a `P` block instead), resuming an interrupted session on relaunch,
custom FIT fields for interval name and number, and localisation beyond English.
