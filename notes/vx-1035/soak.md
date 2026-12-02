# The scenes' soak (VX-1035, plan §14)

Headless; no source or test file changed. Code under test `987d5c2` (identical in code to main `3f8c51c`: only a notes line differs), built once with `swift build -c release` (no warnings), on the Pro (Apple M3 Pro, 12 cores), 2026-11-22 19:24–21:27. All 24 registered scenes (`AmbientRender --order --config ambient.json`).

**Headline: no crash, no leak, no scene slowing with age.** 722 runs, every one exit 0; no `AmbientRender-*.ips` crash report written after 19:27. Every scene's quiet footprint holds flat from ten minutes to two hours, except sand-garden's slow creep (no leak; MINOR 1). No scene breaks its 1× bars outright. Sand-garden's two-hour window is the one just over 1 ms/frame. At speed the flock (starlings, murmuration) and sand-garden cost 4–5.4 ms/frame at 16× and 8.4–9.7 at 32×, and shore 2.0 / 3.5. All 438 tests in the 28 scene suites pass in release, every click-storm pin among them.

## Method

```
B=.build/out/Products/Release/AmbientRender
# every run, one process, under /usr/bin/time -l (exit code; maximum resident set size; peak memory footprint):
/usr/bin/time -l $B --config ambient.json --scene NAME --stay --pointer wander --bench --seed 1 …
#   Pro 10 min   --size 576x373 --clock 12:00 --skip 600  --seconds 60
#   Pro 2 h      --size 576x373 --clock 12:00 --skip 7200 --seconds 60
#   Air 10 min   --size 490x319 --clock 18:00 --skip 600  --seconds 60     (crosses dusk into night)
#   Air 2 h      --size 490x319 --clock 18:00 --skip 7200 --seconds 60
#   16x, 32x     --size 576x373 --clock 12:00 --speed 16|32 --seconds 60   (720 frames; 20 | 40 update calls a frame)
#   sizes        each pane size (864x559 576x373 432x280 346x224 288x187 735x478 490x319 368x239 294x192 245x160)
#                × --seed 1|2, --clock 15:00 --skip 120 --seconds 5         (exit code only)
# age curves (koi-color, sand-garden): the Pro 2 h command with --skip 600 1800 3600 7200 14400 (28800), with and
#   without --pointer wander, and koi-color with the clock moved against the age (--clock 10:00 --skip 7200,
#   --clock 13:50 --skip 600)
# determinism: every scene, --skip 600 --seconds 0.1 --frames DIR, twice in separate processes, PNGs compared by md5
#   (koi-color also at --skip 7200)
# leaks: leaks --atExit -- $B … --scene sand-garden … --skip 1800|7200 --seconds 5
# tests: swift test -c release --filter '\.(<the 28 suites in the scene test files, KoiPondTests included>)/'
```

- `ambient.json` sets 12 fps. A frame is 1/12 s, and two simulated hours are 86,400 frames, each stepped AND drawn (`--skip` plays frame by frame). `--bench` then times 720 more frames (ms/frame). Separately it times 900 `update` calls of 1/15 s on a twin scene warmed for the same simulated time with the same scripted pointer (ms/update). At her own 30 fps a 16× frame makes 8 update calls, not 20: the per-frame costs at speed fall, and the per-second cost is the same.
- The scripted pointer roams, clicks every 2.5–5.5 s while roaming, rests and leaves; over two hours that is several hundred spread-out clicks. **The tool has no denser click mode**, so the click storm is each scene's own pin. The table names it; all ran green in release at 21:26.
- Timing runs went one at a time, gated to start only below load 5. The exit-and-memory lanes ran four at a time and never beside a timing run. Each run's log (`.build/soak/runs/<id>.log`) holds its start and end wall time and the load at both. A timing run above load 6, or whose real time exceeded its CPU time by a quarter, was re-run. Harness: `.build/soak/run.py`, `gen.py`, `table.py`, `final.py` (not committed).
- **Memory:** the Mac was swapping (2.4 GB used, thin free pages) and, while it is, peak RSS of identical runs varies by several MB. koi-color's 2 h run read 25.7, 20.1 and 23.8 MB on three runs of one command. Peak footprint is steadier: quiet runs agree to 0.01 MB at every age, and under load it still varied 1.9 MB. So the leak verdict rests on the quiet footprints and the age curves. RSS is in the table as asked.
- **Determinism:** all 24 scenes render byte-identical frames for the same seed in two processes (koi-color at 2 h too).

## Load averages (1-minute), by batch

| when | batch | load |
|---|---|---|
| 19:28–19:33 | first eight scenes' timings | 3.1–7.3 (city, koi-color, jellyfish above 6: re-run 20:14–20:16 at 2.2–5.0) |
| 19:33–19:58 | first eight's exit, memory, sizes | the pause, then 12–28 (`mediaanalysisd`, `corespotlightd`, another session's build and simulator) |
| 19:59–20:04 | the other sixteen's exit, memory, sizes | 7–25 |
| 20:05–20:14 | koi-color age curve | 2.2–4.9 (the 4 h point ended at 6.5) |
| 20:16–20:55 | the other sixteen's timings | 2.6–6.8 (reef 10 min starved and koi-ripple 2 h ended at 6.8: re-run 20:56–20:58 at 1.8–2.3) |
| 20:56–21:16 | lighthouse 2 h re-run, sand-garden curve | 1.8–5.1 (the 8 h point ended at 11.4, the no-pointer 2 h at 14.2: marked below) |
| 21:16–21:20 | determinism; the first eight's Air memory re-taken | 8–13 (no timing used) |
| 21:20–21:27 | leaks; the scene suites | 5–21 (no timing used) |

## Pauses (the coordinator froze this soak for another session's timing runs)

- **19:33:27 → about 19:56:30.** In flight: the Air 2 h runs of valley, high-country, bonsai and tea-garden, which carry exit and memory only (their timings are not used). Their memory read low after the freeze, so the first eight's Air memory was re-taken at 21:17–21:20.
- **20:21:14 → about 20:41:30.** In flight: lighthouse's Pro 2 h run. Its timing was void and was re-run at 20:57 (0.553 ms/frame, 0.005 ms/update; the table shows the re-run).

## The table

Exit 0 everywhere. Also exit 0 for every scene: the 10-minute runs at both sizes, 16× and 32×, and all 20 size runs (10 pane sizes × 2 seeds). **Bold** burn-in is within 5 points of its bar. Burn-in is the worst `nothingBrightStaysStill` share the scene's own tests printed in the release run. The bar is 60% for colour scenes and 50% for 1-bit scenes, as each test asserts.

| scene | 2 h exit Pro · Air | peak RSS MB, Pro 10 min → 2 h | footprint MB, Pro 10 min → 2 h (Air) | ms/frame 10 min → 2 h | ms/update 10 min · 2 h | ms/frame 16× · 32× | burn-in / bar | storm pin |
|---|---|---|---|---|---|---|---|---|
| valley | 0 · 0 | 21.9 → 21.2 | 13.1 → 13.1 (10.4 → 10.4) | 0.38 → 0.46 | 0.008 · 0.008 | 1.08 · 1.84 | 52 / 60 | `ValleyTests.aClickStormLeavesTheValleyAnswering` |
| high-country | 0 · 0 | 23.7 → 23.7 | 14.9 → 14.9 (12.0 → 12.0) | 0.25 → 0.40 | 0.002 · 0.002 | 0.61 · 0.73 | **57** / 60 | `HighCountryTests.aClickStormLeavesItWorking` |
| bonsai | 0 · 0 | 18.8 → 18.8 | 10.2 → 10.1 (8.5 → 8.5) | 0.12 → 0.12 | 0.003 · 0.004 | 0.28 · 0.38 | 31 / 60 | none (untouched; single-click pins only) |
| tea-garden | 0 · 0 | 20.7 → 20.9 | 11.9 → 12.1 (9.8 → 9.7) | 0.43 → 0.45 | 0.002 · 0.002 | 0.51 · 0.56 | **56** / 60 | `TeaGardenTests.aClickStormLeavesItWorking` |
| wildflowers | 0 · 0 | 16.3 → 16.1 | 7.6 → 7.6 (6.4 → 6.4) | 0.15 → 0.15 | 0.003 · 0.007 | 0.16 · 0.20 | 30 / 60 | `WildflowersTests.aClickStormLeavesItWorking` |
| city | 0 · 0 | 19.5 → 19.5 | 10.0 → 9.9 (8.3 → 8.4) | 0.22 → 0.10 | 0.002 · 0.003 | 0.23 · 0.37 | 49 / 60 | `CityTests.aClickStormLeavesTheCityAnswering` |
| koi-color | 0 · 0 | 23.8 → 20.1 | 15.0 → 15.0 (12.9 → 12.2) | 0.85 → 0.89 | 0.009 · 0.009 | 1.16 · 1.42 | 53 / 60 | `KoiColorTests.aClickStormLeavesItWorking` |
| jellyfish | 0 · 0 | 17.3 → 17.4 | 8.8 → 8.8 (7.4 → 7.4) | 0.45 → 0.46 | 0.024 · 0.034 | 1.00 · 1.65 | 15 / 60 | `JellyfishTests.aClickStormLeavesItWorking` |
| reef | 0 · 0 | 19.3 → 19.3 | 10.6 → 10.6 (8.8 → 8.8) | 0.27 → 0.29 | 0.008 · 0.009 | 0.43 · 0.59 | 45 / 60 | `ReefTests.aClickStormLeavesItWorking` |
| shore | 0 · 0 | 20.0 → 20.0 | 11.4 → 11.4 (9.5 → 9.4) | 0.52 → 0.55 | 0.080 · 0.081 | 1.98 · 3.52 | 37 / 60 | `ShoreTests.aClickStormLeavesItAnswering` |
| big-sur | 0 · 0 | 17.7 → 17.7 | 9.0 → 9.0 (7.5 → 7.5) | 0.20 → 0.21 | 0.001 · 0.001 | 0.30 · 0.31 | **57** / 60 | `BigSurTests.aClickStormLeavesItWorking` |
| lighthouse | 0 · 0 | 18.5 → 18.6 | 9.8 → 9.9 (8.4 → 8.5) | 0.61 → 0.55 | 0.005 · 0.005 | 0.70 · 0.83 | 52 / 60 | `LighthouseTests.aStormOfClicksLeavesTheHornAnswering` |
| fireflies | 0 · 0 | 20.1 → 20.2 | 11.5 → 11.6 (9.8 → 9.7) | 0.82 → 0.66 | 0.010 · 0.011 | 0.99 · 1.22 | 32 / 60 | none (untouched) |
| starlings | 0 · 0 | 22.2 → 22.2 | 13.5 → 13.5 (11.3 → 11.2) | 0.58 → 0.52 | 0.234 · 0.225 | 5.37 · 9.74 | 53 / 60 | `StarlingsTests.aClickStormLeavesItAnswering` |
| rome | 0 · 0 | 18.5 → 18.5 | 9.6 → 9.6 (7.9 → 7.9) | 0.08 → 0.13 | 0.001 · 0.001 | 0.31 · 0.40 | **57** / 60 | `RomeTests.aClickStormLeavesItAnswering` |
| life-clear | 0 · 0 | 18.6 → 18.7 | 10.0 → 10.1 (8.6 → 8.7) | 0.07 → 0.07 | 0.008 · 0.008 | 0.21 · 0.36 | 16 / 60 | `LifeClearTests.aClickStormLeavesItWorking` |
| koi | 0 · 0 | 16.7 → 16.3 | 8.2 → 8.2 (7.0 → 7.0) | 0.42 → 0.41 | 0.006 · 0.006 | 1.51 · 1.65 | 38 / 50 | n/a (takes no pointer) |
| koi-ripple | 0 · 0 | 18.5 → 18.5 | 10.0 → 9.9 (8.4 → 8.3) | 0.66 → 0.69 | 0.007 · 0.007 | 1.55 · 1.70 | 41 / 50 | `KoiRippleTests.aClickStormLeavesThePondAnswering` |
| rain | 0 · 0 | 34.1 → 32.8 | 25.6 → 25.5 (19.4 → 19.4) | 0.63 → 0.56 | 0.054 · 0.048 | 1.22 · 1.88 | 41 / 50 | `RainTests.aClickStormLeavesTheGlassAnswering` |
| snow-pines | 0 · 0 | 20.1 → 20.1 | 11.4 → 11.4 (9.3 → 9.4) | 0.63 → 0.72 | 0.022 · 0.019 | 1.18 · 1.82 | 35 / 50 | `SnowPinesTests.clicksAndNonsenseNeverPileUp` (bounds only) |
| night-sky | 0 · 0 | 16.0 → 16.0 | 7.4 → 7.4 (6.4 → 6.4) | 0.77 → 0.78 | 0.000 · 0.000 | 0.52 · 0.62 | **45** / 50 | `NightSkyTests.clicksNeverPileUpWithoutEnd` (bounds only) |
| murmuration | 0 · 0 | 16.1 → 16.1 | 7.5 → 7.5 (6.5 → 6.4) | 0.50 → 0.51 | 0.236 · 0.233 | 4.54 · 9.26 | 43 / 50 | `MurmurationTests.aClickStormLeavesItAnswering` |
| sand-garden | 0 · 0 | 24.9 → 25.5 | 16.3 → 16.9 (12.9 → 13.2) | 0.69 → 1.07 | 0.178 · 0.248 | 4.03 · 8.44 | 42 / 50 | `SandGardenTests.aClickStormLeavesTheGardenAnswering` |
| life | 0 · 0 | 16.6 → 16.7 | 7.9 → 8.0 (6.9 → 7.1) | 0.19 → 0.19 | 0.020 · 0.019 | 0.51 · 0.85 | 39 / 50 | `LifeClickTests.aClickStormLeavesTheGardenWorking` |

Where 10 min and 2 h differ (high-country, city, rome, fireflies), the two windows fall in different seasons, weather or hours. The age curves below show the difference is the state, not the age.

### The two age curves (Pro size, quiet unless marked)

| age | koi-color ms/frame · ms/update · footprint MB | sand-garden ms/frame · ms/update · footprint MB |
|---|---|---|
| 10 min | 0.84 · 0.0085 · 14.97 | 0.70 · 0.181 · 16.28 |
| 30 min | 0.89 · 0.0085 · 14.97 | 0.83 · 0.253 · 16.39 |
| 1 h | 0.84 · 0.0091 · 14.98 | 0.72 · 0.191 · 16.78 |
| 2 h | 0.89 · 0.0090 · 14.98 | 1.09 · 0.253 · 16.92 (and 1.07 · 0.248 on the first run) |
| 4 h | 0.92 · 0.0088 · 14.97 | 0.76 · 0.204 · 17.38 |
| 8 h | — | 0.86 · 0.283 · 17.58 (ended at load 11.4; the update figure is not clean) |
| no pointer, 10 min | 0.67 · 0.0080 · 14.92 | 0.62 · 0.142 · 15.78 |
| no pointer, 2 h | 0.83 · 0.0085 · 14.92 | 1.23 · 0.165 · 16.28 (ended at load 14.2; the timings are not clean) |
| clock moved against age | 10:00 + 2 h: 0.87; 13:50 + 10 min: 0.84 | — |

## Findings

**BLOCKER — none.** No trap in any scene: two hours at the Pro's and the Air's sizes (48 runs), ten minutes at both (48), 16× and 32× (48), every size the pane reaches on both Macs with two seeds (480), the age curves to 4 h and 8 h, and the 438 scene tests in release. `SceneSizeTests` passes too.

**MAJOR — none.** Nothing breaks a bar by more than a hair, and nothing grows unboundedly within a show's lifetime.

**MINOR** (ranked):

1. **sand-garden is the heaviest scene at 1× and the only one whose memory climbs.**
   - Its two-hour window costs 1.07–1.09 ms/frame (two quiet runs), the only scene over §4's rough 1 ms. Its update costs 0.18–0.25 ms, rising and falling with the garden's stage rather than with age (the curve), so it sits at §5's 0.25 ms bar. That gives 4.03 / 8.44 ms/frame at 16× / 32×.
   - Its peak footprint grows at every point of the curve: 16.28 → 17.58 MB over 8 h, about 0.16 MB/h, with the pointer or without.
   - `leaks --atExit` finds 0 leaks at 30 min and at 2 h. Live heap: 1,942 allocations / 8,555 KB → 1,990 / 8,634 KB, so the heap grew 79 KB while the footprint grew about 0.5 MB.
   - So it is creep, most likely fragmentation from the per-pebble sprite buffers each landing allocates (`Stones.swift:55`); a cap is not missing (waiting, pebbles and mends are all capped). Harmless over a show; worth a look in the same pass as the update cost.
   - Show it: `$B --config ambient.json --scene sand-garden --stay --pointer wander --bench --seed 1 --size 576x373 --clock 12:00 --skip 7200 --seconds 60` (1.09 ms/frame, 0.253 ms/update); the same run under `/usr/bin/time -l` with `--skip 600` and `--skip 28800` shows peak footprint 16.28 vs 17.58 MB.
2. **The flock (starlings, murmuration) is the heaviest at speed, as known going in.**
   - Update: 0.234 / 0.225 ms (starlings) and 0.236 / 0.233 ms (murmuration) at 10 min / 2 h. Just under the 0.25 bar, so 16× costs 5.37 and 4.54 ms/frame, and 32× costs 9.74 and 9.26 (9× and 18× their own 1× frame).
   - At 12 fps, 32× is about 12% of one fast core offscreen. Starlings embeds murmuration's simulation, so one fix to the flock's update serves both.
   - Show it: `$B --config ambient.json --scene starlings --stay --pointer wander --bench --seed 1 --size 576x373 --clock 12:00 --speed 16 --seconds 60`.
3. **shore is the third heaviest at speed:** 0.080 ms/update, so 1.98 / 3.52 ms/frame at 16× / 32×, 3.8× and 6.8× its 1× frame. It is the heaviest update among the scenes reworked in this run after the flock and sand-garden. Show it: the starlings command with `--scene shore`.
4. **Over 1 ms a frame at 16×, but the cost is in drawing, not in `update`.**
   - Frames at 16× / 32×: koi 1.51 / 1.65 and koi-ripple 1.55 / 1.70, valley 1.08 / 1.84, rain 1.22 / 1.88, snow-pines 1.18 / 1.82, koi-color 1.16 / 1.42, jellyfish 1.00 / 1.65, fireflies 0.99 / 1.22.
   - For koi and koi-ripple, `update` alone is 0.006 ms and 32× barely costs more than 16×. That fits the caustic field (`PondLife.swift:53`) being rebuilt at most once per DRAWN frame once a simulated second has passed (the plan's known item). koi is frozen.
   - For valley (frozen by R-1035-1), `update` stays at 0.011 ms or less across its year (timed at 5, 15, 17.5 and 20 min), so its extra 0.5–1.3 ms at speed is in drawing a fast-turning year.
   - Show any of these: the starlings command with `--scene NAME`.
5. **Burn-in within 5 points of its bar** (the scenes' own tests, release; burn-in is not re-measured here): high-country 57 / 60 (spring and summer), big-sur 57 / 60, rome 57 / 60, tea-garden 56 / 60 (summer; deep winter 55), night-sky 45 / 50 (seed 12). All pass. Show it: `swift test -c release --filter '\.(HighCountryTests|BigSurTests|RomeTests|TeaGardenTests|NightSkyTests)/'` and read the `nothingBrightStaysStill` lines.
6. **Click-storm pin gaps.** bonsai and fireflies answer clicks but have no storm pin. Both are untouched in this run, so §5 does not bind them, and both survived the soak's scripted clicking. snow-pines and night-sky have 400-click pile-up pins that check their lists stay bounded but not that a click still answers afterwards. koi takes no pointer.

## What could not be measured

- **A click storm denser than the scripted pointer's.** `AmbientRender` has no such mode, so the scenes' own pins stand in (all green), and no scene code was written.
- **Cost on screen.** This run was headless; rail 6's on-screen cost belongs to a live look.
- **Her 30 fps config.** The soak ran `ambient.json`'s 12 fps; at 30 fps the per-frame costs at speed fall, and the per-second costs stay the same.
- **Air memory under calm.** The Air memory pairs were taken at load 6–25 while the Mac swapped. They are kept as exit-code evidence and as a rough cross-check of the Pro's quiet footprints, with which they agree except where the load was 12 or more.
