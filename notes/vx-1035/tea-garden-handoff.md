# tea-garden — handoff to a successor (VX-1035, row N3)

Branch `vx-1035/tea-garden`, worktree `~/dev/ambient-wt/v2/tea-garden`. Written when the first agent was stopped by the usage limit, about an hour in. Read this whole file, then the STATUS block at the top of `Sources/AmbientKit/Scenes/TeaGarden/TeaGarden.swift`, then the files it names.

## THE BRIEF I WAS GIVEN, VERBATIM

You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.

WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/tea-garden`, branch `vx-1035/tea-garden`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter TeaGardenTests`.

THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Land a first rough-but-working commit EARLY (the scene builds, is registered, draws the garden with the year clock turning) and push; then commit and push after every piece. Keep a STATUS block comment at the top of your scene's main file — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.

READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar — "Detail is the bar", "Pixel art means it" and "Speed" are yours; §6 row N3 is your scene; §7 your rules); `notes/plan.md` §3.1 (the scene contract: `AmbientScene`, `ColorCanvas`, `RGB`, `AmbientEnvironment`) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then study `Sources/AmbientKit/Scenes/Valley/` (the owner's favourite: how a year runs — `yearPhase`, the weather system, snow that settles and melts, the tree's year), `Scenes/City/` (the house style for pixel art: a deliberate palette, sprites drawn pixel by pixel in code, cached layers) and `Scenes/Bonsai/` (her other favourite). Do not edit any of them; copy what you need into your own folder.

YOUR SCENE — N3, `tea-garden` (type `TeaGarden`, colour PIXEL ART, a traditional Japanese garden through the four seasons). The owner: "flowers blooming and a garden throughout the year might be cool (or a traditional japanese garden going through the seasons might make a nice seasonal addition)". One garden, seen from a low veranda's-eye view, a year passing in about 20 minutes with day and night crossing it:
- The garden: a still pond with koi (seen as moving colour under the surface and the odd rising mouth) crossed by an arched vermilion bridge whose reflection wobbles; a stone lantern on the bank (lit at dusk); a great maple leaning over the water, a weeping cherry, a cloud-pruned black pine, a stand of bamboo that sways and clacks, clipped azalea mounds, moss; a bed of raked white gravel with three stones (its rake lines renewed now and then by an unseen hand); stepping stones; a bamboo water spout (shishi-odoshi) that fills, tips with a splash and rocks back; a tea house corner with a paper lantern and a wind chime that swings; a wall with a tiled roof and far hills beyond, a pagoda roof among distant trees.
- SPRING: plum then cherry blossom opening in stages to a full pink cloud, petals drifting down, settling on the gravel, the moss and the pond where they raft together and slide on the wind; azaleas flaring magenta; fresh maple leaves unfurling red-tipped; a bush warbler; spring rain making rings; a carp streamer on a pole for a few days.
- SUMMER: deep layered greens, irises along the water, lotus and water lilies opening by day, hydrangeas blue in the rainy season with steady rain dripping from the eaves and a frog on a stone, then high summer — cicada heat, dragonflies, a heron standing in the shallows and striking, fireflies over the pond at dusk, a paper lantern festival night with lanterns floated on the water, a distant firework or two.
- AUTUMN: the maple turning from the top — green to gold to orange to deep crimson — the whole garden lit by it; leaves letting go to float on the pond and scatter on the raked gravel; the full harvest moon reflected in the pond, pampas grass, a persimmon tree hung with orange fruit and a crow that takes one, morning mist over the water, the first cold rain.
- WINTER: snow falling quietly and settling in caps on the lantern, the bridge rails, each pine bough (tied up with rope cones, yukitsuri) and each stone; the pond rimmed with ice, the koi slow shadows below; bare branches inked against grey sky; a red camellia blooming in the snow and dropping one flower; a wagtail; the tea house window warm; then the thaw, dripping, and plum blossom on bare wood.
- The pointer: the koi gather under it; the heron and small birds flush from it; a breath of it stirs the wind chime and the petals. A click: on the pond a pebble's rings (or a crack in winter ice that refreezes), on the gravel a ripple mark the rake later smooths, on the cherry or maple a shake that drops petals, leaves or snow, on the water spout it tips. Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, in summer and deep winter, then one more still visibly answers; every list bounded, old things making room.
- The bar (plan §5 and `notes/plan.md` §4): each season its own world with gradual turns between; full, never empty; pixel art that reads from across a room (dark outlines, two or three shades per thing, a deliberate palette per season); nothing bright stays still (copy `nothingBrightStaysStill` from `Tests/AmbientKitTests/SceneTests.swift`; the white gravel and winter snow are the dangers — keep them shaded, dappled by moving leaf-shadow and cloud-shadow, and test deep winter on its own); the same seed builds the same scene; right at any size from about 245×160 to 864×559 (lay out in proportions, test several sizes); at or under about 1 ms a frame offscreen at 576×373, no per-frame allocation (cache static layers); `update(dt:)` cheap and the year a pure function of accumulated `dt` — never the system clock, never frame counts. Tests need a way to place the year (an internal property or initialiser, as the valley's tests do); pin each season's signature.

FILES: only `Sources/AmbientKit/Scenes/TeaGarden/` (split by concern — layout, plants, water, weather, life, palette — no file much over 500 lines), `Tests/AmbientKitTests/TeaGardenTests.swift`, and ONE line `        TeaGarden.self,` between the markers in `Sources/AmbientKit/SceneRegistry.swift`. `static let name = "tea-garden"`. The engine's `SceneGroup` and `title` are not on main yet: put the comment lines `// GROUP: seasons` and `// TITLE: Tea garden` in your main file's header and do not declare `group` or `title`.

RULES: headless only: `swift build`, `swift test`, `AmbientRender` (PNG frames: `--frames dir/ --scene tea-garden --seed N --skip S --seconds S --every N --scale 1`); never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render every season by day, dusk and night and each turn between; open the PNGs with the Read tool, again and again; each season must be recognisable at a glance and lovely.

FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what each season shows; the pointer and click answers; bench ms/frame; the burn-in number per season; the click-storm pin's name; what you could not do or doubt.

## The design as it stands

**Indexed pixel art, the valley's idiom.** Every layer paints INKS (`TG.…`, 109 of them, `TeaGardenInk.swift`) into a byte frame (`TGFrame`); one LUT pass at the end of `draw` turns inks into colours. A season is a palette and the hour is a palette (`TeaGardenPalette.swift`): summer is written whole, spring/autumn/winter as lists of what they change; `seasonMix` blends two neighbours; `light` (0 day, 1 dusk, 2 night) mixes day → dusk → night by formula, sky and cloud inks by their own dusk/night tables, the EMISSIVE inks (sun, moon, star, paperLit, lampGlow, glow, glowCore, fire0–2) untouched by the hour. Overcast greys the sky and dims the land.

**The clocks** (`TeaGarden.swift`). `time` accumulates `dt`; `yearPhase = (yearStart + time/1200) mod 1`, `dayPhase = (dayStart + time/96) mod 1`; nothing reads the system clock or counts frames. `init(size:seed:year:day:)` (internal) places the opening — the tests' and renders' door; `init(size:seed:)` takes the seed's own. It warms up 60 simulated seconds before zero. `dayFraction = 0.40 + 0.07·cos(2π(yp − 0.375))` — daylight is UNDER HALF of every day on purpose: that is the burn-in lever for the sky, the white gravel and the snow (rail 8). Lamps burn from dusk through the first 56% of the night only (`lampsLit`), for the same reason.

**The year, by `yearPhase`** (0 = winter's very end; seasons are quarters: spring 0–0.25, summer 0.25–0.5, autumn 0.5–0.75, winter 0.75–1):
plum blossom 0.925 → 0.075 · cherry buds 0.06, opening 0.10–0.135, full to 0.175, fallen by 0.23, in leaf from 0.19 · maple unfurls red-tipped 0.07–0.20 · azaleas 0.15–0.285 · irises' flags 0.235–0.345 · hydrangea 0.235–0.42 · rainy season 0.26–0.33 (`TGWeather.wetThreshold`) · lotus pads 0.20–0.68, flowers 0.31–0.50 by day · pampas plumes 0.47–0.83 · maple turns from the top 0.50–0.66 (gold → orange → crimson by each cell's `order`), falls 0.655–0.775 · harvest moon 0.535–0.615 · persimmon fruit 0.53–0.88 · autumn morning mist 0.52–0.77 · cold 0.755–0.945, snow cover 0.775–0.96, ice 0.80–0.95 · yukitsuri 0.735–0.998 · camellia 0.77–0.998 · thaw drips 0.92–0.99.

**The composition** (all in canvas fractions, `TGGeo` in `TeaGardenLayout.swift`; `u` = one design pixel, 1 at 576×373). Sky to 0.345H; far blue hills and a line of distant trees with a three-roofed pagoda at 0.39W; a tiled plaster wall 0.345–0.425H across to 0.83W; moss below. Left edge: bamboo (0–0.08W). The great maple: trunk from (0.06W, 0.65H) leaning right, twelve flat tiers of foliage over 0–0.37W, 0.10–0.44H. Plum at 0.385W. Cloud-pruned pine at 0.53W (six pads). Persimmon behind the wall at 0.635W. Weeping cherry at 0.732W. Tea house corner from 0.755W (roof), post at 0.815W, shoji, veranda at 0.588H; paper lantern at 0.782W and wind chime at 0.905W under the eave. Pond: a wobbling ellipse centre (0.44W, 0.71H), radii (0.33W, 0.135H), with an islet at (0.455W, 0.662H) carrying the stone lantern (0.475W) and a mound; the arched bridge from the left bank (0.125W) to the islet (0.405W), feet at 0.668H. Clipped mounds along the far bank; camellia at 0.782W; hydrangea at 0.918W. The water spout on the pond's right rim at (0.775W, 0.705H). Raked gravel bed: an ellipse centre (0.80W, 0.985H) radii (0.30W, 0.25H) with three stones (`tgGravelStones`). Stepping stones along the bottom left; pampas at (0.045W, 0.885H); irises on the near-left rim.

**Files** (`Sources/AmbientKit/Scenes/TeaGarden/`):
- `TeaGarden.swift` — the scene: clocks, `update`, pointer and click, `draw`'s order, the gravel's rake and marks, the moon's road.
- `TeaGardenInk.swift` — inks, `TGKind` (what a backdrop pixel is), `TGFrame` (plot, stroke, disc, the shaded outlined `blob`), `reflected` and `shaded` ink tables.
- `TeaGardenPalette.swift` — the four palettes and the hour.
- `TeaGardenLayout.swift` — `TGGeo`; `TGGarden`: the BACKDROP painted once (`base` inks, `kind`, `snowAt` = cover at which snow settles on a pixel, `rim` = 0 pond middle … 255 edge), `pondSpans`, `rakeLines`.
- `TeaGardenBuilt.swift` — tea house, stone lantern, the bridge (a pixel list drawn over the pond each frame).
- `TeaGardenPlants.swift` — crowns as CELLS (`TGCell`: pixel, shade, `jit`, `order`) painted per frame from the year; the year's curves are the static funcs (`cherryBloom`, `mapleLeaf`, `mapleTurn`, …); the wood and evergreens go into the backdrop.
- `TeaGardenGrasses.swift` — bamboo, iris, pampas, yukitsuri.
- `TeaGardenWater.swift` — mirror, ice, koi, rings, cracks, floaters, lotus, bridge + reflection, the spout's state machine.
- `TeaGardenWeather.swift` — weather as a pure function of time and year; sky bodies and clouds; rain, snow and eave drips drawn straight from the clock; the mote pool; litter; mist; moving cloud shadow.
- `TeaGardenLife.swift` — lamps, paper lantern, wind chime, the hand's stand-in. NO CREATURES YET.

**Bounded lists (all rings: a new one takes the oldest's place):** `TGWater.ringCap` 28, `clickRingCap` 14, `crackCap` 96 (cracks fade from 9 s and are gone at 14 s), `floaterCap` 150; `TGWeather.moteCap` 260, `litterCap` 420 (litter lives 150 s); `TeaGarden.markCap` 16 (gravel marks, 90 s or until the rake passes).

## State at handoff

- Tip before this commit: `cd60004` — builds clean in release, registered, renders (the first three frames above came from it).
- After it, uncommitted until this handoff commit: one round of visual fixes (the mirror as horizontal dashes, calmer ice, snow caps with a blue-grey upper edge, a larger lantern, curved cherry whips, larger koi) — that round BUILT without errors or warnings in the grep and its spring and winter frames were opened; then `gatherPond()` — read over by eye and it looks right, but its release build was still running when I was told to stop, so it is NOT confirmed to compile; and the test file, never compiled.
- If the tree does not build, the cause is in `TeaGardenLayout.swift` (`paintPond` / `gatherPond`) or the test file, nowhere else.
- Nothing was ever benched. No `swift test` was ever run on this branch.

## Built AND looked at (frames opened and judged)

Only four frames were ever opened, all at 576×373, by DAY, ×2 scale: spring (seed 314, yp ≈ 0.15), autumn (seed 4, yp ≈ 0.63), winter (seed 216, yp ≈ 0.87), and spring again after the fixes.
- Spring by day: GOOD. Reads at once as a Japanese garden: pink weeping cherry, maple with red-tipped fresh leaves, pagoda, cloud pine, red bridge, koi, lantern, gravel with rings round the stones.
- Autumn by day: GOOD, the best frame — maple all orange and crimson in tiers, cherry gold, persimmon orange behind the wall, pampas plumes.
- Winter by day: reads as winter (grey sky, snow field, bare maple with snow along the boughs, yukitsuri over the pine, camellia, ice ring with open water and koi). After the caps fix the mounds and stones show caps.
- The water after the mirror fix (horizontal dashes instead of a checker mesh): reads as water.

## Built but UNJUDGED (never seen in a frame)

Summer entirely (irises, hydrangea, lotus, rain, eave drips). Dusk and night in every season: lamps, lit shoji, the lantern's halo and its light on the water, stars, the moon and its phases, the moon's road, the harvest moon. Rain streaks, snowfall close up, mist, cloud shadows in motion. Petals and leaves falling, litter, rafts on the pond. Rings, cracks, gravel marks. The spout tipping. Any size but 576×373. The turns between seasons. The hand's stand-in. The paper lantern and chime in motion.

## The last edit — CHECK IT FIRST

The winter frame showed the stone lantern's body painted over by ice: `pondSpans` were gathered before the lantern, stones and islet were painted. The fix (in the handoff commit) moves the gathering to `TGGarden.gatherPond()`, run after everything is painted, from `kind == pond`. See "State at handoff" below for whether this compiled.

## Not started (against the brief)

- SPRING: the bush warbler; the carp streamer on a pole (inks `streamRed`, `streamBlue` exist; planned behind the wall at about 0.60W, yp 0.19–0.24).
- SUMMER: the frog on its stone (the stone is in the backdrop at (0.262W, 0.795H); ink `frog`); cicada heat; dragonflies (ink `dragon`); the heron standing and striking (planned at about (0.62W, 0.78H); ink `birdWhite`); fireflies over the pond at dusk (inks `glow`, `glowCore`; planned yp 0.27–0.40); the festival night with lanterns floated on the pond and a distant firework (inks `fire0–2`; planned yp 0.43–0.46, at night).
- AUTUMN: the crow that takes a persimmon (`TGPlants.fruitLeft` is the hook: draw only that many).
- WINTER: the wagtail.
- POINTER: the heron and small birds flushing from it (no birds yet).
- "Bamboo clacks" is only sway.

## Known problems and what looked wrong

1. The spout is small and reads as a few green sticks; it needs a bigger, clearer drawing (arm, pivot posts, a pale stone basin).
2. The weeping cherry in winter read as a harp of straight vertical lines; curved whips of varied length were written (`strands`, `whipX`) but NOT looked at.
3. The koi are small; enlarged once (13–19 u), not re-judged.
4. The moss between wall and pond is a large flat green; cloud shadows are blocky 4-px patches. Judge in motion.
5. The winter snow field is very flat white when nothing shades it.
6. The stone lantern was enlarged (about 47 u tall); its snow cap is 1–2 px (`depthFor`).
7. Per-frame allocations to remove: array literals in `TGLife.drawHand`, in `TGPlants.drawYukitsuri` (`[-0.85, …]`), in `TeaGarden.drawGravel` (`[3.5, 7.0]`), and the `[TGRow]` arrays passed to `paint`/`paintOver` in `TGPlants.draw`.
8. `TGPlants.paint` has an unused `fromTop` parameter; `TGLife.drawLamps`/`drawHangings` take parameters they ignore. Check for build warnings.
9. `TeaGarden.update`'s camellia block has a leftover no-op `(q.y - q.y)` and an unneeded `if let q`; tidy it.
10. The palette is 109 inks, well over plan §4's "roughly 16–32" (the valley has 61 and was accepted); say so in the report.

## Next steps, in order

1. `swift build -c release`; fix what the last edit broke, if anything. Then `swift test -c release --filter TeaGardenTests`: the test file HAS NEVER BEEN COMPILED OR RUN. Expect compile errors and thresholds that need tuning (the pixel counts in the season tests are guesses).
2. Look at frames: every season by day, dusk and night, and the turns (commands below). Fix what is wrong before adding anything.
3. The creatures and incidents, most telling first: fireflies and the festival night (summer nights are empty without them), the heron, the frog in the rain, the crow and the persimmon, the wagtail, the warbler, the carp streamer, dragonflies. Each flushes from the hand where the brief says so. Put them in `TeaGardenLife.swift` (split it if it passes about 500 lines).
4. The spout redrawn; the koi judged.
5. Bench (`AmbientRender --bench --scene tea-garden`), remove the per-frame allocations, bring it to about 1 ms a frame at 576×373.
6. Burn-in numbers per season from the test's printed lines; the click storm in summer and deep winter.
7. Update the STATUS block; finish per the brief's FINISH paragraph.

## Render commands

```
cd ~/dev/ambient-wt/v2/tea-garden
B=$(swift build -c release --show-bin-path)
$B/AmbientRender --frames /path/out/ --scene tea-garden --seed N --skip 2 --seconds 1 --every 12 --scale 2
```
`AmbientRender` has no way to place the year, so pick the SEED: the Director gives the scene `SplitMix64(seed: N).next()` and the scene's first draw from its own generator is `yearStart`. Seeds found this way (yearStart): 237 → 0.001, 48 → 0.033, 350 → 0.078, 224 → 0.098, 146 → 0.127, 314 → 0.146, 300 → 0.165, 210 → 0.182, 137 → 0.203, 325 → 0.223, 353 → 0.255, 8 → 0.267, 201 → 0.282, 284 → 0.303, 105 → 0.334, 17 → 0.365, 220 → 0.384, 278 → 0.401, 305 → 0.430, 282 → 0.457, 86 → 0.481, 13 → 0.503, 259 → 0.521, 36 → 0.539, 11 → 0.570, 265 → 0.600, 4 → 0.626, 272 → 0.650, 371 → 0.664, 62 → 0.687, 76 → 0.702, 7 → 0.722, 339 → 0.751, 245 → 0.766, 346 → 0.783, 332 → 0.807, 232 → 0.824, 161 → 0.849, 216 → 0.867, 254 → 0.884, 58 → 0.900, 221 → 0.918, 214 → 0.939, 68 → 0.962, 287 → 0.981. The day opens between 0.34 and 0.6 of `dayPhase` (daylight); a day is 96 s, so `--skip 30` to `--skip 50` reaches dusk and night (`--skip` advances the year by skip/1200). `--pointer wander` adds the scripted hand. Look for: each season recognisable at a glance; the lamps and window at dusk; the moon on the pond; nothing drawn over something that stands in front of it; the pond reading as water; other sizes with `--size 245x160` and `--size 864x559`.

## Tests (`Tests/AmbientKitTests/TeaGardenTests.swift`) — WRITTEN, NEVER COMPILED

Pins as written: `itIsRegisteredAsAColourScene`, `theSameSeedAndHandPaintTheSameFrames`, `itIsRightAtEverySize` (six sizes from 245×160 to 864×559, four seasons each), `theYearIsAPureFunctionOfAccumulatedTime`, `nothingBrightStaysStill(season:)` (each season alone, five simulated minutes, 120 samples, prints its number), `springIsBlossom`, `summerIsDeepGreenIrisLotusAndRain`, `autumnIsTheMapleInFlame`, `winterIsSnowAndIce`, `aClickStormLeavesItWorking(year:)` (0.40 and 0.87 — THE click-storm pin), `cracksRefreezeAndTheRakeSmoothsTheGravel`, `theSpoutFillsTipsAndRocksBackAndAClickTipsIt`, `theKoiGatherUnderTheHandAndTheChimeAnswers`.

Still owed by the bar: every one of those run and green; the burn-in number per season; the bench (never run); the update-only bench; pins for the creatures once they exist.

## Successor's record (the Opus agent that adopted the branch, 2026-11-22) — CLOSED

Adopted cleanly: the handoff was written, the tree clean and pushed. Merged `origin/main` (the engine's second edition, merge commit on this branch); declared `group = .seasons`, `title = "Tea garden"` (the header's GROUP/TITLE comments removed). The last edit (`gatherPond`) and the never-compiled test file both compiled first time.

What was looked at (every frame opened, crops zoomed): all four seasons by day (0.03, 0.15, 0.21, 0.29, 0.40, 0.555, 0.64, 0.72, 0.87), dusk and night in six points of the year, each creature in its season, the festival night, the fireflies, the burn-in heat maps per season.

What changed, and why:
- Burn-in: the per-season worst pixels were things lit by day AND by night — a star fixed on a bright sky pixel, the stone lantern's fixed halo on bright moss or snow, its light on bright ice, the paper lantern over a pale hill. The stars now drift as the sky turns, the halo breathes outward and is warm-dim beyond the flame, the lamp's light lies on open water only, the paper lantern's body is warm-dim. No colour of the garden by day was dimmed.
- The look: moss as soft cushions (dithered patch edges, sparse tufts) instead of per-pixel noise; gravel with crisp rake grooves and a lit ridge; cloud shadows with dithered edges instead of 4-px blocks; snow that caps boughs but not one-pixel twigs (the winter maple's white starbursts), deeper caps on clipped mounds, blue drifts and wall-shade in the snow field, a snow hat on the lantern's cap; the lit shoji glows from a lamp (bright → amber → warm), and on some nights a guest's shadow kneels at tea and raises the bowl.
- The spout: moved onto the open bank so it tips over the pond (rings where it pours); a thick jointed arm, two posts, a knocker stone, a feed pipe on its post.
- Creatures (`TeaGardenCreatures.swift`, sprites in `TeaGardenSprites.swift`): egret (summer, wades, strikes, sometimes a fish, flies from the hand, comes back), frog (rainy season, on its stone, calls, jumps in from the hand, eyes at the surface before it climbs out), dragonflies (blue in summer, red in autumn, dart and hover, flee the hand), crow (autumn, comes for the most visible persimmon and takes it; the fruit returns next year), wagtail (winter, runs on open snow, tail bobbing, paired prints that fill in after 90 s), bush warbler (the plum at the year's turn, sings, hops perch to perch). A click near any of them startles it too.
- Nights (`TeaGardenNights.swift`): fireflies just after the rains (0.29–0.45), gathering round the hand's light; the festival night (the night that falls in the first day after year 0.42): nine paper lanterns set floating from the near-left bank, drifting to the far shore, and seven fireworks over the hills; the carp streamers (0.188–0.246).

Bounded lists: as before, plus `TGCreatures.trackCap` 48 (a ring); the dragonflies are a fixed 3; fireflies, lanterns and fireworks are drawn from the clock (no lists).

Numbers (final): bench 0.43–0.65 ms a frame at 576×373 with the scripted hand, 0.58 at 16× (measured under a load average of 20–190 from the other agents' builds), update at most 0.006 ms a call. Burn-in (`nothingBrightStaysStill`, the worst pixel's share of samples): whole year 47%, spring 51%, summer 56% (the white gravel under the long days), autumn 50%, winter 45%, deep winter 55%.

Pins added: `theEgretWadesStrikesAndFliesFromTheHand`, `theFrogSitsOnItsStoneAndJumpsInFromTheHand`, `theCrowTakesAPersimmon`, `theWagtailRunsOnTheSnowAndLeavesTracks`, `theWarblerSitsInThePlumAtTheYearsTurn`, `firefliesOnSummerNights`, `theFestivalNightFloatsLanternsAndFireworks`, `theStreamersAndTheGuestAtTea`; the burn-in is one parameterised test (year, each season, deep winter). The click-storm pin is `aClickStormLeavesItWorking(year:)` (0.40 and 0.87), now also bounding the tracks and the dragonflies.

Later in the same session:
- A real bug, found by the burn-in map (a white koi held over one pixel in over half the samples): a koi in the strip of water behind the islet steered for the middle of the pond straight through the islet and turned on the spot. A blocked koi now turns well away and swims on unsteered for a moment. Pin `noKoiIsCaughtBehindTheIslet`, red on the old code (run and seen), green on the new.
- Sun glints on the water by day and dusk only.
- Autumn's morning mist was a solid band across the pond; it is now an ordered-dithered haze (never more than four pixels in ten) whose density follows drifting wisps and thins out above and below the water.
- The wagtail runs on the open strip of snow between the pond and the stepping stones, where it reads; its prints are a shade deeper than any snow, in left-right pairs.
- Looked at: 245×160 and 864×559; the four turns between seasons; the harvest moon and its road; rain, snowfall, the mist; the hand's three stand-ins (the fireflies gather round it at night, the koi under it by day); twelve frames a minute apart (plan §5).

## Left open (for the merge and for anyone who returns)

1. AT MERGE, outside this branch's files: `ambient.json`'s `order` must place `tea-garden` in the seasons group, and `Tests/AmbientKitTests/DirectorOrderTests.swift` (`everyRegisteredSceneIsInItsGroup`: the count and `"tea-garden": .seasons`; `PlayOrderTests.committedOrder`) must take it. Until then those three tests fail — as they do on every branch that registers a new scene. The other 431 tests pass in release.
2. Not built from the brief: "cicada heat" (a sound; no honest picture found that was not noise). The heron is a white egret (it reads far better against dark water than a grey heron would).
3. The palette is 111 inks, well over plan §4's "roughly 16–32" (the valley has 61); each season and hour is still a deliberate palette.
4. Summer's worst burn-in pixel is the white gravel at 56% — inside the bar, with the least margin of any season.
5. The creatures are small at 576×373 (the egret about 22 px tall, the wagtail and warbler about 6–11 px): true to scale beside the lantern and the bridge; they read on the Pro's screen at 2×, but the live look should judge them.
