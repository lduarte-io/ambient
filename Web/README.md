# Ambient on the web (VX-1099)

Ambient's own Swift scene code, compiled to WebAssembly, so a web page shows the scenes exactly as the Mac
draws them and plays with them through the pointer the same way. Nothing here is a re-drawing: the module
runs Ambient's `Director` and the scenes' own `update` and `draw`, and the page puts the frame on a canvas.

What the page uses is `Web/dist/`:

| file | what |
|---|---|
| `ambient.wasm` | the module: Ambient's scenes, the Director, the glue (WASI preview 1, a reactor) |
| `ambient-engine.js` | the loader: plain ES module, no dependency, browsers and Node 22 |
| `ambient-engine.d.ts` | its types — the contract below |
| `scenes.json` | the catalog (the same as `engine.scenes`), for a page that wants it before loading the module |
| `thumbs/<name>.png` | a still of each scene, 288 × 187 scene pixels (`Web/build.sh --thumbs`) |

The playground page in this repo (`Web/playground/`, which has its own README) loads that folder in place,
and the website it was first built for copies it; neither builds Swift.

## Building

```
Web/build.sh            # Web/dist/: ambient.wasm, ambient-engine.js, .d.ts, scenes.json; prints the sizes
Web/build.sh --thumbs   # … and Web/dist/thumbs/
Web/build.sh --opt      # … and binaryen's wasm-opt -O3 over the module (see "Sizes")
Web/build.sh --opt --thumbs   # the shipping build: what Web/dist holds
node --test Web/test/   # the engine's tests, against Web/dist through the real loader
```

It needs the swift.org toolchain — **Swift 6.4.3** at `~/Library/Developer/Toolchains/swift-6.4.3-RELEASE.xctoolchain`
(override with `AMBIENT_WASM_TOOLCHAIN`) — with its WebAssembly SDK `swift-6.4.3-RELEASE_wasm`
(`$TC/usr/bin/swift sdk list`; override with `AMBIENT_WASM_SDK`), and Node 22. Xcode's own `swift` cannot
target WebAssembly; it is still what builds and tests the Mac package. A build takes about a minute;
`--opt` adds about four minutes (binaryen compiled to JavaScript, pinned in `Web/tools/package.json` and
installed into `Web/tools/node_modules` on first use — a dev-only tool; nothing ships with the engine).

How it works: the scenes are Ambient's sources, never a fork. `build.sh` **stages** a package under
`.build/web-stage/` from `Sources/AmbientKit`:

- the Mac host's files are left out (`Clip/`, `Host/`, `FrameImage.swift`, `StageClaim.swift`, `Rails.swift`,
  `ConfigFiles.swift`) and so is every scene folder the page does not carry. The carried folders are the
  folders declaring the types `Sources/AmbientKit/Web/WebScenes.swift` names, plus any folder those lean
  on (`Web/tools/folders.mjs`: Starlings runs Murmuration's flock inside itself, so Murmuration comes too);
- `import Foundation` is read as `import AmbientShim` (`Web/Shim/AmbientShim.swift`: the few Foundation
  types the scenes use — `Date`, a fixed-offset `TimeZone`, the hour cycle, `NSLock`, one string replace —
  over WASILibc), so the module links no Foundation at all;
- `Web/Kit/SceneRegistry.swift` takes the place of the Mac's registry (it lists `WebScenes.all`);
- `Web/Engine/` adds the C-ABI exports the loader calls.

It is then built for `wasm32-unknown-wasip1` as a reactor (`-mexec-model=reactor`), stripped
(`llvm-objcopy --strip-all`), and read back through the loader to write `scenes.json`. The staged copy is
written by content, so a rebuild recompiles only what changed. The Mac package (`swift build`,
`swift test`, `bin/ambient`) is untouched by all of this: its own files gained only seams that change
nothing on the Mac (below), and the glue in `Sources/AmbientKit/Web/`, which the Mac tests use.

## The contract

`ambient-engine.d.ts` is the authority; in prose:

```js
import { loadAmbient } from './ambient-engine.js';
const engine = await loadAmbient(new URL('./ambient.wasm', import.meta.url)); // or a Response, or bytes
const show = engine.createShow({ scene: 'koi-color', width: 288, height: 187 });
function frame(dt) {
  show.step(dt);
  ctx.putImageData(new ImageData(show.frame, show.width, show.height), 0, 0); // then scale, unsmoothed
}
canvas.onpointermove = (e) => show.pointerMoved(sceneX, sceneY);
canvas.onpointerleave = () => show.pointerLeft();
canvas.onclick = (e) => show.pointerClicked(sceneX, sceneY);
```

**`loadAmbient(wasm)`** takes the module's URL (string or `URL`; `instantiateStreaming` with a fallback to
the bytes when the server's Content-Type is wrong; in Node a `file:` URL is read from disk), a `Response` or
its promise, or the bytes. It sets the clock to the visitor's own (below) and returns the engine.

**`engine.scenes`** — the scenes in the web play order, each `{ name, title, group, color, seasonal,
drawsPointer, seasons? }`: `koi-color`, `planets`, `koi-ripple`, `jellyfish`, `reef`,
`tea-garden`, `bonsai`, `valley`, `high-country`, `city`, `starlings`, `fireflies`, `night-sky`, `rain`,
`sand-garden`. `title` and `group` are Ambient's own. `seasonal` is the five scenes with a year, and each
of those carries `seasons`: where spring, summer, autumn and winter each read as themselves, as four
phases of `yearPhase` (VX-1100; the table under "The seasonal scenes").
`drawsPointer` is true for every one of them (each paints its own stand-in for the pointer — a dragonfly,
a strider, a butterfly, a moth, shears, a peregrine… — so the page hides the cursor over it, as the Mac
does). `koi`, the Director's fallback, is carried and can be asked for by name, but is not listed.

**`engine.setClock(unixSeconds, utcOffsetSeconds, { frozen?, twelveHour? })`** — the scenes' true time and
the visitor's zone. The loader calls it once with the visitor's own (`Date.now()`,
`-getTimezoneOffset() × 60`, and `twelveHour` from `Intl`'s hour cycle); after that the clock runs on by
itself. `frozen: true` holds it at that instant until the next call (renders, tests). The koi pond's
light, the reef's and the city's sky follow the hour in that zone, and the city's billboard tells the
visitor's local time in the visitor's clock style.

**`engine.createShow({ scene, width, height, seed?, dissolveSeconds?, fps?, keepClear? })`** — a show: Ambient's
`Director` on that scene at that size in scene pixels, `stay` on, never moving on by itself. `seed`
(bigint or number) defaults to random; the same seed and size make the same scene. `dissolveSeconds`
defaults to Ambient's 3; `fps` to Ambient's 12 — give the rate the page steps at (Ambient caps a slow step
at two frames' worth of time, so a hitch never snowballs). A side must be **64 … 4096** scene pixels
(`engine.minSide`, `engine.maxSide`); anything else, or an unknown scene, throws. `keepClear` is a box
to keep clear (below), default none.

**The show**:
- `step(dtSeconds)` advances by real seconds and paints. A long gap is capped at half a second (a tab
  coming back from the background does not race).
- `frame` — the picture after `step`: RGBA, `width × height × 4`, alpha 255. A view on the module's
  memory: put it on the canvas at once; never keep it across a step. (It is re-made when the memory grows.)
- `scene` (the scene on screen; while one dissolves in, that one), `dissolving`.
- `go(name)` — Ambient's random pixel dissolve to that scene (it drops a seek in progress);
  `restart()` — the same scene afresh from a new seed (ignored mid-dissolve, as on the Mac);
  `speed` — Ambient's ¼ … 32 (clamped), each show its own: the scenes' own time, and their clock, run that
  much faster.
- `pointerMoved(x, y)`, `pointerLeft()`, `pointerClicked(x, y)` — scene pixels, y down. A click is a move
  to the point, then the click (what the Mac host reports). A pointer still for four seconds has left, by
  the Director's own rule.
- `yearPhase()` — `null` without a year; else 0 … 1 through the year with **0 the first day of spring and
  the seasons the quarters** (0 spring, 0.25 summer, 0.5 autumn, 0.75 winter). While a seek runs, the
  phase it is turning to.
- `seekYear(phase)` — turns the year: the scene runs on unseen to that phase (the last frame stays up
  meanwhile), and on to the middle of a day where it has a day of its own, then the new state arrives
  through the Director's random pixel dissolve. Always **forward**: a phase behind the present is most of
  a year ahead (that is the scene living that year, which is the honest road). Asked mid-dissolve, it
  turns once the dissolve has landed; asked for a scene without a year, it does nothing. `seeking` is
  true from the call until the turned year has fully dissolved in.
- `remake({ width, height, keepClear?, seed? })` (VX-1155) — this show at another size: a **new** show,
  built by Ambient's own rebuild (`Director.rebuilt`, what a new pixel size does on the Mac), so the engine,
  not the page, decides what survives a rebuild. It carries the scene this show is on (while one dissolves in
  by `go` or `restart`, that one) standing at its place in its year — `yearPhase()` reads the same — and at
  its hour where it keeps a day of its own (the tea garden, the valley, the high country); and this show's
  `speed`, frame rate and dissolve, and its scenes' clock (at another speed it runs ahead of the true time:
  the koi pond's light, the reef's and the city's sky). A turn of the year under way is finished by it: the
  new show stands at the last phase asked (a season asked while the last turn still dissolves in, not the
  turn landing), at the middle of a day, with nothing turning and nothing dissolving. The seed is fresh (random unless given: the same seed, size, box and place make the same
  scene), the pointer has not met the new show, and `keepClear` is the box for the new size (none unless
  given). This show is untouched and alive until the page destroys it, so a refusal — a side outside
  `minSide … maxSide` (a RangeError), or a destroyed show (an Error) — leaves it standing. A page rebuilding
  its picture at a new size remakes the live show, and calls `createShow` only when there is none.
- `keepClear` — `{ x, y, width, height }` in scene pixels (y down) or `null` (VX-1100): a box of the picture
  the scenes keep what the eye rests on out from under — the page's title. A fact scenes read **when they are
  built**: the show itself, a `go`, a `restart`, a `seekYear` that builds the scene afresh (the city's).
  Setting it never moves anything already on screen. A scene that does not care ignores it; today only the
  city cares: its billboard (with its face, the pigeons' perches on it, the snow on its top, a click on it)
  stands clear of the box — its building lower but no lower than the cat's roof; else the pair to one side
  of the box, the billboard on the outer side; else its building lower still, down to a roof above its
  shop; else its building taller where it stands, the billboard wholly above the box: with room over it in
  the picture where there is room (a laptop window under about 1 380 CSS px wide, whose title leaves too
  little beside it and too few rows under it), else with less, and where no whole board fits above the box,
  with the frame's top cutting however many of its rows do not (a phone held sideways, a short window:
  VX-1100's R-RV-1 and R-RV-4; since R-RV-6 the page places its title on the stage's own box, so a phone's
  browser bar no longer moves the box). There is no cap: on the shortest frames only the
  board's lower rows show over the title, and where the box reaches the frame's top none of it does. Every
  road clears the box, so the part of the billboard the picture shows is never under it. A billboard at the
  picture's top keeps its snow on its real top and takes a pigeon only where one fits in the picture. The same seed,
  size and box make the same city, so a season change leaves the billboard where it was. A box with a
  non-number in it, or no area, keeps nothing clear. On the Mac there is never a box, and the city is as it
  always was. (Separately, and with or without a box, the city's billboard now always stands whole from
  side to side, at every width from 240 up: on a narrow picture it ran off the right edge; only the layouts
  where it did change. On a short picture the frame's top may cut it: with no box as it always could, its
  height and its row the seed's own as on `main`, where the billboard's building is too low for its board to
  stand whole under the picture's top — at 267 × 120, a phone held sideways, in 12 of 20 cities; with a box,
  by the rule above.)
- `destroy()` frees the show in the module; every call after it does nothing (`destroyed`). A show the page
  drops without destroying is freed when it is garbage-collected (a `FinalizationRegistry`).

Several shows may be alive at once (the home pond and a hovered preview); each keeps its own Director, its
own scenes' clock and its own speed, and one never moves the other. Extras for tests: `engine.liveShows`,
`engine.memoryBytes`, `engine.seekBudgetMs` (how long a seek may run a scene on in one step: 6 ms by
default, so a seeking step with its drawing stays about 8 ms at 576 × 373).

### Where this differs from the contract first written (the site repo's `notes/runs/vx-1099-playground.md`)

- `setClock` takes a third, optional argument `{ frozen, twelveHour }`. Without it the clock runs on from
  the instant given (the record did not say; a page that set it once would otherwise have a stopped clock).
- `createShow` refuses a side under 64 scene pixels (`engine.minSide`): below that some scenes cannot lay
  themselves out — the city's street is some sixty rows tall, the night sky's dome and the tea garden fail
  under 40 — and a trap there would take every show in the module with it.
- `scene`, while a scene dissolves in, is the incoming one (as the Mac's panel marks it).
- Additions only: `engine.minSide`, `engine.maxSide`, `engine.liveShows`, `engine.memoryBytes`,
  `engine.seekBudgetMs`, `show.destroyed`, (VX-1100) `SceneInfo.seasons`, `createShow`'s `keepClear`
  and `show.keepClear`, and (VX-1155) `show.remake`.

### The seasonal scenes

| scene | its year | `yearPhase` | `seekYear` |
|---|---|---|---|
| `tea-garden` | 1200 s, quarters from spring; a 96 s day | its own phase | runs on, then to midday (`dayPhase` 0.42–0.58) |
| `high-country` | 1200 s, quarters from spring; a 90 s day | its own phase | runs on, then to midday (0.42–0.58) |
| `valley` | 1200 s, quarters from spring; a 90 s day | its own phase | runs on, then to midday (0.40–0.60) |
| `city` | 1200 s (`CityYear`), quarters from spring; the sky is the visitor's hour | its own phase | the same city (same seed) built at the phase, dissolved in (one step of 3–6 ms) |
| `bonsai` | 600 s, **not** quarters: 0 is late winter | mapped (below) | runs on (no day) |

**Where each season reads as itself** (`SceneInfo.seasons`, `WebYear.seasons`; VX-1100). The quarters are
the calendar, not the look: early in the spring quarter the valley is still under snow and the high
country's meadow white, so a glyph that turned every scene to 0.06 for spring landed on a winter picture
there. Each scene names four page phases, the ones a season glyph turns the year to (a run-on seek lands a
little later, at the next midday):

| scene | spring | summer | autumn | winter |
|---|---|---|---|---|
| `tea-garden` | 0.12 (the cherry in blossom) | 0.30 | 0.58 (the maple red) | 0.82 (snow) |
| `valley` | 0.12 (the snow gone, the tree in blossom) | 0.30 | 0.60 (the tree orange) | 0.80 (snow) |
| `high-country` | 0.19 (the meadow green, the aspens in new leaf) | 0.30 | 0.60 (the aspens gold) | 0.85 (snow) |
| `city` | 0.09 (the street trees in blossom) | 0.30 | 0.60 | 0.82 (snow, the lights) |
| `bonsai` | 0.06 (blossom) | 0.30 | 0.60 | 0.80 |

Chosen by looking at the landings over several seeds at 288 × 187 and 293 × 633, and measured: the share
of the ground that is pale and colourless (snow, in sun or under a snowfall's overcast) at the landing of
a spring seek from winter, over 250 seeds — the valley's from 0.12 none over 10 % (from the old 0.06,
53 of 60), the high country's from 0.19 one at 14 %, a passing flurry over a green meadow (from 0.06,
60 of 60). Each point lies in its own quarter. Pinned: `WebGlueTests.theSpringGlyphFromWinterLandsOnSpringNotWinter`,
`Web/test/engine.test.mjs`.

The bonsai's seasons, read off its own curves (`density`, `blossom`, `leafColor`, `isWinter`): spring
0.02–0.29 of its year (the first leaves to the last fresh green), summer 0.29–0.50, autumn 0.50–0.82 (the
first turning to bare), winter 0.82–1.02. The page's quarters map onto these four spans linearly, each its
own length (`WebYear.bonsaiSceneYear` / `bonsaiPagePhase`, pinned both ways). Every scene with a year can be
built standing at a point of it (`SeasonalScene`, `Sources/AmbientKit/SceneYear.swift`: what `remake` builds),
and for a turn of the year a fresh build at the phase was tried first: it is one step, but that step is the
scene's whole warm-up, 24–35 ms in the module — over the 8 ms budget — where running on costs a third of a
second at most, spread over steps of the budget. The city's fresh build is cheap, so it keeps it. (A
`remake` is the one place that warm-up is spent at once: it is the cost of a new show, which a page that
rebuilds its picture paid before `remake` existed.)

## Adding a scene

A scene joins the module with one line, in `Sources/AmbientKit/Web/WebScenes.swift`, between
`web-scenes-begin` and `web-scenes-end`, at its place in the web play order. The worked example is
planets, which went in second, after the colour koi pond:

```swift
        WebScene(KoiColorPond.self, drawsPointer: true),
        WebScene(PlanetsScene.self, drawsPointer: true),   // planets: second in the web order
        WebScene(KoiRipplePond.self, drawsPointer: true),
```

- **The type** is the scene's `AmbientScene` (planets: `PlanetsScene`, in `Sources/AmbientKit/Scenes/Planets/`).
  The build finds the scene's folder by that type and carries any folder it leans on.
- **`drawsPointer`** is whether the scene paints its own stand-in for the pointer (planets: a small
  four-pointed star), so the page hides the cursor over it.
- **A scene with a year** conforms to `SeasonalScene` in its own folder (`SceneYear.swift`: its year, its
  day, and the same place built standing at a point of them — the README's "The scene system") and names a
  `WebYear` (in `WebYear.swift`: its year as the page's quarters from spring and back, where its seasons
  read as themselves, and which road turns it), as `TeaGarden` does with `year: .teaGarden`. Planets has
  none.
- **Build and test:** `Web/build.sh --opt --thumbs`, then `node --test Web/test/`. The catalog test there
  lists the web order (`engine.test.mjs`): add the new name to it at the same place.
- **Before shipping it**, hold it to the rest of this file:
  - the 32-bit rules (below);
  - the soak and the size sweep ("How it was checked": `node Web/tools/soak.mjs --scenes <name>`, and with
    `--minutes 0.5 --sizes …` for the sweep): its smallest legal size must not be above 64;
  - the comparison harness on nine cases of its own, as `Web/harness/spec-planets.json` is for planets,
    run on both sides and set side by side with `compare.mjs`.
- **The page** that shows it lists it too: one line in `Web/playground/playground.json`'s `scenes`, then
  `Web/playground/build.sh` and `node --test Web/playground/test/`; and on the site, one line in
  `src/data/playground.json`'s `scenes`, after `npm run playground-engine` has copied the new build in.

## 32-bit rules for scene authors

`Int` is **32 bits** in the module (wasm32), 64 on the Mac. Code that is right on the Mac can trap or give
another answer there:

- `1 << 53`, `Int.max`-sized constants, or any `Int` arithmetic that passes 2³¹ − 1 **traps** (overflow)
  or wraps differently. Shift and multiply big things as `UInt64`/`Int64`: `Double(UInt64(1) << 53)`.
- A hash on `Int` with `&*`/`&+` (`x &* 73_856_093 ^ y &* 19_349_663`) wraps at 2³² instead of 2⁶⁴:
  if anything above the low 32 bits matters, compute it in `Int64`/`UInt64`. (`UInt32(truncatingIfNeeded:)`
  of such an expression is the same on both: only the low bits survive.)
- `Int(someUInt32)` **traps** for half of all hashes; use `Int(truncatingIfNeeded:)` when the bits are
  what matter. `Int(someUInt64)` traps past 2³¹ − 1.
- `Int(x.rounded(.down))` of a noise coordinate or a time that can grow past 2³¹ traps: keep such a
  lattice in `Int64` (as `Noise.smooth` now does).
- Epoch seconds still fit in an `Int32` until 2038; milliseconds do not.
- Never depend on `hashValue` or the iteration order of a `Set`/`Dictionary` (they differ per run anyway).
- Every fix must be a no-op on the Mac: widen to `Int64`/`UInt64` explicitly; never change what the Mac
  computes. Prove it with the harness (a native dump before and after must be byte-identical).

Also: a scene must not trap at any size from 64 × 64 up, in any season.

## How it was checked

**The comparison harness** runs one spec — a scene, a seed, a size, a frozen clock the harness moves itself
(4:30 PM in Los Angeles, then each step's time), 12 steps a second, an integer-only scripted pointer that
sweeps, clicks every three seconds, leaves and comes back — natively through the glue
(`AMBIENT_WEB_DUMP=$PWD/Web/harness/spec-full.json AMBIENT_WEB_OUT=/abs/dir swift test -c release --filter webHarnessDump`)
and in the module under Node (`node Web/tools/harness.mjs Web/harness/spec-full.json dir`), writing every
step's frame hash and the frames at the checkpoints; `node Web/tools/compare.mjs macDir wasmDir --diffs d`
sets them side by side. The full spec is 15 scenes × seeds 1, 2, 3 × 576 × 373, 288 × 187, 195 × 422, 120 s.
`Web/harness/spec-planets.json` is the same nine cases for planets, which joined after the full spec was
written; it runs the same way on both sides (`spec-full.json` stays 135 cases). A spec may also name `runs`, clicks in
one place on top of the scripted pointer (`runClicks`, the same integer function on both sides, pinned on
both): `Web/harness/spec-planets-secret.json` is the nine planets cases with a run of five on open sky, ten
on the giant and five at a corner (VX-1100, planets' secret) — Mac against module, 9 of 9 identical at
every step. `Web/harness/spec-tall-frame.json` is the tall frame's 24 cases (VX-1100: the tea garden and the
high country, each composed for a frame taller than wide × seeds 1, 2, 3 × 576 × 373, 288 × 187, 195 × 422,
293 × 633, 120 s). A case may also carry `keepClear` and `seek` (the year turned at a step):
`Web/harness/spec-city-keepclear.json` is the city's 36 cases with the page's title-like boxes, the year
turned at step 300 (VX-1100: 576 × 373, 480 × 300, 288 × 187, 293 × 633, 250 × 445, and the three laptop
shows where the billboard goes above the title, 394 × 258, 427 × 234, 342 × 256, the year turned to autumn;
and since ladder round 1 a phone held sideways, 282 × 130, where the frame's top cuts the board, and a short
window, 342 × 167, where it stands with no room over it, the year turned to winter; seeds 1, 2, 3; and since
ladder round 2 a show of 100 rows, 427 × 100 (1280 × 300 at 2×), where the frame's top cuts 16 of its rows, and
282 × 130 with a box at the frame's top, where no row of it shows, seeds 4, 5, 6, the year turned to winter; 60 s).
**On the module VX-1100 shipped (`40d33e22…`)**, Mac against module: `spec-quick.json` 15 of 15,
`spec-planets.json` 9 of 9, `spec-planets-secret.json` 9 of 9, `spec-tall-frame.json` 24 of 24,
`spec-city-keepclear.json` 36 of 36 identical at every step; `spec-full.json` the table below, case for case.
**On VX-1155's module, `9f97dbf1…`** (`remake`; `createShow` and every scene as they were), the
same: `spec-quick.json` 15 of 15, `spec-planets.json` 9 of 9, `spec-planets-secret.json` 9 of 9, `spec-tall-frame.json`
24 of 24, `spec-city-keepclear.json` 36 of 36 identical at every step, `spec-full.json` the table below case for case
(117 of 135) — its dump of every spec byte-identical to `40d33e22…`'s, and the Mac's own dumps byte-identical across
the change. **On the module that ships now, `47cba092…`** (VX-1044: the flock and the sand garden cheaper at speed,
every frame as it was): its dump of every spec byte-identical to `9f97dbf1…`'s (228 cases), and the Mac's
`spec-full.json` dump against it the table below, case for case (117 of 135).

Mac against WebAssembly, the share of pixels that differ (9 cases a scene: 3 seeds × 3 sizes; the
worst case shown), from the final build (the planets row from `spec-planets.json`, on the module
`Web/dist` held then, `387efae7…`; the fireflies row was run again on `3e3099af…`, with its click ripple,
the scripted pointer clicking every three seconds: the same 9 of 9). Run again on the module VX-1100 shipped,
`40d33e22…` (after ladder round 2's fixes), against the Mac's dump from the same tree: the same table,
case for case, to the
first differing step and the worst share:

| scene | identical at every step (of 9 cases) | differing pixels at t = 0 | at 10 s | at 120 s, worst case | first differing step |
|---|---|---|---|---|---|
| koi-color | 2 | 0 | 0 | 29.41 % | 63–115 s |
| planets | **9** | 0 | 0 | 0 | — |
| koi-ripple | 8 | 0 | 0 | 0 | 120 s |
| jellyfish | **9** | 0 | 0 | 0 | — |
| reef | **9** | 0 | 0 | 0 | — |
| tea-garden | **9** | 0 | 0 | 0 | — |
| bonsai | **9** | 0 | 0 | 0 | — |
| valley | **9** | 0 | 0 | 0 | — |
| high-country | **9** | 0 | 0 | 0 | — |
| city | **9** | 0 | 0 | 0 | — |
| starlings | 0 | 0 | 0 | 3.34 % | 13–27 s |
| fireflies | **9** | 0 | 0 | 0 | — |
| night-sky | **9** | 0 | 0 | 0 | — |
| rain | **9** | 0 | 0 | 0 | — |
| sand-garden | **9** | 0 | 0 | 0 | — |
| koi | 8 | 0 | 0 | 0 | 106 s |

Every scene is **identical at t = 0 and at 10 s** in all 135 cases, and 117 of the 135 are identical at
**every step through 120 s**. The rest drift later, and the drift is libm's last bit, not an integer bug:
the Mac's libm and the module's (wasi-libc's, musl's) disagree by one unit in the last place on 4.4 % of
`sin` and `cos` results, 25 % of `atan2`, 38 % of `tan` (up to 3 ulps), 0.2 % of `exp` and `pow`, 1.2 % of
`sinf` (measured over 200 000 inputs each; `sqrt` and `fmod` agree exactly). A scene whose motion feeds
back on itself amplifies such a bit:

- **starlings** — the murmuration is a flock of boids steering by `atan2`, `sin` and `cos`; individual
  birds part ways after 13–27 s, and at 120 s 2–3 % of the pixels differ — the birds within the flock;
  the flock's shape, the sky, the water and the reeds are the same.
- **koi-color** — the koi steer and avoid one another; in seven of nine cases a frame differs after about
  a minute, five of them come back to identical frames by 120 s, one differs in 0.002 % of its pixels and
  one in 29 %: there the koi swim different paths (the pond, its light, the pads and the plants are the
  same).
- **koi** and **koi-ripple** — one case each where a single frame differs near the end and the next ones
  agree again: a pixel rounding the other way while drawing, with nothing fed back.

At each drifting case's first differing step only a handful of pixels differ (`Web/harness/spec-drift.json`, both sides): one pixel for every koi, koi-color and koi-ripple case,
3 to 17 for starlings.

**The proof that the Mac is unchanged**: the native harness dump taken before any 32-bit fix and the one
taken after every source change of this effort are byte-identical — every step's hash and every checkpoint
frame of all 135 cases; and `AmbientRender --frames` of all 24 Mac scenes at 576 × 373 and 195 × 422 (seed 7,
20 s, a wandering pointer, the clock pinned) is byte-identical to the effort's starting point `7338162`
(288 PNGs) — checked after the seams, after the 32-bit pass, and after the last change of the overnight
build (`946aac2`). **One scene has changed since, at her ask: fireflies, on a click** (the grass ripples
out from it — `notes/vx-1099-web.md`, "After her look"). Both scripted pointers click, so under them
fireflies' frames are no longer the ones `7338162` painted; with no pointer they are: `AmbientRender
--frames --scene fireflies` (seed 7, 576 × 373 and 195 × 422, 20 s, the clock pinned) from the build
installed on the Mac (build 525, main before this effort) and from this branch are byte-identical. No
other scene's source changed with the ripple. **And planets, on five clicks in one place (VX-1100, her
secret: `Scenes/Planets/PlanetsSecret.swift`)**: with no pointer, and under the wandering pointer (whose
clicks are seconds and scene widths apart), its `AmbientRender --frames` (seed 7, 576 × 373 and 195 × 422,
20 s, `--clock 16:30`) are byte-identical to `main`'s at `0d81378` (960 PNGs), and `spec-planets.json` (the
harness's pointer, clicking every three seconds) gives the same hash at every step as the module `main`
held. The
Mac suite: `swift test -c release` — 774 tests in 74 suites pass with the fireflies ripple (770 at `946aac2`; 738 in 71 before this effort,
every one still passing; 32 new: `WebGlueTests` 14, `WebHarnessTests` 2, `PlanetsTests` 16; then 4 for the ripple, in `FirefliesTests`); 791 in 75 with planets' secret (15 in `PlanetsTests`, 1 in `WebHarnessTests`, and the contact sheets' env-gated aid `PlanetsSecretSheets`); 799 in 76 with the tea garden's tall frame (7 in `TeaGardenTests` and the stills-and-sheets aid `TallFrameSheets`); 808 in 76 with the high country's (9 in `HighCountryTests`); 819 in 76 with VX-1100's two branches merged
(the engine's: `CityTests` 8, `WebGlueTests` 3); 823 in 77 at the integration (R-U4-1's three in `CityTests`,
and `WebSanitizerSweep`, which runs only when asked, below); 829 in 77 after ladder round 1's fixes (six in
`CityTests`: the page's box rule ported and held to the site's own boxes, the reviewer's grid, the board cut by the
frame, what rests on it, the frame's top with no box, the stream the layout hands back); 831 in 77 after ladder
round 2's (two in `CityTests`: phones held sideways with a browser's bar, and a box at the frame's top). And through the integration of VX-1100 (the
secret, the tall frames, the season points, the city's faults, its billboard round a box, R-U4-1): with no
pointer, `AmbientRender --frames` of all 25 Mac scenes at 576 × 373 (seed 7, 20 s, `--clock 16:30`) are
byte-identical to `main`'s at `0d81378` (6000 PNGs).

**The soak**: `node Web/tools/soak.mjs` — every scene for 30 simulated minutes at 16× (1350 steps), seeds
1, 2, 3 × 576 × 373, 288 × 187, 195 × 422, a pointer that moves, clicks, bursts twenty clicks (scattered, and since VX-1100 also in one place) and leaves, a
restart every 400 steps, the seasonal scenes starting the year in a different season per seed and
turning it every 150 steps: 135 cases, **0 traps** (328 s of Node); on the module VX-1100 shipped, `40d33e22…`,
every scene the module carries, koi too: 144 cases, **0 traps** (286 s; `c4dc9316…` the same, 299 s; `946312c1…`,
390 s). The size sweep (`soak.mjs --minutes 0.5 --sizes …`) found the
small-size traps above; at 64 × 64, 80 × 64, 64 × 80, 96 × 64 and 64 × 120, eight seeds, nothing traps. With
`--remake` (VX-1155: each scene with a year turned to each of its season points and remade at the sweep's size, so
built standing there), on `9f97dbf1…`: at those five sizes and eight seeds, 640 cases and 800 remakes, 0 traps; at
576 × 373, 480 × 300, 288 × 187, 195 × 422, 293 × 633, 574 × 144 and 282 × 130, three seeds, 336 cases and 420
remakes, 0 traps.

**The engine's tests**: `node --test Web/test/` (31: 25 through the real loader, 6 on the build's own tools —
`build.sh` driven with a fake toolchain, `sizes.mjs`'s ceiling, `folders.mjs`, `compare.mjs`; all 31 pass on
`9f97dbf1…`, VX-1155's `remake` among them) and the glue's Swift tests (`swift test --filter WebGlueTests`, 17;
`WebRemakeTests`, 7; and `WebHarnessTests`).

**Memory, under AddressSanitizer** (VX-1100, R-U4-3): `Tests/AmbientKitTests/WebSanitizerSweep.swift` runs every
scene the module carries natively through the glue's `WebShow`, as the page drives it, built with the
sanitizer (`AMBIENT_ASAN_SWEEP=all swift test -c release --sanitize=address --scratch-path <dir> --filter
webScenesUnderTheSanitizer`): 16 scenes × 576 × 373, 480 × 300, 293 × 633, 250 × 445, 282 × 130 × seeds 1, 2, 3,
two simulated minutes at 30 steps a second with the harness's pointer, bursts of clicks in one place, a season
turned and a restart; every scene into the next in the page's order by `go` the moment each dissolve lands,
twice round; rain to the sand garden fifty times at varied moments; a show remade at a new size
mid-dissolve; and a canary, the city where its shimmer once wrote past the canvas. **359 cases, clean** (no
report). The canary proves the build sees that fault: with the shimmer's old band put back it stops at once,
`heap-buffer-overflow … 0 bytes after 61440-byte region` in `CityScene.drawShimmer`, with its stack. Since ladder
round 1 a part `boxes` (in `all`): the city with the page's own title box where its billboard stands at the
picture's top — 282 × 130, 267 × 150, 342 × 167 and 240 × 172 (844 × 390 at 3×, 667 × 375, 1024 × 500 and 600 × 430
at 2×), seeds 1 … 6, a seek into each season, bursts of clicks on the billboard's part in the picture, a restart —
**24 cases, clean** on the code ladder round 1's module was built from, with the canary's 60
(`AMBIENT_ASAN_SWEEP=boxes,canary`). Since ladder round 2 it also holds 427 × 100 (1280 × 300 at 2×: the frame's
top cutting 16 of the board's rows) and 282 × 130 with a box at the frame's top (no row of it showing): **36 cases,
clean**, with the canary's 60, on the code the module above is built from (96 cases, no report).

## Sizes

| `ambient.wasm` | raw | gzip -9 | brotli 11 |
|---|---|---|---|
| **`Web/build.sh --opt`** (binaryen `wasm-opt -O3`; what `Web/dist` holds, `47cba092…`, 6 439 487 B: VX-1044, the flock and the sand garden cheaper at speed; the thumbnails byte-identical to the module before it) | **6.14 MB** | **2.29 MB** | **1.64 MB** |
| the same before VX-1044 (`9f97dbf1…`, 6 433 460 B: VX-1155, `remake`; the thumbnails byte-identical to the module before it) | 6.14 MB | 2.28 MB | 1.64 MB |
| the same before VX-1155 (`40d33e22…`, 6 431 758 B: VX-1100 after ladder round 2's fixes — the city's billboard above the title with the frame's top cutting however many of its rows do not fit, no cap, and no least-overlap road; the thumbnails byte-identical to `main`'s) | 6.13 MB | 2.28 MB | 1.64 MB |
| the same after ladder round 1's fixes (`c4dc9316…`, 6 433 145 B: the billboard above the title with the frame's top cutting at most ten of its rows where nothing else clears) | 6.14 MB | 2.28 MB | 1.63 MB |
| the same at the integration (`946312c1…`: planets' secret, the tea garden's and the high country's tall frames, the season points, the city's faults fixed and its billboard round a box, above the title where nothing else clears) | 6.13 MB | 2.28 MB | 1.63 MB |
| the same at U4 alone (`c26c67db…`: the city's short-height faults fixed, the billboard clear of a box and whole in the picture, and `keepClear`) | 6.09 MB | 2.26 MB | 1.62 MB |
| the same before U4 (`00e35649…`: VX-1100's catalog with each scene's `seasons`) | 6.08 MB | 2.26 MB | 1.62 MB |
| the same before VX-1100 (`3e3099af…`: planets, and the fireflies ripple) | 6.08 MB | 2.26 MB | 1.62 MB |
| the same before the fireflies ripple (`387efae7…`) | 6.08 MB | 2.26 MB | 1.61 MB |
| the same before planets joined | 5.98 MB | 2.22 MB | 1.59 MB |
| `Web/build.sh` | 8.48 MB | 2.69 MB | 1.84 MB |
| `Web/build.sh`, VX-1100 integrated (`4c3276a5…` at the merge; R-U4-1 on top, 9 075 005 B) | 8.65 MB | 2.75 MB | 1.89 MB |
| `-Osize` in place of `-O` (tried, not kept) | 8.23 MB | 2.62 MB | 1.80 MB |
| with all of Foundation (the first probe) | 58 MB | | about 16 MB |

The target was at most about 3.5 MB brotli'd (`sizes.mjs` now fails the build over it); a server sending it
brotli'd sends 1.64 MB. Of the 7.15 MB
of code before `--opt`, Ambient's own is about 2.4 MB, the Swift standard library and its specialisations for Ambient's
types about 3.9 MB, libc and the rest 0.75 MB; the data section (metadata, strings, tables) 1.23 MB. The
loader is 13 KB.

`--opt`'s module was put through everything the plain one was: the full comparison harness gives the same
table, case for case and step for step (every frame hash the same as the plain module's), the thumbnails
come out byte-identical, the 13 engine tests pass, and a ten-minute soak at 16× over every scene, seed and
size traps nothing. It is as fast (the step table below is its own; the plain module's is within ±10 %).
VX-1100's (`946312c1…`, after ladder round 1 `c4dc9316…`, after round 2 `40d33e22…`) was put through the same, its speed aside (the
tables below were not taken again): every spec as above, the thumbnails byte-identical to `main`'s, the 24
engine tests, the soak, and the shortest heights' sweep (below). VX-1155's (`9f97dbf1…`): the thumbnails
byte-identical to the module before it, the 31 engine tests, the page's tests, every harness spec as above, and the
size sweep with remakes (above); the long soak was not run again, since `createShow`'s road is byte-identical and a
remade show steps the same code. VX-1044's (`47cba092…`): the thumbnails byte-identical to the module before it, the
31 engine tests and the page's 86, every harness spec's dump byte-identical to `9f97dbf1…`'s; the soak and the sweeps
were not run again, since every step of every case is the module before it's.

The next levers: (1) a module per group of scenes, so the home page's pond loads only what the pond needs;
(2) Embedded Swift (no runtime metadata, a fraction of the size), which would need the scene protocol's
existentials and the config's Codable reworked — a large change. `-Osize` in place of `-O` buys almost
nothing (above).

## Timings (Node 22 on the Pro, Apple M3 Pro)

Loading: compile and instantiate 32 ms (Node, from bytes); the module's memory is 1.6 MB after loading and
grows to 15.6 MB once a show of every scene has been made at 576 × 373 (it never shrinks; made and destroyed
again, nothing more is taken — `Web/test`).

A step (`show.step(1/12)`: the scenes' update at 1×, the drawing and the RGBA copy) at 576 × 373, 240 steps
with a moving pointer (`node --test Web/test/timing.test.mjs`); nothing is over the 4 ms flag:

| scene | median ms | p95 ms |
|---|---|---|
| koi-color | 1.21 | 1.32 |
| koi-ripple | 0.57 | 2.29 |
| jellyfish | 0.83 | 0.86 |
| reef | 0.55 | 0.82 |
| tea-garden | 0.79 | 1.22 |
| bonsai | 0.24 | 0.34 |
| valley | 0.78 | 1.02 |
| high-country | 0.65 | 0.94 |
| city | 0.37 | 0.38 |
| starlings | 0.86 | 0.93 |
| fireflies | 1.29 | 1.31 |
| night-sky | 0.83 | 0.85 |
| rain | 1.03 | 1.28 |
| sand-garden | 0.59 | 0.61 |

(Fireflies gained its click ripple after this table was taken. Side by side in one session, a moving pointer
and no click, 480 steps, three runs each: the module before the ripple steps in 1.19–1.20 ms at the median,
the one that ships in 1.21 ms, so the row stands. This table's own test printed 1.42 and 1.84 for fireflies
that evening: a busier machine, not the scene.)

Making a show — and `go`, which builds the incoming scene inside one step, as the Mac's Director does —
costs the scene's own set-up (several warm up a minute or more of their simulation):

| scene | a new show (or `go`), ms at 576 × 373 | at 288 × 187 |
|---|---|---|
| koi-color | 36.8 | 12.3 |
| koi-ripple | 5.3 | 2.8 |
| jellyfish | 22.3 | 11.1 |
| reef | 14.0 | 4.7 |
| tea-garden | 22.7 | 5.6 |
| bonsai | 6.1 | 2.6 |
| valley | 20.2 | 5.8 |
| high-country | 22.4 | 6.3 |
| city | 3.9 | 1.4 |
| starlings | 13.5 | 8.3 |
| fireflies | 7.1 | 3.0 |
| night-sky | 6.1 | 1.8 |
| rain | 51.8 | 14.4 |
| sand-garden | 12.1 | 3.7 |

The module runs at about 1.6 to 1.7 times the Mac's native time (the full harness: 135 cases of 1440 steps,
148 s in Node, 86-94 s native).

`seekYear` (`node Web/tools/seekbench.mjs`, 576 × 373, the default budget of 6 ms a step; from a fixed seed,
to the middle of each season in turn — so most of them go forward most of a year):

| scene | from | to | unseen-run steps | wall ms (run) | longest step ms | run at 60 steps/s | run at 12 steps/s |
|---|---|---|---|---|---|---|---|
| tea-garden | 0.369 | spring (0.125) → 0.155 | 6 | 38 | 6.7 | 0.10 s | 0.50 s |
| tea-garden | 0.155 | summer (0.375) → 0.395 | 3 | 18 | 6.2 | 0.05 s | 0.25 s |
| tea-garden | 0.395 | autumn (0.625) → 0.635 | 2 | 8 | 6.2 | 0.03 s | 0.17 s |
| tea-garden | 0.635 | winter (0.875) → 0.875 | 4 | 23 | 6.2 | 0.07 s | 0.33 s |
| bonsai | 0.887 | spring (0.125) → 0.126 | 2 | 10 | 6.2 | 0.03 s | 0.17 s |
| bonsai | 0.126 | summer (0.375) → 0.376 | 2 | 11 | 6.2 | 0.03 s | 0.17 s |
| bonsai | 0.376 | autumn (0.625) → 0.626 | 2 | 10 | 6.2 | 0.03 s | 0.17 s |
| bonsai | 0.626 | winter (0.875) → 0.876 | 4 | 25 | 6.2 | 0.07 s | 0.33 s |
| valley | 0.245 | spring (0.125) → 0.137 | 29 | 190 | 9.6 | 0.48 s | 2.42 s |
| valley | 0.137 | summer (0.375) → 0.375 | 9 | 60 | 9.3 | 0.15 s | 0.75 s |
| valley | 0.375 | autumn (0.625) → 0.662 | 7 | 48 | 10.3 | 0.12 s | 0.58 s |
| valley | 0.662 | winter (0.875) → 0.887 | 9 | 51 | 6.2 | 0.15 s | 0.75 s |
| high-country | 0.248 | spring (0.125) → 0.151 | 17 | 106 | 6.3 | 0.28 s | 1.42 s |
| high-country | 0.151 | summer (0.375) → 0.376 | 3 | 17 | 6.3 | 0.05 s | 0.25 s |
| high-country | 0.376 | autumn (0.625) → 0.676 | 6 | 38 | 7.1 | 0.10 s | 0.50 s |
| high-country | 0.676 | winter (0.875) → 0.901 | 5 | 29 | 6.2 | 0.08 s | 0.42 s |
| city | 0.386 | spring (0.125) → 0.125 | 1 | 4 | 3.7 | 0.02 s | 0.08 s |
| city | 0.125 | summer (0.375) → 0.375 | 1 | 5 | 4.6 | 0.02 s | 0.08 s |
| city | 0.375 | autumn (0.625) → 0.625 | 1 | 3 | 3.3 | 0.02 s | 0.08 s |
| city | 0.625 | winter (0.875) → 0.875 | 1 | 4 | 3.7 | 0.02 s | 0.08 s |

A seeking step is the budget plus the scene's drawing: about 6-7 ms, the valley's up to about 10 ms (one
of its update slices can be heavy); the whole unseen run of the worst case, most of a year of the valley, is 0.6 s at 60 steps a second and 3 s if
the page steps only 12 times a second.

## The Mac-side seams (each a no-op on the Mac)

- `Config.swift`'s file reading and writing moved, unchanged, to `ConfigFiles.swift`.
- `AmbientEnvironment` carries an optional time zone and clock style (nil = `TimeZone.current` and the
  locale, as before); the city, the reef and the colour koi pond read the zone through it, the city its
  clock style. The glue pins them to the visitor's for every call and lets them go afterwards. Since
  VX-1100 it also carries an optional box to keep clear (`keepClear`, nil on the Mac), pinned the same way
  to the show's; the city reads it once, as it builds its layout.
- The `Director` records each scene's seed and has two internal doors for the glue: `holdPicture()` (a
  still of the frame stands in while a scene runs on unseen) and `dissolve(into:)`.
- The 32-bit fixes: `Noise.swift` (`SplitMix64.unit`, `Noise.smooth`, `TileNoise.sample`), the valley's,
  tea garden's and high country's pixel hashes, and the bonsai's soil glyph.
- The city's street snow keeps three row ranges from turning inside out on a short picture.
- On the shortest pictures (VX-1100): the city's summer shimmer keeps its rows inside the picture (at 64 … 67
  rows it wrote a row or two past the canvas, which corrupted the module's memory), and the billboard's
  neighbour is never a building of negative height (at 69 rows and less its wall's rows turned inside out).
  Both change nothing at 68 and 70 rows and up. `node Web/tools/short-sweep.mjs` sweeps a scene's shortest
  heights alone and entered from every other scene, in one module, with a watchdog for hangs: on the
  module VX-1100 shipped (`40d33e22…`), 11 560 cases (the city, 64 … 80 rows), 0 traps, 0 hangs (347 s; `c4dc9316…`
  the same, 370 s).

## What is left

- A scene change (`go`, `restart`, a new show, a `remake`) builds the scene in one step: up to 52 ms (rain), 37 ms
  (koi-color) at 576 × 373 — a hitch of a few frames, as on the Mac (a `remake` costs what a new show of the same
  scene at the same point of its year costs; the valley's dearest point is its autumn). Building it off the
  frame would need the Director to build ahead.
- Exact equality ends where libm's last bit is amplified (starlings after 13-27 s, koi-color after about a
  minute in some cases). Going further would mean one libm on both sides, which would change what the Mac
  computes, so it is not done.
- The visitor's UTC offset is read at load: a page left open across a daylight-saving change is an hour off
  until it calls `setClock` again (or reloads). The module knows no temperature (Ambient's weather is off
  by default), so the city's billboard shows the time alone.
- The module has run under Node 22 (V8) here, and in headless Chrome (158, on the Pro): on the site,
  both of its pages on the production build, every scene (the site's `notes/runs/vx-1099-playground.md`
  has the figures), and this repo's own page, `Web/playground/`, every scene (`notes/vx-1140-plan.md`,
  Unit A's closing record). No other browser has run it yet: Safari and Firefox are untried.
- `seekYear` is always forward, by design (above).
