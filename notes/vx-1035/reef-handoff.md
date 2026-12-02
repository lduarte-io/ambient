# reef (VX-1035 row N1) — handoff to a successor

## 0. The successor's record (Opus, adopted 2026-11-22) — READ THIS FIRST; §1–§6 below are the first agent's

Adopted cleanly (the handoff was there, the tree clean and pushed). Merged `origin/main` (the engine's second
edition); `group = .water`, `title = "Reef"` declared, the header's GROUP/TITLE comments gone.

**Seen and judged** (frames at scale 1 and crops at 3–5×, seeds 1–6, noon and 23:00): the first render with
all the life in did NOT trap. Fixed from what the frames showed: the sergeant-majors read as a checkerboard
(redrawn with full-height bars); a blue-tang school added on the open side's mid-water; every school larger,
wider and breathing (each fish drifts about its place); the jellies' white "X" (two crossing oral arms) is now
two frilled ribbons that sway together; the far ridge read as a city skyline (flat tables, square heads) —
now rounded bommies and smooth heads; the wall face was a forest of mushroom-shaped tables and lettuce — the
face mix is now brain, boulder, tube and barrel sponges, pillar, small staghorn, and a branching soft coral;
the moray (too small to name) has a 7-row body, a 15-wide head shut and gaping, a real oval hole, and is
clipped at the hole's middle so a lurking eel shows only snout and eye; the clam (read as a striped box) is a
giant clam with wavy interlocking valves and a mottled blue mantle; the lobster's front and feelers peek from
an arch-shaped crevice and duck when anything comes near; the octopus (an unreadable camouflaged lump) is a
13×13 mantle with eyes that look, six draped arms curling at the tips, red while it walks and matching what
it sits on only after sitting still; the fast pointer's fright is at the hand itself (the wrasse lags it).
Jellies carry an `id`; each turtle hunts its own `prey` id (`jelliesEaten` counts). Night: the anemone tips
and the clam's spots glow.

**Burn-in, the rule learnt here.** The first test run found pixels bright 98% of the time. Surveyed with
240 frames over 20 minutes (`AmbientRender --stay`, scored per pixel as the test scores them) and fixed by
cause: the clownfish darted about a 13×7 box that does not scale (now about 26×13 at the Pro's size, more
at small ones); the moray sits at its hole half the time (now dark greens and an olive eye — no bright ink);
the sea-grass tips, the garden eels' bases and the anemones' pale tips barely move (all under 0.5 now; the
anemone tips glow a dim teal by night); the seahorse held one fan forever (it now moves between fans every
45–95 s and shifts its grip); the light shafts swayed too little (they drift wide now); the surface's top
row glinted too often. **Anything that holds still for long uses only inks under 0.5; bright inks are for
things that travel.** After: noon 45% (the surface's top row, which travels), night 12%; seeds 1–3 all at
or under 50%.

**Tests: `Tests/AmbientKitTests/ReefTests.swift`, 14 functions, all green in release:**
`itIsRegisteredAsAColourSceneInTheWater`, `theSameSeedAndHandPaintTheSameFrames`,
`throughTheDirectorItIsShownAsPainted`, `everyPixelIsAnInkOfTheLightInForce` (noon, night: no pixel is
anything but an ink of the four tables at the light in force), `itHoldsTogetherAtEverySize` (245×160, 288×187,
490×319, 576×373, 735×478, 864×559: anchors on the rock, finite, bounded), `nothingBrightStaysStill`
(noon, noon with a hand, 23:00), **`aClickStormLeavesItWorking`** (the click-storm pin, noon and night: 400
clicks over 20 s, every list within its cap throughout — `food ≤ foodCap 28` (the oldest crumbs dissolve,
no click dropped), `motes` a 220 ring, `jellies ≤ jellyCap` (6 × area, at least 6), `turtles ≤ 2`,
`schools ≤ residents + 1`, `dolphins ≤ 5`, `threats ≤ 4`, rovers fixed — then after a 60 s settle one more
click lands 4 crumbs, the next 24 frames all differ from the twin without it, ≥ 5 fish come to it, and a click
at the octopus still sends it jetting), `somethingSwimsInEveryThird` (both layouts, 12 minutes: ≥ 3
swimmers in each third across, > 1% of pixels changing in each third across and down every second),
`aFastPointerScattersTheSchools`, `aSlowPointerDrawsASchoolAlong`, `theGardenEelsSinkAndTheOctopusWatches`,
`aTurtleEatsAJelly`, `leftAloneTheReefChanges` (40 min: shark, turtle, manta, dolphins, big school, the
moray gaping, the clam snapping, cloud, dusk and night, the octopus walking; ~21 jellies eaten),
`itsTimeIsTheDtItIsGiven`.

**Bench** (576×373): 0.42 ms/frame, 0.009 ms/update; 0.31 ms/frame with the scripted hand; 0.79 ms/frame
at 864×559; 0.62 ms/frame at 16×. No per-frame array literals left in the draw path.

**Looked at last:** twelve frames a minute apart (seed 5, 15:00, the hand on): every frame full in every
third; the shark passes, the octopus walks red on the wall, a cloud dims the light, the reef's own dusk,
night and dawn come round. Sizes 245×160 (crowded — sprites do not scale — but every animal reads) and
864×559 (full).

**The whole suite** (`swift test -c release`, 426 tests): every reef test and `SceneSizeTests` (reef at every
pane size) green; **5 issues in 3 engine tests, all from the registry gaining a 17th scene** — files outside
this unit, left untouched, for the orchestrator at the merge: `ambient.json`'s `order` needs `"reef"` in the
water group (e.g. after `"lighthouse"`); `Tests/AmbientKitTests/DirectorOrderTests.swift` needs
`SceneRegistry.all.count == 17` and `"reef": .water` in `everyRegisteredSceneIsInItsGroup`, and `"reef"` at
the same place in `PlayOrderTests.committedOrder` (which feeds `theCommittedOrderIsTheGroupedDefault` and
`herExistingFileLoadsAndBehaves`). Every new scene of this run trips the same lines.

**What I doubt or did not do:** the far school and the dolphins are faint by design (through the far
table); the lobster's body is small and its feelers carry it; the reef's own short evening (every 16
minutes, 4 of them dim) is the first agent's choice and could be judged at the live look; nothing was
seen on a real screen (headless only).

Written by the first implementer (Fable) when the usage limit ended the session. Branch `vx-1035/reef`,
worktree `~/dev/ambient-wt/v2/reef`. Read this whole file, then the STATUS block at the top of
`Sources/AmbientKit/Scenes/Reef/ReefScene.swift`, before changing anything.

**The state in one paragraph.** The tree BUILDS in release with no warning. The first cut (the set, the
light, the schools, the pointer, the food) was rendered and looked at once and is good. Everything
added after it — every plant, every big animal, every dweller, about 1,242 lines in five new files — has
NEVER been seen in a frame: the one render attempted with it trapped (exit 133), the cause was traced
by reading to one line and guarded, the rebuild finished clean, and the handoff order arrived before
the re-render. There is NO test file. Nothing of the bar (burn-in, click storm, sizes, bench with the
life in) has been measured.

## 1. The brief I was given, verbatim

~~~text
You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.

WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/reef`, branch `vx-1035/reef`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter ReefTests`.

THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Land a first rough-but-working commit EARLY (the scene builds, is registered, draws water, a reef and one school of fish) and push; then commit and push after every piece. Keep a STATUS block comment at the top of your scene's main file — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.

READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar you are held to; §6 row N1 is your scene; §7 your rules); `notes/plan.md` §3.1 (the scene contract: `AmbientScene`, `ColorCanvas`, `RGB`, `AmbientEnvironment`) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then study `Sources/AmbientKit/Scenes/City/` (the house style for pixel art: a deliberate palette, sprites drawn pixel by pixel in code, cached layers), `Scenes/Jellyfish/` (bells and tentacle chains the owner likes — you may copy what you need into your own folder; do not edit theirs), and `Scenes/Valley/` (her favourite: how a scene stays alive for hours).

YOUR SCENE — N1, `reef` (type `ReefScene`, colour PIXEL ART, side-on underwater). The owner: "another screen that's a more vibrant and constantly moving underwater scene with a lot more diversity - that one can have sharks, turtles, jellyfish and turtles eating them, coral, seahorse, octopus, little plants, a more rich underwater scene." Build a bright tropical coral reef in constant motion:
- The set: sunlit turquoise water grading to deep blue, light shafts and a rippling caustic net from the surface, a sandy floor with ripple marks; a reef built up across the bottom third and climbing one side — brain coral, staghorn and elkhorn branches, table coral, fan corals and sea whips that sway, tube sponges, anemones with waving tentacles, a giant clam that slowly opens and snaps shut, sea grass and kelp fronds that bend with the surge; distant reef silhouettes in the blue behind for depth (three layers: far, middle, near).
- Constant life, each animal a real pixel sprite with an outline, two or three shades, and its own way of moving: schools of small bright fish that turn together and flash (several species: blue chromis, yellow tang, orange anthias, a striped sergeant-major school), a pair of clownfish that never leave their anemone, a parrotfish that nibbles coral and leaves a puff of sand, angelfish and butterflyfish in pairs, a moray eel that slides out of its hole and gapes, a reef shark that cruises through and makes the schools bunch and part, a manta ray gliding across the far blue, sea turtles that paddle through — and now and then one swims up to a jellyfish and eats it in a few bites — jellyfish pulsing in the open water, a seahorse holding a sea fan by its tail and bobbing, an octopus that creeps over the rocks changing colour to match what it crosses and jets away in a puff of ink when startled, a crab and a hermit crab on the sand, a lobster's feelers in a crevice, a pufferfish that puffs, cleaner shrimp, a starfish inching, garden eels swaying from the sand and sinking as anything passes, bubbles rising from a vent.
- Incidents so the tenth minute differs from the first: a big school pours through; a pod of dolphins crosses the far surface; the light dims as a cloud passes above; dusk comes (follow `AmbientEnvironment.shared.now` only lightly — the reef should be vivid most of the day) and at night corals fluoresce and a few animals glow.
- The pointer: schools scatter from a fast pointer and curiously trail a slow one; garden eels sink; the octopus watches it. A click drops a pinch of food that small fish rush to and squabble over. Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, then one more still visibly answers; every list bounded.
- The bar (plan §5 and `notes/plan.md` §4): full, never empty — something moving in every third of the frame at every moment; nothing bright stays still (copy `nothingBrightStaysStill` from `Tests/AmbientKitTests/SceneTests.swift` into your test file: no pixel bright in more than ~60% of samples over 20 simulated minutes — sway, shimmer and caustics keep the reef moving); the same seed builds the same scene; right at any size from about 245×160 to 864×559 (lay out in proportions, test several sizes); at or under about 1 ms a frame offscreen at 576×373 (`AmbientRender --bench --scene reef --seconds 60`), no per-frame allocation — pre-render the static reef into a cached layer and sprites into small bitmaps; `update(dt:)` cheap (about 0.25 ms) and a pure function of accumulated `dt` (never the system clock, never frame counts).

FILES: only `Sources/AmbientKit/Scenes/Reef/` (split by concern — set, sprites, each kind of life, drawing — no file much over 500 lines), `Tests/AmbientKitTests/ReefTests.swift`, and ONE line `        ReefScene.self,` between the markers in `Sources/AmbientKit/SceneRegistry.swift`. `static let name = "reef"`. The engine's `SceneGroup` and `title` are not on main yet: put the comment lines `// GROUP: water` and `// TITLE: Reef` in your main file's header and do not declare `group` or `title`.

RULES: headless only: `swift build`, `swift test`, `AmbientRender` (PNG frames: `--frames dir/ --scene reef --seed N --skip S --seconds S --every N --scale 1 --pointer wander`); never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render frames and open the PNGs with the Read tool, again and again, and fix what looks wrong — every animal must be recognisable at a glance at scale 1; a scene nobody looked at is not done.

FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what it looks like and what lives in it; the pointer and click answers; bench ms/frame; the burn-in number; the click-storm pin's name; what you could not do or doubt.
~~~

(The handoff order added one file outside that list: this one, `notes/vx-1035/reef-handoff.md`.)

## 2. The design as it stands

### One idea under everything: inks through a light table

Every pixel on screen is an INK — an index into `ReefInk.list` (65 entries; the tables' stride is
`ReefInk.count = 72`, which MUST stay ≥ the list's length: 64 was the first crash). Nothing paints a raw
colour. `ReefLight` precomputes, for 27 light levels (9 dark notches × 3 cloud notches), four tables of
packed `0xFFRRGGBB`:

- `base` — the ink as painted in that light;
- `lit` — the ink under the caustic net (differs from `base` ONLY for solid inks, `ReefInk.isSolid`: the
  run from `s` to `X` in the list — sand, rock, coral);
- `shaft` — any ink inside a light shaft (lightened toward pale aqua); also used as the "flash" table
  for a school fish in the moment it turns;
- `far` — any ink mixed 72% into the water's haze: draw ANY sprite through it and it is far off.

So day, cloud, dusk and night are one table switch; the coral inks (`1 2 3 4 5 6 7 8 9 0 d D x X`) carry
a second, fluorescent night colour and swap to it by the same road. The octopus's skin is two ink slots
(`A`, `a`) repainted in a scratch copy of the table (`skinTable`) each frame.

**Burn-in is designed in, not yet measured.** Every ink used for something that stays still was chosen
with luminance under 0.5 (the water bands, sand `s`, rock `h H i`, the coral inks by day AND by night).
The bright inks (`w W y o c l m e q z`) are for things that move. The caustic net and the shafts are what
lift still pixels over 0.5, and they travel. If the burn-in pin fails, look first for a bright ink in the
set (`ReefSet`) or in something that sits still (the clam's shell uses `T`/`i`; its mantle `d`/`5`).

### Composition (all in proportions of W and H; `u = H / 373` scales sizes; `area` scales counts)

- Water: nine bands `α…ι`, surface to deep, dithered into each other (Bayer), over the top 82% of H.
- Two far reef ridges at about 0.60 H and 0.69 H: painted as "the water one (then two) bands deeper",
  with mesas and pinnacles on their crests (`paintFarReefs`).
- The sand line at 0.80 H (`set.sand[x]`), a pale far-sand band dithered up behind it, ripple marks.
- The rock (`paintFloorAndRock`): a wall climbing ONE side to about 0.43 H above the sand, a mound on the
  other side, a head between, a low rubble ridge with gaps of sand. Built canonically with the wall on
  the RIGHT; `set.flipped` (by seed) mirrors the art and every anchor. `set.top[x]` is the rock's top
  (the sand line where there is none). `seaward` (ReefDwellers) is −1/1: the side the open water is on.
- Corals (`ReefSet.coral(kind…)`, each built in a `ReefStamp` and auto-outlined): 0 brain, 1 staghorn,
  2 elkhorn, 3 table, 4 tube sponges, 5 pillar, 6 lettuce, 7 boulder; seven colour pairs
  (`ReefSet.pairs`). Small ones scattered on the rock's face, tall ones along the crest.
- Anchors named by the set: `fans`, `whips`, `anemones` (index 0 is the clownfish's), `grass`, `kelp`,
  `nibbles` (the parrotfish's corals), `clam`, `eelHole`, `vent`, `crevice`, `eelPatch`, `starfish`.
- The near layer (`nearAt`/`nearInk`, sparse): dark rock mounds at the two lower corners with three coral
  heads in shade inks; kelp is drawn live on top of it.

### The frame, in order (`ReefScene.draw`)

1. copy the tinted backdrop (`base[art]`, rebuilt only when the light level changes);
2. `ReefWater.paintShafts`, `paintSurface` (glints on the top rows);
3. `drawFar` — the far school, the manta, the dolphins, through the `far` table;
4. `ReefWater.paintCaustics` over the rows from `set.solidTop` down;
5. `drawLife` (ReefLife.swift holds the order): fans, whips, hiding clownfish, anemones, clam, eel,
   shrimp, lobster, starfish, seahorse, octopus, grass, garden eels, crabs, jellies, turtles, rovers,
   schools, shark;
6. food, motes; 7. `drawNear` (near layer, kelp); 8. the pointer's wrasse.

### The light

`dark = max(own, clock)`. Own: a 960 s cycle (day to 720, dusk to 790, night to 890, dawn to 960),
offset 0–500 s by seed. Clock (read every 2 simulated seconds from the injected `AmbientEnvironment`):
0.9 from 21:00 to 05:00, ramps 19:30–21:00 and 05:00–06:30. A cloud every 110–260 s for 14–30 s.
`sun = (1 − dark)(1 − 0.7·cloud)` drives shafts and caustics.

### Files (`Sources/AmbientKit/Scenes/Reef/`)

| File | Lines | Holds |
|---|---|---|
| `ReefScene.swift` | 435 | the type, all stored state, init, pointer, `update`, light, food, `draw`, `ReefTables`, `ReefMotes` |
| `ReefInk.swift` | 302 | `ReefInk` (palette), `ReefLight`, `ReefPen`, `ReefSprite`, `ReefStamp`, `ReefHash` |
| `ReefArt.swift` | 152 | hand-typed sprites |
| `ReefBeasts.swift` | 132 | sprites built in code: shark, turtle ×3, manta ×3, dolphin ×5, puffed puffer |
| `ReefSet.swift` | 466 | the still set and the anchors |
| `ReefWater.swift` | 99 | surface glints, shafts, caustic net |
| `ReefSchools.swift` | 177 | `ReefSchool`, `ReefFish`, `ReefThreat`, `ReefFood` |
| `ReefPlants.swift` | 244 | fans, whips, anemones, grass, kelp, the clam; `surge(x)` |
| `ReefSwimmers.swift` | 337 | jellies, turtles (and the eating), shark, manta, dolphins, the big school |
| `ReefRovers.swift` | 152 | parrotfish, angelfish pair, butterflyfish pair, puffer, clownfish pair |
| `ReefDwellers.swift` | 377 | eel, octopus, crab, hermit, garden eels, shrimp, lobster, starfish, seahorse, vent |
| `ReefLife.swift` | 75 | update order, threats, what a click frightens, draw order |

### Sprite conventions

- A sprite is rows of characters, each an ink (`.` clear); every animal is drawn FACING RIGHT, tail on
  the left; `flip:` mirrors. `ReefSprite.init` pads short rows, so a miscounted row never traps (it
  just draws ragged — look).
- Small school fish: two typed frames (tail open/shut), outlined in their own dark shade, not navy.
- Bigger fish: one picture, swum by `draw(… wave:amp:k:)` — a sine down the columns, growing tailward.
- Big animals: built from shapes in a `ReefStamp`, then `.outlined(k)` rings them in the dark ink.
- `ReefPen` carries the frame and the ink table in force; set `pen.ink = inks.far` to draw far off.

### Key constants and caps (name these in the click-storm pin)

`ReefScene.foodCap = 28` (a click adds 4 crumbs; the OLDEST dissolve to make room, new clicks are never
dropped) · `ReefMotes.cap = 220` (a ring; the oldest gives way) · `ReefScene.jellyCap = 6` · turtles ≤ 2 ·
one shark, one manta, one visiting school at a time · dolphins 3–5 per pod · threats rebuilt each step.
Threat radii: fast pointer 46u (pointer speed > 90u px/s), shark 56u, turtle 20u. A slow pointer
(< 45u px/s) is a lure for schools within 190 px.

### Three traps already met

1. `ReefInk.count` smaller than the list → out-of-bounds in `ReefLight.init`.
2. `var x: T { set.flipped … }` — a computed property body that begins with `set` parses as a setter.
   Write `self.set`.
3. `Int(x.rounded())` on a NaN traps. Any `.squareRoot()` of something that can dip below zero needs
   `max(0, …)`. Prefer `ifloor`, which never traps.

## 3. What is built — against the brief, piece by piece

**LOOKED AT AND JUDGED GOOD (one frame: seed 3, 576×373, noon, 20 s in; commit `da796c3`):**
banded turquoise-to-deep water; slanted dithered light shafts; the caustic net over sand and reef (reads
well); the two far ridges (subtle, right); the rock with corals in seven colours; the dark near corners;
four schools (chromis, anthias, tang, sergeant-major) and the far specks. It reads as a reef at a glance.

**BUILT, NEVER SEEN IN A FRAME (compiles; behaviour and looks unjudged):**

| Brief | Where | Note |
|---|---|---|
| fan corals that sway | `ReefFan`, `drawFans` | lattice of ribs and cross-links, no outline |
| sea whips | `drawWhips` | |
| anemones with waving tentacles | `drawAnemone` | |
| giant clam opens slowly, snaps shut | `ReefClam`, `updateClam`, `drawClam` | snaps at threats, the pointer, rovers, a click, and on a timer |
| sea grass, kelp bending with the surge | `drawGrass`, `drawKelp` | kelp is in the near layer |
| schools turn together and flash | `ReefSchool` | SEEN still, not seen turning; the flash is the `shaft` table |
| clownfish pair at their anemone | `ReefRover.clown` | hide behind the tentacles when frightened |
| parrotfish nibbles, puff of sand | `ReefRover.parrot` | |
| angelfish and butterflyfish in pairs | `ReefRover.angel/.butterfly` | follower trails its leader |
| moray slides out and gapes | `ReefEel`, `drawEel` | head placement arithmetic for both sides is a guess |
| reef shark; schools bunch and part | `ReefShark`, `gatherLifeThreats`, `ReefSchool.update` | first pass 22–45 s in |
| manta in the far blue | `ReefFarVisitor`, `drawFarVisitors` | first 50–110 s in |
| turtles paddle through; one eats a jelly in three bites | `ReefTurtle`, `updateTurtles`, `drawJelly`'s `bitten` | `huntedJelly` is an array INDEX — fragile; see problems |
| jellyfish pulsing | `ReefJelly`, `drawJelly` | own simple bell, not the Jellyfish scene's chains |
| seahorse on a sea fan, bobbing | `drawSeahorse` | offsets are guesses; check the tail meets the fan |
| octopus: creeps, matches colour, jets in ink, watches the pointer | `ReefOctopus`, `drawOctopus` | pupils move sideways only |
| crab, hermit crab | `ReefCrab`, `drawCrab` | |
| lobster's feelers | `drawLobster` | feelers and a red stub only |
| pufferfish that puffs | `ReefRover.puffer`, `ReefBeasts.puffed` | |
| cleaner shrimp | `drawShrimp` | crude: hops beside the eel's hole |
| starfish inching | `drawStarfish` | a slow sine creep, crude |
| garden eels sway and sink | `ReefGardenEel` | |
| bubbles from a vent | `updateDwellers`, `ReefMotes.bubble` | |
| a big school pours through | `updateSwimmers` (`passing`) | fusiliers, first 35–70 s in |
| dolphins cross the far surface | `updateFarVisitors`, `ReefBeasts.dolphin` | check the pitch follows the arc the right way |
| a cloud dims the light | `readLight` | |
| dusk, night, fluorescence | `readLight`, `ReefLight` | night glow so far: the jellies' rim and sparks in the water only |
| pointer: scatter / trail / eels sink / octopus watches | `updatePointer`, `gatherThreats`, lure in `update` | the stand-in is a cleaner wrasse |
| click: a pinch of food the fish rush and squabble over | `pointerClicked`, `ReefSchool.update`, `updateFood` | |

**HALF-BUILT:** "a few animals glow" at night (only jellies and sparks). The lobster (no body). The
octopus's eyes (no vertical look). Nothing else is knowingly half-typed: there is no commented-out code.

**NOT STARTED:**
- `Tests/AmbientKitTests/ReefTests.swift` — does not exist. Every pin is owed (§6).
- Any look at a size other than 576×373; any look at night, at dusk, under cloud.
- The bench with the life in; `update(dt:)` alone.
- "Something moving in every third at every moment" — designed for (school homes are spread; the far
  school and jellies hold the upper water), never checked.

## 4. Known problems and what looked wrong

1. **The trap.** The only render with all the life in exited 133 before writing a frame. Traced by
   reading: `drawJelly` took the square root of a negative when the bell's rounded row count exceeded
   its height, and `Int(NaN)` trapped. Guarded with `max(0, …)`; rebuilt clean; NOT re-rendered. There
   may be a second trap behind it. If it traps again: the suspects are every `Int(….rounded())` in the
   draw code (grep `rounded())`), and `ReefBeasts`' static sprites, which are first built when first
   drawn (the turtle 6–16 s in, the shark 22–45 s). `lldb` hung here; reading was faster.
2. `huntedJelly` is an index into `jellies`. Removing ANY jelly sends every hunting turtle back to
   cruising and un-holds every jelly — crude. Give jellies an id.
3. From the one frame judged: the wall could climb higher and read more as a wall; table corals are too
   many and read as mushrooms (vary `plantCorals`' face mix); the schools sit tight in small knots —
   widen `spread`, raise counts; the sand is flat and a little dull.
4. The surface glint ink is `c`, a bright ink, on the top rows: row 0 is lit about 43% of the time by
   the threshold I chose. Check it in the burn-in pin.
5. `ReefSchool.update` scans every crumb for every fish (≤ 28 × ~250). Fine by estimate; unmeasured.
6. `updateLife` runs before the step's threats are gathered, so rovers and dwellers react to the
   previous step's threats. Deliberate and harmless; say so if a test trips on it.
7. Crumb motes carry an ink in `size` (the eaten jelly's colour). Works, reads oddly.

## 5. Next steps, most valuable first

1. **Render and look** (commands below). If it traps, fix the trap first. This is the whole job until a
   frame with the life in it exists.
2. Look at every animal at scale 1 and at scale 3, one by one; redraw whatever is not recognisable at a
   glance. The hand-typed sprites in `ReefArt` were never seen except the school fish.
3. Write `ReefTests.swift` with the pins of §6; the click storm and the burn-in first.
4. Bench with the life in; then `update` alone.
5. Sizes: 245×160, 288×187, 490×319, 576×373, 735×478, 864×559 — build, step, look.
6. Night and dusk: `--clock 23:00`; check fluorescence reads and add a glow to a few animals.
7. The taste fixes of §4.3; then the brief's "full, never empty", twelve frames a minute apart.
8. Keep the STATUS block current; commit and push after every piece.

## 6. Commands, and what the bar still owes

The scratchpad is SHARED between agents (a frame of another scene turned up in mine): render into a
directory of your own.

```
cd ~/dev/ambient-wt/v2/reef
swift build -c release                       # 75–190 s with the machine busy
B=$(swift build -c release --show-bin-path)
D=<a directory only you use>
# day, with the scripted pointer; one frame every 10 s of show
$B/AmbientRender --frames $D/day/ --scene reef --seed 3 --size 576x373 --skip 30 --seconds 20 --every 120 --scale 2 --clock 12:00 --pointer wander
# an animal up close: --scale 3 and a short --skip chosen for when it is on screen
# night
$B/AmbientRender --frames $D/night/ --scene reef --seed 3 --size 576x373 --skip 30 --seconds 2 --every 12 --scale 2 --clock 23:00
# the bench (the first cut alone measured 0.308 ms/frame; with the life in: unmeasured)
$B/AmbientRender --bench --scene reef --seconds 60 --size 576x373 --clock 12:00
```

`--every` counts frames at the config's fps (the bench printed 12 fps; a 1 s render at `--every 30` gave
one frame). Exit 133 is a Swift trap.

What to look for: an animal you cannot name at a glance; anything bright that does not move; a third of
the frame with nothing moving; the seahorse's tail off its fan; the eel's head detached from its body;
the clam and anemones standing in mid-water (an anchor off the rock) at small sizes.

**Tests: none exist.** Owed, in `Tests/AmbientKitTests/ReefTests.swift` (JellyfishTests.swift is the
pattern; hand the scene its own `AmbientEnvironment` through
`ReefScene(size:seed:environment:timeZone:)` so no other suite's clock leaks in):

- registered as a colour scene named `reef`;
- the same seed and the same scripted hand paint the same frames; another seed does not;
- `nothingBrightStaysStill`, by luminance > 0.5, 20 simulated minutes, under 60% — at noon AND at 23:00;
- the click storm: 400 clicks over 20 simulated seconds, a settle, one more click, and the frames after
  it differ from the same run without it; `food.count ≤ foodCap`, `motes` ≤ `ReefMotes.cap`,
  `jellies.count ≤ jellyCap`, `turtles.count ≤ 2`, `schools.count` bounded;
- every size the pane can reach builds, steps and draws without a trap;
- something changes in each third of the frame between frames a second apart;
- the pointer: a fast pass scatters a school (its fish spread), a slow one draws its leader nearer; the
  garden eels' `out` falls when the pointer is over them.

Not run at all: `swift test` (the whole suite) on this branch.
