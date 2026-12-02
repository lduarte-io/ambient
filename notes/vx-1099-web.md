# Ambient on the web — the engine (VX-1099)

**STATUS: MERGED to main on 2026-11-28 (`61b701b`, a merge of `vx-1099-web`) at her word, and installed on the
Pro (`bin/ambient install`: build 573, 25 scenes, planets first of Places). The site that shows it is live
(stargazing.tech/playground).** Built 2026-11-27 on branch `vx-1099-web` with `planets` (merged in at `1b48bd5`),
two ladder rounds' fixes, then her look's changes (below) and one more cold review's. The run's record is the
site repo's `notes/runs/vx-1099-playground.md` (her words, the road, the engine contract as first written, what
shipped). The full account of the engine — the build, the contract, the measurements — is `Web/README.md`;
this file is the short record. Left for her: the Air's install (`git pull && bin/ambient install` there).

## After her look (2026-11-27, late evening)

Her words, the passages about Ambient: "it would be nice if clicking could make a grass ripple start in
fireflies." and "i'd like for the planet one to be added to ambient the mac app - I love it."

- **The fireflies ripple** — `Scenes/Fireflies/MeadowGrass.swift` (`MeadowRipple`; `MeadowWind.startRipple` begins
  one, `rippleBend` is what it asks of the grass) and one line in `FireflyMeadow.pointerClicked`. A click still
  claps; it now also sets a ripple going in the wind: two rings, one behind the other, spreading over the
  ground from where the click landed (a click in the sky lands in the middle distance), each leaning the grass
  away from the middle as it passes, so the blades bend and pale in a band exactly as under a gust's crest. It
  spends itself in 4.2 s; at most six run at once (a run of clicks drops the oldest). It is part of the wind
  (`at` = `steady`, the wind as it was, plus the ripples). The rings are broad because the wind is sampled on
  the grass's own coarse grid (20 bands of depth): a thinner ring fell between the bands and showed only at
  its sides.
- **A perched firefly rides the ring** — `MeadowSwarm.move`: while a ripple runs, a fly on a blade asks the
  wind where that blade is drawn asking it (the middle of its band of depth, `MeadowGrass.depth(ofBand:)`), so
  it stays on the tip; asked at the blade's own depth it sat up to 6.6 px off it as a ring passed (the cold
  review's finding). With no ripple it asks as it always has.
- **No click, no change** — fireflies' frames without a pointer are byte-identical to the installed app's
  build (`AmbientRender --frames`, seed 7, 576 × 373 and 195 × 422, 20 s), checked again after the review's
  fixes. The ripple draws no random number, and with none running the grass samples `steady` alone. The cost
  with no click: natively 0.757–0.762 ms a frame for the installed build against 0.768–0.773 before the
  sampling was hoisted (`AmbientRender --bench`, 120 s, three runs each); in the module, side by side, 1.19–1.20
  ms a step before the ripple and 1.21 with it.
- **Pins** — `FirefliesTests`: `aClickRipplesTheGrassOutward`, `theRipplePalesTheGrassWhereItPasses` (the
  ripple alone, no clap), `aRippleDiesAwayAndAStormOfClicksIsBounded`, `aPerchedFireflyRidesTheRingOnItsBladesTip`
  (red on the old swarm line: 6.6 px off the drawn tip; green: 0.0). `swift test -c release`: 774 tests in 74
  suites pass.
- **The module** — rebuilt (`Web/build.sh --opt --thumbs`): `3e3099af…`, 6.08 MB raw, 2.26 MB gzip, 1.62 MB
  brotli; the thumbnails came out byte-identical. `node --test Web/test/`: 19 pass. The comparison harness on
  fireflies (seeds 1–3 × the three sizes, the scripted pointer clicking every three seconds): 9 of 9 identical
  at every step, Mac against module. The soak on fireflies: 0 traps.
- **The review** — one cold Opus reviewer read this diff and the site's: no blocker, no major. Its findings
  and what was done with each are in the site repo, `notes/runs/vx-1099/review-after-her-look.md` (here: the
  perched firefly, the names, the pin without a clap, `Web/README.md`'s proof paragraph, the cost measured).
- **Planets on her Mac** — ruled by her words above: it stays registered, first of Places, as built.

## FOR A LATER READER

**What was built.** Ambient's own Swift scenes compiled to WebAssembly and driven from a web page, so the
page shows the same picture and plays with the pointer the same way:

- **The web build** — `Web/build.sh` stages a package from `Sources/AmbientKit` (the Mac host's files and the
  scenes the page does not carry left out; `import Foundation` read as `import AmbientShim`, `Web/Shim`), builds
  it with the swift.org 6.4.3 toolchain for `wasm32-unknown-wasip1` as a reactor, strips it, writes
  `scenes.json` and (`--thumbs`) the stills. No Foundation in the module.
- **The glue** — `Sources/AmbientKit/Web/` (`WebShow`, `WebEngine`, `WebScenes`, `WebYear`), compiled on the Mac
  too; the module's exports over it are `Web/Engine/Exports.swift`.
- **The loader** — `Web/js/ambient-engine.js` + `.d.ts` (ESM, no dependency, a hand-written WASI preview 1,
  browsers and Node 22). The contract is the `.d.ts`; its differences from the record's are listed in
  `Web/README.md` ("Where this differs"): a third `setClock` argument `{ frozen, twelveHour }`, a 64 … 4096
  side for a show, `scene` naming the incoming scene mid-dissolve, and test-only extras.
- **The 32-bit pass** — fixes in Ambient's source, each a no-op on the Mac: `Noise.swift`
  (`SplitMix64.unit`, `Noise.smooth`, `TileNoise.sample`), `valleyHash`/`tgHash`/`hcHash`,
  `Bonsai.drawSoil`. And one size fix, also a no-op on the Mac: `CityScene.drawStreetSnow`'s ranges.
- **The proof** — the comparison harness (`WebHarnessTests.webHarnessDump` natively, `Web/tools/harness.mjs`
  in the module, `Web/tools/compare.mjs`), the soak (`Web/tools/soak.mjs`), the seek bench
  (`Web/tools/seekbench.mjs`).
- **Tests** — `Tests/AmbientKitTests/WebGlueTests.swift` (14) and `WebHarnessTests.swift` (2);
  `Web/test/` (19, `node --test Web/test/`: 13 through the real loader, 6 on the build's own tools).
- **`Web/dist/`** — first usable at commit `a446bee`; the shipping build (`Web/build.sh --opt --thumbs`,
  binaryen's `wasm-opt -O3` over the module) since `78235da`.

**Adding a scene** is one line in `Sources/AmbientKit/Web/WebScenes.swift` between its markers, at its place in
the play order (planets: second, after `koi-color`); then `Web/build.sh --opt --thumbs` and the rest of
`Web/README.md`'s "Adding a scene" (planets is its worked example).

**Evidence lines.**
- Mac vs module, 15 scenes × 3 seeds × 3 sizes × 120 s: identical at t = 0 and at 10 s in all 135 cases;
  identical at every step through 120 s in 117. The rest — starlings (after 13–27 s; 2–3 % of pixels at
  120 s, birds within the flock), koi-color (after a minute in seven cases; at 120 s five back to identical,
  one 0.002 %, one 29 % — the koi swimming other paths), one transient frame each in koi and koi-ripple — begin
  as 1 pixel (koi scenes) or 3–17 (starlings) and are libm's last bit: Apple's and musl's libm differ by an
  ulp on 4.4 % of `sin`/`cos`, 25 % of `atan2`, 38 % of `tan` (200 000 inputs each).
- The Mac unchanged: the native harness dump before the 32-bit pass and after everything is byte-identical
  (all 135 cases, every step's hash and the checkpoint frames); AmbientRender's frames of all 24 Mac scenes
  at two sizes are byte-identical to the pristine `main` (288 PNGs), checked after each source change.
- `swift test -c release`: 770 tests in 74 suites pass at `946aac2` (738 in 71 before, all still passing; the
  new ones `WebGlueTests` 14, `WebHarnessTests` 2 and planets' `PlanetsTests` 16).
- Soak, 30 simulated minutes at 16×, 135 cases: 0 traps. Size sweep: three scenes trap below some size, on
  the Mac too (the city below about 135 rows before its fix, 64 after; the night sky and the tea garden below
  40), so the glue refuses a side under 64; from 64 × 64 nothing traps.
- `ambient.wasm` as shipped (`--opt`, with planets, after round 1): 6.08 MB raw, 2.26 MB gzip, **1.61 MB brotli**
  (sha256 `387efae7…`). Before planets: 5.98 MB raw, 2.22 MB gzip, 1.59 MB brotli (target ≤ 3.5; without
  `--opt` 8.48 / 2.69 / 1.84). The `--opt` module gives the same harness table step for step as the plain
  one, byte-identical thumbnails, all 13 engine tests, and a ten-minute soak with no trap.
- A step at 576 × 373 in Node: 0.24–1.29 ms median, every scene (flag at 4 ms: none). A seek's unseen run:
  at most 0.6 s at 60 steps a second (the valley, most of a year); a seeking step about 6-7 ms, the
  valley's up to about 10 ms.

**Open items.**
- A scene change builds the scene in one step (up to 52 ms for rain at 576 × 373): a hitch, as on the Mac.
- Browsers: the site has run the module in headless Chrome (158, on the Pro) since its first look, both pages
  on the production build, every scene (the site's run record has the figures). Safari and Firefox are
  untried.
- The visitor's UTC offset is read at load (a daylight-saving change while the page is open is an hour off
  until `setClock` is called again).
- ❓ (hers; ladder round 2's G2, not ruled) **Planets on her Mac.** As built, `planets` is registered in the
  Mac's `SceneRegistry.all` and placed first of Places in `ambient.json`, so once this branch merges and a
  build is installed it plays in her Mac's rotation. Her ask was for the site ("that's just because i'm on
  stargazing.tech"). The two options: (a) as built, it plays on her Mac, first of Places; (b) it stays
  registered, with `weight: 0` in `ambient.json`, so her Mac plays it only once she turns it on (the tools
  that name a scene still find it). The site is the same either way: the web module and its stills read no
  `ambient.json` (`WebShow.config` builds its order from `WebScenes`, and the stage leaves
  `ConfigFiles.swift` out). The same question is DECISIONS #113's in the site repo.

## Commits

`db16ff1` the Mac-side seams · `458a8c6` the glue · `7f587b5` the web build and the loader · `27f9d41` the
32-bit pass and the harness · `87028ec` small shows refused, the city's snow ranges, the soak · `eed3333` the
tests, the tea garden and the high country turning their year by running on · `a446bee` `Web/dist`, first
usable · `121cbbb` the README and this record · `78235da` the loader's input kinds and the shipping `--opt` build ·
`1b48bd5` / `8382352` planets merged in and carried · ladder round 1 (the site repo's
`notes/runs/vx-1099/review-round-1.md` and its dispositions): `11ce6e4` F1, a seek's held picture lets the scene go
of the pointer · `deca4b1` F2/F8/F15/F16, the tools fail when they should · `9dae186` F9 the scene docs · `aaa8a33`
the nits (F11–F13, F17, F18) · `946aac2` `Web/dist` rebuilt (`--opt --thumbs`, module `387efae7…`) · `d8931dc` the
loader's doc comment back in its place (the dist's loader recopied; the module unchanged) · ladder round 2
(`notes/runs/vx-1099/review-round-2.md` and its dispositions, in the site repo): `5a0fece` G8, a longer module
side called long · `e031f28` G7, `Web/harness/spec-planets.json` and its row · `7ccf200` G6, the docs brought
up to date · then G2's ❓ above, with this STATUS.

Round 1's proof: the native harness dump of the full spec (135 cases, every step's hash and every checkpoint
frame) and of nine planets cases is byte-identical before (`8382352`) and after every source change; the
rebuilt module matches the Mac at every step in 15 of 15 quick cases, 9 of 9 planets cases
(`Web/harness/spec-planets.json`, committed after round 2 so the claim reproduces from the repo: 0 differing
pixels at steps 1, 120 and 1440) and 117 of 135 full cases (the same drift as before); a soak of every
scene at the site's sizes and 64 × 64 (two seeds, four simulated minutes at 16×) traps nothing; the
thumbnails come out byte-identical.

## Decisions taken here (the architect's, recorded)

- **The staged copy over a second manifest or an env switch in `Package.swift`**: the Mac's manifest is not
  touched at all; the stage is generated from the sources on every build, never edited.
- **No Foundation**: a small shim (`Web/Shim`) stands in for the few things the scenes use; full Foundation would be
  58 MB, FoundationEssentials 12.8 MB before the scenes.
- **The zone and the clock style reach the scenes through `AmbientEnvironment`** (nil on the Mac = as before),
  rather than through a shim's `TimeZone.current`, so the Mac tests can check the city's billboard in another
  zone too.
- **seekYear runs the scene itself on** (tea-garden, high-country, valley, bonsai) — the scene living the
  year, under a still of the last frame — and builds the same place fresh only for the city, the one scene
  whose fresh build fits a step (3–6 ms; the tea garden's and high country's were 24–35 ms). Always forward.
- **The bonsai's year**, which is not in quarters, maps piecewise onto the page's quarters by its own curves
  (spring 0.02–0.29, summer –0.50, autumn –0.82, winter –1.02).
- **A smallest show of 64 × 64** rather than more scene fixes: a trap in one show kills the module; the
  city's snow got the one fix that took it from about 135 rows to 64 (a landscape phone at 3 points a pixel
  is 130).
- **Drift is reported, not chased**: exactness past libm's last bit would mean changing the Mac's maths.
