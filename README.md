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
| Clock | 36 | `HH:MM`, follows the device 12/24h setting |
| Header | 66 | `3/8` plus the block name, one line, in the block colour |
| Digits | 120 | remaining time, custom font |
| Total | 174 | session remaining — doubles as the blinking `PAUSED` indicator |
| Heart rate | 204 | blinking heart plus bpm |

The bands are symmetric about the centre: clock and heart rate at ±84, header
and total at ±54.

Rings: session ring blue at r = 114, block ring in the block colour at r = 105,
both pen 7, leaving 2 px of black between them. Both deplete clockwise from
twelve o'clock. Usable radius is ~99.5 px, which is what sets the font sizes.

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
| `FontBig` | 80 px | `0-9` | `59` = 130 px |
| `FontMid` | 50 px | `0-9:` | `59:59` = 184 px |

Under a minute the view uses the native 80 px cut for the two-digit seconds;
past a minute it drops to the 50 px cut so `MM:SS` clears the rings by 3 px.
Past an hour it falls back to `FONT_NUMBER_MEDIUM`.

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

The settings property behaves as an inbox: it is parsed, merged into the stored
list, then cleared. A timer whose name already exists is replaced rather than
duplicated, so timers created on the watch survive a phone sync.

## Buttons

| Button | Action |
|---|---|
| START/STOP | start / pause |
| BACK/LAP | reset while running, exit while paused |
| UP long | timer list |
| DOWN / UP | next / previous block |

A reset more than five seconds into a session asks for confirmation — BACK is
also the LAP button, and a misfire otherwise throws the session away. Exiting
with a recording in progress prompts save or discard; being killed by the system
saves. The FIT is written as a generic "Other" activity.

## Alerts

Three beeps and vibration pulses over the last three seconds, then a longer
alert at zero: descending when a work block ends, ascending when a rest block
ends. Blocks shorter than three seconds simply get fewer beeps.

Direction comes from the block **type**, not the name — the app cannot know that
"SPRINT" means work. Set `W`/`R` correctly in the config.

`Attention.ToneProfile` is a fēnix 6X Pro-generation API and fenix 5 will almost
certainly report it missing, in which case the swept tones degrade to
`TONE_ALERT_HI` / `TONE_ALERT_LO`. The ToneProfile path stays in the build so
newer devices get the real thing from the same source.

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
