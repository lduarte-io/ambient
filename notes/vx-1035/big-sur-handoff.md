# big-sur — handoff to a successor (VX-1035, plan §6 row N5)

Branch `vx-1035/big-sur`, worktree `~/dev/ambient-wt/v2/big-sur`. Written by the first implementer when the usage limit ended the session. Read this, then the STATUS block at the top of `Sources/AmbientKit/Scenes/BigSur/BigSur.swift`.

## THE BRIEF I WAS GIVEN (verbatim)

You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.

WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/big-sur`, branch `vx-1035/big-sur`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter BigSurTests`.

THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Land a first rough-but-working commit EARLY (the scene builds, is registered, draws the cliffs, the sea and one breaking swell) and push; then commit and push after every piece. Keep a STATUS block comment at the top of your scene's main file — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.

READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar you are held to; §6 row N5 is your scene; §7 your rules); `notes/plan.md` §3.1 (the scene contract: `AmbientScene`, `ColorCanvas`, `RGB`, `AmbientEnvironment`) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then study `Sources/AmbientKit/Scenes/Valley/` (the owner's favourite: how light, weather and animals keep a landscape alive for hours), `Scenes/City/` (the house style for pixel art) and `Scenes/Shore/` (the existing overhead beach — yours is a different scene and a different view; another agent is reworking that one; do not edit it).

YOUR SCENE — N5, `big-sur` (type `BigSur`, colour). The owner: "the waves washing up on shore video - there could also be a california coast esque one." The California coast seen from a bluff looking along the shore, a whole day passing gently and repeating (the scene's own day of about 20 minutes, a pure function of accumulated `dt`, so it works at any speed — do not follow the wall clock):
- The view: headland behind headland stepping away up the coast and paling into haze, cliffs of tawny rock falling to a cove with a crescent of pale sand and a creek's waterfall dropping onto the beach, sea stacks and an arch rock offshore, a far concrete arch bridge spanning a canyon (small, unmistakably the coast highway) with a tiny car crossing now and then, in the foreground the bluff's edge with a wind-bent Monterey cypress, pampas plumes, ice plant in magenta bloom, orange poppies and lupine nodding in the wind, a wooden fence post with a hawk on it.
- The sea is the centre: long Pacific swells marching in as dark lines, wrapping round the stacks, steepening and breaking in the cove — a curling crest, white water running up the sand and sliding back leaving a sheen — and bursting up the rocks in tall spray that hangs and falls; surge sucking back through the arch; foam patterns drifting in the cove's eddy; the water jade and turquoise near the sand, deep cobalt outside, with a kelp forest's amber canopy rising and falling on the swell.
- Life: a sea otter floating on its back in the kelp cracking a shell on its chest and rolling; harbour seals hauled out on a rock, one flopping in; a line of pelicans gliding low along a swell in formation and one folding to dive with a splash; cormorants drying wings on a stack; gulls; a whale's spout and the arc of a back and flukes far out, in season; dolphins riding a swell; a condor or red-tailed hawk circling on the updraft; a surfer in the cove once in a while; a sailboat or a container ship on the horizon.
- The day and the weather are the drama: a grey morning with the marine layer — a fog bank lying on the water and spilling over the headlands, the bridge showing and vanishing — burning off to brilliant midday blue; afternoon wind raising whitecaps; then the long golden hour, the sun dropping into the Pacific in bands of orange and rose with a glitter path, a green flash if you are lucky; blue dusk with the first star and a lighthouse flashing on a far point; a moonlit night with the surf glowing and, some nights, the fog returning under the moon; the stars wheeling. Now and then a winter storm swell: bigger sets, spray over the stacks, rain squalls crossing.
- The pointer: gulls and pelicans veer from it; the otter looks up; the seals lift their heads. A click in the water makes a splash ring (or the otter dives and surfaces elsewhere), on the cypress a gust shakes it, on the bluff's flowers a puff of petals and a butterfly. Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, then one more still visibly answers; every list bounded, old things making room.
- The bar (plan §5 and `notes/plan.md` §4): full, never empty — foreground, middle and far layers, something moving in every third of the frame at every moment; pixel art: a deliberate palette that shifts with the hour, hard pixels, dither or band instead of smooth ramps, dark outlines on rocks and animals; nothing bright stays still (copy `nothingBrightStaysStill` from `Tests/AmbientKitTests/SceneTests.swift`; the sun's path, the foam and the fog must keep moving); the same seed builds the same scene; right at any size from about 245×160 to 864×559 (lay out in proportions, test several sizes); at or under about 1 ms a frame offscreen at 576×373, no per-frame allocation (cache the land per light band); `update(dt:)` cheap — never the system clock, never frame counts. Tests need a way to place the time of day.

FILES: only `Sources/AmbientKit/Scenes/BigSur/` (split by concern — land, sea, sky and fog, life, palette — no file much over 500 lines), `Tests/AmbientKitTests/BigSurTests.swift`, and ONE line `        BigSur.self,` between the markers in `Sources/AmbientKit/SceneRegistry.swift`. `static let name = "big-sur"`. The engine's `SceneGroup` and `title` are not on main yet: put the comment lines `// GROUP: water` and `// TITLE: Big Sur` in your main file's header and do not declare `group` or `title`.

RULES: headless only: `swift build`, `swift test`, `AmbientRender` (PNG frames: `--frames dir/ --scene big-sur --seed N --skip S --seconds S --every N --scale 1 --pointer wander`); never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render the fog morning, noon, golden hour, sunset, dusk and night, and a wave breaking frame by frame; open the PNGs with the Read tool, again and again; it must read as the California coast at a glance and be beautiful.

FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what it looks like through its day and what lives in it; the pointer and click answers; bench ms/frame; the burn-in number; the click-storm pin's name; what you could not do or doubt.

## STATE NOW (the Opus successor, 2026-11-22) — this supersedes everything below it

**Done to the bar.** Merged `origin/main` (the engine's second edition); `group = .water`, `title = "Big Sur"` declared (the header's GROUP/TITLE lines gone). `swift build -c release` clean, no warnings; the 14 BigSur pins green. The full `swift test -c release`: 426 tests, every one green but three engine pins in `DirectorOrderTests` (5 issues) that name the registered scenes — `SceneRegistry.all.count == 16`, the group table in `everyRegisteredSceneIsInItsGroup`, and `ambient.json`'s committed order (`theCommittedOrderIsTheGroupedDefault`, `herExistingFileLoadsAndBehaves`). Every new-scene branch meets them; their files are the engine's, not this unit's. **At the merge:** add `big-sur` to `ambient.json`'s `order` in the water group (plan §3: after `shore`/`reef`), to `committedOrder` and the group table (`"big-sur": .water`), and the count to 17 (or more with the other new scenes). Burn-in **57%** (bar 60%). Bench at 576×373: **0.33–0.53 ms/frame** (load average ~18 at the time), **0.001 ms/update** (0.016 at `--speed 16`).

**What changed, and why (each looked at in frames):**
- **Burn-in, traced not guessed.** The test now prints, for its worst pixel and the worst one well away from it, *when in the day* they are bright. That found three causes: (1) the far light's lamp was painted every night frame, and its 5 s flash period was in step with the test's 5 s samples (a strobe), so its beam row read as always lit — now a dark lantern, a flash every **7.3 s**, the tower in the shade ink; (2) night and dusk foam were over half-bright and the swash zone is foam much of every night — both now just under 0.5 (still the brightest thing on dark water); (3) in the grey morning the fog's haze lifted the sand over 0.5 — the grey key now holds its palest inks under 0.44. Also: spray drops end when they fall back past the row they were thrown from (they no longer lie on the cove's sand), the waterfall's mist is wider and thinner, the grey morning lasts a little longer (stops: grey to 0.19, noon from 0.26; fog burns off 0.16–0.255).
- **The swells** were dead-straight ruled lines across the whole sea. Now each crest has an envelope along its length (wave groups) and a bow, from 16 wrapping tables built once at init (`envelope`, `undulation`, no per-frame noise): a shadowed face of whole rows where it stands, a dithered last row, a scatter where it lies down, a lit back in dashes. **Wind chop** (`drawChop`) between them: short glints and dark ripples that come and go, more in a wind.
- **The cove's wave:** the break now has a fizzing **bore of white water** behind the lip that widens as it rolls in and thins seaward, and a **remnant** that lingers off the sand while the swash runs up (it used to vanish in one frame).
- **The marine layer:** a real **bank** (`drawBank`) lying on the water along the horizon, its top billowing from a wrapping table that drifts, thick enough in full fog to swallow the far points and (where a billow rises) the bridge; its lit tops are a cap whose depth varies smoothly (a column-wise ink switch made rectangles at 864×559). Cloud and fog masks fade to their own box edges.
- **The storm:** a dark **overcast deck** (new ink `stormCloud`, dark at every hour so a storm afternoon cannot break burn-in) lowering with the storm, its ragged belly drifting; the fair clouds fade under it.
- **The cypress:** nine stacked, wind-combed pads with lit tufts and shadowed undersides; a two-stemmed gnarled trunk with bark ridges and limbs out to the pads. **Otter** 18×6 (pale head, paws, a shell, feet up; crack, look and roll frames), **seals** 16×6, **hawk** 7×11 (a red-tail). The bluff's grass swathes are sampled on a slant with a dithered edge (thresholded on the lattice they made straight-edged blocks).

**Looked at:** the day's tour (noon, golden, sunset, dusk, night, the fog morning, burn-off), twelve frames a minute apart, a wave frame by frame (contact sheets of the cove), a held storm, full-moon and new-moon nights, night fog, 245×160 and 864×559, the animals at 4–5×.

**Doubts / not done:**
- Burn-in has 3 points of margin on seed 3 at 288×187; the brightest places are the swash's corner by the point and the bridge deck (bright all day and grey-bright under the morning haze).
- Never caught in a frame: the green flash, the whale, the dolphins, the pelican's dive, the surfer riding (all are schedules off `time`; the tests do not pin them).
- At noon the open sea is still mostly one blue between swells; more could live there (more kelp, a second raft of birds).
- The hawk never leaves its post; the otter is legible but small.
- To render a held storm or a chosen night there is no AmbientRender flag. The scratch still-writer used for that is not committed. To make one, add a test that sets `fogOverride`/`stormOverride`, calls `place(dayPhase:day:)`, and writes `FrameImage.rgb(c.pixels, size:, scale:)` with ImageIO.

## THE FIRST IMPLEMENTER'S HANDOFF, AS IT STOOD (history)

### STATE IN ONE PARAGRAPH

The whole scene exists, is registered, and renders every hour of its day. Commit `d7a1ce3` was BUILT (release, no warnings) and its 14 tests RAN: 13 green, ONE RED — `nothingBrightStaysStill` (worst pixel bright in 96% of samples). The handoff commit on top of it carries small edits that were NOT build-verified (a build + test run was in flight when the stop came): the burn-in fixes (palette + waterfall), softer cloud/fog masks, a smoother bend in the cove wave, and a test print of the worst pixel's place. FIRST ACT: `swift build -c release`, fix any slip, then `swift test -c release --filter BigSurTests` and read the `big-sur nothingBrightStaysStill:` line.

### THE DESIGN AS IT STANDS

**One idea carries it:** every pixel is an INK (a `UInt8`, `BInk` in `BigSurPalette.swift`, 108 of them). The land is painted ONCE at init as inks plus a depth per pixel (`BigSurLand.base`, `.depth`). A frame is: build a 256-entry colour table for this moment (`BigSurPalette.fill`), one pass `px[i] = lut[base[i]]`, then the moving things drawn on top through `BSurf` (`put`, `putSea` only over open sea, `putWater`, `putSky`, `putBehind(maxDepth)`, `draw(sprite)`), which test the base ink or depth so rocks and land occlude by themselves. Nothing is blended; clouds and fog are density masks laid by ordered dither.

**Depth ids:** 0 sky · 1 far sea · 2,3,4 headlands far→near · 5 sea · 6 offshore rocks · 7 near cliff + sand · 9 the bluff.

**The view (all in proportions of W×H; `k = min(W/576, H/373)` scales sizes):** horizon at 0.40H. Three far headlands with tips at 0.33W, 0.44W, 0.54W, each rising to the right edge (`heads`, `headRidge`, `headBase`); a far light on the first tip (`lighthouse`); the bridge spans a notch in headland 2 centred 0.70W (`paintBridge`, `bridge`). The near cliff runs from its point at 0.575W to the right edge (`cliffTop`), chaparral cap, buttressed tawny face, the waterfall's cleft at 0.775W (`fall`, `creek`). The cove: sand from `coveX0` = 0.60W to the right edge between `cliffFoot[x]` and `shore[x]` (still-water row per column); jade then turquoise bands below it. Offshore: `stackB` 0.295W, `stackA` 0.365W, `archRock` 0.495W (with `archHole`), `sealRock` 0.265W. The bluff (`fgTop[x]`, 0.805H left to 0.92H right) with three ice-plant mats, the cypress trunk from (0.075W, 0.9H) to `cypressTop` (0.15W, 0.615H), the hawk's post at 0.635W (`post`) and a leaning one at 0.70W.

**The day clock (`BigSur.swift`):** `dayLength = 1200` s. `clock` accumulates `dt`; `dayPhase` = its fraction, `dayIndex` = which day. `place(dayPhase:day:)` is the tests' hook; `fogOverride`, `stormOverride` hold the weather still. Phases: 0–0.03 night · 0.075–0.17 grey marine-layer morning · 0.24–0.47 noon · 0.555 golden · 0.615 sunset · 0.665 dusk · 0.735–1.0 night (`BigSurPalette.stops`). Sun: `BigSurSky.sunArc` = (d − 0.03)/0.602, rising right, setting INTO the sea at about 0.17W at d ≈ 0.632. Moon arc d 0.69 → 0.06 next day, phase over 8 days. Stars turn once a day round `pole` (0.68W, 0.09H). Each day rolls its own weather from its index (`dayRoll`): `fogStrength` (0.62–1), `nightFog` (45%), `stormDay` (22%, d 0.29–0.56), `whaleDay` (60%), `greenFlashDay` (40%). `wind` peaks in the afternoon (whitecaps) and in storms; `swellSize` 0.95 (+0.9 in a storm).

**The sea (`BigSurSea.swift`):** swells are a pure function of time — `travel = 54` s from horizon to her feet, `count = 9` on the water, wave n at `p = (g − n)/count`, row `swellRow(p, x)` (perspective p², a slight tilt); `amp(n)` makes sets. Each rock holds a passing swell back (`bend`, `hold`). A swell crossing a rock's base in `update` calls `burst` (spray: `drops`, fixed pool `dropCap = 320`). The cove wave has period `travel/count` = 6 s (`drawCove`): phase 0–1 it comes in, steepens, breaks at 0.66 and peels along the beach with a curl; 1–2 the white water runs up (`reach`, scalloped by `lace`) and slides back; to 2.76 its sheen dries by dither. Also: whitecaps by wind, the glitter path under sun or moon, far surf flicker on `farShore`, 70 kelp fronds lifting with the swell, 46 foam flecks turning in the cove's `eddy`, the surge in the arch, click rings (`rings`, fixed pool `ringCap = 16`).

**Weather (`BigSurWeather.swift`):** 11 clouds (6 only in storms), 24 fog puffs — 16 the bank along the horizon, 8 spilling seaward off the ridges across the bridge — each with a `threshold` so the bank thins puff by puff as `fog` falls; rain in two crossing squalls; the lighthouse's 5 s flash with a short beam.

**Flora (`BigSurFlora.swift`):** six cypress clumps as ink sprites slid by the gust (`shake` on a click), 7 pampas plumes, poppies (closed at night and in fog) and lupine, `petals` (fixed pool 90: petals, cypress needles, cliff pebbles), `butterflies` (fixed pool 6).

**Life (`BigSurLife.swift`):** sprites as character rows in `BArt`. Mostly schedules read off `time`: otter (31 s round: crack, roll, float; `otterLooks`; `startleOtter` dives it to another of four spots), three seals (one flops in every 131 s), three cormorants, six pelicans every 83 s (bird 3 dives on even passes), whale every 97 s on whale days, three dolphins every 143 s, condor circling over the cliffs, the hawk on the post, a surfer on some cove waves by day, ship or sailboat (430 s crossings), a car on the bridge every 19 s. Six gulls wander on noise and are pushed by the pointer and by clicks.

**Pointer and clicks (`BigSur.pointerClicked`):** stand-in = a monarch (a pale moth at night) trailing the pointer. Click: cypress → gust + needles; bluff → petals + a butterfly; water → splash ring, or the otter dives if within 34k px; cliff → pebbles tumble; sky → gulls scatter, and at night a shooting star (`meteors`, fixed pool 4).

**Draw order:** table pass → stars/sun/moon → meteors → clouds → far life (ship, whale, car) → lighthouse → sea → waterfall → fog → life → flora → rain → the hand.

### AGAINST THE BRIEF, ITEM BY ITEM

**Built AND looked at (frames opened; judged good unless noted):**
- The view at noon, golden hour, sunset, dusk, fog morning, burn-off, night with fog (576×373, seed 4). Reads as the California coast at a glance. Sunset and golden hour are the best frames; dusk with the light flashing and first stars is good.
- Headlands paling into haze, the bridge (small but clearly an open-spandrel arch), tawny cliff, cove, sand, waterfall, stacks, arch rock, bluff with ice plant, poppies, lupine, pampas, cypress, post.
- Swells as dark lines; glitter path; turquoise/jade cove; kelp's amber; the cove wave as a white curved line with white water behind; spray dots at the stacks; whitecaps.
- Pelicans in a line, ship on the horizon, seals as pale shapes, cormorants, condor, gulls, moon with phase, clouds.

**Built but NOT judged in frames:** the wave frame by frame (only single frames seen — the curl, the run-up's lace and the sheen were never watched in sequence); spray "hanging"; swells bending round the stacks; the arch's surge; storm (rain squalls, bigger sets); the green flash (seen once by luck as green pixels at the horizon); the whale, dolphins, surfer, sailboat, car, otter's roll and dive, seal's flop, pelican's dive; a clear starry night (the one night frame had fog); the shooting star; petals, butterfly, pebbles, the hand's monarch; every size but 576×373 (the size test passed, no frame was opened); the latest cloud and fog mask shapes.

**Half-built / known weak:**
- Fog puffs looked like flat rectangles with dithered edges (mask edit made, unseen). The bridge "showing and vanishing" relies on the 8 spill puffs — never watched.
- The otter (13×5) and the post's hawk (5×8) are too small to read; the cypress crown is thin for a tree that frames the view; the trunk is a thin line.
- "Steepening" of open-sea swells is only a thickness step; "surf glowing" at night is just the foam ink's night colour.
- Clouds had a notch between two lobes (mask edit made, unseen).

**Not started:** nothing in the brief is wholly absent. Not done from the bar: `bench` for `update` alone; the twelve-frames-a-minute-apart look; old-vs-new does not apply.

### KNOWN PROBLEMS

1. **Burn-in RED at `d7a1ce3`: 96%.** Traced by reading, not yet confirmed by a run: the waterfall column was lit by day in both its inks and at night in `fall`, with the mist on top. Fixes in the handoff commit: `fall` night/dusk colours dimmed; the fall draws 3 of 7 pixels and leaves the rock showing; the grey-morning light for every `lit` ink dimmed to ×(0.55, 0.57, 0.62) so sand and cliff are bright only from about d 0.19 to 0.61; `turq1` grey key darkened; sunset light a touch darker. The test now prints the worst pixel's coordinates and how many pixels are over 50% — use that to find any next offender. Suspects if still red: the sand (`sand0`), the jade band (`turq1`), the horizon sky band at noon (`sky7` noon lum 0.488, just under), pampas plumes, the hawk's breast, the far light's tower.
2. The grey morning is now dimmer than the frame I judged; look at it again (`--skip 930` below) — if too dark, shorten the bright window another way (the stops) rather than brightening it.
3. `AmbientRender` rotates scenes after 10 minutes: ALWAYS pass `--stay`, or frames past `--skip 600` are a dissolve into another scene.
4. `theFogLiesOnTheWaterInTheMorningAndBurnsOff` asserts the bank covers over 20% of the far headlands at full fog; it passed with the old masks, the softer masks may undercut it.
5. The click-storm test's twin scenes must stay byte-identical before the last click — any new state must be seeded, never time-of-run.

### NEXT STEPS, MOST VALUABLE FIRST

1. Build; run `--filter BigSurTests`; get burn-in under 60% (aim near 45%).
2. Render the tour below and open every frame; fix what reads wrong (fog shapes first, then the grey morning's level).
3. Watch a wave frame by frame at scale 2 (the curl, run-up, sheen); tune `drawCove`.
4. Make the otter and hawk readable (larger sprites, a lighter outline against dark water); thicken the cypress.
5. Look at a storm (`stormOverride` has no render flag — find a storm day by seed, or temporarily force it) and a clear night.
6. Sizes: open frames at `--size 245x160` and `--size 864x559`.
7. `swift build -c release` clean, full `swift test -c release` green, bench, then the 15-line report the brief asks for.

### COMMANDS

```
cd ~/dev/ambient-wt/v2/big-sur
swift build -c release && swift test -c release --filter BigSurTests
B=.build/release
# seed 4 opens at about dayPhase 0.35; --skip S adds S/1200 of a day:
for k in 0 300 330 400 600 860 930 1010; do mkdir -p OUT/$k; $B/AmbientRender --frames OUT/$k/ --scene big-sur --stay --seed 4 --skip $k --seconds 0.2 --every 12 --scale 1 --pointer wander; done
#   0 noon · 240 golden hour · 300/330 sunset (sun on the horizon) · 400 dusk (the light, first stars)
#   600 night · 860–930 the fog morning · 1010 burn-off
$B/AmbientRender --frames OUT/wave/ --scene big-sur --stay --seed 4 --skip 20 --seconds 6 --every 2 --scale 2   # a wave, frame by frame
$B/AmbientRender --bench --scene big-sur --seconds 60        # was 0.295 ms/frame at 576×373 (before fog-mask edits)
```
Look for: the coast reading at a glance; the cove's white line curling and running up the sand; fog as soft banks, not boxes; the bridge visible at noon; nothing but background in no third of the frame.

### TESTS (`Tests/AmbientKitTests/BigSurTests.swift`, 14)

Green at `d7a1ce3`: registered; same seed + hand = same frames; six sizes 245×160 … 864×559 (`itHoldsTogetherAtEverySize`); the clock a pure function of dt; the light's six keys; fog every morning, gone by midday, hiding the far headlands; storms / night fog / whale days over 60 days; the wave runs up the sand and back and breaks white; spray on the stacks; the animals answer the pointer; the otter dives; **the click storm `aClickStormLeavesItWorking`** (400 clicks in 20 s at phases 0.3, 0.1, 0.62, 0.85; pools `dropCap` 320, `ringCap` 16, `petalCap` 90, `butterflyCap` 6, `meteorCap` 4, 6 gulls; then one more click on water / flowers / cypress / sky must change the frames); an hour left alone. RED: `nothingBrightStaysStill` (above). The bar still owes: burn-in green and its number; bench after the last edits; the full suite (`swift test -c release`) was never run on this branch.

### ADDENDUM — the build that was in flight finished after the handoff was written

- **The handoff commit's code BUILDS** (release, `Build complete`, no warning lines; only the STATUS comment changed after that build began).
- **13 of 14 pins green again; burn-in is STILL RED: 92%**, worst pixel at (103, 68) of 288×187, with 1627 pixels over 50%. So the waterfall was not the worst offender (or not the only one).
- **That pixel is the far lighthouse** (x = 0.36W, six rows above the horizon): by day it is the tower's `concrete` ink, and from dusk through the night `BigSurWeather.drawLighthouse` paints `BInk.lamp` there on EVERY frame (`s.put(l.x, l.y, BInk.lamp)` before the flash test). Smallest fix: paint the lamp only during the flash (move that line under the `ph < 0.14` guard, or use a dim ink between flashes), and paint the tower in `concreteShade`. NOT done — the stop came first.
- Then deal with the 1627 pixels over 50%: print or dump the `lit` map (the test has it) to see where they lie; my guess, unconfirmed, is the sand and the lit cliff face, whose bright window is the whole daylight stretch. The aim is the worst pixel under 60% with room to spare.
