# VX-1035 S4 — the lighthouse rework: the unit's record

Branch `vx-1035/lighthouse`, worktree `~/dev/ambient-wt/v2/lighthouse`. Built by a first
agent (cut off by the owner's usage limit, it wrote §1–§7 below as a handoff), then adopted and finished
by an Opus successor, whose record is §0. The STATUS block at the top of
`Sources/AmbientKit/Scenes/Lighthouse/Lighthouse.swift` is kept current with it.

## 0. FOR A LATER READER — the successor's record (Opus, 2026-11-22)

**Adopted** at `30d19ab` (the first agent's handoff commit; tree clean, pushed); merged `origin/main` (the
engine's second edition) with no conflict — the one-line `group = SceneGroup.water` came in with it.

**The first agent's two unverified pins were green** on the first build: burn-in 41% / 52% (with the
hand), the lamp 42% of a turn (bar 45%). The tip built clean. So the successor's work was the look and
the speed.

**What the successor changed, each looked at in rendered frames (old beside new):**
- *Fog banks layered.* The three banks shared one ink, so the two nearer banks' pale rims ran as two
  squiggly lines through one flat slab. Now the far wall is a darker ink (`CoastInk.fog0`, new), a rim
  shows only where its bank stands against the sky or a bank of another tone (tested three rows above
  its top, before the bank is painted), and the rows below every column's top are filled whole. It reads
  as layered banks with lit billowing tops (`CoastFog.drawFar`).
- *Near mist.* The wisps were full-width one-to-three-row dotted lines (they read as scanlines). Now six
  lenses of mist drift over the near water, bigger and quicker nearer the viewer, each a solid core with
  a dithered fringe and a lumpy top, coming in by lengthening as the fog thickens; one too thin to read
  as mist is not drawn; mist only ever lightens what lies under it (`CoastInk.mistOver`: dark water and
  rock take fog1, lit water fog2, crests, foam and lights show through) (`CoastFog.drawNear`).
- *Crest lips a couple of rows thick at any distance.* A fixed lip width in phase meant ~9 rows at the
  viewer's feet: a steep near crest was a 20-row slab of glint. The lip, its shoulder and the wind sea's
  crest line are now per sample row (`rowLip1`, `rowShoulder1`, `rowLip2`), and a slope's own light is
  capped (`slopeCap`) so only the lip and the moon reach the pale inks.
- *The beam on the water.* Facing the viewer it laid a brown smear over the broad near swell backs; the
  near water now uses `CoastInk.litNear` (its weakest light only brightens the blue, warm in the core),
  the far water keeps `litBy`'s warm path to the horizon (a pin counts it). A beam swung along the coast
  lays no light on the water (it only grazes it).
- *The seal* is an outlined 13×5 sprite (lying, or head up looking about) in the tower's greys, paler than
  its rock; it was a ten-pixel lump in rock inks nobody could name.
- *The moon's after-glow* fades as a rate in `dt` (it was a fixed fraction per `update` call: plan §5,
  "Speed").

**Performance (VX-1002).** `AmbientRender --bench --scene lighthouse --stay --seed S --skip T --seconds 15`,
the minimum of four alternating runs of the final build beside main's, on a shared Mac in a quiet
window (koi read 0.395 ms beside them, its quiet figure):

| Moment | main (`v1.0`'s lighthouse) | this branch |
|---|---|---|
| the opening, seed 1 | 0.91 ms/frame | 0.55 |
| fog, seed 7 at 120 s | 0.93 | 0.58 |
| a squall, seed 3 at 545 s | 0.82 | 0.64 |

`update` alone: 0.005–0.006 ms a call on both (plan §5's bar is 0.25). What did it, beyond the first
agent's pass: the march samples near rows only every 2nd–4th screen row, at most ~1.6 m of water apart
(`CoastSea.rowKeep`; the lips are widened to half a stride so no crest slips between samples; frames
looked at beside the old stride: indistinguishable); the march's per-pixel path (foam and the moon path)
runs row by row and only the rows that need it go per pixel (pixel-identical, checked byte for byte on
twelve squall and moonlit frames); the squall deck's dither is a table of integers; the fog banks fill
whole rows; the ship's lights are a kept scratch array (the one allocation a frame had). Tried and
dropped: a SIMD4 shading of whole column groups (Swift's generic SIMD conversion made it three times
slower) and an unrolled four-pixel store (no gain). What is left: the march itself is ~57% of a frame
(~125 marched rows, ~10k column-group steps, ~73k pixels a frame), the palette pass ~12%, the white
water on the rocks ~5–7% in a squall. **The squall moment is still about 0.04 ms over the ~0.6 bar.**

**The bar, item by item.** Plainly better at a glance at dusk, deep night, fog and storm (frames opened
old beside new, at 576×373, 490×319, 600×400 and 480×310). The click-storm pin
`aStormOfClicksLeavesTheHornAnswering` (400 clicks over 20 simulated seconds in clear weather, fog and a
squall; then one more click changes 6,700–10,500 pixels over six frames; spray ≤ 900 drops, smoke ≤ 20
puffs, the flock and the rain pool fixed). It cannot be red on old: the old horn answered every click
(each restarted it) and its rings were bounded by their ten-second life, so the lighthouse had no click
bug. Burn-in 41% (no hand) / 52% (the scripted hand), bar 60%. `swift test -c release`: 413 tests in 47
suites green; the build prints no warning.

**Doubts and what is not done.**
- The squall's 0.64 ms (above). Further cuts would have to come from the march's structure (wider
  column groups far out, or a flat fast path for the farthest rows), each a change to the look to be
  judged by eye.
- The lens coming round to face the viewer: the shaft fades out as a short dithered stripe running up
  to a top corner for about half a second before the flare takes over. Physically right (that is where
  a beam aimed at you projects), and brief; left as it is.
- The seal is still only 13 px: it reads as a pale animal on the rock up close, as a pale fleck from
  across the room. The fishing boat is ~13 px (a lit wheelhouse and a mast lamp) — right for its distance.
- Lightning, the Milky Way, the horn's three pulses and the gulls lifting were all watched in frame
  sequences and read well; no pin covers lightning, the Milky Way or the seal's drawing.

## 1. THE FIRST AGENT'S BRIEF, VERBATIM (the successor's brief too)

> You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.
>
> WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/lighthouse`, branch `vx-1035/lighthouse`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter LighthouseTests`.
>
> THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Commit and push after every piece — a first improved-and-working commit EARLY. Keep a STATUS block comment at the top of `Lighthouse.swift` — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.
>
> READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar; §6 row S4 is your unit; §7 your rules); `notes/plan.md` §3.1 (the scene contract) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then every file in `Sources/AmbientKit/Scenes/Lighthouse/` and `Tests/AmbientKitTests/LighthouseTests.swift`. For the house style of pixel art look at `Sources/AmbientKit/Scenes/City/` (palette, sprites) and at the owner's favourite, `Scenes/Valley/` (how weather and light change a scene).
>
> YOUR UNIT — S4, the lighthouse (`lighthouse`, colour). The owner: "I think that lighthouse and waves both need a little more work to look good but i like the concept of both a lot." Render it first (`AmbientRender --frames dir/ --scene lighthouse --seed 7 --skip 120 --seconds 12 --every 72 --scale 1 --clock 21:30`) and look: today it is muddy — blue-grey noise bands across the whole frame, the tower and headland hard to find, the beam a short wedge, the foghorn's rings reading as stray interface circles, the sea a flat dark slab. Rework the PICTURE (keep the concept: a night coast, the sweeping beam, the pointer as a small boat's lantern):
> - Composition a child could name: a rocky headland on one side with a tall white-and-red banded tower and a keeper's cottage with one lit window, crisp against the sky; open sea across the rest; a clear horizon.
> - The beam is the star: a long warm shaft that visibly sweeps round, brightening as it swings toward the viewer, lighting spray, fog and the wave crests it crosses, with a slow glow on the lantern room.
> - The sea is alive in layers: far swells as banded lines, mid swells with real crests, breakers that hit the rocks in bursts of white spray and drain back in runnels; a moon path that glitters and breaks with the swell.
> - Sky and weather: a moon that crosses and changes phase, stars, cloud banks, fog that rolls in and thins (drawn as soft dithered bands, not noise), a squall with rain now and then, a clear night with the Milky Way.
> - Life: a ship's lights crossing the horizon, a fishing boat, gulls at dusk, a seal on the rocks, the keeper's window, the pointer's boat lantern bobbing on the swell; a click sounds the horn — show it as something of the scene (the lamp flaring, birds lifting), not interface rings.
> - Pixel art means it (plan §5): a small deliberate palette, hard pixels, dither or band instead of smooth ramps, dark outlines on the tower and rocks.
> - Performance (ticket VX-1002 rides here): this was the heaviest scene, about 0.9–1.2 ms a frame. Measure with `AmbientRender --bench --scene lighthouse --seconds 60`, profile the hot loops, cache static layers, and land at or under about 0.6 ms a frame at 576×373 with no per-frame allocation.
> - Plan §5's click-storm bar (400 clicks over 20 simulated seconds, then one more still visibly answers; lists bounded) and the "full, never empty" line apply; the burn-in pin must stay green.
>
> RULES: touch ONLY `Sources/AmbientKit/Scenes/Lighthouse/` and `Tests/AmbientKitTests/LighthouseTests.swift` (the scene's `name` stays `lighthouse`). The engine's `SceneGroup` is not on main yet: do not declare `group`. Headless only: `swift build`, `swift test`, `AmbientRender`; never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render frames, open the PNGs with the Read tool, again and again, old beside new, at dusk, deep night, fog and storm; it must be plainly better at a glance.
>
> FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what it looks like now; the pointer and click answers; bench ms/frame before and after; the burn-in number; the click-storm pin's name; what you could not do or doubt.

(The only file written outside those two paths is this handoff, at the coordinator's word.)

## 2. The design as it stands

*§2–§7 are the first agent's handoff as it stood at `30d19ab`, kept as written. Where they differ from §0,
§0 is the truth: the fog (§2's `CoastFog.swift` bullet), the seal, and every open item of §3–§5 were
taken up there.*

**Composition.** Drawn for a headland on the RIGHT and mirrored at the last pass for half the seeds
(`mirrored`). The horizon is at 43% of the height. A dark rocky headland of flat-shaded facets runs in from
the right edge to a point at about 57–62% of the width; on its knoll stands a tall tower (lamp at 13.5% of
the height, about 100 rows tall at 373), five bands white-red-white-red-white, a 1-pixel dark outline down
both sides, an iron gallery and rail, a glass lantern room, a red dome; behind it the keeper's cottage,
white walls, a red roof, a chimney, one window. Open sea across the rest, one dark row of far water on the
horizon under the sky's lighter glow band.

**Indexed painting.** Every layer paints an INK (a palette slot, one byte) into `CoastFrame`; one pass at
the end turns inks into colours through a 256-entry LUT (`refreshPalette`, rebuilt only when night, moon,
storm or lightning step). Light is ink-to-ink tables (`CoastInk.litBy` levels 1–3, `litBehind` for a shaft
passing behind the land), so the beam only ever brightens and stays on-palette. 42 inks (`CoastInk.count`).

**Files.**
- `Lighthouse.swift` — the scene: cycles (night 24 min, weather clear→building→squall→clearing, fog level
  from noise), the horn, lightning (`strike`, `drawBolt`), the pointer's boat (`drawBoat`, `drawLantern`),
  the draw order, the palette pass. STATUS block at the top.
- `CoastInk.swift` — inks, the `litBy` tables, the two palettes (`dusk`, `night`), moon and storm weights.
- `CoastLand.swift` — camera (`CoastCamera`, perspective in metres), the headland sprite, tower and cottage.
  The walls are part of the static sprite; `paintWalls(litSide:)` repaints them only when the moon changes
  side. `blit` is row-major over per-row runs. `sealRock` is the biggest skerry's top.
- `CoastSea.swift` — the perspective march (two Gerstner trains, sets, occlusion), kept from the first
  edition and retuned: `shadeBase` 2.7→1.7, `tiltGain` 38, crest lips for both trains, `rowBand` (the far
  swells as creeping banded lines), a boosted moon path, `caps` (tabled whitecap noise), every other sample
  row near the viewer (`nearFrom`), `faceW` 64. `drawSurf` (white water on the rocks, runnels) is untouched.
- `CoastBeam.swift` — the lens (`period` 13–17 s, `theta` with cached sine/cosine), `pulse` (the horn),
  `glow = max(flare, pulse² · 0.85)`, `drawLamp`, `drawShaft` (a long quad, `tilt` 0.011, reach 1400 m,
  leaving from the glass edge, three banded levels), `drawOnWater`, `drawFlare`, `light(X:z:lim:)`.
- `CoastFog.swift` — REWRITTEN: three banks behind the headland (`drawFar`, before the land blit: flat
  fills, a billowing top from a periodic profile table, a pale rim, two rows of ordered-dither fringe, a
  stepped dither skirt on the far water) and thin half-tone wisps in front (`drawNear`).
- `CoastSky.swift` — bands, stars (denser), the moon and its phase, clouds, the squall deck, the ship;
  NEW: `milky` (the Milky Way, shown when night is deep, the moon low/thin, no storm or fog).
- `CoastLife.swift` — spray (cap 900), gulls (`startle` replaces the rings' `hear`; `crying`), rain,
  smoke; NEW `CoastSeal`, `CoastTrawler` (the fishing boat). `CoastRings` is DELETED.

**The hand.** The pointer is a boat's lantern on the swell (`seaSpot` keeps it on open water). A click
moves the boat there and sounds the horn: `beam.pulse = 1` at once and twice more 1.1 s apart, every gull
answers (perched ones lift, wheeling ones climb flapping hard and turn pale), the seal dives with a splash
and climbs back after 22–45 s. The horn also sounds by itself in fog above 0.55.

## 3. Against the brief, item by item

| Item | State |
|---|---|
| Composition: headland, banded tower, cottage, clear horizon | BUILT AND LOOKED AT — good at a glance in every frame opened (seeds 3, 7, 11; dusk, night, fog, squall) |
| The beam: long warm shaft, sweeping, brightening toward the viewer, lighting fog/spray/crests, lamp-room glow | BUILT AND LOOKED AT — the shaft runs out of the frame, flares facing the viewer, gold glitter on crests. The lamp-room thresholds were changed in the last commit and NOT looked at since |
| Sea in layers: far banded lines, mid crests, breakers and runnels, moon path | BUILT AND LOOKED AT — far lines, crest lips, glittering moon path all read. Breakers/runnels are the first edition's `drawSurf`, seen bursting white on the point; not reworked |
| Sky and weather: moon and phase, stars, cloud banks, banked fog, squall with rain, Milky Way | Moon, stars, fog banks, squall: built and looked at. Clouds: lighter ink, seen, still small and few. Milky Way and lightning: BUILT, NEVER SEEN in a frame |
| Life: ship, fishing boat, gulls at dusk, seal, keeper's window, boat lantern, horn as scene | Ship, gulls, window, lantern: seen. Fishing boat and seal: BUILT, NOT judged up close (too small in the sheets to tell). Horn: built, pinned by tests, never watched as an animation |
| Pixel art: small palette, hard pixels, outlines | Tower and cottage: yes, looked at enlarged. Rocks: first edition's facets, no outline (a dark outline does not show on a dark sky; the turf line and lit rim carry it) |
| Performance ≤ 0.6 ms | PARTLY. On a loaded Mac: 2.1 ms before, 0.84–0.99 ms after, with `koi` reading 0.57–0.66 there (koi is 0.40 quiet), so about 0.6 ms equivalent. NOT measured on a quiet machine. No profiler was used |
| Click storm | PIN WRITTEN AND GREEN on an earlier build: `aStormOfClicksLeavesTheHornAnswering` (three states: clear, fog, squall) |
| Full, never empty | Mostly. The bottom quarter of the sea is flat dark between swells in some frames |
| Burn-in pin | RED at the last completed run (75% without the hand, 59% with). A fix is committed and UNVERIFIED (§4) |

## 4. Known problems, and what is unverified (as the first agent left them; each taken up in §0)

1. **The tip commit's build is unconfirmed.** The last completed test run compiled everything up to and
   including the shaft-origin change. After it only constants changed (four palette hex values in
   `CoastInk.swift`, three thresholds in `CoastBeam.drawLamp`); the test run for those was stopped mid-build
   at the handoff. It very probably compiles; nobody saw it do so.
2. **Burn-in (`nothingBrightStaysStill`) was RED**: worst pixel 75% (no hand), bar 60%. Traced by reasoning,
   not by finding the pixel: `foamDim` had been raised to luminance 0.62, so the lace and runnels that sit
   on the same waterline pixels wave after wave counted as bright. The committed fix pulls `foamDim` and
   `crest` under 0.5 in both palettes. If it is still red, print the worst pixel's coordinates in the test
   and look at what is there (candidates: `foam` on the rocks in `drawSurf`, the lamp room).
3. **`theLampPulsesWithTheSweepAndFlaresTowardTheViewer` was RED** at 46% (bar: under 45%). The committed
   fix narrows the lamp core to `c > 0.52` and the lens bar to `c > 0.25`; unverified. The earlier cause
   (the shaft's quad starting on the lamp and lifting the glass to a bright ink) is fixed and was verified
   (80% → 46%).
4. Whitecap lace under a crest read as rectangular dotted patches in an enlarged crop; `faceW` was cut from
   120 to 64 to keep it near the crest. Not looked at since.
5. The squall frame is dark overall; readable, but worth another look with the lighter cloud ink.
6. The near fog wisps were first bold lavender stripes across the water (wrong); now thin half-tone. The
   thin version was seen only in passing.
7. A beam swung away from the viewer shows as a dim mauve band (`warm1`); `warm1` was warmed slightly in the
   last commits, not looked at since.
8. The scene was only ever rendered at 576×373. `itHoldsTogetherAtEverySize` passed on an earlier build, but
   no frame at 490×319 or 600×400 was opened.
9. `swift test -c release` (the whole suite) was never run on this branch.

## 5. Next steps, most valuable first (as the first agent left them; done, see §0)

1. `swift build -c release 2>&1 | grep -E "error|warning"` — confirm the tip builds with no warning.
2. `swift test -c release --filter LighthouseTests` — expect the two pins of §4.2 and §4.3 to be the only
   doubts. Fix them (never by loosening the 60% bar).
3. Render and LOOK (§6): a fog frame, a squall frame, a clear moonless deep night (the Milky Way), a frame
   with the fishing boat out, the seal enlarged, 490×319.
4. Watch the horn: render a short GIF with `--pointer wander` and see the three pulses and the gulls lift.
5. Bench on as quiet a machine as you can get, beside `koi`; if over 0.6 ms, the suspects in order are the
   sea march (`CoastSea.draw`), `CoastBeam.drawOnWater`, `prepare()`, the palette pass.
6. Fill the bottom quarter of the sea (a little chop near the viewer, or a third, short wave train).
7. Bigger cloud banks; then the whole suite, the STATUS block, the 15-line report of the brief's FINISH.

## 6. The render commands I used, and what to look for

```
cd ~/dev/ambient-wt/v2/lighthouse
B=.build/release
# the brief's reference moment (it is a FOG moment for seed 7: the banks must stand behind a crisp tower)
$B/AmbientRender --frames DIR/ --scene lighthouse --seed 7 --skip 120 --seconds 12 --every 36 --scale 1 --clock 21:30
# a spread a minute apart with the scripted pointer (seed 3 meets fog, dusk, a clear night and a squall
# inside nine minutes; the default config rotates to another scene after ten minutes — ignore that frame)
$B/AmbientRender --frames DIR/ --scene lighthouse --seed 3 --skip 30 --seconds 540 --every 720 --scale 1 --clock 21:30 --pointer wander
$B/AmbientRender --frames DIR/ --scene lighthouse --seed 11 --skip 200 --seconds 400 --every 1440 --scale 1 --clock 23:30 --pointer wander
$B/AmbientRender --bench --scene lighthouse --seconds 120 ; $B/AmbientRender --bench --scene koi --seconds 120
```

`--clock` does not set this scene's night (it keeps its own 24-minute cycle); weather and fog cannot be
forced from the command line — tests use `forcedFog` and `forcedStorm`. Look for: the tower readable in one
glance in every frame; the shaft reaching the frame's edge; fog as shapes with rims, never grain over the
picture; crest lines and the moon path on the water; nothing bright that sits still. The first edition's
frame for comparison is the brief's command run at tag `v1.0`.

## 7. Tests (`Tests/AmbientKitTests/LighthouseTests.swift`, 19 tests)

Green at the last completed run: registration, determinism, the Director, either side, every pixel an ink,
three sizes, the beam's sweep, the shaft's swing, the banded tower (`theTowerIsBandedWhiteAndRedAndNeverBrightInItself`,
replacing `theTowerStaysDim`), the beam on water and spray, the breakers, the boat's lantern, the boat on
water, the horn (`aClickSoundsTheFoghornTheLampFlaresAndTheGullsLift`, `theHornFlaresTheLamp`, replacing
the two ring tests), the click storm (`aStormOfClicksLeavesTheHornAnswering`), `leftAloneTheNightTurns`.
Red at the last completed run, fixes committed and unverified: `nothingBrightStaysStill` (both arms count;
the no-hand arm was the red one), `theLampPulsesWithTheSweepAndFlaresTowardTheViewer`.
Still owed against the bar: the burn-in number green, the whole suite, a quiet bench, frames at other sizes.
No pin covers lightning, the Milky Way, the seal's draw or the fishing boat.
