# koi-color (VX-1035, unit S9) — handoff to a successor

Written 2026-11-22 by the first implementer (Fable), stopped by the coordinator's word before the usage
limit ended. Branch `vx-1035/koi-color`, worktree `~/dev/ambient-wt/v2/koi-color`. This note was written
at the coordinator's instruction; it is the one file outside the scene's folder and test file.

**The state in one paragraph.** `swift build -c release` is GREEN, without warnings, on the tip. The
test file was rewritten for the new pond and has NEVER BEEN COMPILED OR RUN — `swift test` is unknown,
and several thresholds in it are guesses. Everything in the first commit (`11a1549`) was looked at in
frames and is good. Everything added after it — all the animals, the night, the lantern's glow, the
tree's shade, two visual fixes — compiles and has not been seen in a single frame. The bench is OVER the
bar and the performance pass has not begun.

## 1. The brief I was given, verbatim

```
You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.

WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/koi-color`, branch `vx-1035/koi-color`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter KoiColorTests`.

THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Commit and push after every piece — one addition at a time, each a working commit. Keep a STATUS block comment at the top of `KoiColorPond.swift` — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.

READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar — "Full, never empty" is written for this scene; §6 row S9 is your unit; §7 your rules); `notes/plan.md` §3.1 (the scene contract) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then every file in `Sources/AmbientKit/Scenes/KoiColor/` and `Tests/AmbientKitTests/KoiColorTests.swift`, and the shared koi simulation in `Sources/AmbientKit/Scenes/Koi/` (FROZEN: those files must not change by a byte — the black-and-white `koi` scene renders from them and is pinned byte-identical by `KoiUnchangedTests`).

YOUR UNIT — S9, the colour koi pond (`koi-color`, colour pixel art, seen from straight overhead). The owner: "the koi pond in color i think could look nicer - it looks a bit empty at times and i feel like it could be a richer and cuter scene, you can interpret that, i like the concept but i feel like it looks a bit bland." Render it first (`AmbientRender --frames dir/ --scene koi-color --seed 7 --skip 120 --seconds 12 --every 72 --scale 1 --pointer wander`, several seeds) and look: teal water under a web of pale caustic lines, five or so koi, four or five small pads, and large stretches of nothing. Make it rich and charming, keeping the concept, the overhead view and the koi's living motion:
- A pond with an EDGE: mossy rounded stones and a bank along two or three sides (never a straight frame), reeds and irises leaning over the water casting shadows, a stepping-stone or a small wooden jetty corner, a stone lantern's shadow; shallow sandy-green water near the bank with pebbles showing, deepening to rich teal in the middle.
- Much more on the water: clusters of lily pads of many sizes (some overlapping, some with a notch, a few turned-up red-edged young ones), lotus and water lilies in pink, white and yellow that open in the day and close toward night, floating petals and a fallen maple leaf drifting, duckweed specks collecting in the lee of the pads, bubbles rising.
- Cute life: koi with round faces, whiskers and big eyes that blink up at the pointer, tails that fan; a school of tiny baby koi that darts and regroups; a frog that sits on a pad, blinks, puffs its throat, and hops pad to pad (the pad dips and rings spread) or plops in; a turtle that swims lazily and climbs out to bask on a stone, pulling in its head when the pointer comes near; a mother duck with a line of ducklings paddling across once in a while with a V wake, the last duckling hurrying to catch up; dragonflies; water striders; a snail on a pad; a butterfly.
- Light: softer, fewer caustic lines so they do not net the whole frame; the koi's shadows on the pond floor; dappled leaf shade that sways; the day passing to a warm dusk with fireflies and a lantern's glow on the water, and a moonlit night (follow `AmbientEnvironment.shared.now`); light rain now and then, each drop a ring.
- The pointer: koi gather under a resting pointer hoping to be fed, mouths opening at the surface; a click drops food pellets they rush to and gulp (and ripples, as now). Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, then one more still visibly answers; every list bounded — today `pond.ripples` is trimmed with `removeFirst` past 60, which makes rings vanish mid-life: old rings must fade out instead.
- Performance (ticket VX-1002 rides here): this was the one scene over the bar, about 0.85–1.2 ms a frame. Measure (`AmbientRender --bench --scene koi-color --seconds 60`), profile, cache the static layers (bank, floor, pads' sprites), and land at or under about 0.8 ms a frame at 576×373 even with everything added; no per-frame allocation. The burn-in pin must stay green.
- Pixel art means it (plan §5): deliberate palette, dark outlines, two or three shades per thing, readable from across a room.

RULES: touch ONLY `Sources/AmbientKit/Scenes/KoiColor/` and `Tests/AmbientKitTests/KoiColorTests.swift` (the scene's `name` stays `koi-color`). The engine's `SceneGroup` is not on main yet: do not declare `group`. Headless only: `swift build`, `swift test`, `AmbientRender`; never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render frames, open the PNGs with the Read tool, again and again, old beside new, day and dusk and night; twelve frames a minute apart, none of them empty, each of them charming.

FINISH: `swift build -c release` without warnings, `swift test -c release` green (including `KoiUnchangedTests`), pushed, and a report of at most 15 lines: branch and tip; what is in the pond now; the pointer and click answers; bench ms/frame before and after; the burn-in number; the click-storm pin's name; what you could not do or doubt.
```

## 2. The design as it stands

**The spine.** `KoiColorPond` owns the frozen shared `KoiPond` (`Scenes/Koi/`, untouched — `git diff
origin/main -- Sources/AmbientKit/Scenes/Koi` is empty) and steps it every `update`. The koi, the pond's
own 4–7 drifting pads, its leaves and its ripple list are the shared simulation's; this folder paints
them and adds everything else. Everything is painted as palette slots ("inks") into one byte canvas
(`frame`, an `IndexCanvas`) and turned into colours by a 256-entry lookup at the end of `draw`, so no
pixel is ever off-palette and a change of light is a change of palette.

**Composition** (fixed layout, shaped by the seed's noise; `PondBank.init`): a mossy bank along the whole
TOP (6–14% of the height) and the RIGHT side (4–10% of the width, tapering away below about 58% of the
height), and a rounded LOBE of land in the bottom-left corner (radii about 0.2 W × 0.27 H). The LEFT side
and the BOTTOM (right of the lobe) are open water running off the picture. Rounded stones along the whole
waterline (a fifth left out so moss meets the water), a wooden jetty out from the right bank at about
55% of the height, a six-sided stone lantern on the top bank at 62–78% of the width with a long baked
shadow, three flat stones in the water off the lobe at about (0.36 W, 0.83 H) — the first is the
turtle's — and up to 13 clumps of reeds, irises and cattails spaced along the waterline. A tree's shade
lies over the upper left.

**Files** (all in `Sources/AmbientKit/Scenes/KoiColor/`):

| File | What |
|---|---|
| `KoiColorPond.swift` | The scene: STATUS block, the hand (pointer, click, the dragonfly), `update` and `draw`'s order, feeding (`dropFood`, `updateFeeding`), `keepOffTheBank`, `fadeOldRings`, the clock (`hourOverride`, `readClock`, `light(hour:)`), weather, `refreshPalette`. |
| `PondBank.swift` | NEW. The still geography, made once: `land` (inks; 0 = water), `shore` (pixels to the nearest land, a chamfer distance field), `runs` (the land's row runs, for putting the bank back over anything that strayed under it), `clumps`, `islands`, `lantern`, `jettyEnd`; `distance(_:)` and `away(_:)` are what koi, pads and animals steer by. |
| `PondPaint.swift` | `ColorWater`: the floor with the bank, its shadow and the lantern's baked in (sand → deeper sand → five teal bands by distance from the bank), `gain` (how much light web each pixel takes; 0 on land and in shadow), the light web in pools, `bakeShadow` (the tethered pads'). `ColorPadSprite` gained `Style` (floating / tethered / young) and `Tone` (pink / white / yellow) and an `open` 0…1 bloom. |
| `PondFlora.swift` | NEW. `PondFlora`: up to 7 clusters of tethered pads (`TetheredPad`, 5–8 each, radius 3.4–14.5 units), the bloom cycle (`breath`), duckweed `specks`, `seats` (pads a frog can sit on). `IndexCanvas.clump` paints reeds and their shadows; `shadeLine`. |
| `PondCritters.swift` | NEW, UNSEEN. `PondWildlife` (state) and an extension of the scene: frog, turtle, duck family, baby koi (`fry`), striders, butterfly, bubbles, floaters (petals, yellow leaves, one maple leaf), fireflies, the lantern's glow, the tree's shade; `startle(at:reach:)`, `openWater(clear:)`, `ring(at:…)`; four paint layers `paintUnderwater`, `paintOnTheWater`, `paintOnTheBank(night:)`, `paintInTheAir(night:)`. |
| `PondSprites.swift` | NEW, UNSEEN. `PondStamp` (a sprite as rows of letters, facing up, no outline), `PondSprites` (frog sit / puff / leap, turtle, shell, duck, duckling, butterfly open / shut, maple leaf), `PondStampPainter` (turns a stamp to any heading, then derives its one-pixel dark outline, optional ink remap and shadow). |
| `KoiPaint.swift` | The koi: rounder head (`width` table × up to 1.3 before s = 0.17), wider tail (`0.03 + 0.14·tf^0.6`), `paint(_:into:blink:mouth:)` — 2×2 eyes with a glint, a pink cheek pixel, whiskers, an open mouth. `castShadow` uses `Ink.floorShadow`. |
| `PondInk.swift` | 55 inks (was 40): added stone ×3, moss ×2, sand, sandDeep, pebble, wood ×2, iris ×2, and three that never dim (`glow`, `glowDim`, `lampWater`; `Ink.selfLit`). `Ink.floorShadow`. Palettes `day`, `dusk`, `night` (dusk and night derived from day by tinting). |
| `Dragonfly.swift` | Unchanged. |

**Key constants.** `ringCap = 70` (past it the oldest rings lose strength with τ = 0.18 s and then end);
`pelletCap = 18`; `bubbleCap = 14`; `pelletBase = 2_000_000`, `petalBase = 1_000_000`, `lureID = -1`
(ids of the things that ride in `pond.leaves`). Light by hour (`light(hour:)`): night eases in
19:24–21:00 and out 5:00–6:30; dusk warmth 16:48–18:36 up, 19:36–20:54 down, a smaller bump at dawn.
Blooms: period 380–640 s, open when `sin` of the cycle is over about 0.2 (well under half the time —
this is what keeps bright petals under the burn-in bar), multiplied by daylight. Showers every
700–1700 s (first at 420–1100 s), 60–130 s long. Ducks every 150–330 s (first at 45–120 s). Frog hops
every 8–24 s. Turtle swims 50–120 s, basks 70–150 s.

**Burn-in reasoning (not yet measured).** Everything that stands still is an ink under 0.5 luminance:
the bank's stones (lightest `0x748272`, 0.49), moss, sand (`0x558868`, 0.48), wood, the tethered pads
(painted a shade down: padMid/padVein), irises, the basking turtle. Bright things move or come and go:
koi, drifting pads, blooms (the cycle), ducklings, the frog, fireflies. The lantern's flame alternates
`glow` with `lampWater` on noise so it is bright under 60% of the time.

**`draw`'s order.** floor + web copied in → shared pads' shadows → koi shadows → koi → `paintUnderwater`
→ ripples → glints → leaves, petals, pellets → `flora.paint` (duckweed, tethered pads) → shared pads →
`paintOnTheWater` → splash and drops → the bank's runs copied back → reed shadows, reeds →
`paintOnTheBank` → falling leaves → `paintInTheAir` → dragonfly → lookup.

## 3. Against the brief, item by item

**Built AND looked at** (frames opened and judged good — commit `11a1549`; noon seed 7 with the scripted
pointer, dusk 19:20 seed 3):
- The edge: bank on two sides and a corner, rounded outlined stones, the jetty, sandy shallows with
  pebbles deepening in bands to dark teal, reeds / irises / cattails leaning out with shadows. Reads as
  a garden pond at a glance; the old frame beside it is plainly emptier.
- Pad clusters of many sizes, overlapping, notched; pink lotus open; duckweed.
- The light web in pools (it no longer nets the frame); amber at dusk — pretty.
- Koi: rounder heads, whiskers (visible on the pale koi), fan tails. Eyes and cheeks are small at this
  size; not judged closely.
- The dusk palette.

**Built, compiles, NEVER SEEN in a frame:**
- All of `PondCritters.swift` and `PondSprites.swift`: frog (sit, blink, throat puff, hop with the pad
  dipping 1 px and rings, plop and swim), turtle (swim, climb, bask, head in near the pointer), duck and
  4–6 ducklings (arc from the left edge to the bottom or back, wake rings, the last dawdles then
  hurries), 16 baby koi (school, scatter on `startle`, regroup), 3 striders, butterfly, bubbles, 9
  floaters (6 petals, 2 yellow leaves, 1 maple leaf), 14 fireflies at dusk and night, the lantern's
  flame and its glow on the water, the tree's dappled shade. The sprites are drawn blind: expect some to
  need redrawing, and check each faces the way it travels.
- The night palette (derived, never rendered).
- Two fixes to things that looked wrong in the first frames: the moss ground read as a coarse
  CHECKERBOARD of big squares (now `TileNoise` tufts in `PondBank.init`); the young pads read as bright
  RED RINGS (now a red-brown rim, lit side only).
- Food on a click, the koi's rush and gulp, mouths, blinks: logic built in `11a1549`, not seen happening
  (the looked-at frames had no pellet in them).
- Rain (unchanged logic, thinner), blooms shutting at night.

**Half-built:** none in the tree — but the test file is unverified in its entirety (§5).

**Not started:**
- The performance pass (VX-1002). See §4.
- A snail on a pad; a second dragonfly ("dragonflies"); a true stepping-stone path (there are three flat
  stones; one is the turtle's).
- "Eyes that blink up at the pointer" is only a faster blink within 70 units of the pointer — no gaze.
- The pad "dips" is a one-pixel shift; no sprite change.
- Looking at twelve frames a minute apart, at several seeds, at 480×310 and 600×400, and at night.
- The red-on-old proof for the click-storm pin (argued in its comment, not run against old code).

## 4. Known problems

1. **Bench is over the bar.** Before this unit: 0.888 ms/frame. After `11a1549` (before the animals):
   2.316 ms/frame — but both were taken with about eighteen agents building (load average 18–33), so
   neither is trustworthy; re-measure on a quiet machine, old and new in the same minute. A `sample`
   of the bench after `11a1549` (on-CPU samples): `KoiPainter.segment` 41%, `KoiColorPond.draw` (the
   stamps, shadows and the lookup, inlined) 15%, `ColorWater.withWeb` 14%, `KoiPainter.paint` 5%, `pow`
   4%, `ColorPadSprite.stamp` 3%. So the koi are the frame. Ideas, cheapest first: in `segment`, take
   `Self.width` through a local unsafe pointer and lerp the half-width along each link instead of the
   table lookup per pixel; hoist `gain` (a class array read in `pixelRows`' inner loop) and `Ink.shaded`
   (read per pixel in `IndexCanvas.shade`) to local pointers; the wider tail and rounder head I added
   cost pixels — narrow them if they do not earn it; repaint a deep (tier 2) or pausing koi every other
   frame. The animals add little by design, unmeasured.
2. **`PondBank.init` is not cheap** (three full-frame distance passes and a noise field). Fine once per
   scene; it may make the DEBUG test run slower (VX-1003 is someone else's unit, but say so).
3. **The lantern is small** and hard to read as a lantern in the day frames.
4. A koi that starts on the corner lobe is hidden under the bank until `keepOffTheBank` eases it out
   (a second or two at the start).
5. Leaves, petals and pellets that land on the bank are simply covered by it.
6. `aRestingPointerDrawsKoiIn` (three seeds, strict counts) predates the bank; the new steering may have
   moved its numbers. Unknown.

## 5. Tests — status

`Tests/AmbientKitTests/KoiColorTests.swift` is rewritten and has NOT been compiled (`swift build` does
not build tests). Expect compile errors first, then wrong thresholds. Pins in it:

| Pin | Status |
|---|---|
| `itIsRegisteredAsAColourScene`, `theSameSeedAndHandPaintTheSameFrames`, `throughTheDirectorItIsShownAsPainted`, `everyPixelIsAnInkOfThePalette`, `itHoldsTogetherAtEverySize`, `aMovingPointerIsTheDragonfly`, `aRestingPointerDrawsKoiIn`, `leftAloneTheDayTurns` | kept from before, now built through `Self.pond(…, hour:)` so the hour is pinned; some extended; unrun |
| `nothingBrightStaysStill(arm:)` — noon, noon with the hand, dusk 19.1, night 23.5 | the burn-in bar; unrun, NO NUMBER YET |
| `aClickStormLeavesItWorking` | the click-storm pin (400 clicks in 20 s, caps named in its comment, twins, one more click answers and is eaten); unrun; red-on-old unproven |
| `aClickDropsFoodTheKoiRushToAndEat` | replaces the old dart-and-dive pin (a click is food now, by the brief); unrun |
| `theFrogKeepsToThePads`, `theDucksCrossInALine`, `theTurtleBasksAndHides`, `theBabyKoiScatterAndRegroup`, `theBloomsOpenByDayAndShutAtNight`, `itIsFullNeverEmpty` | new; every threshold is a guess |

Guesses most likely to be wrong: `leftAloneTheDayTurns` wants 20 frog hops and 5 duck crossings in an
hour; `itIsFullNeverEmpty` wants 40 changed pixels per third within a second and a sixth of the frame
not bare water; `theBabyKoiScatterAndRegroup`'s spreads; `theBloomsOpenByDayAndShutAtNight` wants every
bloom over 0.9 and under 0.1 within 700 s. Fix the scene where the scene is wrong and the number where
the number was only a guess — say which in the commit.

Still owed against the bar: the burn-in number (all four arms), the click storm green and red on old,
the three sizes, `KoiUnchangedTests` (the Koi folder is untouched, so it should hold — run it), the whole
`swift test -c release`, and the bench at or under about 0.8 ms/frame.

## 6. Next steps, most valuable first

1. `swift test -c release --filter KoiColorTests` — make the test file compile, then read each failure
   as either a scene bug or a guessed threshold.
2. LOOK at the animals. Render (commands below), open the PNGs, and judge each: frog, turtle, ducks,
   baby koi, butterfly, maple leaf, striders; then the moss and the young pads; then dusk and night
   (fireflies, the lantern's glow). Redraw the sprites that do not read. This is the unit's point — her
   words are "richer and cuter" — and none of it has been seen.
3. Twelve frames a minute apart at two or three seeds: none empty.
4. The performance pass (§4.1), measured on a quiet machine.
5. The wished-for extras if there is room: a snail, a second dragonfly, a clearer lantern.
6. Keep the STATUS block at the top of `KoiColorPond.swift` true in every commit.

## 7. Commands

```
cd ~/dev/ambient-wt/v2/koi-color
swift build -c release
B=$(swift build -c release --show-bin-path)
# the brief's look (two frames six seconds apart, the scripted pointer roaming and clicking), at noon:
$B/AmbientRender --frames /tmp/k7/ --scene koi-color --seed 7 --skip 120 --seconds 12 --every 72 --scale 1 --pointer wander --clock 13:00
# dusk and night, another seed, left alone:
$B/AmbientRender --frames /tmp/k3d/ --scene koi-color --seed 3 --skip 200 --seconds 2 --every 72 --scale 1 --clock 19:20
$B/AmbientRender --frames /tmp/k3n/ --scene koi-color --seed 3 --skip 200 --seconds 2 --every 72 --scale 1 --clock 23:00
# twelve frames a minute apart (720 frames a minute at 12 fps):
$B/AmbientRender --frames /tmp/k12/ --scene koi-color --seed 5 --skip 60 --seconds 720 --every 720 --scale 1 --clock 14:00
# a short GIF to watch the frog and the ducks move:
$B/AmbientRender --render-gif /tmp/k.gif --scene koi-color --seed 7 --skip 60 --seconds 30 --scale 2 --clock 13:00
$B/AmbientRender --bench --scene koi-color --seconds 60
swift test -c release --filter KoiColorTests
swift test -c release            # includes KoiUnchangedTests
```

The first ducks arrive 45–120 s in, so `--skip 60` to `--skip 120` with a 30–60 s window should catch a
crossing; the frog hops every 8–24 s. What to look for: every sprite outlined and facing its heading;
the frog ON a pad, not beside it; the turtle on the flat stone, not floating over it; ducklings in a
line behind the duck; the baby koi as a loose school, not a clump or a scatter; no bright thing standing
still; nothing drawn over the bank that should be under it. The baseline I compared against is `main`'s
`koi-color` (tag `v1.0`).

---

## 8. The successor's log (Opus, adopted 2026-11-22)

Adopted when the predecessor had closed (this file present, tree clean, all pushed). Merged `origin/main`
(the engine's second edition) by merge, no conflict; `public static let group = SceneGroup.water` was
already in the scene. Everything below was LOOKED AT in frames (scale 1, and 3–6× crops), old beside new.

**What the frames showed at adoption.** The first commit's pond was already plainly richer than main's
(bank, stones, jetty, shallows, pad clusters, blooms, reeds). The animals, the night and the tests had
never been seen or run. In frames: every animal too small to read at scale 1 (the duck ~10×16 px against
koi of 53–83 px); the baby koi as coloured confetti; the tree's shade as dark polka dots (discs shaded
twice where they overlapped, dithered); the lantern's night light as a solid orange blob on the stones;
the deep middle band often a broad dark empty channel. Twelve frames a minute apart were never empty.

**The tests.** The rewritten file compiled at the first try. Two real failures: the click storm (rings
passed 140 — the soft fade alone does not bound the list under 20 clicks a second) and the frog (sitting
a frame behind its pad: it read the pad's place before the pads were stepped; and a frog arriving by
swimming sat up to half a pad's radius off-centre for a step). One test was wrong, not the scene:
`theTurtleBasksAndHides` assumed the turtle could not be basking again 200 s later, which its own cycle
allows; it now waits for it to slip back into the water.

**Red on old, run.** A scratch copy of main (`git archive origin/main`, built in the scratchpad, never
in main's tree) ran the storm pin's exact storm and per-click check against main's `koi-color`: **386 of
400 clicks took living rings off the water** (it trimmed `pond.ripples` with `removeFirst` past 60).

**What changed (by file).**
- `KoiColorPond.swift`: update order — the pads move before the animals (the frog sits where its pad is
  now); `fadeOldRings` runs last; past 70 the oldest rings fade (faster the further over), and the list
  never passes `ringLimit` 120 — the faintest ring makes room, and `faintestCut` records the strongest
  ring that ever had to (the storm pin holds it under 0.15). The LUT pass is unrolled 8 inks a load.
- `PondSprites.swift`: every animal redrawn at the size it is shown — frog 13×13 (bulging gold eyes,
  speckled back, folded legs; puff and leap forms), turtle 15×17 (scuted brown shell, red patch behind
  each eye — all under the burn-in bar, it basks for minutes), a mallard hen 13×23 (orange bill, dark
  crown between buff cheeks, mottled back, blue speculum), ducklings 9×11, baby koi as tiny outlined fish
  in four colourings, a pair of blue damselflies (flying / perched), a snail.
- `PondCritters.swift`: the new sprites at scale 1; ducklings spaced for their size; the baby koi drawn
  as stamps facing their way; a frog that arrives by swimming climbs on with a little hop; damselflies
  (dart to a reed tip or a pad, rest 2–9 s, now and then chase each other; still at night) and a snail
  creeping round the biggest pad; the lantern's light now broken, trembling streaks on the water
  (every other row, each its own length and sway, `lampWater` only — under the bar); the polka-dot shade
  replaced by the maple's shadow.
- `PondCanopy.swift` (new): a red Japanese maple over the top-left corner — the picture's foreground —
  drawn once as overlapping rounded clumps (lit on the upper left, a dark crescent where one lies over
  another, a ragged outline, single-leaf specks), two layers swaying a pixel or two out of step, boughs
  reaching out over the water, and one dappled shadow (each pixel darkened once, sun flecks through it).
  Its inks (`hi` 0.43, `hiSh`, `brownSh`, outline) are all under the burn-in bar.
- `PondFlora.swift`: waterweed — up to nine swaying clumps on the deep floor, under the koi.
- `KoiPaint.swift` (VX-1002): each body link scans only its row spans with exact radii (the flank's band
  at the link's widest half-width + 1, each cap's half-disc at its own end's), the cap pass asks "already
  body?" first, the pattern and the width table are read once a link; the tail fin is walked forward
  (0.4 px along, 0.5 px across) instead of three capsules as wide as the fan — same rules, a shallow
  notch at the tip as before; its pixels carry `tailFlag`. Empty sprite bytes are skipped eight at a time
  in the stamps and shadows (also `ColorPadSprite`). A forward-walked BODY was tried and measured slower
  (4.5 M instructions a frame against 2.6 M): reverted.
- `PondPaint.swift`: the web asks for a pool before its costly cell search (same result); `gain` read
  through a pointer; the sweep spread over 24 frames (two seconds) instead of 16.
- `PondInk.swift`: `Bayer.at` reads a packed constant (equal to `Dither.bayer4`).

**Measuring on a loaded machine.** Load averages ran 15–240 most of the session (many agents building),
so the wall-clock bench was meaningless in absolute terms (main's own `koi-color` read 1.1–3.7 ms). The
yardstick used: instructions retired and cycles per frame from `/usr/bin/time -l` over `--bench --stay`
runs (240 s minus 60 s, later 900 s minus 60 s on two seeds — the new animals draw from the shared dice,
so a short window tells a different story each build), main's binary and this one in the same minute.
Every byte-identical trim was checked against the pre-change renderer over 41 frames (four seeds, two
sizes, noon / dusk / night).

**Where it ended (tip of this branch).**
- Bench (`--bench --stay --seconds 60`, at load ~8, main's renderer alternating with this one):
  **old 0.86–0.88 ms a frame → now 0.78–0.80 ms**, with everything added; **update 0.008 ms** a call
  (bar 0.25). Cycles over 60→900 s: old 3.6–3.8 M a frame, now 3.1 M (seeds 1 and 5).
- Tests: `swift test -c release` — 419 tests in 47 suites green, `KoiUnchangedTests` included (the Koi
  folder is untouched: `git diff origin/main -- Sources/AmbientKit/Scenes/Koi` is empty).
- Burn-in (`nothingBrightStaysStill`, worst pixel's share of samples over 20 min): 46% noon, 47% noon
  with the hand, 39% dusk, 53% night (bar 60%).
- The click-storm pin: `aClickStormLeavesItWorking` (400 clicks in 20 s; caps named in its comment; the
  faintest ring the limit ever ended: 0.0; one more click answers and is eaten). Red on old: 386 / 400.
- Looked at: noon, dusk, night; twelve frames a minute apart on seeds 5 and 11; 480×310, 490×319,
  600×400; the scripted pointer (the dragonfly follows, click rings and food, koi gathering).

**Doubts and what is not done.**
- The bench's absolute number depends on the machine's load; on a quiet Pro it should sit under 0.8.
- The duck reads as a duck at scale 1 but is still small beside the koi (13×23 px); a bigger hen would
  need a redrawn, larger sprite (scaling a stamp blurs its pixels when it turns).
- The swimming turtle is drawn in true colours (it swims at the surface); the lantern by day is still
  a small hexagon.
- The night arm's worst pixel (53%) is the lantern's flame flicker; it stays under the bar.

