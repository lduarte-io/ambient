# VX-1035 unit S5 (`shore`) — handoff to a successor

## FOR A LATER READER — the successor's close (Opus, 2026-11-22)

The successor adopted the branch after the first implementer's handoff (below, kept whole), merged main (the engine's second edition: `group = .water`, clean merge `304dd21`) and finished the picture. Everything below this section is the first implementer's record.

**What was wrong when adopted, as seen in frames** (old main and the adopted tip rendered side by side, 576×373, seeds 7/11, 16:40 / noon / night / dawn):
- VERTICAL WALLS in the white water and the sheets, tens of rows high: a column whose depth over the bar just dipped under its breaking depth broke on the bar while its neighbour broke at the beach seconds later; a bore ran about 1.5× an unbroken swell; the run-up's ~40 rows/s start magnified any arrival gap. Fixed in `ShoreSea.spreadBreak`: the break spreads along the crest (`peelLag`, about 3.5 s across the frame) wherever the swell is already steepening, and the run-up's START spreads the same way to a near-shore neighbour (it starts as if one lag later); a bore now runs 1.08–1.22× the swell beside it. Pin `noColumnStepsOutOfLine`: RED on `95355c8` (25–35 rows), green now (≤ 4.5 rows along a wave; the edge notches ≤ 8.5 rows only at a scallop's cusp).
- Trapezoid "mountain ranges" in the drying sand: faded value noise (flat shelves, steep ramps) drove the waterline, each wave's height and reach. Now `ShoreSea.along` (Catmull-Rom through hashed values); the swash lobes are scallops (round lobes, seaward cusps).
- The draining film was coloured per column by the newest front → vertical bands; now ONE sheet from the waterline to its edge, mottled by the `froth` texture drifting seaward; newer fronts show by their own white foam. `thin` is eased over 17 columns.
- The fading white water was a regular chicken-wire net; it fades through `froth` (blots of two sizes, fine bubbles, a trace of net) → rafts and patches.
- Kelp read as scattered green sprigs → weed BEDS (dithered blots made once, fronds swaying over them; fronds scale with the picture).
- New: a WRACK LINE (`ShoreLife.wrackY/wrack`): weed along the highest water's mark, carried up by any sheet that reaches it, thinned while covered, fed by waves that top out there; drawn along an 11-column-eased line. A crab SPRITE (claws, eyes, stepping legs, claws up when it pauses).
- Speed and allocation: the clock read once a frame (and the zone's offsets once a minute); no array built in the frame path (rain, glitter, palette weights, the sandpipers' sort, rings); decay skips rows under water and fades in twelfths; the dead swell fields gone; `drawBase`'s all-deep / all-sand row loops checked by reading (identical to the general loop).

**Evidence (release, loaded machine, load average 20–30):** bench min of five interleaved 30 s runs: shore 0.85 ms/frame, 0.11 ms/update; main's old shore 1.33 ms/frame on the same minute; valley 0.71. Burn-in (`nothingBrightStaysStill`): noon 37%, noon with the hand 37%, night 25% (bar 60%). Click storm `aClickStormLeavesItAnswering` (noon and night): caps prints 40, rings 14, castles 3, spray 160, gulls 6, items 48, holes 4, waves ≤ the pool of 12; the click after the storm changes 60 (sand) / 279 (water) pixels near it. 24 shore tests green (the storm runs at noon and at night); the whole suite 418 tests in 47 suites green in release; `swift build -c release` clean of warnings.

**The pointer and clicks:** the pointer is a gull gliding over its own small shadow (circling a still pointer); sandpipers near it scatter and fly, the shoal darts, a standing gull leaves, the crab digs in. A click on the sand leaves a footprint the next water erases (the wind fills one on dry sand in ~2 min); on the water, a dive: a splash of foam and a spreading ring.

**Open / doubts:** (the sandpipers flying along the beach read as sticks — fixed: wings foreshortened by the slant); whitecaps under wind are many small dashes (fine at a glance, not judged at 3×); at the pane's smallest size (245×160) the caustic web is coarse for the picture (texture not scaled); the castle is small. Never seen on the real screen (headless only).

---

Written 2026-11-22 by the first implementer (cut off by the usage limit). Branch `vx-1035/shore`, worktree `~/dev/ambient-wt/v2/shore`. Read this, then the STATUS block at the top of `Sources/AmbientKit/Scenes/Shore/Shore.swift`.

## THE BRIEF I WAS GIVEN (verbatim)

> You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.
>
> WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/shore`, branch `vx-1035/shore`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter ShoreTests`.
>
> THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Commit and push after every piece — a first improved-and-working commit EARLY. Keep a STATUS block comment at the top of `Shore.swift` — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.
>
> READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar; §6 row S5 is your unit; §7 your rules); `notes/plan.md` §3.1 (the scene contract) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then every file in `Sources/AmbientKit/Scenes/Shore/` and `Tests/AmbientKitTests/ShoreTests.swift`. For the house style of pixel art look at `Sources/AmbientKit/Scenes/City/` and at the owner's favourite, `Scenes/Valley/`.
>
> YOUR UNIT — S5, waves on a shore (`shore`, colour; seen from above at a slant: deep water at the top, shallows, wet sand, dry sand at the bottom). The owner: "I think that lighthouse and waves both need a little more work to look good but i like the concept of both a lot." Render it first (`AmbientRender --frames dir/ --scene shore --seed 7 --skip 120 --seconds 30 --every 36 --scale 1 --clock 16:40`, and again at noon and at night) and look: today the breaking wave is one thin sparkly line, the water is flat bands, and large dark blobs (gull shadows) read as stains on the picture. Rework the PICTURE, keeping the concept and the view:
> - The waves are the scene. A set should be seen coming: swell lines darkening and steepening as they near, a crest that feathers and breaks from one end along its length, a thick band of white water tumbling in, then the run-up — a sheet of foam sliding up the sand with a lacy leading edge, slowing, stopping, and draining back in thin streaks leaving a dark wet sheen with a bright reflective edge that dries from the top. Then a lull. Every wave different in reach and angle.
> - The water has depth: deep blue through teal to pale turquoise and sandy shallows, with caustic ripples of light on the sandy bottom in the shallows, a darker channel, patches of seaweed, a shoal of small fish as a moving shadow.
> - The sand has life: ripple marks, shells and pebbles and wrack left at the high-water line and taken again, a crab that scuttles sideways and hides in a hole, sandpipers running down behind each retreating wave and back up before the next, footprints, a sandcastle the tide slowly takes.
> - Shadows must read: a gull's shadow is a small crisp gull-shaped shadow that crosses with a wingbeat (and the gull itself sometimes lands and stands at the water's edge); nothing blobby. Cloud shadows only as very soft wide drifts, or not at all.
> - The tide creeps in and out over a long cycle; the light follows the real time of day (`AmbientEnvironment.shared.now`) to a moonlit night with phosphorescent foam; weather now and then (an onshore wind with whitecaps, light rain dimpling the wet sand).
> - The pointer scatters the sandpipers; a click on the sand leaves a footprint the next wave erases, and a click in the water makes a small splash ring. Plan §5's click-storm bar (400 clicks over 20 simulated seconds, then one more still visibly answers; lists bounded) and the "full, never empty" line apply; the burn-in pin must stay green (foam is bright: it must keep moving).
> - Pixel art means it (plan §5): a small deliberate palette, hard pixels, dither or band instead of smooth ramps. About 1 ms a frame offscreen at most, no per-frame allocation.
>
> RULES: touch ONLY `Sources/AmbientKit/Scenes/Shore/` and `Tests/AmbientKitTests/ShoreTests.swift` (the scene's `name` stays `shore`). The engine's `SceneGroup` is not on main yet: do not declare `group`. Headless only: `swift build`, `swift test`, `AmbientRender`; never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render a sequence across a whole wave (every half second for 20 seconds), open the PNGs with the Read tool, again and again, old beside new; the run-up must be seen and must be beautiful.
>
> FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what it looks like now; the pointer and click answers; bench ms/frame; the burn-in number; the click-storm pin's name; what you could not do or doubt.

(This handoff file is outside the two paths the brief allows; it was written at the coordinator's explicit instruction.)

## FIRST: the tip builds, but its last edits were never looked at or tested

(RESOLVED by the successor: the tests ran green on this tip after the merge; the row fast paths read identical to the general loop; the wrack was looked at.)

The whole package built clean at the tip's sources (`swift build -c release`: "Build complete!", no warning or error line) — the build finished as the stop arrived. But the edits made after the last frames I opened and after the last test run are UNJUDGED and UNTESTED:
- `ShoreSea.swift`: `rowBedMin` / `rowBedMax` (filled in `init`) and two short loops at the top of `drawBase`'s row loop for rows that are all deep water or all sand. A speed change only: the picture must be pixel-identical with and without it. Not checked.
- `ShoreLife.itemCapacity` 28 → 48 and the deposit chance 0.0045 → 0.011 (more wrack on the sand). Not looked at; `itHoldsTogetherAtEverySize` reads the cap by name, `leftAloneTheShoreLives` counts deposits.
- One test expectation (`theSandIsLeftWetAndDries`: `maxWet == 255` → `>= 250`). Not run.

So: run `swift test -c release --filter ShoreTests` first, then render and look.

## The design as it stands

**View and composition** (576×373 is the design size; `unit = H/373`): deep water at the top, the waterline at about 0.585 H (± the tide's 0.055 H, plus a curve, a wander and small cusps per column — `shoreBase`), sand below. Sea = top ~58%, swash zone, sand.

**Files** (`Sources/AmbientKit/Scenes/Shore/`):
- `Shore.swift` — the scene: clock → light (`readClock`), weather (`wind`, `rain`, `cloudCover`, each forceable for tests), the hand (`pointerMoved/Left/Clicked`), the draw order, `drawWeather` (whitecaps, rain dimples), `drawGlitter` (sun/moon glitter, unchanged), `refreshPalette` (cloud greys the palette).
- `ShoreSea.swift` — the bed, the waves, the foam and wetness fields, and the passes `drawBase`, `drawWaves`, `drawFilm`, `drawFoam`, `drawSpray`.
- `ShoreLife.swift` — sandpipers, crab, items the sea leaves, footprints, castles (unchanged systems, small edits); NEW: `ShoreGull` (sprites), the shoal (`ShoreFish`), `ShoreKelp`, `ShoreRing`.
- `ShoreInk.swift` — 46 inks, five hand-picked palettes (noon, golden, dusk, dawn, night; inks past index 24 derive from noon × a tint), the ink tables `shaded` / `lifted` / `sunk`. New inks: `kelp`, `kelpLight`, `fish`, `gullGrey`, `beak`, `trough` (darker than `deep`; each key derives it from its own `deep`).
- `ShoreClock.swift` — untouched.

**Draw order:** base (water ramp by depth + chop + caustics; sand by wetness) → underwater (kelp, shoal) → waves (swell backs/faces, the dark step before a bore) → film (the sheet over the sand) → ground (holes, prints, castles, items) → foam field → spray → rings → weather → glitter → creatures → gulls → ink→colour LUT.

**Waves** (`ShoreWave`, a front per column, phases swell → bore → up → back → gone; pool of 12):
- SETS (`update`): 3–5 waves at 5.5–8 s building to a biggest (`setPeak = 0.55 + 0.6·setLevel·… `), then 8–13 s, then a lull of 1–3 small waves (height 0.16–0.32) at 4.5–7 s. 4% of set waves are the big one (1.25–1.5).
- Each wave: its own angle (`slope`), its own PEEL (`brk[x] = 1 + peel·(x/W − ½)`, peel ±0.25–0.6, a factor on the breaking depth, so it breaks first at one end).
- Swell speed `c0 = 14u` rows/s × the slant × √depth; breaking depth `(9 + 28·hx)u`; bore speed `(7 + 6·hx)u`, white band thickness `(3.5 + 9·hx)u` growing over the first second; run-up `reach = (0.035 + 0.19·hx^1.15)·H`, `aUp = 13u`, `aDown = 5.5u` (≈3 s up, ≈5 s back for a big one).
- Drawn swell: a lifted (lighter) back, a doubly-lifted crest, a sunk (darker) face, all growing with size and steepness; `trough` lets the face show on the deepest water. The crest feathers (foam written from steepness 0.5 up).
- Foam field (`foam`, a byte per pixel): written 255 by bores and sheet fronts, fades `v − (v>>6) − 1` per 1/24 s (≈5.5 s), drawn through the `lace` texture (weights fine 0.24, coarse 0.34, blot 0.42) so solid white thins to rafts, a net, threads.
- Wetness (`wet`): 255 where water covers. 255→238 runs down at +15/s (the glassy second: `sheen` ≥ 248, `sheenDim` ≥ 239, both dithered); then `dryRate` 2.6–3.6/s: `wet` ≥ 196, `damp` ≥ 96, `dry`. `glassRing` keeps the lowest row covered in the last 1.5 s so the fast pass touches few rows.
- Film (`drawFilm`): water6 / film1 / film0 by thickness; draining, a thin `sheen` rim at its edge and moving `lace` threads (the lace texture stretched ×4 along the flow).
- Bed: a bar (gaussian ridge) cut by a gap, a channel between bar and beach running out through the gap, a rolling 2D relief further out (so depth bands wander), ripples under the shallows. Caustics: `max` of two cell-edge webs, in water shallower than 64 rows.

**Life:** gulls are hand-drawn sprites (`gullFlight` three wingbeat frames from above, `gullStand` two frames from the side), the shadow is the same sprite through `shaded`, offset by the sun; 40% of arrivals land (`landing` → `standing` 18–45 s, stepping back from the water, startled by the pointer) → `leaving`. The pointer's own gull (`handGull`) uses the same drawing. Shoal: 22–30 two-pixel fish round `shoalP`, wandering between bar and beach, darting from the pointer or a splash. Kelp: 4–6 patches of swaying strands below the lowest water. A castle is "built" (rises over ~22 s) near the high-water line every 4–10 minutes; water takes 1/6 of it per second of contact.

**The hand:** pointer = a gull over its shadow (follows; circles a still pointer); sandpipers within 16u scatter and fly; the shoal darts; a standing gull leaves. Click on sand (anywhere, wet or dry) = a footprint (washed by the next water to reach it; on dry sand the wind fills it over ~2 min). Click on water = the gull dives, a foam splash and a spreading ring.

**Caps (all "oldest makes room"):** prints 40, rings 14 (1.4 s each), castles 3, spray drops 160, gulls 6, items 48, waves 12.

**Removed:** the cloud SHADOWS entirely (texture, `clouded`, the per-pixel test). Cloud now only greys the palette. The periodic swell stripes over the deep water are gone from `drawBase`; their fields (`rowPhase`, `colBend`, `swellTab`, `rowTau`, `swellPeriod`) are still allocated and unused — dead weight to delete.

## Against the brief, item by item

BUILT AND LOOKED AT (frames opened and judged good, 576×373, seed 7, noon / 16:40 / 23:30, and a 25-minute sheet at 10:00 seed 11):
- Sets seen coming, swells darkening as they near; the peel (a breaker running along the crest); the thick white band; lace behind it; the run-up sheet with a white front; the bright glassy edge following the retreating water; wet → damp → dry; lulls. Every frame of the 25-minute sheet was a different state of the sea.
- Depth: navy → blue → teal → turquoise with wandering band edges; caustic web in the shallows; kelp tufts; the shoal as dark dashes.
- No blobs: cloud shadows gone; a crossing gull is a small crisp sprite.
- Golden hour (warm sand, peach glassy edge) and night (phosphorescent foam, moon glitter) both read well.

BUILT BUT NOT JUDGED IN A FRAME (logic pinned by tests at most):
- The standing gull sprite and the landing/leaving flight; the gull's shadow (over deep water it maps to `trough`).
- The pointer's gull and its dive; the splash ring; footprints, on dry sand especially; the castle rising and slumping.
- Rain dimples and the grey light up close; whitecaps after their "ragged" rewrite (before it they were a dotted dash that looked artificial); a windy frame.
- The new 6-row sandpiper sprites (seen only tiny); the threads in the backwash after the rewrite (before it they were straight dashed vertical lines that looked like artefacts).
- The dawn and dusk palettes with the new sheen colours and `trough`; any size other than 576×373.
- "Dries from the top": true by construction (the top of the run-up is uncovered first), not checked in a sequence.
- The darker channel: present in the bed, subtle in frames — not sure it reads.

HALF-BUILT: nothing is half-written; the three edits under FIRST are built but unjudged and untested.

NOT STARTED: a wrack LINE that reads as a line (items are deposited and taken, but they are 1–3 px specks); a bigger/clearer crab; "soft wide cloud drifts" (chose "not at all").

## Known problems, and what looked wrong in frames

- At high tide a large flat dark-brown band of wet sand dominates the lower third; lobed like terraces. Softer would be nicer (damp nearer to dry, or texture in the wet).
- The caustic web and the foam lace are both thin nets; side by side they can read as one cracked-glass pattern.
- Sandpipers, crab, shells are tiny; the sand's "life" is the weakest part of the picture.
- Kelp tufts read a little like bushes.
- Stale comments: `ShoreSea.drawBase`'s doc still says "the clouds' shadows over both"; `ShoreLife.swift`'s header still says a click on dry sand builds a castle.
- Bench, final tree, the machine's load average over 100 at the time: shore 0.833 and 1.082 ms/frame, with `valley` at 0.692 and 0.771 and `city` at 0.097 and 0.072 in the same two passes (the old shore read 1.307 on a quieter machine at the start). So it is near the ~1 ms bar and about 1.2–1.4× the valley; confirm on a quiet machine before quoting a number.

## Next steps, most valuable first

1. `swift test -c release --filter ShoreTests` (see FIRST).
2. Render the half-second sequence at noon and LOOK, then 16:40 and 23:30, then 06:30 (dawn, never rendered).
3. Judge the unjudged list with the scripted pointer (`--pointer wander`) and zooms: gull, ring, footprint, castle, rain, whitecaps.
4. Bench on a quiet machine beside `valley`; if over ~1 ms, the costs are `drawBase` (per pixel), the foam fade pass and `decay`.
5. The sand's life: bigger readable sprites, a wrack line.
6. Delete the dead swell fields; fix the stale comments; then `swift build -c release` again (it was clean at this tip) and `swift test -c release` — the WHOLE suite, which I never ran.

## Render commands I used, and what to look for

```
cd ~/dev/ambient-wt/v2/shore
swift build -c release --product AmbientRender
B=.build/release/AmbientRender
# a whole wave at half-second steps (12 fps → --every 6): the peel, the band, the run-up, the glassy edge
$B --frames out/noon --scene shore --stay --seed 7 --skip 120 --seconds 20 --every 6 --scale 1 --clock 12:00
$B --frames out/gold --scene shore --stay --seed 7 --skip 120 --seconds 12 --every 24 --scale 1 --clock 16:40
$B --frames out/night --scene shore --stay --seed 7 --skip 120 --seconds 12 --every 24 --scale 1 --clock 23:30
# 25 minutes, a frame every 75 s: is it ever empty, does the weather show (greyer frames = rain)
$B --frames out/long --scene shore --stay --seed 11 --seconds 1500 --every 900 --scale 1 --clock 10:00
$B --bench --scene shore --stay --seconds 60      # and --scene valley beside it, same minute
```
PNGs are small: crop and enlarge 3–4× with PIL (nearest) to judge sprites and foam. My own renders were in a session scratch folder and are gone.

Build notes: `swift build -c release --build-tests` FAILS here ("unable to resolve Swift module dependency … AmbientKit" — testability); use `swift test -c release --filter ShoreTests`. Going between `swift test` and `swift build --product AmbientRender` recompiles AmbientKit each way (1.5–3 min under load). Do not edit sources while a build is compiling the module.

## Test status

`Tests/AmbientKitTests/ShoreTests.swift`, 23 tests. Last run: on commit `3cb24da` — 22 green, 1 red (`theSandIsLeftWetAndDries`, the `maxWet == 255` line; the glassy pass now takes a unit or two within the same step). The fix (`>= 250`) is in the handoff commit and has NOT been run; nothing has been tested on the tip's sources. The whole suite (`swift test -c release`) has not been run by me at all.

Pins that exist: determinism; registered; through the Director; every pixel an ink of the palette (5 times of day); four sizes; burn-in ×3 (`nothingBrightStaysStill`: last numbers noon 30%, noon with the hand 30%, night 18% — bar is under 60%); `atNoonOnlyWhatMovesIsBright` (sheen, gullGrey, beak are in its moving set); run-up and back; scalloped edge; breaking offshore; wet and drying; tide; footprint washed; castle taken little by little; the pointer's gull (small: fewer than 80 pixels changed) scattering sandpipers; sandpipers keep to the edge; the shoal darts; `aClickStormLeavesItAnswering` (400 clicks / 20 s, caps asserted every step, prints and rings shown to fill, then a click on sand and one on water each change ≥ 40 pixels near them: last 72 and 250); `wavesComeInSetsAndPeel` (9 sets, 41 of 41 waves peeled ≥ 1 s); `aGullLandsAtTheWatersEdge` (6 of 23 landed in 20 min; it was red once — a gull stood in a sheet that outran its walk — and green on `3cb24da` after the clamp that keeps it at the water's edge); `theWeatherShowsOnThePicture`; the light follows the clock; left alone for an hour.

Still owed against the bar: a bench number from a quiet machine; ms/update at speed (plan §5; the engine's E1 is not on this branch); a look at 480×310 and 600×400; the whole-suite run; no click-storm pin was run red on the OLD code (the old scene had no cap bug I traced — prints were already capped at 40, castles at 6 — so there is no "red on old" claim to make).
