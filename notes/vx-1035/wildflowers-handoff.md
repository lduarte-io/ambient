# `wildflowers` (VX-1035, row N4) — the unit's record

## 0. The successor's record (Opus, 2026-11-22) — read this first

**State.** Adopted from the first implementer (whose handoff follows, unchanged, from section 1). The scene builds clean in release with no warning, every `WildflowersTests` pin is green in release (26 tests), and every season has been looked at, at noon and at night, at 245×160, 576×373 and 864×559, beside the bonsai. Branch `vx-1035/wildflowers`, merged with `origin/main` (the engine's second edition): the type declares `group = .seasons` and `title = "Wildflowers"`.

**What changed, in order of value.**
- *The tests.* They compiled at the first try; two were red and both were placement, not mechanism: the autumn pin started at year 0.6, after the fast-forward had already filled the bed's seed quota (`sowNatural`'s `waiting < wantPlants`), so it now runs from 0.45 to 0.72; the summer visitors pin ran 360 s from 0.41 straight into the second storm and the end of the nectar season, so it now watches the whole of summer from 0.24. The handoff's `wildflowers-next.patch` (makeRoom keeps stalks standing; `capPlants` 1.5 × cols) is APPLIED; the patch file is stale and may be deleted at the merge.
- *Visitors find a plant when one exists.* `visitorPick` walks the bed from a random row instead of ten random tries (the hummingbird found a nectar bloom one try in nine). Bees spread over different blooms, 6 px apart, never a blob of four.
- *A far layer: the range.* `raiseRidge` makes a few real peaks (each its own height and steepness) over a shoulder; `drawRidge` fills the mountain a shade darker than the sky, snowfields above a snow line that comes down the slopes in autumn and goes back up in spring, scree below, the slope cells filled pixel-exactly on the mountain side of each `/` and `\`; in front, a band of spruce (`^`, `A`) that holds snow in winter. Inks `peakBody`, `peakSnowBody`, `peakFace`, `pine`, `pineLit`, `pineBody`; none is ever bright (luminance under 0.5).
- *Each season its own sky* (`daySky`, `seasonBlend`): fresh blue, deep blue, hazy violet-grey, cold grey, blended across the turns, all still dark so the characters are the light.
- *Night keeps the flowers*: the bed dims to 0.6 (was 0.36) and turns moonlit blue.
- *The rainbow* was a wall of `=` down to the soil; it is now six clean bands, one cell deep (each sky cell asks its distance from the bow's centre), a wide arc in the upper sky whose feet are lost above the bed, by day only.
- *Winter.* Drifts read as snow: a slate body packed with pale glyphs, a bright crest of `_` and `~`, glints; caps of `_` on seed heads and dots on leaves as the snow deepens (`drawSnowCaps`); the rabbit is a two-row cottontail `(\_/)` over `(o.o)` (it blinks; an ear twitches) drawn with its prints OVER the drifts (`drawOnSnow`), where before the drifts painted over both.
- *Autumn.* Frost lies on the soil's surface too, glinting.
- *Geese* (`WildflowersGeese.swift`): a skein of 5–13 `v`/`-` in a V crosses high over the bed every minute or two, leftward in spring (0.03–0.2), rightward in autumn (0.55–0.76), by daylight and dusk, never in hard rain.
- *Lightning*: the bolt drawn twice a pixel apart (the boldest line in the picture); the flash a little softer (inks to white 0.6, was 0.75).
- *Seed words* never run together: a newer word typed over an older one wins.
- *The soil* is 12% of the rows (was 15%), its Swift strata darker with depth so the band reads as earth with words pressed into it.

**Measured.** `AmbientRender --bench --scene wildflowers --stay --seconds 60` at 576×373: 0.131 ms a frame, 0.006 ms an update; across a whole year at `--speed 16 --pointer wander` (seeds 1, 7, 12): 0.20 ms a frame, 0.003–0.006 ms an update. Burn-in (`nothingBrightStaysStill`, 20 simulated minutes, 480×310): worst pixel bright in 30% (seed 3) and 25% (seed 12) of samples. No per-frame allocation by reading (every array is made at init; the closures are non-escaping); not measured with an allocation counter — the repo has none.

**The pins** (`Tests/AmbientKitTests/WildflowersTests.swift`): registered and in colour through the Director; same seed and hand, same frames; the year a pure function of accumulated `dt` (16× slicing, blind to the wall clock); a plant lives every stage in order and never goes back; a stem only climbs; spring, summer, the storm, autumn and winter each pinned by its signature; geese only in spring (left) and autumn (right); the range's snow low in winter, high in summer; what seeded itself comes up and the next year's bed differs; a click plants (summer: sprout in seconds; winter: waits for spring); a click picks a bloom and it flowers again; the breeze leans stems and they spring back; bees give the pointer a berth; **`aClickStormLeavesItWorking`** (year 0.4 and 0.9: 400 clicks over 20 s, then one more still answers and its seed is in the bed; `plants` held at `capPlants`, `motes` at `maxMotes`) and `whenTheBedIsFullTheOldestAndWeakestWitherAndTheNewSeedIsNeverTheOneLost`; the soil's lines found in the sources; at least eight distinct flowers; burn-in; six sizes from 245×160 to 864×559; hostile canvases and inputs; three years bounded.

**For the merge (files this unit may not touch).** The whole `swift test -c release` runs 437 tests with 5 issues, all in the engine's pins of the roster, and all from this unit's one registry line: `SceneGroupTests.everyRegisteredSceneIsInItsGroup` (count 16, and no `want` entry for `wildflowers`), `PlayOrderTests.theCommittedOrderIsTheGroupedDefault` and `herExistingFileLoadsAndBehaves` (`ambient.json`'s order does not name `wildflowers`, so the play order appends it last). At the merge: put `"wildflowers"` in `ambient.json`'s `order` among the seasons (after `"bonsai"`, or wherever the orchestrator sets the seasons), and in `Tests/AmbientKitTests/DirectorOrderTests.swift` add `"wildflowers": .seasons` to `want`, raise the count by one and add the name to `committedOrder` in the same place. Every other test is green.

**What I doubt, or left.** At a minute's sampling about half the frames are night (the day is 150 s, nights half of it) — moonlit and calm, but dim at thumbnail size; if the owner finds the night too long, `dayLength` is the one knob. The rabbit is small (30×15 px) and tan beside tan stalks. The forest band reads as blocky dark cells where drifts dip. Summer is colourful but the blooms are a cell or three each: that is the font's scale, the bonsai's too. Placing the year from a render needs a test rig (`WildflowersRig(seed:year:)`): `AmbientRender` has no year option, and the frame tool I used for looking was a scratch test, now removed.

---

Written when the owner's usage limit stopped the first implementer mid-work. Branch `vx-1035/wildflowers`, worktree `~/dev/ambient-wt/v2/wildflowers`. Read this whole file, then the STATUS block at the top of `Sources/AmbientKit/Scenes/Wildflowers/Wildflowers.swift`, then every file in that folder before changing any.

**State in one paragraph.** The scene exists, is registered, and `swift build -c release` was clean (no warnings) on exactly the sources at this tip. Every part of the brief has code behind it. Only two frames of the current state were opened and judged (a summer frame: good; a winter frame: two real problems, below). **The test file has never been compiled or run** — `swift build` does not build tests, and the one `swift test` run was stopped while still compiling. No bench, no burn-in number, no size has been rendered other than 576×373.

---

## 1. The brief I was given, verbatim

> You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.
>
> WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/wildflowers`, branch `vx-1035/wildflowers`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter WildflowersTests`.
>
> THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Land a first rough-but-working commit EARLY (the scene builds, is registered, draws a character grid with a few plants growing) and push; then commit and push after every piece. Keep a STATUS block comment at the top of your scene's main file — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.
>
> READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar — "ASCII means it", "Detail is the bar" and "Speed" are yours; §6 row N4 is your scene; §7 your rules); `notes/plan.md` §3.1 (the scene contract: `AmbientScene`, `ColorCanvas`, `RGB`, `AmbientEnvironment`) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then read EVERY file of `Sources/AmbientKit/Scenes/Bonsai/` and render it (`AmbientRender --frames dir/ --scene bonsai --seed 7 --skip S --seconds 10 --every 60 --scale 1` at several `--skip` values): the bonsai is one of the owner's two favourite scenes — "I also love the bonsai tree and how it also goes through the seasons, i love that you can trim it, the code looks great" — and yours is its sibling. Do not change a byte of it; copy `BonsaiFont` and whatever else you need into your own folder. Also study `Scenes/Valley/` for how a year runs.
>
> YOUR SCENE — N4, `wildflowers` (type `Wildflowers`, colour ASCII: the whole picture is characters from a 5×7 pixel font drawn in code, on a character grid, in colour on a dark ground). The owner: "flowers blooming and a garden throughout the year might be cool" and "i also want you to explore doing more with pixel art and more with ascii". A wildflower garden bed grown from characters, through a year of about 20 minutes:
> - The bed: a strip of soil along the bottom made of dense dark glyphs (`. , : ; ~ _` with the odd `o` pebble and a worm `~` that surfaces after rain), and above it open air where the plants grow. As the bonsai's bark is real Swift source, let something here be real text too — the soil could be made of lines of source code compacted into dim earth, or each plant could grow from a seed that is a word; choose what looks best and make the code itself look good.
> - Growth is the show (the bonsai's growth is the model): each plant sprouts as a single `'` or `,`, climbs glyph by glyph (`|`, `/`, `\`, `)`, `(`, `Y` at a fork), puts out leaves (`{`, `}`, `<`, `>`, `v`), sets a bud (`o`), and opens into a bloom built of several characters, a different form for each species — at least eight Colorado wildflowers recognisable by shape and colour: blue-and-white columbine (`*` within `%`), red paintbrush (stacked `W` and `^` in scarlet), purple lupine (a spire of `8` and `&`), sunflower (`@` ringed by `*`), white yarrow (a flat cluster of `:` and `+`), fireweed (a pink spike), blue flax, golden banner, an aster (`#` with rays), a thistle, tall grasses of `|`, `/`, `\`, `'` with seed heads of `"` and `^`. Plants differ in height, timing and vigour; they lean and sway as wind crosses the bed in waves.
> - SPRING: bare soil, a late snow of `*` melting, first sprouts, pasque flowers, rain as falling `'` and `|` that darkens the soil and leaves puddle glyphs, everything climbing. SUMMER: full bloom in many colours; bees (a small moving cluster such as `8>` with a buzzing path between flowers), a butterfly made of `}{` whose wings open and close as it flutters, a hummingbird that hovers and sips, a ladybird climbing a stem, a spider's web of `/`, `\`, `-` between two stems with dew; an afternoon thunderstorm (dark cloud glyphs, lightning as a jagged run of `/` and `\` that lights every character for a moment, hard rain, then a rainbow of coloured `=`). AUTUMN: blooms fade to seed heads (`*` becomes `%` becomes `:`), stems yellow and bend, seeds drift off on the wind as `'` and `.` and sow themselves where they land, leaves fall as tumbling glyphs and gather on the soil, a goldfinch on a sunflower head, first frost sparkling as pale `.` on everything. WINTER: snow falling as `.`, `*`, `+` of several sizes, settling in drifts of pale glyphs with dry stalks and seed heads poking through, a rabbit `(\_/)` that hops across leaving tracks, stars as `.` and `+` in a clear cold sky and a moon of characters; then the thaw. Each year's bed differs: what seeded itself last autumn is what comes up.
> - Day and night cross it (the scene's own day, from accumulated `dt`): the sky is characters too — a sun `O` with rays, clouds as soft banks of `~` and `-` drifting, stars at night, fireflies are not needed.
> - The pointer is a breeze: stems lean away as it passes and spring back; bees detour round it. A click plants a seed where it lands (it falls, settles into the soil, and grows in its season — a visible sprout soon in spring or summer, a seed that waits under the snow in winter); a click on a full bloom picks it (petals scatter as glyphs) and the plant buds again. Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, in summer and deep winter, then one more still visibly answers; every list bounded (cap the bed's plants by letting the oldest and weakest wither to make room — never drop a new seed).
> - The bar (plan §5 and `notes/plan.md` §4): each season its own world with gradual turns; full, never empty; nothing bright stays still (copy `nothingBrightStaysStill` from `Tests/AmbientKitTests/SceneTests.swift`; glyphs must sway, flicker and scroll enough — the bonsai's tests show how it passes); the same seed builds the same scene; right at any size from about 245×160 to 864×559 (the character grid scales with the picture: fewer columns on a small one; test several sizes); at or under about 0.5 ms a frame offscreen at 576×373, no per-frame allocation; `update(dt:)` cheap and the year a pure function of accumulated `dt` — never the system clock, never frame counts. Tests need a way to place the year; pin each season's signature and that growth follows the stages.
>
> FILES: only `Sources/AmbientKit/Scenes/Wildflowers/` (split by concern — font, grid, plants and species, weather, creatures, drawing — no file much over 500 lines), `Tests/AmbientKitTests/WildflowersTests.swift`, and ONE line `        Wildflowers.self,` between the markers in `Sources/AmbientKit/SceneRegistry.swift`. `static let name = "wildflowers"`. The engine's `SceneGroup` and `title` are not on main yet: put the comment lines `// GROUP: seasons` and `// TITLE: Wildflowers` in your main file's header and do not declare `group` or `title`.
>
> RULES: headless only: `swift build`, `swift test`, `AmbientRender` (PNG frames: `--frames dir/ --scene wildflowers --seed N --skip S --seconds S --every N --scale 1 --pointer wander`); never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render every season and the growth of one plant stage by stage; open the PNGs with the Read tool, again and again, beside the bonsai's frames; it must be as charming as the bonsai, and each flower must be recognisable.
>
> FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what each season shows and which species grow; the pointer and click answers; bench ms/frame; the burn-in number; the click-storm pin's name; what you could not do or doubt.

(The two files added outside that file list — this note and `wildflowers-next.patch` beside it — were asked for by the coordinator's stop message.)

---

## 2. The design as it stands

**Grid and font.** `WildflowersFont.swift` is a copy of `BonsaiFont` (5×7 glyphs, a descender row, 6×8 cells; `WildflowersPen` blits glyphs, partial glyph rows, fills). `cols = W/6`, `rows = H/8`, the grid is pushed to the bottom (`oy = H − rows·8`). `soilRows = clamp(round(rows × 0.15), 1, 12)`, `groundRow = rows − soilRows`, `groundY` = the soil's top in pixels. At 576×373: 96×46 cells, 7 soil rows, 39 rows of air.

**The clock** (`Wildflowers.swift`). `clock` is the sum of every `dt`. `readClock()` derives `year` (0…1), `yearIndex` and `day` (0…1, 0.5 = noon) from it: `yearSeconds = 1200`, `daySeconds = 150`. Spring 0–0.25, summer 0.25–0.5, autumn 0.5–0.75, winter 0.75–1. Nothing reads the wall clock or counts frames. `init(size:seed:year:)` (internal) places the year: the bed is seeded at year 0 and its life is run forward to that moment in 0.5 s steps with `fastForward = true` (no motes; seeds land at once). The public `init(size:seed:)` lets the seed choose.

**Weather** (`WildflowersWeather.swift`) is read from the clock each update, nearly all of it a pure function of `year`: `snowDepth(y)` (late snow melting to 0.045, none to 0.765, full 0.86–0.955, sinking toward the thaw), `frostAt(y)` (0.675–0.82), `dayLength(y)`, two storms a year at `stormAt(0)` ∈ [0.325, 0.36] and `stormAt(1)` ∈ [0.425, 0.46] (each: build, break with lightning and hard rain, a rainbow after), spring and autumn rain and winter snow in "spells" (a 78 s swell mixed with noise). Stored state: only `wet` (the soil soaks and dries), `flash` and the last `bolt`. `driftRows(c)` is the snow's depth per column.

**A plant** (`WildflowersPlants.swift`) is one row of `plants` (fixed length `capPlants`). Fields that drive what is drawn: `grow` (rows of stem), `open` (bloom 0…1), `fade` (to seed head), `dry`, `fall` (last year's stalk crumbling). `stage` is derived: seed → sprout → stem → bud → bloom → seedHead → dry. `stepPlants` moves it: a seed waits for `wakeYear`/`wake` (and for the snow to thin), sprouts, climbs at `rate` rows a second until `tall`, opens from `flowerAt`, fades from `fadeAt`, lets `seeds` go (drifting motes that `sowNatural` where they land, for next spring), dries from about 0.585–0.655, and crumbles the next spring. `topUpBed()` at each new year sows wind-blown seeds into any stretch of soil holding fewer than two. `sow(...)` always returns a row: `freeSlot() ?? makeRoom()`. `makeRoom()` scores every row and withers the worst.

**How a plant is drawn glyph by glyph** (`WildflowersDraw.swift`, `drawPlant`). Below 0.3 rows: `,` in the soil; to 0.6: `'`; then stem cells, one per row, the top one revealed a pixel row at a time (`glyphRows`). Each cell is nudged sideways in whole pixels by `lean(p, k, wind:)` (wind wave + own curve + pointer push + autumn droop, growing toward the top); where the offset between rows is ≥ 2 px the `|` becomes `/` or `\`. Slender species wander with `)` `(`, the thistle has `+` prickles, a fork row is `Y` with a run of `/` or `\` to a sprig. Leaves sit one cell to the side (`leafSide`), fall as tumbling motes when the stem dries (`shed` bits). `drawBloom`: a bud `o`, then the species' cells in opening order, `%` from fade 0.3, `:` from 0.65, thinner once the seeds have gone. The far third of plants (`far`) is drawn first through a dimmer ink table.

**Species** (`WildflowersSpecies.swift`) — each written as rows of characters (top first; the bottom row's middle sits on the stem) plus a same-shaped picture of ink letters:

| name | bloom (top → bottom) | inks | stem rows @576 (×1.5) | sprout / flower / fade |
|---|---|---|---|---|
| pasque | `(o)` | violet, yellow | 3–4 | .012 / .045 / .19 |
| banner (golden banner) | `,` `d` `b` `d` `b` | yellow, gold | 6–10 | .05 / .17 / .43 |
| columbine | ` % ` over `%*%`, sprig `%*%` | blue, white | 9–13 | .06 / .21 / .47 |
| flax | `*`, three forked sprigs `*` | sky, pale | 9–13 | .07 / .22 / .50 |
| lupine | `'` `8` `&` `8` `&` `8` | purple, violet, pale tip; leaves `*` | 7–12 | .05 / .24 / .50 |
| paintbrush | `^` `W` `W` | scarlet, orange | 6–10 | .08 / .26 / .55 |
| yarrow | `+:+:+` over three rays (backslash, bar, slash) | white, cream, green rays | 7–12 | .08 / .28 / .58 |
| fireweed | `.` `:` `x` `X` `x` `X` `X` | pink, magenta, bud | 10–15 | .09 / .31 / .56 |
| thistle | `\W/` over `(#)`, sprig `(W)` | pink, grey-green | 12–18 | .07 / .33 / .58 |
| sunflower | `***` / `*@*` / `***` | gold, deep gold, brown disc | 16–24 | .08 / .35 / .60 |
| aster | rays (backslash, bar, slash) / `-#-` / rays (slash, bar, backslash), sprigs `(#)` | lavender, yellow | 7–12 | .10 / .40 / .64 |
| grass | `'` `"` `^` `"`, two side blades | straw | 7–16 | .03 / .30 / .55 |

**Key constants.** `unit = groundRow / 26` (stem heights scale with the grid), `wantPlants = clamp(cols × 0.44, 3, 64)`, `capPlants = clamp(cols, 8, 128)`, `maxMotes = 384`, clicked seeds grow to full height in 55 s, a bloom opens in 20 s, fades in 50 s, a stalk dries in 90 s and crumbles in 28 s.

**Palette** (`WildflowersInk.swift`): an enum of about 80 inks with their noon colours. `mixInks()` builds the frame's two tables (near, far) once a frame: night dims and cools, cloud greys, rain darkens the earth inks, lightning whitens everything.

**Real text.** Both of the brief's ideas are in: the soil's strata are lines of this scene's own Swift (`WildflowersSource.swift`), each row creeping its own way; and every seed is a word — the species' name is typed along the soil's surface row when a seed settles and again when it sprouts, then crumbles (`drawSeedWords`).

**Files.** `Wildflowers.swift` (state, clock, pointer), `WildflowersSpecies.swift`, `WildflowersPlants.swift`, `WildflowersMotes.swift`, `WildflowersWeather.swift`, `WildflowersVisitors.swift` (behaviour) + `WildflowersVisitorsDraw.swift`, `WildflowersDraw.swift` (bed, soil, drifts), `WildflowersSky.swift` (sky, ridge, cloud, rainbow, rain, snow, bolt), `WildflowersInk.swift`, `WildflowersFont.swift`, `WildflowersSource.swift`. `Tests/AmbientKitTests/WildflowersTests.swift` is 581 lines — over the "not much over 500" guidance; the visitors file is 470.

---

## 3. What has been looked at, and what has not

Frames opened (seed 7, 576×373; seed 7 opens at about year 0.62, so `--skip S` is about year `0.62 + S/1200` — an estimate from the pictures, never measured):

| Frame | Sources | What I saw |
|---|---|---|
| skip 0 (autumn, drizzle) and skip 300 (winter) | first commit `3981639` | Works. Plants far too short, drifts one row thin. |
| skip 900 (summer), skip 720 (spring rain) | first commit | Charming already (lupine spires, paintbrush `W`, banner `d`/`b`, flax stars, rain, cloud), but short plants and a bare right third. Led to the taller `unit`, `topUpBed` by stretch, calmer seed drift. |
| **skip 900, `--pointer wander` (summer)** | this tip | **Good.** A full, colourful meadow: sunflowers plainly sunflowers, fireweed spikes, lupine, paintbrush, yarrow umbels, thistle, flax; bees visible; green understorey of stems and leaves. |
| **skip 300, `--pointer wander` (winter)** | this tip | **Two problems** (section 4, items 1 and 2). The seed words "lupine" and "fireweed" typed in the soil read well. |

Rendered at this tip but **never opened**: skip 60 (autumn), 720 (spring), 1020 (late summer) with `--pointer wander`.

**Built but never looked at:** the growth of one plant stage by stage; the storm, lightning, its flash and the rainbow; night (stars, the moon and its phases); frost; puddles and the worm; falling leaves and drifting seeds; a picked bloom's scatter; the butterfly, hummingbird, ladybird, goldfinch, rabbit and its tracks, the web; the pointer's wisps; the late snow at the year's start; every size other than 576×373.

**Against the brief:**
- Spring — late snow melting, sprouts, pasque, rain, wet soil, puddles: built; only the rain was seen (in the first commit's state).
- Summer — full bloom: seen, good. Bees: seen as small `8>` marks. Butterfly, hummingbird, ladybird, web, thunderstorm, rainbow: built, unjudged.
- Autumn — seed heads, yellowing and bending, drifting seeds that sow themselves, falling leaves, goldfinch, frost: built, unjudged. Frost is drawn on stems only, not on the soil ("on everything" is not met).
- Winter — snowfall in three sizes, drifts, stalks through the snow, rabbit and tracks, stars, moon, thaw: built; judged poor in the one frame opened.
- Not started: snow caps on standing seed heads; frost on the soil; any tuning of a visitor's look.

---

## 4. Known problems

1. **Clicks in autumn and winter strip the dry stalks.** `makeRoom()` scores dead stalks highest (4000), so once the rows are full every planted seed removes a stalk; with `--pointer wander` half the winter bed was bare. The fix I had typed but **not compiled** is saved beside this file as `wildflowers-next.patch`: `capPlants = clamp(cols * 3 / 2, 12, 160)` and a new order in `makeRoom` (wind-brought seeds first; stalks and grown plants only while more than `wantPlants / 2` of each stand; then earlier planted seeds, young sprouts, and the last stalks and grown plants last). I reverted it so this tip is exactly what last built clean. Apply with `git apply notes/vx-1035/wildflowers-next.patch`, build, and re-check the two tests that depend on it (`aClickStormLeavesItWorking`, `whenTheBedIsFullTheOldestAndWeakestWitherAndTheNewSeedIsNeverTheOneLost`).
2. **Drifts look one row deep** in the winter frame although `driftRows` should give about 0.6–5 rows at full cover. Not traced. Check `driftRows` (the `heap * heap` term may simply be small across most columns) and `drawDrifts`; the test `winterIsSnowInDriftsWithDryStalksThroughItARabbitAndSeedsWaiting` asserts a spread of over 1.5 rows and will say which.
3. **The tests are unproven.** Expect compile errors and wrong thresholds. The ones I think most likely to need a number changed: the rain in `springIsBareSoilLateSnowSproutsAndRain` (rain spells are partly noise), the four visitors in `summerIsFullBloomInManyColoursWithVisitors` (its 360 s run crosses a storm and ends in autumn), `aPlantGoesFromSeedToSproutToStemToBudToBloomToSeedHeadToDryStalk` (two thirds of plants must be seen in all seven stages, sampled once a second), `thePointerIsABreezeStemsLeanAwayAndSpringBack` (expects a push under −2 px; the steady push there is about −3). A red test may be a real bug or a bad number: trace before changing either.
4. `WildflowersRig.noon()` moves `dayStart` (made a `var` for it) so ink counts do not depend on the hour.
5. Per-frame allocation was reasoned about, not measured (`Ink(rawValue:)` in a loop rather than `allCases`; non-escaping closures in `visitorPick`). Bench it.
6. The far ridge is nearly invisible behind a summer bed, and the day sky is fairly empty above the plants.
7. Summer bees are small; whether they read as bees from across a room is unjudged.

---

## 5. Next steps, most valuable first

1. `swift build -c release` (confirm clean), then `swift test -c release --filter WildflowersTests`; make it compile; triage each red test by tracing the mechanism.
2. Apply `wildflowers-next.patch` (problem 1), rebuild, re-run.
3. Look at winter again and fix the drifts (problem 2) until snow lies in real heaps with stalks and seed heads through it.
4. Look at everything in section 3's "never looked at" list, a season at a time, beside the bonsai's frames; fix what is not charming or not recognisable. One plant's growth stage by stage first (it is "the show").
5. Sizes: render 245×160 and 864×559 (`--size WxH`) in summer and winter.
6. `AmbientRender --bench --scene wildflowers --stay --seconds 60` (bar: about 0.5 ms a frame at 576×373); read the burn-in line the test prints (bar: under 60%).
7. Frost on the soil; snow caps on seed heads; then the STATUS block, the full `swift test -c release`, and the 15-line report the brief asks for.

## 6. Render commands

```
cd ~/dev/ambient-wt/v2/wildflowers && swift build -c release
B=.build/release/AmbientRender
# one frame at a point in the year (seed 7: year ≈ 0.62 + S/1200; --stay keeps the Director from rotating away)
$B --frames out/sS/ --scene wildflowers --stay --seed 7 --skip S --seconds 1 --every 60 --scale 1 [--pointer wander]
# S: 60 autumn · 144 frost · 300 winter · 480 the thaw · 540 late snow, first sprouts · 720 spring rain
#    840–900 the first storm · 900 summer · 960–1010 the second storm and rainbow · 1020 late summer · 1140 going to seed
# a run of frames, to watch growth or a visitor: --seconds 30 --every 12 gives one frame a second
# the bonsai, for comparison
$B --frames out/bonsai/ --scene bonsai --seed 7 --skip 120 --seconds 2 --every 60 --scale 1
```

Without `--stay` the renderer rotates to another scene after ten minutes (a skip of 750 or more shows `scene=koi`). Copy the binary elsewhere before starting `swift test`, which rebuilds in the same folder. To place the year exactly, use the tests' `WildflowersRig(seed:year:)`; the renderer has no such option.

What to look for: each flower recognisable by shape and colour at a glance; stems reading as unbroken lines that bend in gusts; nothing bright sitting still; no empty third of the picture; the seasons as four different worlds.

## 7. Test status

Pins written in `WildflowersTests.swift`, none yet compiled or run: registered and in colour through the Director; same seed and hand, same frames; the year a pure function of accumulated `dt` (also at 16× slicing, and blind to the wall clock); stages in order for a whole bed; a stem only climbs; one test per season's signature; the storm, the flash and the rainbow; what seeded itself comes up, and the next year's bed differs; a click plants (summer: sprout in seconds; winter: waits for spring); a click picks a bloom and it buds again; the pointer's lean and spring-back; bees keep clear of the pointer; **`aClickStormLeavesItWorking`** (summer 0.4 and winter 0.9) and `whenTheBedIsFullTheOldestAndWeakestWitherAndTheNewSeedIsNeverTheOneLost`; the soil's lines found in the scene's sources; at least eight distinct flowers; `nothingBrightStaysStill` (two seeds, 20 minutes); six sizes from 245×160 to 864×559; hostile canvases and inputs; three years bounded.

Still owed to the bar: all of them green; the burn-in number; the click storm proven; sizes proven and looked at; bench ms a frame and ms an update; `swift test -c release` whole.
