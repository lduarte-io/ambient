# T1 — the closing test batch (VX-1035 §8 row T1; VX-1003)

**STATUS: DONE** (Opus implementer, branch `vx-1035/tests`, worktree `~/dev/ambient-wt/v2/tests`;
everything pushed). Tests and test support only: no file under `Sources/` changed.

## FOR A LATER READER

- **Part 1, the registry-wide click-storm pin** (`Tests/AmbientKitTests/ClickStormRegistryTests.swift`,
  commit `2fcbb3b`): every registered scene, as byte-identical twins, takes 400 clicks in 20 simulated
  seconds and then still answers one more click; only `koi` takes no click (pinned exactly). All 24 pass;
  no FINDING. Its own pin (`ClickStormMethodTests`) shows it catches a scene whose clicks stop answering.
  1.1 s in release.
- **Part 2, VX-1003** — `Tests/AmbientKitTests/SoakLength.swift` is the one rule: release runs every long
  simulation exactly as written (the documented loop; it proves the bars); debug runs a twentieth of each
  length, the first seed/size/season of each list, and computes and prints — but does not assert — every
  bar that depends on the length (`if SoakLength.provesBars { #expect(…) }`). Plus `patience`, a
  helper process's wall-clock guard, ten times longer in debug.
- **Release is unchanged in meaning:** before and after, every test passes and the run's printed
  measurements (burn-in shares, the flock hash, every count it prints) are byte-identical; 735 → 738
  tests (the three new ones), the same parameterised case counts. 27.1 s → 29.3 s run (the new pin ~1 s).
- **Debug: 28 min 14 s → 5 min 39 s** (CPU 12,022 s → 3,433 s), and now GREEN where main's was red (two
  failures, both mechanisms below). **The two-minute target is NOT met.** What is left is unoptimised scene
  code in hundreds of behavioural tests whose scripts need their seconds (shortening them is not a length
  rule but a rewrite), slowed further when every core runs it at once (sampled: the Swift runtime's
  type-metadata lookups in unspecialised `Range` iteration, e.g. `ShoreSea.absorb`, contend across
  threads — the shore's storm pin takes 9 s alone and 339 s inside the full run). The one lever left is
  outside this batch's files: building `AmbientKit` optimised in the debug configuration
  (`Package.swift`), which is the architect's call.
- Timings were taken beside another session's probes (its word: the machine was not fully quiet); the
  load averages are beside each number below.

## Part 1 — the registry-wide click-storm pin

`Tests/AmbientKitTests/ClickStormRegistryTests.swift`, parameterised over `SceneRegistry.all` (every
scene, by name), at the Pro's size 576×373, seed 7, the storm's own dice seed 1035.

**Method — twins.** Two scenes built from the same seed, handed exactly the same pointer, stepped exactly
alike with `Director.advance` (frames of 1/12 s, so no step is over 1/15 s), drawn through the scene's
own `draw(into:)` for its kind (a colour frame as painted; a 1-bit frame dithered as the Director dithers
it) and compared byte for byte (`memcmp`) every sixth frame of the run-up: they must stay identical, or
the run is not a twin run (the pin fails, naming the frame). Then the pointer moves to a point for BOTH
twins and ONE click goes to twin A alone; both step on, drawn and compared every frame for three
seconds; the click answers when some frame differs. (The move is given to both, so it is the click and
not the pointer's stand-in arriving that A answers.)

1. **Before any storm** (a 6 s warm-up, then the click): does the scene take a click at all? The click is
   tried at a fixed grid of fifteen points — the middle of each third across (centre, left, right) at
   five heights (0.5, 0.7, 0.85, 0.3, 0.15 of the picture), the centre first — and the first that answers
   wins. A scene no point moves "takes no click". The set is pinned exactly: `takesNoClick == ["koi"]`,
   and every case asserts `(it answered) != takesNoClick.contains(name)`.
2. **The storm:** a fresh pair of twins, the warm-up, then 400 clicks at seeded points scattered over the
   whole picture across 20 simulated seconds (one every 0.05 s), the pointer moving to each in two steps
   from the last; then a 6 s settle in which the hand goes still and, at the Director's four seconds,
   leaves (`pointerLeft`). Then the one more click, at the same points in the same order but beginning
   with the one that answered before the storm, each try on a fresh pair replayed through the same
   storm. Some point must answer.
3. **No trap, no flood:** the median wall time of a stormed frame (its pointer events and its step) and of
   a settled frame must stay within 25× the warm-up's median plus 1 ms. Generous on purpose (the suite
   runs in parallel; a timing pin must not flake); a scene that floods itself with objects costs orders
   of magnitude.

The four scenes that read the time of day (`city`, `reef`, `shore`, `koi-color`) are built on a pinned
clock of their own (a summer noon, UTC; `koi-color` by its `hourOverride`), so neither the hour the suite
runs at nor another test pinning the shared clock can tell the twins apart.

**The pin is not hollow:** `ClickStormMethodTests.aSceneWhoseClicksStopAnsweringIsCaught` runs the same
machinery on a test-only scene whose clicks fill a list nothing empties (the valley's old ice): it
answers before the storm and NOT after it.

**Results (release, 2026-11-22), every one green — 1.1 s for all 24:**

| scene | answers before the storm | after it | stormed step vs warm-up |
|---|---|---|---|
| koi | takes no click (the frozen scene; pinned) | — | — |
| valley | centre low (the pond: seed 7 is spring, so a stone) | centre low | 1.8× |
| city | left (the middle of the left third; its clicks answer on windows, trees, the cat, the hydrant, the board) | left | 1.0× |
| high-country | right | right | 12.5× (0.001 → 0.018 ms) |
| every other scene (bonsai, life, night-sky, fireflies, lighthouse, life-clear, snow-pines, murmuration, koi-ripple, rome, wildflowers, jellyfish, koi-color, reef, big-sur, sand-garden, shore, tea-garden, starlings, rain) | centre | centre (murmuration at its second frame) | at most 9.9× (rain: 0.073 → 0.718 ms) |

No FINDING: every registered scene still answers a click after 400 in 20 seconds, and none floods.
What the pin proves and what it does not: that SOME click still answers after a storm. A scene with two
kinds of click target where one breaks and the other still works passes (the valley's ice is the
example — its own `ValleyTests.everyClickCracksTheIceAllWinterLong` covers that). It tries one seed, so
one state of a seasonal scene (the valley's spring pond, not its ice); the scenes' own storm pins cover
their seasons.

## Part 2 — VX-1003, the debug test run made short

### Measured before (main `816e77d`, this branch's base)

- Release `swift test -c release`: **735 tests in 69 suites, all passing; the test run 27.1 s** (the
  whole command with its build 2 min 52 s; load 4.4).
- Debug `swift test` (after `swift build --build-tests`): **28 min 14 s wall, 12,022 s of CPU**, 735 tests,
  and **two failures** (six issues):
  - `MurmurationTests.theFlockAndTheHawkAreUnchangedByTheRedraw`: the flock hash pinned there was taken
    from a RELEASE build; a debug build computes `eb4d5acba298b0c7`, deterministically (confirmed by
    running the old test alone in debug: same value), not `257d0b5da90ae178`. So on main the debug suite
    was red, and had been since S8 merged.
  - `ClipHelperRunTests.thePanelsRoadSavesAClip`: the debug clip helper said nothing within the test's 60 s.
    Alone it passes in 0.5 s. Its output is read on `DispatchQueue.global(qos: .utility)`; with every
    core held by long debug simulations for minutes, utility-QoS work starves. It follows the run's
    length, not the code.
  - The machine was NOT quiet: other sessions' compiles held the load at 20–73 for most of the run.
- The per-test times a parallel Swift Testing run prints are not run times (a test "starts" when it is
  scheduled; most read 13–28 minutes), so the ranking below is from a SERIAL release run
  (`--no-parallel --xunit-output`, 123 s) — the release cost of each test, which is what the debug cost
  scales from (15× for the flock's pure arithmetic, about 75× for the drawing scenes).

The ten slowest tests before (serial release seconds):

| s | test |
|---|---|
| 17.45 | `MurmurationTests.anHourStaysSane(size:)` (two sizes, an hour of the flock each) |
| 6.56 | `SceneSizeTests.everySceneBuildsAndRunsAtEverySizeThePaneReaches(name:)` |
| 4.56 | `LifeClickTests.clicksVisiblyLive()` |
| 3.90 | `CommandRoadTests.offKillsOnlyItsShowWhenTheShowIgnoresTerm()` (waits on processes; not CPU) |
| 3.11 | `LifeGardenTests.twoHoursNeitherStagnatesNorEmpties(seed:)` |
| 2.84 | `BonsaiTests.theBarkIsThisPackagesOwnSwift()` (a scan of the sources) |
| 2.61 | `StageClaimTests.aShowThatIgnoresTermIsKilledAndTheClaimStillSucceeds()` (processes) |
| 2.41 | `StarlingsTests.nothingBrightStaysStill(withHand:)` |
| 2.39 | `MurmurationTests.itSettlesAndLiftsByItself()` |
| 1.92 | `CommandRoadTests.aRequestNotYetTakenIsGivenItsMomentThenReplacedWhole()` (processes) |

### The rule (`Tests/AmbientKitTests/SoakLength.swift`)

| Call | Release | Debug |
|---|---|---|
| `SoakLength.count(n, floor:)` — frames, samples, steps, trials | `n` | `n / 20`, at least `floor` (and 1) |
| `SoakLength.seconds(s, floor:)` — simulated seconds | `s` | `s / 20`, at least `floor` |
| `SoakLength.some(list)` — seeds, sizes, hours, seasons, stages | the whole list | its first entry |
| `SoakLength.provesBars` — wraps a bar that depends on the length | `true` | `false`: the number is computed and printed, not asserted |
| `SoakLength.patience(t)` — a wall-clock guard on a helper process | `t` | `10 t` |

Each test says its release length once, through the helper (`let samples = SoakLength.count(240)`).
Assertions that hold at any length — determinism, bounds and caps, palettes, finiteness, "never steps out
of line" (a maximum over the moments seen) — stay asserted in debug. No bar was loosened anywhere: a bar
is either asserted as written or (in debug only) not asserted. In the murmuration's redraw pin the flock
hash is a release bar for a second reason: it was taken from an optimised build of the old code, and a
debug build's arithmetic computes another value even at full length (checked: `eb4d5acba298b0c7`
deterministically, against release's `257d0b5da90ae178`).

What uses it: every `nothingBrightStaysStill*` (its samples, its argument list, its bar); every hour-,
year- and forty-minute "left alone" run; the every-size pins (`SceneSizeTests` and each scene's
`itHoldsTogetherAtEverySize`/`itFits…` — fewer seconds, one seed; in debug `SceneSizeTests` takes its
first size only); the determinism tests' run lengths; every scene's own storm pin's argument list (one
season or hour in debug; the shore's storm also shortened, its "the storm really filled them" bar release's);
the Director tests' five-minute rebuild runs; the click-storm registry pin itself (in debug: a twentieth of
the warm-up, storm, settle; the answer window at least a second; the twins and the takes-no-click set
still asserted; the post-storm answer and the time bound printed only); and `patience` on the three
waits in `ClipHelperRunTests`. 28 files under `Tests/` (two new); `git diff 816e77d -- Tests/` shows each edit.

### Measured after (final code, branch tip)

- Release `swift test -c release`: **738 tests in 71 suites, all passing; the test run 29.3 s** (the
  command with its build 2 min 57 s). Load 16.2 at the start, 6.2 at the end. Test names and parameterised
  case counts identical to before but for the three new tests; every printed measurement line identical.
  `swift build -c release`: clean, no warning.
- Debug `swift test` (after `swift build --build-tests`): **5 min 39 s wall, 3,433 s of CPU, 738 tests,
  GREEN.** Load 4.9 at the start, 19.8 at the end (47.6 at its height, mostly its own threads; another
  session's probes and `mediaanalysisd` beside it).
- An earlier run at a tenth (before the share went to a twentieth and the shore's and rain's scripted runs
  were shortened) took 9 min 3 s (5,031 s CPU) under a load of ~13 from others.

### The two failures debug had on main, and what became of them

1. `MurmurationTests.theFlockAndTheHawkAreUnchangedByTheRedraw` — the release-only hash (above). Its bar
   is now `provesBars`; release still asserts it, unchanged.
2. `ClipHelperRunTests.thePanelsRoadSavesAClip` — the test waits 60 s for the debug-built clip helper.
   Alone it passes in half a second; in a full debug run it heard NOTHING (not even frame 0) for 60 s, in
   main's run and in mine, because the run keeps every core busy for minutes and the helper's output is
   read on `DispatchQueue.global(qos: .utility)` (`ClipHelperRun.swift`), which waits behind them. Now
   its three waits are `SoakLength.patience(…)` (600 s and 300 s in debug, unchanged in release); it
   passes. This is a test guard, not a product promise; the starvation itself is the host's to judge
   (a utility-QoS reader for a job the user is watching) — noted for the orchestrator, not changed.

### How the ranking was done (for whoever pushes the debug run further)

The per-test times a parallel Swift Testing run prints are scheduling times, not run times. Three tools
that worked: (1) a SERIAL release run with `--xunit-output` (true release costs); (2) the same with
`SoakLength.isShort` flipped to `true` in a release build (a temporary edit, never committed) — the
release cost of the DEBUG workload: 26 s of non-process tests at a tenth, 23 s of it scene code, spread
over hundreds of tests (219 tests over 0.02 s carry 21.7 s); (3) `sample <pid> 900 10 -mayDie` on
`swiftpm-testing-helper` during a debug run, attributing samples to the outermost `AmbientKitTests`
frame. The debug cost of scene code is about 75× release alone (the valley's and koi's drawing) and
15× for the flock's arithmetic; in a parallel run add contention in the runtime's metadata cache.

### Not done, or in doubt

- The two-minute debug target (above). Lowering the share further buys little now: most of what remains
  is behavioural tests (a scripted few seconds each) and construction/drawing at full size.
- The click-storm registry pin tries one seed per scene, so one state of a seasonal scene (the valley's
  spring pond, not its ice); the scenes' own storm pins cover their seasons.
- Timings were taken beside another session's probes, as the coordinator directed; none on a quiet Mac.
- No red-on-old run for the registry pin against old scene code (it pins a property every scene has
  now); its non-hollowness is `ClickStormMethodTests` instead.
