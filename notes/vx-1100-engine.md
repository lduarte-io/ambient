# VX-1100 — the engine's glue (branch `vx-1100-engine`)

The glue side of VX-1100's unit U3 (the site's playground: spring, Firefox's resize, the flicker). The run's
record is the site's `notes/runs/vx-1100-playground-follow-ups.md`; U3's own is the site's
`notes/runs/vx-1100/u3-behaviour.md`, with the traces, the pictures and every measurement. This file says
what changed here and the proof the Mac is unchanged.

## What changed

| Piece | Where | Pin |
|---|---|---|
| Each seasonal scene names where its four seasons read as themselves (a static fact per scene) | `Sources/AmbientKit/Web/WebYear.swift` (`seasons`), `WebScenes.swift` (`WebScene.seasons`, the catalog's `"seasons"`) | `WebGlueTests.eachSeasonalSceneNamesWhereItsSeasonsReadAsThemselves` |
| The catalog carries it to the page: `SceneInfo.seasons` in `engine.scenes`, `scenes.json` and the types | `Web/js/ambient-engine.js`, `Web/js/ambient-engine.d.ts`; `Web/README.md` (the contract, and the table under "The seasonal scenes") | `Web/test/engine.test.mjs` 'each scene with a year names where its seasons read as themselves' — red on the old module (no `seasons`) |
| A seek to each scene's spring point from its winter lands out of the snow | (the points themselves) | `WebGlueTests.theSpringGlyphFromWinterLandsOnSpringNotWinter`, `Web/test/engine.test.mjs` 'the spring point, from winter, lands out of the snow' — red with the spring points set back to 0.06 (12 issues: the valley and the high country, six seeds each) |

`seekYear` is unchanged, and so is the Director. No fair-weather landing rule was needed. The high
country's spring at 0.19 landed with pale ground over 10% in one of 250 seeds (14%: a passing flurry over a
green meadow), and the valley's at 0.12 in none.

## The Mac

No file the Mac app runs changed. Only the web glue (`Sources/AmbientKit/Web/`, which on the Mac only the
glue's tests and the comparison harness call), the loader, the tests and the docs did. No scene's source and
not the Director.

## A fault found and handed on (not fixed here)

U3's search for the site's note 5 found that **the city traps at its shortest heights (64–66 rows) in the release WebAssembly module**: out-of-bounds memory or `unreachable`, and at 240 × 66 seed 2 a hang while the show is made. The same shows run clean natively (debug with its bounds checks, AddressSanitizer, release) and in a debug WebAssembly build. The symptom changes with what ran before, which points to memory corruption in the release module; the cause is not traced. A page reaches these sizes with a short, wide window (720 × 192 at 1× fits to 240 × 64). It is pinned as a `todo` in `Web/test/engine.test.mjs` (`0cfd2ac`), which reports it and does not fail the suite. The traces are in the site's `notes/runs/vx-1100/u3-behaviour.md`, "A different fault the search found". It is scene code, not the glue's, so it goes to the architect.

## Web/dist

Rebuilt once, at the end, with `Web/build.sh --opt --thumbs`: module `00e35649…` (6.08 MB raw, 1.62 MB brotli 11); `scenes.json` carries each seasonal scene's `seasons`; the thumbnails, rendered through the module, are byte-identical to `main`'s.

## Tests

`swift test -c release`: 776 tests in 74 suites pass (774 on main; `WebGlueTests` 16, 14 before). `node --test Web/test/` on the shipping module: 21 pass, 1 todo (19 before).

---

# U4 (VX-1100): the city at its shortest heights, its billboard clear of the title

The unit's record, with the traces, the commands and the pictures, is the site's `notes/runs/vx-1100/u4-city.md`.
This part says what changed here and the proof the Mac is unchanged.

## Piece 1 — the city at its shortest heights (R-U3-4): two faults, not one

| Fault | Where it happened | Fix | Pins |
|---|---|---|---|
| Summer's shimmer over the asphalt shifts whole rows of the canvas through a raw pointer (`c.pixels.baseAddress! + y * W`: no bounds check, debug or release). Its band, `groundY + 9 ..< roadTop + 9`, ran one or two rows past the bottom of a picture 64 … 67 rows tall (the ground is 0.6 of the height there, so the band ends at row `groundY + 27`). It read those rows and wrote them back shifted a pixel: in the module, the header of the block after the canvas (the Director's frame), so the show trapped when it was freed (memory access out of bounds), a later show hung in the allocator, or an array read out of range somewhere else (the debug module's catch in `windowLit`). Only in a hot, clear, dry summer daylight (the shimmer's own conditions), so only on summer seeds. AddressSanitizer catches it natively (`heap-buffer-overflow … 0 bytes after 61440-byte region`, the 240 × 64 canvas) once the shimmer runs; U3's native runs were clean because they never ran it. | 64 … 67 rows, any width, high summer at midday | `CityScene.drawShimmer` (`CitySeasons.swift`): the band ends at the picture's last row | `CityTests.theSummerShimmerStaysInsideThePictureAtTheShortestHeights` (drawn into a canvas 4 rows taller, the rows past the picture must stay as they were; red on the old code: 7 of 9 sizes, 1 615 … 5 172 pixels written past the last row) |
| The billboard's neighbour on the side away from the cat is kept below the billboard: `billboardH + rng.int(-14, 4)` rows. On a ground under 42 rows the billboard's building is under 14 rows (it is 0.34 … 0.40 of the ground), so the neighbour could be a building of negative height, its top below the street, and its wall's rows (`top ..< groundY` in `paintBuilding`) a range turned inside out: a Swift precondition, which traps everywhere (natively too: "Range requires lowerBound <= upperBound"), the first time the backdrop is painted. Depends on the seed alone: it showed entering the city by `go` (the Director's seed for it), at 280 × 64 and 320 × 64 seed 4 from the night sky, the rain, the sand garden. | 69 rows and less, some seeds | `CityLayout.buildRow`: the neighbour's height never below 0 | `CityTests.noBuildingStandsBelowTheStreetAtTheShortestHeights` (every layout at 64 … 80 rows, seven widths, 400 seeds; red on the old code) |

`Web/test/engine.test.mjs`'s todo is now a real test, "the city at its shortest heights runs without trapping
(it trapped at 64 … 69 rows)": eight summer cases for the shimmer, four into the city by `go` for the
neighbour, each in a module of its own. On the module before U4 (`00e35649`): 12 of 12 trapped. On a module with
the shimmer fixed and the neighbour not: the four `go` cases trapped. On the fixed module: none.

**Can it disturb a later scene at an ordinary size?** The overflow happens only in a show 64 … 67 rows tall:
the city at any ordinary size, and a dissolve into it from any scene, draws inside its picture (the night sky
before it only changed what lay next to the canvas in memory). But every show on a page shares one module's
memory, so a short window's city in high summer could leave the allocator wrong for a show made later (a
resize to an ordinary size rebuilds the show in the same memory). Searched on the old module: 129 sequences
of a short city (alive, then destroyed as a resize destroys it) followed by a show at 288 × 187 cycling
through every scene, 36 more with one later show, and 384 with a second show alive beside the short city:
the later show's frames were byte-identical to a module that never ran the short city, in every one; the
only effect seen is the short show's own trap (15 of 144), which stops it (a frozen picture and the page's
"the show stopped"), not a flicker. So: it could, in principle; it was not seen to. Note 5's flicker stays
unexplained by it.

**The sweep** (`Web/tools/short-sweep.mjs`, new): every height 64 … 80 at widths 64, 96, 240, 432, 864,
seeds 1 … 8 — the city alone, through its four seasons' points, at 1 PM and 9 PM (UTC−7); and entered by
`go` mid-run from each of the other fifteen scenes (koi too), then turned to high summer, at 1 PM — in one
module per run of cases, a case not finished in 20 s counted as a hang. On the fixed module (plain build):
11 560 cases, 0 traps, 0 hangs. Native: the same heights and widths, 300 seeds, release (25 500 cities, no
trap), and debug under AddressSanitizer at 64, 240, 864 wide, 16 seeds (816 cities, clean).

**The Mac:** the native harness dump of the city's nine cases (`spec-full.json`'s city cases, 1440 steps:
every step's hash and the checkpoint frames, 36 files) before and after: byte-identical. `AmbientRender --frames
--scene city --stay --seed 7 --seconds 20 --pointer wander --clock 16:30 --temperature 54°F` at 576 × 373 and
195 × 422 (480 frames) before and after: byte-identical. (The branch's city was main's before U4: no file under
`Scenes/City` had changed.)

## Piece 2 — the billboard clear of the title (her note 6, C7), and whole in the picture

**The contract** (`85afb49`): `createShow({ …, keepClear })` and a settable `show.keepClear` — a box of the
picture in scene pixels, read by scenes **as they are built** (the show, a `go`, a `restart`, the city's fresh
seek), never moving what is on screen; frozen when read back; a box with a non-number or no area keeps
nothing clear. In step: the loader, the `.d.ts` (`KeepClear`), `Web/README.md`, the exports
(`ambient_show_create` takes the box, `ambient_show_set_keep_clear`), the site's stand-in. The glue:
`AmbientEnvironment.keepClear` (`SceneBox`), nil on the Mac; `WebShow` pins its show's box for every call and
lets it go after.

**The city** (`CityLayout.placePair`): the pair stands as drawn unless (1) its billboard would run off the
picture — the pair starts 0.24 … 0.36 of the way across but is 150 … 182 pixels wide whatever the width, so
with the cat first the billboard ran off the right edge below about 294 wide (main's layouts, seeds 1 … 20:
off at 195, 240, 250, 258 and 270 wide; the architect's 250 × 445 phone) — moved in until whole; or (2) a box
to keep clear: lower but no lower than the cat's roof, else to one side (the billboard outermost), else lower
still (to 40 rows), else the least of it under the box. Never raised; the same seed, size and box, the same
city. A moved pair leaves the rest of the seed's city as it was (the year, the weather, the far skyline and the
traffic draw from the stream the drawn pair would have left).

**The Mac:** with no box, unchanged wherever the billboard was whole — of 480 layouts (12 sizes × 20 seeds ×
the city's own and a show's seeds) exactly the 42 whose billboard ran off changed. The harness dump of the
city's nine cases: seven byte-identical; the two 195 × 422 cases with seeds 1 and 2 changed (their billboards
ran off the right edge; now whole). `AmbientRender --frames --scene city` (seed 7, 576 × 373 and 195 × 422):
byte-identical. With a box, Mac against the module: `Web/harness/spec-city-keepclear.json` (new; both harnesses
now take a case's `keepClear` and `seek`), 15 cases, the year turned at step 300: identical at every step.
Without a box: 9 of 9 identical.

**Pins:** `CityTests` — `theBillboardStandsWholeInThePictureFromTheNarrowestShowUp` (red on main's layout: 35
off), `theBillboardStaysOutFromUnderTheTitle`, `thePairsPlacementIsTheLeastUnderTheBoxThatCanBe`,
`withNoBoxTheCityIsTheOneItAlwaysWas` (main's layout digests), `aSeasonChangeLeavesTheBillboardWhereItWas`,
`aMovedPairLeavesTheRestOfTheSeedsCityAsItWas`; `WebGlueTests.aBoxToKeepClearReachesTheCityWheneverItIsBuilt`
(24 issues with the city not reading the box); `Web/test` "keepClear: …" (red on the old module).

## Web/dist

Rebuilt once, at the end, with `Web/build.sh --opt --thumbs`: module `c26c67db…` (6.09 MB raw, 2.26 MB gzip,
1.62 MB brotli 11); `scenes.json` unchanged; the thumbnails byte-identical to `00e35649`'s. On it: `node --test
Web/test/` 23 pass, 0 todo; the short-heights sweep and the city's soak (below).

**On the shipping module** (`c26c67db`): the short-heights sweep, 11 560 cases, 0 traps, 0 hangs (450 s); the
city's soak, 0 traps. (The plain build before it: the same; the module before U4, `00e35649`: 1 816 traps and 5
hangs, all at 64 … 67 rows.)

## Tests (end of U4)

`swift test -c release`: 785 tests in 74 suites pass (776 before U4; `CityTests` +8, `WebGlueTests` +1).
`node --test Web/test/` on the shipping module: 23 pass, 0 todo (21 and 1 todo before).
