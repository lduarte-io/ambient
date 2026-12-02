# life-clear (N7) — handoff to a successor

Written 2026-11-22 by the first implementer (Fable), stopped by the coordinator's word before the usage limit ended. Branch `vx-1035/life-clear`, worktree `~/dev/ambient-wt/v2/life-clear`. You know nothing; everything you need is here and in the STATUS block at the top of `Sources/AmbientKit/Scenes/LifeClear/LifeClear.swift`.

**CURRENT STATE: read §10 first.** §2–§9 are the first implementer's record as it stood at `2dcc47a`, kept verbatim; §10 is the Opus successor's log (adopted the same day) and supersedes them where they differ.

## 1. THE BRIEF I WAS GIVEN, VERBATIM

You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.

WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/life-clear`, branch `vx-1035/life-clear`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter LifeClearTests`.

THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Land a first rough-but-working commit EARLY (the scene builds, is registered, runs Life with coloured cells) and push; then commit and push after every piece. Keep a STATUS block comment at the top of your scene's main file — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.

READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar you are held to; §6 row N7 is your scene; §7 your rules); `notes/plan.md` §3.1 (the scene contract: `AmbientScene`, `ColorCanvas`, `RGB`, `AmbientEnvironment`) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then read `Sources/AmbientKit/Scenes/Life/` and render it (`AmbientRender --frames dir/ --scene life --seed 7 --skip 120 --seconds 12 --every 36 --scale 1`): that is the existing Life scene — a black-and-white garden of hedged beds and a pond where Life runs inside the beds. Another agent is improving it at this moment: DO NOT EDIT that folder and do not depend on its types (Conway's rule is small — write your own field in your own folder; you may copy pattern data).

YOUR SCENE — N7, `life-clear` (type `LifeClear`, colour). The owner: "I also want a different attempt at showing the game of life that makes it a bit clearer." Where the garden dresses Life up, this one shows it PLAINLY, so that someone who has never seen Conway's Game of Life understands within a minute that cells are born and die by counting neighbours — and it is still beautiful and calm enough to watch for hours:
- One open field: a dark, quiet ground with a barely-visible grid; LARGE crisp square cells (about 5 to 7 scene pixels with a 1-pixel gap; choose by picture size) so every single cell and every single generation can be followed.
- Time you can follow: about 3 to 5 generations a second by the scene's own clock (accumulated `dt`, never frames), each step eased so it reads as a change, not a flicker: a BIRTH blooms in from the centre in a bright warm colour; a cell that survives cools generation by generation through a deliberate ramp (say gold → green → teal → blue → violet) so age is visible at a glance and still lifes glow steady and cool while active fronts sparkle warm; a DEATH shrinks out and leaves a faint ember on the ground that fades over a few seconds, so gliders draw fading trails and you can see where things have been.
- Staging for clarity: do not fill the field with soup. Set down well-known patterns with room around them, a few at a time, composed like exhibits — a Gosper glider gun streaming gliders across the field into an eater, a pulsar and a pentadecathlon beating, lightweight/middleweight/heavyweight spaceships crossing, an R-pentomino or acorn allowed to grow into its long chaos in a clear quarter, a puffer leaving a trail, still lifes (block, beehive, loaf, boat) as quiet furniture, glider collisions arranged to make something. Acts follow one another: when the field settles or after a while, it clears gracefully region by region (cells fading out in a wave) and a new arrangement is set down. The field wraps or has a soft border where gliders are quietly retired — decide and make it look intentional.
- The rule made visible, lightly: at the pointer's cell show the 3×3 neighbourhood — a soft outline round the eight neighbours and a tiny count drawn as pips or a small digit, with the centre cell tinted for its fate next step (to be born, to survive, to die). No words on screen.
- The pointer and clicks: a click toggles the cell under it (and its bloom or ember shows); a drag draws cells; a click on empty ground far from anything sets down a glider heading toward the centre. Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, then one more still visibly answers; every list bounded; the field never floods permanently (your act-change rule clears a field that has gone to noise).
- The bar (plan §5 and `notes/plan.md` §4): nothing bright stays still (copy `nothingBrightStaysStill` from `Tests/AmbientKitTests/SceneTests.swift`; still lifes are the danger — they cool to dim colours, breathe very slightly, and the whole field drifts by a cell every so often or acts change before anything sits bright for long); the same seed builds the same scene; right at any size from about 245×160 to 864×559; at or under about 0.5 ms a frame offscreen at 576×373, no per-frame allocation; `update(dt:)` cheap, a pure function of accumulated `dt`. Pin Conway's rule itself against known patterns (a blinker's period, a glider's displacement after 4 generations, a block's stillness, the gun's period 30).

FILES: only `Sources/AmbientKit/Scenes/LifeClear/` (split by concern — the field, patterns and acts, drawing, palette — no file much over 500 lines), `Tests/AmbientKitTests/LifeClearTests.swift`, and ONE line `        LifeClear.self,` between the markers in `Sources/AmbientKit/SceneRegistry.swift`. `static let name = "life-clear"`. The engine's `SceneGroup` and `title` are not on main yet: put the comment lines `// GROUP: places` and `// TITLE: Life, plainly` in your main file's header and do not declare `group` or `title`.

RULES: headless only: `swift build`, `swift test`, `AmbientRender` (PNG frames: `--frames dir/ --scene life-clear --seed N --skip S --seconds S --every N --scale 1 --pointer wander`); never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render consecutive frames and open the PNGs with the Read tool, again and again; ask of each: could a newcomer see births, deaths, age and the gliders' paths here?

FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what it looks like and how it makes the rule clear; the acts it stages; the pointer and click answers; bench ms/frame; the burn-in number; the click-storm pin's name; what you could not do or doubt.

(End of the brief. The only file outside the brief's list is this handoff, written at the coordinator's word.)

## 2. READ THIS FIRST: the state of the tree at the handoff commit

- **The last BUILT AND TESTED state is commit `4a403f9`** (release build clean of warnings; `LifeClearTests` ran: 30 of 31 tests green, one red — see §6).
- **The handoff commit adds four changes that were MID-BUILD when I was stopped — never compiled, never run:**
  1. `ClearField.retire(at:)` rewritten and `ClearField.margin` 7 → 16 (the soft border: see §3 "The border"). This is the fix for the one red test. It is the only change with real compile risk.
  2. `LifeClear.tickGuide()`: the guide's search walks the field from a random cell instead of 24 random probes.
  3. `ClearActs.swift`: the gun act sets its side exhibits down sooner (generations 14, 28, 42…); the puffer act ends soon after the puffer has left (`hold 2·cols + 30`, `limit 2·cols + 44`); the collisions act holds `t + 110` (was `t + 220`).
  4. `LifeClearTests.theActsStageWhatTheyPromise`: the collisions run shortened to `pairs * 30 + 100` generations to stay inside the new hold.
- **If the tree does not compile**, the fault is almost certainly in (1). Fix it there (it is forty lines), or get back to the last built field with `git checkout 4a403f9 -- Sources/AmbientKit/Scenes/LifeClear/ClearField.swift` (then the fleet test is red again, for the reason in §6).

## 3. The design as it stands

**Files** (`Sources/AmbientKit/Scenes/LifeClear/`):
- `LifeClear.swift` — the scene type, the STATUS block, the clock, `update`, the hand (pointer, click, pen, pending glider), the guide lens's scheduling, the test door `stageAct(_:)`.
- `ClearField.swift` — `ClearField`: Conway's B3/S23 on a bounded board; per-cell memories; `step(at:)`, `retire(at:)`, `set`, `kill`, `place`, `emptyView`, `emptyMargin`, `neighbours`, `lives(alive:neighbours:)`.
- `ClearPatterns.swift` — `ClearPattern` (text and RLE initialisers, `turned`, `mirrored`, `flipped`) and `ClearLibrary` (still lifes, oscillators, glider, the three ships, pufferfish, R-pentomino, acorn, B- and pi-heptomino, Gosper gun, eater). Pattern data copied from the Life garden's catalogue; no type is shared.
- `ClearActs.swift` — `ClearRect`, `ClearExhibit`, `ClearActKind`, `ClearAct`, `ClearComposer` (builds an act for a field size from the rng, then mirrors and/or flips it at random).
- `ClearStage.swift` — `ClearStage`: runs one act, decides when it is over, the clearing wave, the rest, the next act. Ticks once per GENERATION.
- `ClearDraw.swift` — `paintGround()`, `draw(into:)`, the click rings, the lens.
- `ClearPalette.swift` — `ClearInk` (all colours), `ClearInkTable` (the inks as frame pixels at three border strengths), `ClearDigits` (3 × 5 digits 0…8).
- Registry: one line `LifeClear.self,` in `SceneRegistry.swift`. Tests: `Tests/AmbientKitTests/LifeClearTests.swift`.

**The field and cell size.** `pitch = clamp(round(width / 92), 4, 10)` scene pixels per cell including a 1-pixel gap; the cell is `pitch - 1` square. So 576×373 → pitch 6 (5-pixel cells), 96 × 62 cells; 864×559 → pitch 9, 96 × 62; 245×160 → pitch 4 (3-pixel cells), 61 × 40. The field is centred; `fieldFits` guards a canvas too small for eight cells (drawn as bare ground, never a trap).

**The border** (decided: bounded, not wrapping). The board is the visible field plus a hidden margin of `ClearField.margin` cells on every side, with an always-dead outermost ring. The two outermost visible rings of cells paint dimmer (`ClearInk.borderStrength` 0.30, 0.62, 1) so leaving reads as fading out. `retire(at:)` runs after every step:
  - AS BUILT at `4a403f9` (margin 7): everything within 3 cells of the board's edge is killed, and any hidden cell aged 4+ generations. A gun firing off the edge passes its test, but SHIPS are cut from the front and the wreck sometimes throws debris back (this is what I believe makes the fleet act go to chaos — see §6).
  - AS REWRITTEN, UNBUILT (margin 16): the rule runs normally in the margin; a group of hidden cells (cells within two of one another) with nothing alive in the visible field within two cells of any member is ended whole, at once. Travellers leave intact and vanish when wholly out of sight.

**The clock.** `clock` is accumulated `dt` only. `LifeClear.period = 0.25` s: four generations a second. `update` steps the field whenever `clock >= nextStepAt`, then `retire`, then `stage.tick`, then `tickGuide`. Everything that changes the field without a hand is counted in generations, so the show is identical however `dt` is sliced (pinned).

**Easing** (all from per-cell stamps `bornAt` / `diedAt` on the scene clock, so it is right at any frame rate): a birth blooms from the centre over `bloomSeconds = 0.21` through square sizes 1 → 3 → 5 (for a 5-pixel cell), in the flash ink for the first 55%; a death shrinks over `shrinkSeconds = 0.21` (3 → 1) in one hot ink (`ClearInk.dying`) on top of the hottest ember; then the ember. At 12 fps each generation is exactly three frames.

**The age ramp** (`ClearInk.ramp`, `inkForAge`): flash `FFF4C8` · bright gold (age 0) · gold (1) · yellow-green (2) · green (3–4) · green-teal (5–7) · teal (8–11) · cyan-blue (12–17) · blue (18–27) · blue-violet (28–41) · violet (42–63) · old violet (64+), which alternates with a slightly darker violet in slow diagonal bands (the breath). Nothing older than about 12 generations (3 s) is bright (luminance over 0.5).

**Embers** (`ClearInk.embers`, `emberSeconds`): five inks from `6E2A1B` down to `18121A`, lasting 0.9, 1.2, 1.5, 1.7, 1.9 s — about 7.4 s with the shrink. Gliders draw trails about seven cells long; ships about fifteen.

**The ground.** Gaps `07090E`, tiles `0D1119` (the barely-visible grid is the tiles being a shade lighter than the gaps). Painted once into `ground` at init and copied under every frame.

**The acts** (`ClearActKind`; the stage deals them like a deck — every kind before any repeats, never the same twice running):
- `gun` — Gosper's gun at the top-left firing down the diagonal into an eater set as far down the lane as the field allows (`ClearComposer.eaterNearGun = (34, 20)` from the gun's top-left, plus any k along the diagonal; found by exhaustive search, pinned), a pulsar below the stream, a pentadecathlon above it, four still lifes.
- `clockwork` — pulsar, two pentadecathlons, Kok's galaxy, figure eight, then toads, beacons, clocks, blinkers, scattered with room, set down one every few seconds.
- `fleet` — lanes 13 rows apart; furniture (3-row still lifes) between lanes; LWSS, MWSS, HWSS launched every 26 generations, alternate lanes the other way.
- `methuselah` — one seed near the centre (R-pentomino most often; acorn, B-heptomino, pi-heptomino), nothing else; limit 1360 generations.
- `puffer` — the pufferfish crossing left to right, laying two rows of blocks, with a few still lifes off its road.
- `collisions` — a grid of stalls (30 × 24 cells); in each, two gliders set down six cells back along their roads so they are seen coming; eight collisions in `ClearComposer.collisionTable` (a block; four blocks; nothing; a beehive; two blocks; a traffic light; six blinkers; a tub, a block, a loaf and a blinker), found by search, each pinned in all four mirrorings.
- Every composed act is mirrored and/or flipped at random, so it never sits on the same pixels twice running.

**How acts change** (`ClearStage.tick`): an act is over when (a) it reaches its `limit`; or (b) every exhibit is down, it has run its `hold`, and there has been no birth on new ground for `quietToEnd = 96` generations ("new ground" = nothing alive there for `ClearField.novelAfter = 72` generations, so a gun's lane is not news); or (c) the field is crowded — over `crowdedShare = 15%` of cells alive for `crowdedToEnd = 72` generations, or ever over `floodShare = 30%`. Then the clearing wave (`waveGenerations = 20`, 5 s): from a corner, from the middle outward, or a curtain from a side; each cell dies at its own moment inside the generation so the front reads as a sweep; nothing lives behind the front. Then `restGenerations = 10` (2.5 s) of empty field with the embers fading, then the next act.

**The neighbourhood display (the lens)** (`ClearDraw.drawLens`): at the pointer's cell — a soft outline in the gaps round the 3 × 3; each LIVE neighbour (the ones being counted) ringed in near-white; the centre cell ringed in its fate's colour (gold = will be born, mint = survives, red = dies, grey = stays empty) with a gold seed in a cell about to be born or a dark heart in one about to die; and the count as a small digit beside the top-right corner (3 × 5 pixels × `max(1, pitch / 3)`) in the fate colour. No words. It fades in over 0.25 s and out over 0.7 s.

**The guide** (my addition, not in the brief — the brief asks that a newcomer understand the counting within a minute, and without it the counting is only ever seen by someone who touches the mouse): while no hand is on the field, the same lens visits a QUIET cell by itself (an old still-life cell, or an empty cell beside one, with nothing young within two cells) for `guideGenerations = 26` (6.5 s), then stays away 13–23 s. Seeded, decided once a generation, sent away at once by the pointer. `guideEnabled` turns it off (the palette test does). If the orchestrator or the owner thinks it is clutter, delete `tickGuide` and the `else if` in `draw`.

**The hand.** A click on a live cell kills it (ember shows); on a dead cell with something alive within `farFromAnything = 6` cells, it is born (bloom shows) and the pen goes down; on empty ground far from anything, a glider is set down 0.16 s later, centred on the cell, heading for the middle of the field. A drag: the host reports a drag only as `pointerMoved` after `pointerClicked` (there is no button-up), so the pen is a heuristic — moves that keep coming (gaps under 0.3 s) after a click draw a line of cells, for at most `penSeconds = 1.0` and `penCells = 14`; a far-empty click that sweeps to another cell within 0.16 s becomes a line instead of a glider. Each click also gets a small square ring (`rings`, capped at `ringCap = 8`, 0.6 s). `rings` is the only list the scene keeps for the hand.

## 4. Against the brief, item by item

| Brief item | State |
|---|---|
| Open dark field, barely-visible grid, large crisp cells by picture size | BUILT, LOOKED AT (576×373, 245×160; 864×559 rendered but I did not open that frame) |
| 3–5 generations a second on the scene's clock | BUILT, pinned (4 a second) |
| Birth blooms warm from the centre | BUILT, LOOKED AT (four consecutive frames, zoomed) and pinned |
| Survivors cool gold → green → teal → blue → violet | BUILT, LOOKED AT, pinned |
| Death shrinks out, leaves an ember fading over seconds; gliders draw trails | BUILT; embers and trails LOOKED AT and good; the one-hot-ink shrink (`ClearInk.dying`) is built but I never opened a frame of it |
| Gun into an eater | BUILT, LOOKED AT (five seeds), pinned |
| Pulsar and pentadecathlon beating | BUILT, LOOKED AT |
| LWSS / MWSS / HWSS crossing | BUILT, **BROKEN as last tested** (goes to chaos) — fix written, unbuilt (§6) |
| R-pentomino or acorn growing in a clear field | BUILT, LOOKED AT (seed 1 at 50 s) |
| Puffer leaving a trail | BUILT, LOOKED AT and lovely while it crosses; static once it has left (hold shortened, unbuilt) |
| Still lifes as furniture | BUILT, LOOKED AT |
| Glider collisions arranged to make something | BUILT, pinned; LOOKED AT only after the collisions were over (seed 3 at 70 s: sparse leftovers). Never watched mid-collision |
| Acts follow one another; clears in a wave; new arrangement | BUILT, pinned (15 acts in 40 simulated minutes, all six kinds). **The wave itself was never looked at in frames** |
| Soft border, intentional | Dim rings BUILT and LOOKED AT; the retirement rule rewritten, unbuilt |
| Lens: 3×3 outline, count, fate tint, no words | BUILT, pinned; LOOKED AT only small in two frames (it read as a small frame with a mint "2"). Not judged up close at every pitch |
| Click toggles; drag draws; far click sets a glider toward the centre | BUILT, pinned. Drag is a heuristic (see §5) |
| Click storm | BUILT, pinned, green at `4a403f9` |
| Nothing bright stays still | pinned, green: 17% (alone), 16% (hand) |
| Same seed, same scene | pinned, green |
| Sizes 245×160 … 864×559 | pinned, green (every pane size plus 600×400, 480×310, and three tiny canvases) |
| ≤ 0.5 ms a frame, no per-frame allocation | bench at the FIRST commit: 0.052 ms/frame at 576×373. Not re-run since the guide and the margin change; `update` alone not benched (the tool reports it only after E1) |
| `update` a pure function of accumulated `dt` | BUILT, pinned (five slicings give the same field at generation 2600) |
| Rule pinned: blinker, glider, block, gun's period | pinned, green (plus the three ships and the rule table) |
| `// GROUP: places`, `// TITLE: Life, plainly` in the header | DONE |
| Whole `swift test -c release` green | **NEVER RUN** — only `--filter LifeClearTests` |
| `swift build -c release` without warnings | true at `4a403f9`; unknown at the handoff commit |

Not started: nothing in the brief is unstarted. Ideas I did not build: a slow passage (the first generations of an act at one a second), a whole-field drift for burn-in (not needed at 17%).

## 5. Known problems and what looked wrong

1. **The fleet act goes to chaos** (seeds 1 and 6 on the contact sheet at 70 s; `theActsStageWhatTheyPromise` red: population ≥ 220 after 60 s). My reading, NOT proven: ships are cut from the front at the old border and the wreck sends debris back into the lanes. The rewritten `retire` is the fix. If the fleet is still chaotic after it builds, the cause is elsewhere — look at lane spacing against furniture in `ClearComposer.fleet` (ship rows `+1…+5`, furniture rows `+9…+11` of a 13-row lane) and at a ship launched on top of something.
2. **The scripted pointer (`--pointer wander`) clicks while moving, so every one of its clicks becomes a drawn line** and the field under it is much busier than under a real hand (seed 11 frame: a large chaos in the middle of a clockwork act). The crowding rule keeps it bounded. A true drag needs the host to say when the button is down or up; that is the app agent's file (`Sources/Ambient/ShowWindow.swift` sends `mouseDragged` as a plain move). Say so in the report.
3. At speeds above 1× the pen and the pending-glider windows (scene seconds) shrink in real time, so a drag stops drawing at high speed. Accepted, unreported so far.
4. **Stretches with little moving** (plan §5 "full, never empty"): the right half of the gun act for its first 15–20 s (side exhibits now set down sooner, unbuilt); the puffer act after the puffer leaves (shortened, unbuilt); the collisions act after the last pair settles (shortened, unbuilt). The brief also says "do not fill the field with soup", so I leaned to room over fullness; judge it in frames.
5. The gun's end blocks look "damaged" in stills (one column younger than the other). That is the gun's real behaviour, not a bug.
6. The lens's digit is small (6 × 10 scene pixels at pitch 6). Judge it at 3× on a real picture size before calling it readable.
7. A click behind the clearing wave's front is born and dies within a generation (ring and ember show; the test for "answers in every phase" is green).

## 6. Test status (`Tests/AmbientKitTests/LifeClearTests.swift`, 31 tests at `4a403f9`)

Green at `4a403f9`: the rule table; blinker period 2; block still and ageing; glider one cell every four generations (all four headings); ships at c/2; `theGunHasPeriodThirty`; `travellersLeaveByTheSoftBorderAndNothingComesBack`; `theGunFeedsTheEaterForever`; `everyStagedCollisionMakesWhatItSays`; bloom and cooling; shrink and ember; glider trail; the lens; the guide; click toggles; far click sets a glider for the centre (four quarters); click-and-sweep draws and the pen runs out; every act inside the field with room (ten pane sizes); the wave empties the field and a new act begins; `theShowMovesFromActToAct` (15 acts, 6 kinds, peak population 426, longest empty 4.0 s); `theShowIsTheSameHoweverTimeIsSliced`; same seed same frames; through the Director; every pixel an ink of the palette; sizes (12); tiny canvases; `nothingBrightStaysStill` (17% and 16%); **`aClickStormLeavesItWorking(kind:)`** — the click-storm pin — on gun, clockwork, methuselah (peak 21–22% of the field alive, 2–4% after the settle); `aClickAnswersInEveryPhase`.

Red at `4a403f9`: `theActsStageWhatTheyPromise`, the fleet line only (`f.field.population < 220`).

The bar still owes: the fleet green; a re-run of everything after the unbuilt changes (the border test and the HWSS line in it are the ones to watch; `theShowMovesFromActToAct` may shift since act lengths changed); the WHOLE suite `swift test -c release` (never run — `SceneSizeTests` runs every registered scene, this one included); a fresh bench.

## 7. Next steps, most valuable first

1. `swift build -c release 2>&1 | grep -E "error|warning|Build"`. Make it compile (§2).
2. `swift test -c release --filter LifeClearTests`. Fix what is red.
3. LOOK at the fleet act and the clearing wave (never seen), then the collisions mid-flight and the lens up close. Commands in §8.
4. Bench; whole suite; update the STATUS block; commit; push.
5. Then judgement calls: is the guide welcome or clutter; are the quiet stretches too quiet; is the digit readable.
6. The 15-line report the brief asks for (its last paragraph).

## 8. The render commands I used, and what to look for

```
cd ~/dev/ambient-wt/v2/life-clear
B=$(swift build -c release --show-bin-path)
# one still, two points a pixel:
$B/AmbientRender --frames OUT/ --scene life-clear --stay --seed 7 --skip 40 --seconds 3 --every 12 --scale 2
# four consecutive frames (one generation and a bit), to judge the easing — crop and zoom them:
$B/AmbientRender --frames OUT/ --scene life-clear --stay --seed 5 --skip 100 --seconds 0.34 --every 1 --scale 4
# under the scripted hand:
$B/AmbientRender --frames OUT/ --scene life-clear --stay --seed 11 --skip 45 --seconds 1 --every 12 --scale 2 --pointer wander
# the smallest and largest pictures:
$B/AmbientRender --frames OUT/ --scene life-clear --stay --seed 5 --size 245x160 --skip 100 --seconds 0.1 --every 12 --scale 3
$B/AmbientRender --frames OUT/ --scene life-clear --stay --seed 5 --size 864x559 --skip 100 --seconds 0.1 --every 12 --scale 1
$B/AmbientRender --bench --scene life-clear --stay --seed 7 --skip 30 --seconds 60
```
`--seconds` must be at least 0.1 (one frame at 12 fps) or nothing is written. Write frames to your scratchpad, not the repo.

Which seed opens on which act AT `4a403f9` (it will shift once `ClearActs.swift` changes the rng's use; make a contact sheet of seeds 1–12 at `--skip 70` to find them again): gun — 2, 4, 5, 9, 10; puffer — 7, 11, 12 (the puffer is mid-field at `--skip 40`); collisions — 3; clockwork — 8; fleet — 1, 6 (the chaotic ones); methuselah — look at `--skip 50` on any seed whose second act it is. There is no flag to pick an act from the render tool (that file is the engine agent's); in a test, `scene.stageAct(.fleet)` does it.

What to look for in every frame: can a newcomer see births (small pale squares growing to gold), deaths (a shrinking hot square on a red-brown tile), age (still lifes violet, fronts gold and green), and where things have been (ember trails behind gliders and ships)? Is anything bright sitting still? Is any third of the picture dead for long?

## 9. How I found the eater's place and the collisions

Throwaway Python (numpy) in my scratchpad, not in the repo: every eater orientation and offset beside the gun, kept where the population became periodic with period 30 and nothing got past; every two-glider placement head-on and from the side, with a six-cell approach, kept where the wreck settled small. The Swift tests pin each result against `ClearField` itself, so the scripts are not needed again.

## 10. The successor's log (Opus, 2026-11-22) — the state now

**Adopted** at `2dcc47a` (handoff present, tree clean, pushed). Merged `origin/main` twice (the engine's second edition, then the app, reef, starlings, rome and the reworks); the scene declares `group = .places` and `title = "Life, plainly"` (the header's GROUP/TITLE lines are gone). The margin-16 `retire` compiled clean as written.

**What was wrong, and what changed** (one commit each, all pushed):
1. **The fleet went to chaos — the border was not the cause.** A lightweight/middleweight/heavyweight ship flips over every two generations and its other phase sits two rows lower, so it sweeps SEVEN rows (+0 … +6 of where it is set down), not its drawn four or five. The lanes left one clear row between that sweep and the furniture; a cell in that one gap row counts the ship and a beehive both, and the act wrecked. Lanes now 14 apart: ship +1 … +7, two clear rows, furniture +10 … +12, two clear rows, the next ship. Pin `theFleetPassesWithoutTouchingTheFurniture` (four sizes × four seeds: every piece of furniture still standing, untouched, after the last ship has gone) — RED on the old lanes at every size and seed, green now.
2. **The staged pieces keep exact time.** Pin `theStagedPiecesKeepTheirOwnTime`: the gun act (gun, eater, pulsar, pentadecathlon, still lifes) repeats with period 30 once the stream reaches the eater; the clockwork repeats with period 120 (periods 2, 3, 8, 15) — on a bare field, every mirroring the composer deals, four sizes. Green as built (no fix needed).
3. **The collisions act was nearly bare** (one pair every 7.5 s in six fixed stalls; most frames were one tiny event on an empty field — plan §5 "full, never empty"). Now: each `Collision` carries its measured `reach` (every cell the pair and its wreck touch from the meeting on; measured, then pinned in `everyStagedCollisionMakesWhatItSays`); a pair's envelope is that reach plus both gliders' roads; the envelopes are packed in rows with two clear cells between (no cell can then count two pairs); a pair sets off every 14 generations after 8 cells of approach (`collisionApproach` 6 → 8), in a dealt order, so two or three are in flight at once and the act ends in a gallery of what they made. Six to nine pairs on the Pro's field, two at 245×160. A fixed grid was tried first and its pin caught two strays — "six blinkers" spreads 16 cells and "a tub, a block, a loaf and a blinker" 20 × 15. Pin `theCollisionsKeepToTheirOwnGround`: run together, the pairs leave exactly the union of what each leaves alone, four sizes × five rounds.
4. **The clearing wave's front is drawn**: a faint cool band of lit tiles (`ClearInk.sheen`, two inks, luminance well under 0.2) travels exactly where the wave ends cells (`ClearStage.waveFront(at:period:)`, from the clock of the wave's first generation). Before, on sparse ground the wave was invisible and read as things dying left to right. Pinned in `theClearingWaveEmptiesTheFieldAndANewActBegins` (the band on screen mid-wave, nothing alive behind it, gone once the next act plays).
5. **A click followed by the hand moving on drew a line.** The host (`Sources/Ambient/ShowWindow.swift`) sends a click on mouse-down, drags as plain moves, and nothing on mouse-up — so a drag and "click, then move away" are the same events. The tell left is pace: the pen now draws only to where the pointer got SLOWLY (`penSpeed` 30 cells per scene-second, judged once per clock advance from the moves since — `lookAtThePen`); faster is a hand leaving: the pen lifts, nothing is drawn, and a far click keeps its glider. Pin `aClickThenAHandMovingOnDrawsNothing` — RED on the old code (a line drawn; the glider lost), green now. `aClickAndSweepDrawsALine` now advances the clock between moves, as frames do.

**Looked at** (PNG frames opened, scale 1–6): a contact sheet of seeds 1–12; twelve frames a minute apart (methuselah and its ash, the gun into its eater, clockwork, the fleet); the fleet mid-crossing (comets with ember wakes between violet furniture); the wave from a corner, the middle and a side, with and without its front; the collisions before and after the rework; the lens up close over the pentadecathlon (a live cell, one neighbour: red ring, dark heart, red "1"; an empty cell, one neighbour: grey "1") and on bare ground ("0"); the puffer laying its blocks (gold → teal → blue → violet) and the field after it leaves; 245×160 (3-pixel cells, the gun act fills it) and 864×559 (8-pixel cells); the scripted hand before and after the pen change.

**The judgement calls the first implementer left:** the guide stays — it is how someone who never touches the mouse sees the counting, and it is calm (one small frame, a while at a time). The digit reads at the Pro's scale (6 × 10 scene pixels at pitch 6). Quiet stretches: the puffer act ends about ten seconds after the puffer leaves; a methuselah's settled ash stands about 24 s (the `quietToEnd` rule) before its wave — kept, it is the result being shown.

**Numbers** (576×373): bench 0.079 ms/frame and 0.0115 ms/update at 1×; 0.247 ms/frame at 16×, 0.426 at 32× (update stays ~0.01 ms: a 1/15 s slice holds at most one generation). Burn-in (`nothingBrightStaysStill`): worst pixel bright in 15% of samples alone, 16% under the hand. Click storm (`aClickStormLeavesItWorking`, gun · clockwork · methuselah): peak about 10% of the field alive, 3–4% after the settle; `rings` capped at 8; exhibits bounded by the act. 37 scene tests green.

**OPEN, for the orchestrator at the merge:**
- The whole suite is green but for `DirectorOrderTests`' three order pins, red by construction on any unmerged scene branch: `ambient.json`'s `order` and `PlayOrderTests.committedOrder` need `"life-clear"` in the places group (plan §3: fireflies, starlings, rome, life-clear — after the places already there), and `everyRegisteredSceneIsInItsGroup`'s table needs `"life-clear": .places`. Those files are the engine's; this branch does not touch them.
- A true drag wants the host to say when the button comes up (a `pointerReleased`, or drags marked as drags) — `ShowWindow.mouseUp` is empty. With it, the pace rule could go. The app agent's files.
- At high speed the hand's windows (the pen's 1 s, the far click's 0.16 s) are scene seconds, so they shrink in real time; drawing at 8× and above is short-lived. Accepted.
