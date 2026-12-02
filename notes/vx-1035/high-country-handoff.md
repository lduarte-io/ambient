# high-country (N2) — the unit's record

Written 2026-11-22 by the first implementer (a Fable agent), stopped by the owner's usage limit. Branch
`vx-1035/high-country`, worktree `~/dev/ambient-wt/v2/high-country`. Everything below the brief is my own
account; where I did not check something I say so.

## THE BRIEF I WAS GIVEN, VERBATIM

You are the IMPLEMENTER for ONE unit of the Ambient app — a Swift package of living pixel scenes for the Mac's built-in screen (a few hundred pixels across, about 12 fps, scaled up nearest-neighbour). It is NOT the Variorum app: ignore any Variorum instructions about walks, stores or the stage. This unit is headless.

WORKTREE (already made, on your branch, upstream set): `~/dev/ambient-wt/v2/high-country`, branch `vx-1035/high-country`. Work ONLY there. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`. About eighteen agents are building at once on this Mac: builds are slow; be patient; your loop is `swift build -c release` and `swift test -c release --filter HighCountryTests`.

THE CLOCK: the owner's usage limit may end your session WITHOUT WARNING within the hour. Only pushed commits survive. Land a first rough-but-working commit EARLY (the scene builds, is registered, draws the land and sky with the year clock turning) and push; then commit and push after every piece. Keep a STATUS block comment at the top of your scene's main file — the design in a few lines, what is done, what is next — updated in every commit, so a fresh agent can adopt the branch cold.

READ FIRST, yourself: `notes/vx-1035-plan.md` whole (§1 the owner's words; §5 the bar — "Detail is the bar" and "Speed" are written for you; §6 row N2 is your scene; §7 your rules); `notes/plan.md` §3.1 (the scene contract: `AmbientScene`, `ColorCanvas`, `RGB`, `AmbientEnvironment`) and §4 (the first scene bar); `README.md` "The scene system" and "Dev aids". Then read EVERY file of `Sources/AmbientKit/Scenes/Valley/` and its tests, and render it across its year (`AmbientRender --frames dir/ --scene valley --seed 7 --skip S --seconds 10 --every 60 --scale 1` at many `--skip` values up to 1200): the valley is the owner's favourite scene and yours is its successor. You must not change a byte of it; copy what you need into your own folder.

YOUR SCENE — N2, `high-country` (type `HighCountry`, colour). The owner: 'I also want you to make a "seasons 2.0" that is a similar concept of the tree in the meadow and the seasons but that is more detailed. leave the existing one as is because i like it so much, i like it so much i want multiple versions of it. i live in colorado, if that adds anything to it.' And of the valley: "the little fox in the seasons world, the seasons world in general is beautiful and i love the natural variation between the seasons, the lightning, everything that it shows". So: the same idea — one place, a year passing in about 20 minutes with day and night crossing it — set in the Colorado high country, and MORE DETAILED than the valley in every layer:
- The place: a mountain meadow under a range of high, sharp peaks (fourteeners: rock faces, couloirs that hold snow, a treeline of dark spruce and fir below bare rock), foothills with aspen stands, a creek winding through the meadow with willows and a beaver pond, an aspen grove on one side and ONE great old cottonwood (or a lone ponderosa) as the scene's tree, a split-rail fence, a small cabin far off whose window lights at dusk and whose chimney smokes in the cold.
- SPRING: snowmelt — the snow line climbing the peaks week by week, the creek running high and loud with white riffles, mud and old snow patches in the meadow giving way to green climbing the slopes, catkins then pale new aspen leaves, pasque flowers, a mountain bluebird on the fence, robins, a spring snow squall that whitens everything for a morning and melts by afternoon.
- SUMMER: the meadow in flower — blue columbine, red paintbrush, lupine, sunflowers — moving in the wind in waves; mornings clear and blue, then cumulus building over the peaks into towering thunderheads, a real storm: wind running through the grass, a grey curtain of rain crossing the meadow, lightning forks that light the whole scene and strike a far ridge, hail for a moment, then sun breaking under the cloud, a rainbow, and steam off the meadow; hummingbirds at the flowers, a marmot sunning on a rock, a hawk circling, trout rings in the pond, fireflies are NOT here (Colorado) — instead the Milky Way, very bright, on clear nights.
- AUTUMN: the aspens turning in patches — green to lime to gold to orange — whole hillsides glowing, leaves shimmering ("quaking") and letting go in gusts to spin down the creek; the meadow grass going tawny; elk crossing the meadow, a bull bugling with his breath showing on a cold morning; frost at dawn; the first snow dusting the peaks and creeping down; a harvest moon.
- WINTER: deep snow with drifts and cornices that grow and are sculpted by wind, blue shadows, the creek narrowed to a dark thread between ice shelves, the pond frozen, snow sliding off the spruce, spindrift plumes off the peaks, alpenglow turning the summits pink at dusk, cold clear nights with brilliant stars and a moon that lights the snow; A FOX (she loves the fox): it trots the fence line, listens, and pounces head-first into the snow mousing; its tracks, and a snowshoe hare's, fill in with new snow; a great horned owl on the cottonwood; chickadees.
- Between seasons the turns are gradual and uneven, as in life. Weather is its own system over the year (the valley's `ValleyWeather` is the model) so no two years are the same. Day and night cross it (the scene's own day, a pure function of accumulated `dt`, several days to a season, as the valley does).
- The pointer: birds lift from the tree when it comes near; the fox looks at it; the elk raise their heads. A click answers by place — on the pond or creek a stone's splash (or a crack in the ice that refreezes), on the tree a shake that drops leaves or snow, in the meadow it flushes a bird or sends the marmot down its hole. Plan §5's click-storm bar: 400 clicks over 20 simulated seconds, in summer and in deep winter, then one more still visibly answers; every list bounded, old things making room (heal, fade), never new clicks dropped.
- The bar (plan §5 and `notes/plan.md` §4): each season its own world; full, never empty; nothing bright stays still (copy `nothingBrightStaysStill` from `Tests/AmbientKitTests/SceneTests.swift`; the valley's snow field sat at 52% against a 60% limit — keep snow shaded, drifting and lit by moving light, and test deep winter on its own); the same seed builds the same scene; right at any size from about 245×160 to 864×559 (lay out in proportions, test several sizes); at or under about 1 ms a frame offscreen at 576×373, no per-frame allocation (cache the land per snow level as the valley does); `update(dt:)` cheap and the year a pure function of accumulated `dt` — never the system clock, never frame counts. Tests need a way to place the year (an internal property or initialiser, as the valley's tests do); pin each season's signature.

FILES: only `Sources/AmbientKit/Scenes/HighCountry/` (split by concern — land, sky, weather, trees, creek, life, palette — no file much over 500 lines), `Tests/AmbientKitTests/HighCountryTests.swift`, and ONE line `        HighCountry.self,` between the markers in `Sources/AmbientKit/SceneRegistry.swift`. `static let name = "high-country"`. The engine's `SceneGroup` and `title` are not on main yet: put the comment lines `// GROUP: seasons` and `// TITLE: Seasons in the high country` in your main file's header and do not declare `group` or `title`.

RULES: headless only: `swift build`, `swift test`, `AmbientRender`; never launch the window app, never `bin/ambient on|install`, no network. Commit by explicit path (never `git add -A`), message `VX-1035: <what>`, NO trailers of any kind. No subagents (at most one Sonnet lookup for an external fact). LOOK AT YOUR WORK: render every season at dawn, noon, dusk and night, each turn between, and the storm frame by frame; open the PNGs with the Read tool, again and again, beside the valley's; it must be more detailed than the valley and as beautiful.

FINISH: `swift build -c release` without warnings, `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip; what each season shows; the pointer and click answers; bench ms/frame; the burn-in number per season; the click-storm pin's name; what you could not do or doubt.

## THE SUCCESSOR'S ACCOUNT (an Opus implementer, adopted 2026-11-22; kept current)

**State.** Adopted cleanly (the handoff present, the tree clean and pushed at `664932e`), merged `origin/main`
(the engine's second edition), declared `group = .seasons` and `title = "Seasons in the high country"`.
The design is the first implementer's; I finished it and rewrote only what read wrong in frames. Every
change below was looked at in rendered frames (the gallery, the zoo, the storm series, `AmbientRender`).

**What I changed, and why (each seen wrong in a frame first):**
- *The peaks.* Snow was a per-pixel speckle and the faces had vertical "organ-pipe" stripes. Couloirs now
  run down the fall line from each summit (`atan2` from the summit), the snow lies in broad fields and on
  tilted ledges by the calendar (couloirs hold it all summer, sunny summer faces go bare, the steepest crags
  never hold it), and snow turned from the light is a softer shade (`HCLand.buildTerrain`).
- *The sky.* Clouds were discs filled every frame (lumpy, costly): they are now the valley's sprite idiom —
  painted once per shape (`HCSky.paintSprite`, per-lobe so a growing tower repaints cheaply), blitted over
  the open sky; far ones sit low among the summits. The thunderhead is a broad cauliflower tower with an
  anvil, built over the range left of the cottonwood. **Cloud shadows** cross the peaks and the meadow by
  day (`drawShadows`) — moving light, and half the burn-in cure. The sky is a deeper Colorado blue.
- *The storm.* It started at day 0.41–0.46 and lasts a third of a day, so it cleared after sunset and the
  rainbow almost never came: it now builds late morning (0.34–0.40), breaks early afternoon, clears with
  the sun low. Summer mornings are clear, cumulus piling toward the storm hour; under heavy overcast the
  sun goes in; the rain curtain is denser and its shadow crosses the land with it.
- *The meadow's snow.* Partial cover came as a few dark blobs (one smooth noise); it is now a mottle that
  lies first in the hollows. Drifts were oval puddles, then blue stripes; they are now broad soft swells
  with pale lee shadows that lengthen and shorten slowly (a triangle wave, never a jump). Leaf litter is
  buried by snow. The frozen pond lies under wind-scoured snow patches, not a stipple.
- *Mist.* It drew hard horizontal bars (and dark blots at night): `TileNoise` samples in texels with a
  lattice cell every 16, and the old x-scale spanned less than one cell over the whole frame. Now streaks
  with solid hearts and dithered edges, at dawn twilight and as steam after a storm, never over snow.
- *Smoke* climbs, curls and thins (it was a straight dotted streak). *Willows* are thickets of stems with
  leaves on the cottonwood's calendar, buried to their twig tips in deep snow (they read as red crabs).
  The bare aspen grove has a lavender haze of twigs. The cottonwood keeps its own autumn, after the aspens.
- *The fox* (she loves the fox): redrawn 22×9 — black-tipped ears, white cheek and chest, cream belly,
  black stockings, a darker back, the white-tipped brush; trot (two frames), sit-and-listen with the brush
  round the paws, the leap, the head-first dive (rump and brush up out of the snow); it comes by day or in
  the twilight, so it is seen.
- *Added (were not started):* the pond mirrors the range (and the sky's clouds, sun and stars) a shade
  darker and wavering; robins hop and pull at worms in the spring and summer grass and flush from the
  hand; the harvest moon (an autumn full moon, big and amber while low); a beaver crossing the pond at
  dusk with its V-wake and a tail-slap; the tree's birds roost out of sight at night.
- *Burn-in.* The test now names the worst pixel's place and the inks it wore while bright. Culprits found
  and fixed: fixed stars on a sky band bright all day (the sky now wheels west through the night), the
  owl's eye (a fixed-bright ink on one perch every night; now amber and a new bough each night), the cabin
  window lit all night (now dark in the small hours, lit again for an early riser), a frost-white edge on
  the aspen trunks, sunny summit snow lingering into summer.
- *Speed and cost.* The land re-settles in 1/96 steps of snow cover (it was every 1/255, several times a
  second in a snowfall); `settle` reuses its level table (no allocation a frame).

**What each season shows** (a year is 20 min, a day 90 s; turns gradual and uneven):
- *Spring:* the melt — old snow patches in a greening meadow, the creek high and white, the peaks still
  white and the snow line climbing week by week; pasque flowers; bare aspens with catkins, then lime new
  leaf after the meadow clears (late May at 9,000 ft); the bluebird on the fence, robins in the grass;
  showers and, in the small hours early on, a squall that wakes the meadow white.
- *Summer:* the meadow in flower (columbine, paintbrush, lupine, sunflowers) bending in gust-waves; clear
  mornings, cumulus piling over the range, a thunderhead towering behind the summits by late morning, the
  sky going slate, a dense rain curtain and its shadow crossing the meadow, lightning forking to the ridge
  with the whole scene flashing, hail, then steam off the grass and a rainbow with the sun low and the
  alpenglow; the marmot on its boulder, the hawk circling, a hummingbird at the flowers, trout rings; the
  Milky Way on clear nights; snow only in the couloirs.
- *Autumn:* the aspen stands turning in patches (green, lime, gold, orange) on their own weeks, the
  cottonwood after them; leaves letting go in gusts and riding the creek; the meadow tawny; elk crossing to
  the pond and the bull's bugle with his breath; frost and mist at dawn; first snow dusting the peaks and
  creeping down; the harvest moon.
- *Winter:* deep snow in sculpted drifts with blue lee shade, the creek a dark thread between ice shelves,
  the pond under wind-scoured snow, snow on the boughs, rails and roof, spindrift off the summits,
  alpenglow on the snowfields at dusk, cold clear stars; the fox trotting the fence line, sitting to
  listen, leaping and diving head-first; its tracks and the hare's filling with new snow; the owl at night;
  chickadees. Day and night cross every season; the cabin's window lights at dusk.

**The pointer and the clicks.** The hand's stand-in is a butterfly by day, a moth's glow at night, a
snowflake in winter. Near the cottonwood its birds lift and come back; the fox stops and sits to listen
toward it; the elk raise their heads and stop; the marmot ducks into its hole; robins and the bluebird
flush. A click answers by place: on open water a stone (two rings and a crown of spray), on ice a crack
that heals from the middle out over 16 s; on the cottonwood a shake (leaves in season, snow off the boughs
in winter) and its birds lift; in the meadow a bird bursts out of the grass (and near the boulder the
marmot drops). Caps, oldest making room: particles 1400, rings 24, cracks 14, floaters 40, tracks 240,
puffs 40, flushed birds 12, clouds 10. Pin: `aClickStormLeavesItWorking` (summer and deep winter).

**Numbers** (576×373 unless said; this Mac with many agents building):
- Bench (`AmbientRender --bench --scene high-country --stay --seed 7`): 0.21–0.42 ms/frame across the
  year at 1×, 0.61–0.65 ms/frame at `--speed 16`; `update` alone 0.0005–0.006 ms.
- Burn-in (288×187, bright = luminance > 0.5): the whole year 51% (with and without the hand); each
  season alone: spring 57%, summer 57%, autumn 56%, deep winter 47% — all under 60%.
- Sizes 245×160 … 864×559 hold together (`itHoldsTogetherAtEverySize`, four seasons each).

**Tests** (`Tests/AmbientKitTests/HighCountryTests.swift`, all green): registration and palette ·
same seed same frames · every size · burn-in for the year and for each season · the year as a pure function
of accumulated dt (1/12 vs 1/15 slices) · spring is the melt · summer builds a thunderstorm (lightning,
hail, bow, the tower) · autumn turns the aspens and brings the elk · winter is deep snow and the fox
mousing · birds lift and come back · a click answers by place · the hand has a stand-in · the click storm.
Not pins: `gallery` (`HC_GALLERY=dir`, and `HC_ONLY=storm` for the storm frame by frame with a lightning
frame) and `zoo` (`HC_ZOOM=dir`, each animal close up at 5×).

**The full suite** (`swift test -c release`): 428 tests, 425 green. The three red are E1's pins of the
16-scene roster in `DirectorOrderTests` (`everyRegisteredSceneIsInItsGroup` counts 16 and maps each name to
a group; `theCommittedOrderIsTheGroupedDefault` and `herExistingFileLoadsAndBehaves` expect the committed
order without high-country). They go red on any branch that adds its registry line; the fix is outside
this unit's files (`ambient.json` and the engine's test): at the merge, add `"high-country"` to
`ambient.json`'s order in the seasons group after `"bonsai"`, and to those pins (count 17, the group map,
`committedOrder`).

**Doubts and not done.**
- Not built: cornices that grow (the drifts' shadows breathe instead); "sun breaking under the cloud" as
  its own light (the bow and the clearing stand in); catkins drawn on the cottonwood; a distinct head-up
  sprite for the cow elk (they stop walking near the hand); depth-sorting the elk against the willows.
- The steam after a storm is a soft translucent band with a wandering top; it reads as haze, not wisps.
- The pond's reflection is compressed into its ~22 rows; at full size it reads as the range upside down,
  close up it is bands.
- Palette: 129 inks, far over plan §4's "roughly 16–32" (the valley's 61 was accepted); it is indexed and
  each ink is a role, not a gradient.
- `AmbientRender` without `--stay` rotates away during a long `--skip`: always pass `--stay`.

**Commands.**
```
cd ~/dev/ambient-wt/v2/high-country
swift build -c release && swift test -c release --filter HighCountryTests
HC_GALLERY=/tmp/g swift test -c release --filter HighCountryTests/gallery              # the year
HC_GALLERY=/tmp/s HC_ONLY=storm swift test -c release --filter HighCountryTests/gallery # the storm
HC_ZOOM=/tmp/z swift test -c release --filter HighCountryTests/zoo                     # the animals
B=.build/release; $B/AmbientRender --frames d/ --scene high-country --stay --seed 7 --skip 0 --seconds 40 --every 12 --scale 1
$B/AmbientRender --bench --scene high-country --stay --seed 7 --skip 450 --seconds 60 [--speed 16]
```

## THE FIRST IMPLEMENTER'S ACCOUNT (as written at the handoff; superseded where the account above says so)

### WHERE IT STANDS, IN ONE PARAGRAPH

The scene exists, is registered, and draws a whole picture in every season; it was built in about an hour
and LOOKED AT only four times. Almost everything the brief names has code behind it, but most of that code
has never been seen in a frame, and the test file has NEVER BEEN RUN TO COMPLETION — its first run was still
compiling when I was stopped. Treat every animal, the storm, and every test number as unjudged.

What I did NOT do from the brief's "read first": I read `vx-1035-plan.md` whole, `plan.md` §3.1–§4,
the README sections, and of the valley only `Valley.swift`, `ValleyInk.swift`, `ValleyPalette.swift`, the
first 120 lines of `ValleyWeather.swift` and the head of `ValleyTests.swift`. I did NOT read
`ValleyLand/Sky/Tree/Pond/Life/Glyphs` and I did NOT render the valley across its year. So nothing here has
been compared side by side with the valley. That comparison is owed.

### THE DESIGN AS IT STANDS

**Idiom.** Indexed pixel art, the valley's: every layer paints "inks" (palette slots, `HInk`, 124 of them)
into a byte frame (`HCFrame`); one pass at the end turns inks to colours through a LUT. The year and the
hour are palette changes. The hour is handed over by a 4×4 ordered dither between `steps = 16` LUTs
(day → dusk → night).

**Clocks** (`HighCountry.swift`). `time` is accumulated `dt`, nothing else. `yearLength = 1200` s,
`dayLength = 90` s (13.3 days a year), `lunarDays = 7.3`. `yearPhase = yearStart + time/1200`:
**0 = first day of spring**, 0.25 summer, 0.5 autumn, 0.75 winter. `dayPhase` 0.5 = noon.
`dayFraction = 0.44 + 0.095·cos(2π(yp − 0.375))`. `light` 0 day / 1 dusk-dawn / 2 night (the valley's
formula). The public `init(size:seed:)` opens at a seeded random phase by day; the internal
`init(size:seed:year:day:)` places the opening moment — the tests' and the gallery's road. Both warm up
120 s of weather before zero.

**The place** (`HCGeometry` in `HCLand.swift`; everything in proportions, `unit = height/373`).
Six summits across the top (one "great" one at 0.075–0.095 H, the rest 0.13–0.25 H) → forested ridge at
~0.47 H with a saw of fir tips → foothills at ~0.555 H → meadow from `meadowLine = 0.615 H` to the bottom.
The creek comes down from 0.50 W, swings right to ~0.65 W, leaves by the near left (~0.28 W)
(`creekX(t)`, `creekHalf(t)`). Beaver pond at (0.635 W, meadowLine + 0.30·depth), radii 0.105 W × 0.03 H,
with a dam on its near rim and a lodge. Cottonwood base (0.80 W, 0.845 H), height 0.44 H. Aspen grove on
the left, x 0.015–0.29 W. Two near spruce at the right edge. Boulder (the marmot's) at (0.40 W, 0.79 H).
Cabin at (0.345 W, meadowLine). Split-rail fence along `fenceY(x)` ≈ 0.905 H → 0.865 H.

**The land is cached** (`HCLand`). Per pixel: `base` ink, `kind` (`HLayer`: sky, peak, ridge, hill,
meadow, creek, pond, thing), `snowAt` (a threshold: the pixel is snow when `snowAt < level`), `snowInk`,
`drift` (the snow's shading noise), and a leaf overlay `overAt/overInk/overGroup` (a leaf shows when
`overAt < leafLevel[group]`; groups 0–3 the aspens, 4 the cottonwood). `settle(land:peaks:phase:leaves:)`
recomposes `layer` only when a quantized input moves: the meadow's snow level, the peaks' snow line, the
drift phase (one step per 1.6 s while snow lies — the drifts' blue shadows crawl, for burn-in), or a leaf
level (51 steps). The frame starts each draw as a `memcpy` of `layer`.
`HCTrees.swift` paints what stands on the land into those same arrays, far to near.

**Palette** (`HCPalette.swift`). Four day colours per ink (spring, summer, autumn, winter), mixed across
the turns by `seasonMix`. The aspens have their own calendar (`aspenKeys`: bare haze → catkin → lime →
green → lime → gold → orange → bare) with `aspenOffsets = [0, 0.014, 0.03, 0.05]` so the four stands turn
on different weeks; the eight aspen inks are recomputed from `yearPhase` on each palette build. `shifts`
say how each ink goes to dusk and night — alpenglow is here (`rockLit`, `peakSnow` go rose at dusk).
`overcast`, `moon`, `frost` (whitens the meadow inks) and `flash` modify it. The cabin `window` ink is
dark by day and warm at dusk and night.

**Weather** (`HCWeather.swift`). Temperature `13·cos(2π(yp−0.375)) + 3 + 3·sin(2π(dp−0.3))`. Events:
spring `squall` / `shower`; summer `storm` keyed to the day clock (it starts when `dayPhase` crosses
0.41–0.46, 78% of days, 30–36 s: build → break with the rain `curtain` crossing, lightning, a hail burst →
clear, then `rainbowWanted` and `steam`); autumn `gusts` / `drizzle` / `snowfall`; winter `snowfall` /
`gusts`. State the rest reads: `wind`, `gust`, `rain`, `snowfall`, `hail`, `overcast`, `mist`, `steam`,
`snowCover`, `peakDust`, `ice`, `frost`. `peaks(yp)` is the snow line by the calendar plus dustings; each
year draws its own `firstSnow` (0.535–0.6) and `thaw`. One bounded particle pool
(`maxParticles = 900`; when full the OLDEST is overwritten — `emit`): rain, snow, hail, leaf, spray.

**Caps (every list, oldest makes room):** particles 900 · rings 24 · cracks 14 (`crackLife = 16` s, heals
from the middle out) · floaters 40 · tracks 240 · puffs 40 · flushed birds 12 · clouds 10.

**Files** (`Sources/AmbientKit/Scenes/HighCountry/`): `HighCountry.swift` (clocks, update, draw, LUT) ·
`HCInk.swift` (inks, frame, layers) · `HCPalette.swift` · `HCLand.swift` (geometry, terrain, settle) ·
`HCTrees.swift` (spruce, cabin, willows, lodge, boulder, aspens, cottonwood, fence) · `HCSky.swift`
(stars, Milky Way, sun, moon, clouds, thunderhead, bolt, bow, spindrift) · `HCWeather.swift` ·
`HCCreek.swift` (`HCWater`: creek, pond, ice, rings, cracks, floaters) · `HCMeadow.swift` (grass, flowers,
litter, blades, mist) · `HCSprites.swift` (the animals as character maps) · `HCLife.swift` (their
behaviour) · `HCLiving.swift` (the per-frame glue, the pointer, the clicks). None over ~330 lines.
Test file `Tests/AmbientKitTests/HighCountryTests.swift`. Registry line added.

### BUILT AND LOOKED AT (four frames, seed 7, 576×373)

1. **Summer day, before the animals and water existed** — the composition: peaks with lit and shaded rock
   faces and summer snow patches, the dark ridge, foothills, the pond, the fence, the cabin, the
   cottonwood in leaf. Judged good as a base. The cottonwood was too big and the aspens too thin; I then
   shrank the tree (0.50 H → 0.44 H), widened the creek, and grew and thickened the grove — **those three
   changes have not been looked at since**, except as they appear in frames 2–4.
2. **Deep winter, day** (`--skip 0`) — judged the best frame: snow to the trees on the peaks, spindrift
   lines off the summits, the snow field with blue drift shadows, the bare cottonwood with snow on its
   boughs, snow caps on the fence rails and the spruce, the pond iced and snowed over, aspens bare and
   white. Wrong in it: the willows read as scattered red crabs; the peaks' snow is speckled.
3. **Summer night** (`--skip 300`) — the Milky Way band reads well; the cabin window is a warm dot with a
   pale smoke streak; the land is dark but readable.
4. **Autumn dusk** (`--skip 600`) — the alpenglow on the peaks is the scene's best moment. Wrong in it:
   coarse dither noise over the whole picture (the hour hand-over at 8 steps), and a dotted pale arc from
   the great peak down to the pond that I did not identify (my guess: the rainbow still drawn at dusk).

### BUILT BUT UNJUDGED (never seen in a frame, or changed since it was seen)

- The three fixes made after frame 2–4: `steps` 8 → 16; the bow cut off at `light > 0.7`; the winter
  willow colours toned down. **None verified.**
- Spring: the melt (`creekHigh`, riffles), mud by the creek, old-snow patches (the `snowAt` thresholds),
  pasque flowers, the squall, showers, the rainbow, the bluebird on the fence, aspen leaf-out.
- Summer: columbine, paintbrush, lupine, sunflower sprites; the gust wave through the grass; the
  thunderhead tower and anvil; the rain curtain; the lightning bolt and its strike bloom; hail; steam;
  the hummingbird; the marmot; the hawk; trout rings.
- Autumn: the stands turning in patches (the palette calendar); leaves falling and floating down the
  creek; litter under the trees; the elk herd, the bull's bugle and breath; frost; the first snow.
- Winter: the fox (trot, listen, leap, dive, rise) and its tracks; the hare and its tracks; the owl;
  chickadees (the tree's birds in winter colours); snow sliding off the spruce; ice shelves on the creek;
  cracks in the ice.
- The pointer's stand-in (butterfly / moth glow / snowflake); birds lifting from the tree; every click.
- **Every sprite in `HCSprites.swift`** — drawn blind as character maps. Expect some to read badly.
- Any size but 576×373.

### HALF-BUILT

- "The elk raise their heads": near the pointer they stop walking (`headUp`), but the cows have no
  head-up sprite distinct from walking.
- "Catkins": the `catkin` ink exists and the aspen calendar passes through a catkin colour; nothing draws
  catkins on the cottonwood.
- "Mornings clear and blue, then cumulus building": `cloudTarget` drops by two before `dayPhase 0.42` in
  summer; no deliberate build-up of cumulus over the peaks before the tower.
- The cottonwood does not sway; only the "quake" flicker moves its crown.
- Depth: the elk are drawn over the aspen trunks and willows (no sort against things baked into the land).

### NOT STARTED

- Robins in the meadow (only the tree's birds and the fence bluebird exist).
- A harvest moon (the moon has phases; nothing makes autumn's special).
- Cornices that grow and are sculpted (only the crawling drift shading).
- A beaver (the lodge and dam are there, no animal).
- "Sun breaking under the cloud" as a lit effect (only the overcast easing and the rainbow).
- Cloud shadows crossing the land.
- The pond mirroring the peaks.

### KNOWN PROBLEMS

1. **Performance is over the bar in places.** One bench run, 576×373, seed 7, `--stay`, 60 s each, on a
   Mac with about eighteen agents building: `--skip 0` 0.458 ms/frame · `--skip 300` **1.678** ·
   `--skip 600` **1.033** · `--skip 900` **1.260**. Not profiled. My suspects, in order:
   `HCMeadow.drawMist` (two `TileNoise` samples per pixel over whole rows), `HCSky.draw` (every cloud
   lump is filled as a disc every frame; a storm adds 46), the Milky Way list at night, `drawBow`.
   `update(dt:)` alone was never benched.
2. The four things seen wrong in frames (above): dusk dither noise, the unidentified arc at dusk, the
   willows in winter, the speckled peak snow. For the last, `drift` on peak pixels is the high-frequency
   crag noise (`HCLand.buildTerrain`); a lower frequency would give shadow shapes instead of speckle.
3. `AmbientRender` WITHOUT `--stay` rotates to another scene during a long `--skip`: my `--skip 900`
   frame was the koi pond. Always pass `--stay`.
4. After a storm the thunderhead's `storm` value decays to 0.02 and never reaches 0, so the cloud stays
   flagged as a storm cloud until it drifts off. Unjudged.
5. `HCLife.updateFox` draws a random number inside a comparison every step while listening — fine for
   determinism at a fixed `dt`, but the fox's timing differs between `dt = 1/12` and `1/15`.
6. Palette size is 124 inks, far over `plan.md` §4's "roughly 16–32" (the valley's 61 was accepted).

### TEST STATUS

`Tests/AmbientKitTests/HighCountryTests.swift` is written and pushed. **It has never finished a run**: the
first `swift test -c release --filter HighCountryTests` was still compiling when I was stopped, with no
output. I do not know that the test file compiles. The source tree built clean (`swift build -c release`,
no errors, no warnings) at commit `cff5697`; the three one-line edits after it (above) were not built
separately.

Pins that exist (all unverified): `itIsRegisteredAsAColourScene` · `theSameSeedAndHandPaintTheSameFrames` ·
`itHoldsTogetherAtEverySize` (245×160 … 864×559, four seasons each) · `nothingBrightStaysStill`
(whole year, with and without the hand) · `nothingBrightStaysStillInASeason` (each season alone — deep
winter is the `0.75` argument) · `theYearIsAPureFunctionOfAccumulatedTime` · `springIsTheMelt` ·
`summerBuildsAThunderstorm` · `autumnTurnsTheAspensAndBringsTheElk` · `winterIsDeepSnowAndTheFoxMousing` ·
`birdsLiftWhenThePointerComesNearAndComeBack` · `aClickAnswersByPlace` · `thePointerHasAStandIn` ·
**`aClickStormLeavesItWorking`** (summer and deep winter — the click-storm pin) · `gallery` (not a pin).

What the bar still owes: every one of those green; the burn-in number per season read off the test's
printed lines; the bench at or under ~1 ms/frame and `update` at or under ~0.25 ms; the full
`swift test -c release` green; frames looked at.

### COMMANDS

```
cd ~/dev/ambient-wt/v2/high-country
swift build -c release
swift test -c release --filter HighCountryTests
B=$(swift build -c release --show-bin-path)

# The gallery: each season at dawn, noon, dusk, night, and fifteen turns between, as PNGs (seed 7).
HC_GALLERY=/some/dir swift test -c release --filter HighCountryTests/gallery
HC_GALLERY=/some/dir HC_ONLY=4winter swift test -c release --filter HighCountryTests/gallery

# Frames through the public door (the year opens at a seeded phase; seed 7 opens in deep winter by day:
# --skip 0 winter day, 300 summer night, 600 autumn dusk). ALWAYS --stay.
$B/AmbientRender --frames dir/ --scene high-country --stay --seed 7 --skip 0 --seconds 1 --every 60 --scale 1
$B/AmbientRender --frames dir/ --scene high-country --stay --seed 7 --skip 300 --seconds 40 --every 6 --scale 1 --pointer wander

$B/AmbientRender --bench --scene high-country --stay --seed 7 --skip 300 --seconds 60
```

What to look for: in the gallery, whether each season is its own world and nothing reads as noise; the
storm frame by frame (place `year: 0.33, day: 0.40` and step — the tower, the curtain, the bolt, hail,
the bow); the fox in `4winter` frames (it needs up to ~36 s to appear: lengthen the gallery's run, or
write a short loop that steps until `life.foxState != .away`); the elk at `year: 0.6`.

### NEXT STEPS, MOST VALUABLE FIRST

1. Run `swift test -c release --filter HighCountryTests`; make the test file compile and read which pins
   fail. Expect to tune the season pins' thresholds — they were written without a run.
2. Run the gallery and LOOK at all 31 frames; fix what reads wrong before adding anything.
3. Read the rest of the valley and render it across its year, and put frames side by side — the brief's
   bar is "more detailed than the valley and as beautiful", and that comparison has not been made.
4. Look at every animal up close; redraw the sprites that read badly. The fox first — she loves the fox.
5. Watch the storm frame by frame.
6. Bring the bench under ~1 ms (profile problem 1) and bench `update` alone.
7. The four seen-wrong items, then the half-built list, then the not-started list.
8. Burn-in per season, the click storm, the sizes; then the full `swift test -c release`; the STATUS
   block; the report the brief asks for.
