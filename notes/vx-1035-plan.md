# Ambient, the second effort — the plan and running record (VX-1035)

**STATUS: CLOSED 2026-11-23 (Pro) — kicked off 2026-11-22; everything merged to main, build 525 installed, her handoff is `notes/vx-1035-handoff.md`.** Run ticket VX-1035 (Linear, team VX; parent VX-997). Member: VX-1008. Orchestrator: the Fable session launched in `~/dev/variorum` under `/architect-phase`. Stage coordinator: `nov22`. The first effort's record is `notes/plan.md` (VX-997); its §2 rails, §3.1 contract, §4 scene bar and §5 agent rules still bind and are REQUIRED READING with `README.md`. This file says only what changes.

**The point to return to:** tag `v1.0` (commit `12220a5`, pushed) is the seventeen-scene show exactly as installed on the Pro as build 274. `git checkout v1.0 && bin/ambient install` puts it back.

## FOR A LATER READER

**What this effort was.** Her ask of 2026-11-22 (§1, verbatim): the show in an order she can set, a queue, a speed setting, an app that is easier to use, and the scene set reworked and extended. It ran in one day under `/architect-phase`: twenty-seven units, each on its own branch, merged to main with a merge commit after the orchestrator's check; four live looks on the Pro's screen through the stage coordinator `nov22`; a two-round cold review; a soak of every scene.

**What is true now (main `1e71ddb`; installed `/Applications/Ambient.app` build 525 = main `3ac909e` in code).**
- **Twenty-four scenes** in four groups (`SceneGroup`), in a default order kept in `ambient.json`: Seasons (valley, high-country, bonsai, tea-garden, wildflowers, city), Water (koi-color, jellyfish, reef, shore, big-sur, lighthouse), Places (fireflies, starlings, rome, life-clear), Black & white (koi, koi-ripple, rain, snow-pines, night-sky, murmuration, sand-garden, life). New: reef, high-country, tea-garden, wildflowers (ASCII), big-sur, starlings, life-clear, rome. Reworked: lighthouse, shore, jellyfish (jellyfish only), city (four seasons), koi-color, rain, life, murmuration's sky. Fixed: the valley's ice, the sand garden, koi-ripple. Gone: ants (kept in tag `v1.0` and on `scene/ants`). Untouched but for one `group` line or nothing: valley's picture (pinned byte-identical with no click), bonsai, koi, snow-pines, fireflies, night-sky.
- **The engine** (§3; `Scene.swift`, `Config.swift`, `AmbientEnvironment.swift`): the Director plays in order with a cursor, a queue that does not move it, previous, go-to, restart; config keys `order`, `shuffle`, `speed`, `advance`, all layered and saved sparse; speed runs the scenes' own time (0.25x–32x) in slices of at most 1/15 s with a cap, while minutes on screen, the dissolve and the pointer's rest stay real; `ShowClock` runs the scenes' wall clock at the show's speed and `realNow` is the true time (the city's billboard reads it).
- **The app** (§4; `Sources/Ambient/`, rules in `Sources/AmbientKit/Host/`): one panel, three tabs — Scenes (thumbnails, groups, Play, Next, a handle drag handled inside the panel, a row menu drawn inside the panel, option-arrows, Reset order, the two choices), Settings (timing, speed, picture, weather), Clips. Keys: Esc ends; Space/→ next, ← previous, ↑↓ speed, 1 normal, R restart, Tab/G the panel, ⌘,/S settings. The show reopens on the scene she left. `bin/ambient` gained `prev`, `scene NAME`, `queue NAME`, `clip NAME`.
- **Clips**: `AmbientRender --render-movie` writes an H.264 .mp4 at an integer multiple of the picture (default up to x4); the app runs it as a helper process inside the bundle (`Contents/MacOS/AmbientRender`, signed with it) because the scenes share one process-wide clock.
- **A standing rule learned on the screen (§11, §12):** the panel floats above the show at the screen-saver level, so NOTHING in it may be a system drag, a system menu, a file panel or a tooltip — macOS draws those beneath the show. A source guard pins the first three.
- **Tests:** 738 green in release (about half a minute — the documented loop, which proves the bars); the debug run is a machinery check, green in under six minutes (`SoakLength`). Every scene has a click-storm pin; `ClickStormRegistryTests` runs all of them through 400 clicks and then requires one more click to answer.

**Her rulings, by id** (§1, §10): R-1035-1 the valley and bonsai stay as they are; -2 Fable subagents allowed for this work; -3 no more than eight new scenes; -4 open choices are the architect's; -5 everything at once for the limit's last hour; -6 the extras picked (clip, R, reopen — not the caption); -7 all four riders; -8 install each wave; -9 the Fable agents hand off to Opus successors.

**Evidence that matters:** the four looks, §11–§13 and §15; the ladder, §14 (round 1: one MAJOR — the billboard on the sped-up clock — fixed and seen on the screen; round 2: none); the soak, §16 and `notes/vx-1035/soak.md` (722 runs, no crash, no leak); each unit's own record under `notes/vx-1035/`.

**Open, each with an owner:**
- VX-1042 (Low) — Esc during a row lift does not put the row back: the key is not delivered while the button is held; next road an AppKit-handled handle.
- VX-1043 (Low) — tooltips never appear in the panel; move what matters into visible text.
- VX-1044 (Low) — the flock (starlings, murmuration), the sand garden and the shore are heavy at 16x and 32x.
- VX-531 (Low) — activation declined from a background shell: not reproduced in this run's twelve launches, its original condition (the Debug Variorum app in front) never recreated.
- Hers: the taste list and the small defaults in `notes/vx-1035-handoff.md`; Variorum's PR #8 (VX-997) still held at her word, now carrying the skill's updated Ambient lines (`702781004`).
- Not done by decision: the caption on changes, a year's length per seasonal scene (§4.3, not picked).

## §1 Her words (2026-11-22, verbatim) and where each lands

> hello fable! exciting work for you today. I want us to improve the ambient app that's at dev/ambient and that works with the coordinator significantly. the coordinator for today is nov22, you can message them for stage needs. i'm not sure what ticket # the improvements to ambient are, so look for that and use normal /architect-phase discipline. here's the deal: I really like the ambient status in general. make sure that everything is committed because I like this point enough that I really want to be able to return to it. there's a mix between different scenes that I want improved / reworked, and different app behavior that I want to change. on the app side - I want to be able to have the scenes progress in an order, because clicking space and getting a random one means it can take a long time to get the one i want. i also want to be able to re-order them so that i can see them flow in the order i set. being able to queue a stage up for being next would also be super helpful. i want a setting that also changes the speed at which the scene is progressed through - i love the seasons scenes, and their default time is actually good and should be kept, but i need to be able to speed it up to make screen recordings of it for social media easily and such. i also want you to proactively think about what would be helpful to change in the app - it feels like a kind of rough effort right now and isn't the easiest to use. now - onto the scenes. I like the current game of life, but i wish it would work a bit better. many of the scenes kind of bug if you click too many times - the water ripples, breaking the ice stops doing anything, the rocks in the zen garden i'm not sure if they're stopping the raking appropriately if you place a lot of them, etc. I also want a different attempt at showing the game of life that makes it a bit clearer. things i love: the little fox in the seasons world, the seasons world in general is beautiful and i love the natural variation between the seasons, the lightning, everything that it shows, that's nice. I also love the bonsai tree and how it also goes through the seasons, i love that you can trim it, the code looks great, those two are my favorite ones. I also really like the concept of the water drops one - i want to see that one refined a bit, perhaps, but I do love it. i also love the snow pines and firefly one, those are great. I think that lighthouse and waves both need a little more work to look good but i like the concept of both a lot. i don't like ants very much - honestly, just take that one out. I'm open to ideas on more of them - flowers blooming and a garden throughout the year might be cool (or a traditional japanese garden going through the seasons might make a nice seasonal addition). i do want the ones that are seasonal changes grouped, black and white grouped, just normal app improvement there. jellyfish - the jellyfish look good but there's a lot of non jellyfish and the screen looks kind of empty. i do want one jellyfish only screen that has more jellyfish, and then i want another screen that's a more vibrant and constantly moving underwater scene with a lot more diversity -  that one can have sharks, turtles, jellyfish and turtles eating them, coral, seahorse, octopus, little plants, a more rich underwater scene. you can use fable subagents as needed for this work. I also want you to make a "seasons 2.0" that is a similar concept of the tree in the meadow and the seasons but that is more detailed. leave the existing one as is because i like it so much, i like it so much i want multiple versions of it. i live in colorado, if that adds anything to it. the waves washing up on shore video - there could also be a california coast esque one. i also want you to explore doing more with pixel art and more with ascii - not sure which of the scenes would be best suited to that, so i'm open to ideas. don't make so many screens that the details on each one suffers, but maybe 2 pixel art scenes and 1 more ascii scene, open to what you want to build based on what i've said so far. and then the city scene - i like the city, but i want it to be a seasonal scene. you can also rework the city a bit if you'd like to make it look better with the seasons changing, but that one should be an all four seasons one too. the starlings / murmuration one - i really like how the birds are and the cursor is in this one, but the horizontal lines below the birds just look random and don't make that much sense. should be fixed. i also want to see that one in color and maybe over a natural scene that gently progresses through the day and night. finally i want to have one city scene made of rome - doesn't have to be a single particular landmark, but i studied abroad in rome and loved it, so something with that, the vibe of rome more. and finally, the koi pond in color i think could look nicer - it looks a bit empty at times and i feel like it could be a richer and cuter scene, you can interpret that, i like the concept but i feel like it looks a bit bland.

Point by point (the ledger row that owns each is in §8):

| Her point | Where it lands |
|---|---|
| "everything is committed … return to it" | DONE: tag `v1.0` pushed; main was clean and equal to the installed build; the ants worktree's unsaved work committed on `scene/ants` (`0cf2994`). |
| scenes in an order; re-order; queue one for next | E1 (engine), A1 (the Scenes browser) |
| a speed setting; the seasons' default pace kept | E1 (`speed`, default 1), A1 (the setting and the keys) |
| "proactively think about what would be helpful" | §4.3 — a list for her to pick from; nothing on it is built before her word |
| Life "work a bit better"; clicks that break scenes (ripples, the ice, the zen garden's rocks) | S1 (the click fixes: valley's ice, sand garden, koi-ripple), S2 (Life), and §5's click-storm bar for EVERY scene touched |
| a clearer second Game of Life | N7 `life-clear` |
| loves: valley (the fox, the lightning), bonsai | FROZEN but for S1's ice fix in the valley's pond; no other line of either changes |
| the water drops one "refined a bit" | S3 `rain` |
| snow pines, fireflies "great" | untouched |
| lighthouse and waves "need a little more work to look good" | S4 `lighthouse`, S5 `shore` |
| ants out | E1 (removed from main; it stays in `v1.0` and on `scene/ants`) |
| a garden through the year / a Japanese garden through the seasons | N3 `tea-garden` (pixel art) and N4 `wildflowers` (the ASCII scene) |
| seasonal scenes grouped, black and white grouped | E1 (`SceneGroup`, the default order), A1 (the browser's groups) |
| jellyfish-only with more jellyfish | S6 `jellyfish` |
| a vibrant, constantly moving reef | N1 `reef` (pixel art) |
| "seasons 2.0", more detailed; "i live in colorado" | N2 `high-country` |
| a California coast | N5 `big-sur` |
| more pixel art and ASCII; "maybe 2 pixel art scenes and 1 more ascii scene" | pixel art: `reef`, `rome` (and `tea-garden`); ASCII: `wildflowers` |
| the city through all four seasons | S7 `city` |
| starlings: the horizontal lines fixed; a colour one over a natural scene through day and night | S8 `murmuration` (the fix) and N6 `starlings` (colour) |
| a city scene of Rome | N8 `rome` |
| the colour koi richer and cuter | S9 `koi-color` |

Rulings read from her words (R-1035-n):
- R-1035-1 The valley and the bonsai stay as they are: "leave the existing one as is because i like it so much". The one exception is the ice she named as broken.
- R-1035-2 "you can use fable subagents as needed for this work." The standing width (one agent at a time, two if Opus) holds until she widens it (§9).
- R-1035-3 "don't make so many screens that the details on each one suffers" — eight new scenes, no more, each held to §5.
- R-1035-4 Open choices are the architect's: "open to ideas", "you can interpret that", "open to what you want to build based on what i've said so far". Each choice below is PROVISIONAL and hers to overrule.

## §2 Rails

`notes/plan.md` §2 and README's eight, unchanged, with one amendment to rail 5: only Esc ends the show (as ever); the other keys that now act are §4.2's. No key but Esc ends it; no on-screen hint about closing.

## §3 The engine, second edition (batch E1 lands exactly this; A1 and the scene agents write to it)

Additions to `notes/plan.md` §3.1. Nothing there is removed.

```swift
public enum SceneGroup: String, Sendable, CaseIterable, Codable {
    case seasons, water, places, blackAndWhite      // this order is the default order of groups
    public var title: String                        // "Seasons", "Water", "Places", "Black & white"
}

public protocol AmbientScene: AnyObject {
    // …as before, plus:
    static var group: SceneGroup { get }   // default: isColor ? .places : .blackAndWhite
    static var title: String { get }       // default: the name, hyphens to spaces, first letter capital ("koi-ripple" → "Koi ripple")
}
```

**Groups.** `seasons`: valley, bonsai, city, and the new `high-country`, `tea-garden`, `wildflowers`. `water`: koi-color, jellyfish, lighthouse, shore, `reef`, `big-sur`. `places`: fireflies, `starlings`, `rome`, `life-clear`. `blackAndWhite`: every 1-bit scene (the default). E1 adds the one-line override to `Valley`, `Bonsai`, `KoiColorPond`, `JellyfishScene`, `LighthouseCoast`, `ShoreScene` and to nothing else in a scene's folder (the city's is S7's, when it becomes seasonal); a new scene declares its own. A rework branch cut before E1 merged simply meets that one line at its merge.

**Config** gains three keys (all layered and saved sparse exactly like the others):
- `order: [String]` — the play order, by scene name. The repo's `ambient.json` carries the default order (grouped: seasons, water, places, black and white); her file carries hers only when it differs. `AmbientConfig.playOrder(in:)` resolves it: her names in her order (unknown names dropped, a repeat ignored), then every registered scene she did not name, each placed right after the nearest scene before it in the default order that is already placed (or at the front) — so a scene added later lands beside its neighbours, never at the far end. A scene no order names anywhere goes last, by registry order.
- `shuffle: Bool` (default `false`) — `false`: rotation, Space and `next` go IN ORDER. `true`: today's weighted-random pick. `weight` keeps meaning on/off (0 = off) and, under shuffle, the share.
- `speed: Double` (default 1; clamped 0.25…32) — how fast the scenes' own time runs.

**Director** (all pure, pinned in the Director tests; the dissolve and the pointer rules unchanged):
- `next()` — begin dissolving to: the head of the queue if there is one; else, in order, the next playable scene after the order's cursor (wrapping; a scene turned off is skipped); else, under shuffle, the weighted pick. With one playable scene it dissolves into a fresh copy, as today.
- `previous()` — in order: the playable scene before the cursor (wrapping). Under shuffle: the scene shown before this one (one step of history), else nothing.
- `go(to name:)` — dissolve to that scene now and move the order's cursor to it, so the order continues from there. Works for a scene that is turned off (she asked for it by name). Mid-dissolve it replaces the incoming scene (the dissolve goes on from where it is).
- `enqueue(_ name:)`, `dequeue(_ name:)`, `clearQueue()`, `queue: [String]` (read) — "play next". A queued scene plays at the next `next()` or rotation and does NOT move the order's cursor: after it, the order resumes where it was. Enqueueing a name twice is one entry; the queue is not saved.
- `upNext: String` — what `next()` would show now (for the browser).
- `restart()` — dissolve into a freshly seeded copy of the scene on screen.
- `speed` — read from the config. In `step(dt:)` the scenes advance by `dt × speed`, still in slices of at most 1/15 s (so a scene's simulation is the same simulation, only more of it per frame); the simulated advance of one step is capped at `speed × 2 / config.fps` seconds so a slow frame cannot snowball. The rotation clock, the dissolve and the pointer's four-second rest stay on REAL time: "minutes on screen" are minutes she waits.
- The order's cursor follows the scene on screen whenever it arrived by order, `go(to:)` or start-up; `rebuilt` (a new pixel size) carries the cursor, the queue and `shuffle` over.

**The scenes' clock.** `AmbientEnvironment.shared.now` is the scenes' wall clock. At speed 1 it is the real time, as today. While speed is not 1 the host runs it at that speed (an offset that grows by `(speed − 1) × dt`), so scenes that follow the time of day pass through their day faster too; back at 1 the offset eases to zero over about ten seconds, the short way round the day. A new `AmbientEnvironment.shared.realNow` is always the true time (the city's billboard shows it). The rule is a pure type in AmbientKit (`ShowClock`), pinned; the host only feeds it.

**AmbientRender** gains `--speed N` (the same rule, so a sped-up GIF is what the app would show), `--order` (print the resolved order) and `--thumb NAME out.png` (the browser's thumbnail of one scene). `AmbientKit.Thumbnail.render(type:size:seed:seconds:) -> [UInt32]` is the one place a thumbnail is made: the scene built at the given size, stepped, drawn once; pure, no window.

**Ants out.** `AntColony` leaves the registry; `Sources/AmbientKit/Scenes/Ants/` and `Tests/AmbientKitTests/AntsTests.swift` are deleted; `SceneSizeTests`, README and `bin/ambient list`'s expectations are brought in line. A config that still names `ants` is harmless (unknown names are skipped).

**What E1 must not change:** the `koi` frames (`KoiUnchangedTests`), the 1-bit dither, the dissolve, rails 2–4, the state and log files' formats (a new log word is fine), the sparse-save rule. Her existing `config.json` (`{ "fps": 30, "rotateMinutes": 0 }`) must load and behave: no rotation by itself, Space now goes in order.

## §4 The app (batch A1, after E1 merges)

### §4.1 The Scenes browser (VX-1008) and the settings, one panel

One floating panel, two tabs — **Scenes** and **Settings** — dismissed as the pane is today (its close button, Esc, ⌘W; Esc again ends the show). `Tab` or `G` opens it on Scenes; `⌘,` or `S` on Settings.

```
┌ Ambient ─────────────────────────────  [ Scenes | Settings ] ─┐
│ [All] [Seasons] [Water] [Places] [Black & white]      ⟲ Reset order │
│ ≡ ▶ [thumb]  Valley            Seasons    [ 10 ] min  (on)   Play  Next │
│ ≡   [thumb]  Bonsai            Seasons    [    ] min  (on)   Play  Next │
│ ≡   [thumb]  City              Seasons    …                              │
│ …                                                                       │
├─────────────────────────────────────────────────────────────────────────┤
│ Now: Valley   ·   Up next: Bonsai   ·   Queued: Rome ✕, Reef ✕          │
│ When a scene's minutes are up:  (•) go to the next   ( ) stay until Space │
│ Order:  (•) in this order   ( ) shuffled                                  │
└─────────────────────────────────────────────────────────────────────────┘
```

- Every registered scene is a row, in the play order: a drag handle, a small still picture of the scene (made off the main thread by `Thumbnail.render`, a placeholder until it arrives, kept for the session), its title, its group, its minutes, its on/off switch, **Play** (dissolve to it now; the panel stays open) and **Next** (queue it; pressed again, it leaves the queue). A double-click on the picture plays it and closes the panel. The row of the scene on screen is marked.
- Dragging a row re-orders the show (her order is saved, sparse). The group chips filter the list; dragging is offered only under **All** (a filtered list cannot say where a row lands among the hidden ones). **Reset order** returns to the default, grouped order.
- The footer states what is true now (now, up next, the queue with a ✕ on each) and holds the two choices VX-1008 asks for: whether the show moves on by itself, and in order or shuffled. "Stay until Space" is `rotateMinutes = 0`; "go to the next" restores the default minutes (or her last).
- Settings tab: what the pane has today (timing, picture, weather) plus **Speed** — ½×, 1×, 2×, 4×, 8×, 16×, 32× — with a "1×" default button and one line: "Speeds up the scenes' own time (a year in the seasons scenes, a day in the others). Minutes on screen stay real minutes."
- The pure rules (what a drag, a Play, a Next, a filter and the two choices do to the config and the Director) live in AmbientKit (`BrowserRules`), pinned; the SwiftUI file is only the face (P-9: the model splits from the view; nothing over ~300 lines).

### §4.2 Keys (KeyRule, pinned across every key code as today)

| Key | Does |
|---|---|
| Esc | ends the show (closes the panel first if it is open) — unchanged |
| Space, → | the next scene (the queue first, then the order) |
| ← | the previous scene |
| ↑ / ↓ | faster / slower, one step along ½× 1× 2× 4× 8× 16× 32× |
| 1 | back to 1× |
| Tab, G | the Scenes browser |
| ⌘, / S | Settings |
| every other key | swallowed, as today |

`bin/ambient` gains `prev`, `scene NAME` (go to it now) and `queue NAME`, carried to the running show by a small request file beside the state file (`~/.variorum/ambient.ask`, one line, removed when read; the show polls it with the stage claim, four times a second). `next` stays SIGUSR1. `status` gains `speed=` when it is not 1.

### §4.3 Offered, NOT built without her word (the "what would help" list)

1. **Save a clip to a movie file**: pick a scene, a length and a speed; Ambient renders it offscreen to `~/Movies/Ambient/<scene>-<date>.mp4` at the screen's shape, crisp pixels, 30 or 60 frames a second — no screen recording, no cursor, no dropped frames, and a whole year of the valley in about a minute of film.
2. **A small caption** for two seconds when the scene or the speed changes ("Valley", "8×"), bottom-left, dim; a switch turns it off.
3. **R** begins the scene on screen afresh (a new seed; a seasonal scene from the start of its spring) — for starting a recording at the top of the year.
4. **A year's length per seasonal scene** in the browser ("a year takes 20 min"), editable, separate from the overall speed.
5. **Remember where the show was**: the next launch opens on the scene she left, not the first in the order.

## §5 The scene bar, second edition

`notes/plan.md` §4 binds whole. Added, for every scene built or touched in this run:

- **A click storm leaves it working.** Pin, in the scene's own test file: 400 clicks at scattered points across 20 simulated seconds (and, where the scene has seasons or states, in each state that answers a click); then, after a settle, one more click still answers — the frames after it differ from the same run without it — and every list the scene keeps stays bounded (name the caps). Where a cap was the bug (the valley's ice stopped cracking after about ten clicks: `ValleyPond.crack` fills `cracks` to 240 and nothing empties it until the thaw), the fix is that old things make room — heal, fade, lift away — never that new clicks are dropped. Red on old where a scene had the bug.
- **Speed.** `update(dt:)` is called many times a frame at high speed (`dt ≤ 1/15` each). A scene must not count frames, must not read the system clock (only `AmbientEnvironment.shared.now`), and a seasonal scene's year must be a pure function of its accumulated `dt`. Bench `update` alone (`AmbientRender --bench` reports it after E1): at or under about 0.25 ms a call at 576×373, so 16× stays light.
- **Full, never empty.** Her words on jellyfish and the colour koi: "the screen looks kind of empty", "a bit bland". At any moment in a new or reworked scene something is moving in every third of the picture, there is a foreground, a middle and a far layer, and no long stretch where the frame is only background. Look at twelve frames a minute apart before calling it done.
- **Detail is the bar** (R-1035-3). A seasonal scene shows each season as its own world — its light, its weather, its plants, its animals, its incidents — with gradual turns between, not four palette swaps. Her loves in the valley are the reference: the fox, the lightning, "the natural variation between the seasons".
- **Pixel art means it.** A small deliberate palette, sprites drawn pixel by pixel in code with dark outlines and two or three shades, no noise-field mush, no smooth ramps; things read at a glance from across the room (the city is the house style). **ASCII means it**: the picture is made of characters from a pixel font drawn in code (`BonsaiFont` is the model; copy what you need into your own folder), on a character grid, in colour.
- A new scene declares `group` and, where its name is not its title, `title`.

## §6 The roster

Kept untouched: `koi` (byte-identical), `snow-pines`, `fireflies`, `night-sky`, `bonsai`, and `valley` but for S1's ice.

| Row | Scene | Kind | The work |
|---|---|---|---|
| S1 | `valley` (ice only), `sand-garden`, `koi-ripple` | fixes | The three click bugs she named. Valley: the pond's ice cracks at every click all winter (old cracks refreeze); nothing else in the valley changes, and its frames with no click are byte-identical to `v1.0` (pin it). Sand garden: with many pebbles set down, the rake still draws clean rings round each and straight lines between, never through one, and the oldest pebbles lift away gracefully; the leaf reads at a glance. Koi-ripple: a storm of clicks leaves rings, koi and pads behaving. |
| S2 | `life` | rework | "work a bit better": clicks always plant something that visibly lives (never swallowed by a hedge, a cap or a busy bed), the garden never stagnates or floods, the beds read as beds; click storm. Its look is kept. |
| S3 | `rain` | refine | The drops are the scene: clearer beads with highlights, cleaner runs and merges, a calmer, finer mist (the grain was dense across the whole frame), the lamp and treeline readable behind, heavier bursts that feel like weather; the wiped trail kept. |
| S4 | `lighthouse` | rework | It reads muddy: the tower, the headland and the beam must be unmistakable at a glance. A clear silhouette, a beam that visibly sweeps and lights spray and fog, swells with real crests breaking on the rocks, a readable moon path, the ship, the gulls. Also VX-1002's performance pass (it was the heaviest scene). |
| S5 | `shore` | rework | The waves are the scene: a real set rolling in, a breaking crest, foam running up the sand in lace and sliding back, the wet sheen drying; the stray dark blobs gone (shadows must read as gulls or go); sandpipers, shells, the tide. |
| S6 | `jellyfish` | rework | Jellyfish ONLY, and many more: three depth layers (small and dim far off, large and glowing near), several kinds, slow blooms drifting through, always a full frame. The comb jellies, the whale and other non-jellies leave. |
| S7 | `city` | rework | All four seasons over its own year (about 20 minutes, like the valley), on top of the real day and night: spring rain and blossom on the street trees, summer heat, open windows, long evenings and a thunderstorm, autumn leaves blowing down the street and early dusk, winter snow on roofs and ledges, lit windows, strings of lights, breath and scarves, ploughed streets. The billboard, the cat, the traffic and the click answers stay. Joins `seasons`. |
| S8 | `murmuration` | fix | The banded horizontal lines under the flock go: a quiet dusk sky with a simple readable horizon (a treeline or a low hill and the wires only where birds settle). The birds and the hawk at the pointer are untouched. |
| S9 | `koi-color` | rework | Richer and cuter: a living pond edge (stones, reeds, irises), many more lily pads and lotus in bloom, a frog that sits and hops between pads, a turtle basking, ducklings following a duck across, baby koi in a school, petals on the water, dragonflies, and round, charming koi faces; never an empty stretch of water. Also VX-1002's performance pass. |
| N1 | `reef` | new, pixel art | A bright coral reef in constant motion: schools of small fish that turn together, a reef shark cruising, sea turtles (one eats a jellyfish now and then), jellyfish, a seahorse on a sea fan, an octopus that changes colour and slips between rocks, an eel in its hole, clownfish in an anemone, a ray, crabs, swaying sea grass and corals of many shapes, light shafts from the surface. The pointer scatters the schools; a click drops a pinch of food they rush to. `water`. |
| N2 | `high-country` | new, seasons | Seasons 2.0, in Colorado: a mountain meadow under a range of high peaks — an aspen grove and one great old cottonwood by a creek, a split-rail fence, a far cabin. Spring: snowmelt swelling the creek, green-up climbing the slopes, pasque flowers, a bluebird. Summer: columbine and paintbrush, afternoon thunderheads building over the peaks into lightning and rain then a rainbow, hummingbirds, a marmot on a rock. Autumn: the aspens turning gold in patches and shedding in the wind, elk crossing and one bugling, first snow dusting the peaks down to a moving snow line. Winter: deep snow, a fox mousing (she loves the fox), tracks that fill in, blue shadows, alpenglow, clear cold stars. Day and night cross it. More detailed than the valley in every layer. `seasons`. |
| N3 | `tea-garden` | new, pixel art, seasons | A traditional Japanese garden through the year: a pond with koi under an arched red bridge, a stone lantern, a maple, a cherry, a pine, raked gravel, a bamboo water spout that fills and tips. Spring: cherry blossom and petals on the water. Summer: irises, deep green, fireflies, rain on the pond. Autumn: the maple in flame, leaves on the gravel and the water. Winter: snow on the lantern's cap and the pine's boughs, the pond rimmed with ice. `seasons`. |
| N4 | `wildflowers` | new, ASCII, seasons | A garden bed grown from characters through the year, a sibling of the bonsai: stems, leaves and blooms of glyphs in colour that sprout, climb, bud and open over the spring, stand in full flower through summer with bees and a butterfly made of characters, go to seed and bend in autumn, and lie under drifting `.` and `*` in winter with seedheads poking through. A click plants a seed where it lands; the pointer is a breeze through the stems. `seasons`. |
| N5 | `big-sur` | new | The California coast from a bluff: sea stacks and cliffs falling to a cove, long Pacific swells breaking white on the rocks, kelp beds with an otter floating on its back, pelicans gliding in a line, a wind-bent cypress, ice plant and poppies on the bluff, a fog bank that rolls in and burns off, a far whale spout, the whole day from morning marine layer to a long golden sunset. `water`. |
| N6 | `starlings` | new, colour | The murmuration in colour over a natural scene that passes gently through the whole day and night: reed beds and still water with far hills, the flock folding in the dusk sky and mirrored below, settling into the reeds for the night under stars, lifting at dawn. The same flock and the same hawk at the pointer as `murmuration` (share the simulation, do not fork it). `places`. |
| N7 | `life-clear` | new, colour | Conway's Life made plain: one open dark field, large crisp cells, colour by age (a birth flashes, a long-lived cell cools), a faint ember where a cell just died, a pace slow enough to follow, famous patterns set down with room to be seen (a glider gun, a pulsar, spaceships, a puffer), a fresh arrangement when it settles. The pointer shows the eight neighbours it is counting; a click places cells, a drag draws them. `places`. |
| N8 | `rome` | new, pixel art | Rome, by feel rather than landmark: a view over terracotta roofs and domes with umbrella pines on a hill, a small piazza below with a fountain, café tables and a cobbled street; a Vespa passes, people stroll, laundry on a line, shutters opening and closing, pigeons, a cat asleep on a warm wall, swifts wheeling in the evening, church bells sending the pigeons up, the light going from morning through a long golden hour to a blue dusk with lamps and lit windows. A click in the fountain tosses a coin. `places`. |

Names are final for config and code; titles (what the browser shows) are the scene's to declare ("Seasons in the high country", "Tea garden", "Big Sur", "Rome").

## §7 Agent rules (every agent; restated in every brief)

`notes/plan.md` §5 binds, with these changes:
- Worktree `~/dev/ambient-wt/v2/<unit>`, branch `vx-1035/<unit>`, made by the orchestrator from `origin/main` before the spawn. Never touch `~/dev/ambient` (main), another agent's worktree, or `~/dev/variorum`.
- File ownership (`notes/plan.md` §3.2): a scene agent touches ONLY its scene's folder under `Sources/AmbientKit/Scenes/`, its ONE test file, and its ONE registry line. The engine agent owns `Sources/AmbientKit/*.swift`, `Sources/AmbientRender/`, `ambient.json`, the Director tests. The app agent owns `Sources/Ambient/`, `Sources/AmbientKit/Host/`, `bin/`, `README.md`. If you need something outside your files, write it in your own folder and say so in the report.
- Headless only: `swift build`, `swift test`, `AmbientRender`. Never launch the window app, never `bin/ambient on|install`, no network.
- Commits by explicit path, message `VX-1035: <what>`, no trailers of any kind; `git push -u origin <branch>` after EVERY commit; a first rough-but-working commit EARLY.
- LOOK AT YOUR WORK: render frames and open them, many times; a scene nobody looked at is not done. For a seasonal scene, look at each season and each turn between; for a rework, put the old and the new side by side.
- A bug-class fix lands with a pin that is red on the old code (run it against the old code and say so).
- Finish with `swift build -c release` clean of warnings and `swift test -c release` green, pushed, and a report of at most 15 lines: branch and tip, what it looks like now, the pointer and click answers, bench ms/frame (and ms/update once E1 is in), the burn-in number, the click-storm pin's name, anything you could not do or doubt.
- One Sonnet lookup subagent at a time at most, for external facts only; no other subagents.

## §8 Ledger (LIVE STATUS — the orchestrator keeps this)

| Row | Item | Owner | Status |
|---|---|---|---|
| K1 | The return point | orchestrator | DONE — tag `v1.0` on `12220a5`, pushed; `scene/ants` holds the saved WIP `0cf2994` |
| E1 | The engine, second edition (§3) | Opus, `vx-1035/engine` | **MERGED to main `c447dab`** (tip `9ba105c`). Orchestrator's check: the diff is the engine's files, six one-line `group` overrides, the ants' removal, README's two sections and `ambient.json`'s order — nothing in `Sources/Ambient/`, `bin/` or the frozen Koi files; the Director's moves and `step` read line by line; a clean release build; 412 tests green in release on main. Rulings on its PROVISIONALs in §10. Noted for V2: at 16x `koi` draws at 1.6–2.4 ms a frame because its caustic field is recomputed once per SIMULATED second (`PondLife.swift:53`; koi is frozen) — every scene gets a frame-time soak at 16x |
| A1 | The app: the Scenes and Settings panel, the keys (incl. R), reopening where she left off, the command road, VX-1001, the host's clock call (§4.1, §4.2, R-1035-6) | Opus, `vx-1035/app`, worktree `~/dev/ambient-wt/v2/app` | **MERGED to main `476d371`** (tip `e6483af`; only `Sources/Ambient/`, `Sources/AmbientKit/Host/`, `bin/ambient`, README and their tests; no event tap, no posted event, no assertion, no new network use in the added lines; `KeyRule.show` read). 490 tests green on main. NEVER LAUNCHED: the panel is unseen — V1's walk script is the implementer's list in §10. VX-1001 fixed with a red-on-old pin (`aProcessRefusingToStartIsNotTheShow`) |
| X2a | The panel's fixes from the live look (§11): re-ordering that works on the real screen (V1-1), "stay until Space" holding every scene (A1-1), the refusal alert that neither takes the keyboard nor leaves (V1-3) | Opus, `vx-1035/reorder` | **MERGED to main `2c7e815`** (tip `bf6644e`; the panel's files, `Host/` rules, README, its record `notes/vx-1035/reorder-handoff.md`, plus the two engine lines it was given: the `advance` key in `Config.swift` and one condition in `Director.step`). 696 tests green on main. The list is a plain scroll view with a handle gesture, a row menu drawn INSIDE the panel (a system menu opens at window level 101, under the show — the drag's failure again) and option-arrow keys; a source guard pins that nothing in the app starts a system drag or opens a system menu. SEEN WORKING at the second live look (§12) and installed as build 485 |
| X2b | Saving a clip (R-1035-6): `AmbientRender --render-movie`, a Clips tab in the panel, `bin/ambient clip`; the render runs in a helper process inside the bundle; the default size is the largest multiple up to x4 | Opus, `vx-1035/clip-ui` | **MERGED to main `6100d04`** (tip `330239d`; the panel and host files, `Host/` rules, `Sources/AmbientRender/`, `bin/ambient`, README, its record `notes/vx-1035/clip-ui-handoff.md`). 723 tests green on main. Orchestrator's own check of the tool: 20 s of the high country at 16x, x4 — 2304×1492, 30 fps, 20.0 s, 41 MB, written in 5 s; a decoded frame looked at (alpenglow on the peaks over deep snow, crisp). The repo bundle carries the helper and verifies. SEEN WORKING at the third live look (§13) and installed as build 493, the helper signed inside the bundle |
| S1 | The click fixes: valley's ice, sand garden, koi-ripple | Opus, `vx-1035/clicks` | **MERGED to main `5feb0bf`** (tip `0ae058a`; the three scene folders and their test files, the valley's change in `ValleyPond.swift` alone). On the old code 7 of 400 clicks cracked the ice and 13 of 400 stones splashed; now old cracks refreeze to a pale seam and every click answers. Orchestrator's own check of R-1035-1: the valley rendered from main before and after the merge with no pointer, seed 7 at four points of its year, eight frames — byte-identical. Sand garden: clicks wait rather than drop, rings merge round neighbours, no line through a stone (pinned); one frame looked at under the scripted pointer's constant clicking still shows several ring sets round places a pebble was lifted from until the rake's next pass, and the leaf now reads (bigger, greyer) — hers to judge live. Koi-ripple: rings fade instead of vanishing, koi no longer freeze under a storm |
| S2 | `life` works better | Opus, `vx-1035/life` | **MERGED to main** (tip `8205764`; its folder and test file). Seven ways a click was swallowed or died, each fixed with a red-on-old pin (`LifeClickTests`); 96 clicks checked against a twin garden, none lost (7 of 55 bed clicks were, before); the oldest cells hold as a 2×2 seed on the Pro's size. One frame looked at: the garden's look is kept. Caveat: while clicks keep coming under about six seconds apart, the season does not turn |
| S6 | `jellyfish` only, many more | Opus, `vx-1035/jellyfish` | **MERGED to main** (tip `2f2de80`). About 45 jellies in three depth layers, six kinds, blooms every 6–12 minutes; comb jellies, fish and the whale gone. One frame looked at: full in every third. For her taste: a faint sand floor with one or two upside-down jellies, which at a glance read as pink anemones; a lion's mane entering from above shows as a red tangle before its bell |
| S8 | `murmuration`'s lower sky | Opus, `vx-1035/murmuration` | **MERGED to main `9fb46ab`** (tip `abbcdea`). The banded sky replaced by a stippled glow that thins upward, three clean sagging wires, a skyline silhouette, a crescent moon; the flock and hawk unchanged (a ten-minute position hash from the old code, pinned; the frame looked at shows the flock where the old frame had it). Bench about 0.15 ms over its old cost |
| S4, S5, S7, S9 | `lighthouse`, `shore`, `city`, `koi-color` — the four reworks the Fable agents began | Opus successors | **ALL MERGED to main.** Lighthouse (tip `013f2e4`): a banded tower on a rocky headland with a cottage, a long beam, a crescent moon, crested swells and spray — unmistakable (one frame); bench 0.91 → 0.55 ms. Shore (tip `4708d48`): a foam line running up in lace over wet sand, weed beds, swell lines (one frame at dusk light); bench 1.33 → 0.85 on the same minute. City (tip `73d6236`): its own year — a summer shower with green trees and umbrellas, a winter with snow on roofs and pavement, bare trees, a lit fir (two frames); a crash in the old fog drawing found and pinned. Koi-color (tip `850206c`): a stone bank, a red maple, a jetty, lotus pads, baby koi, a frog, a turtle, a duck with ducklings (one frame, noon); bench 0.87 → 0.79, 386 of 400 storm clicks took living rings off the water on the old code |
| N6, N1 | `starlings`, `reef` | Opus successors | **BOTH MERGED to main** (starlings tip `2a0f7fb`, reef tip `fd1c8fa`; each its folder, test file, registry line and handoff record). Orchestrator's look — starlings: a reed wetland with channels of still water mirroring the flock and the clouds, ducks and a swan, a far tower, and a night with the Milky Way and a moon path (three frames: afternoon, day, night; the dusk bands themselves not caught in a frame); reef: coral mounds on both sides, five schools, a far shark, jellies, a clam, kelp, light shafts (one frame). Starlings at 16x costs 6.4 ms a frame (the flock's own update, twenty times a frame) — for the 16x soak in V2. At the merge the orchestrator added both to `ambient.json`'s order and to the order pins (`DirectorOrderTests`: the group table, `committedOrder`; the count pin now follows the table) — for the ladder to read. 515 tests green |
| N2–N5, N7, N8 | `high-country`, `tea-garden`, `wildflowers`, `big-sur`, `life-clear`, `rome` | Opus successors | **ALL MERGED to main** — twenty-four scenes, 676 tests green in release at `2961141`. High country (tip `f7aee1b`; four frames across its year): sharp peaks with snow, an aspen stand, the great cottonwood, a creek and a pond that mirrors the range, a fence and a far cabin; a green spring day, a summer night under the Milky Way, first snow with elk, a winter night — the flagship holds. Tea garden (tip `1463869`; two frames): a red bridge over a koi pond, a stone lantern, a roped pine, a pagoda, raked gravel, a tea house; bare late autumn and a rainy green summer. Wildflowers (tip `893b619`; three frames): glyph flowers over code-made soil with Colorado peaks behind — charming at dusk, but two of three frames fell at night and were very dim (its day is 150 s, half of it night): for her taste, `dayLength` is the knob. Big Sur (tip `d3ff230`; two frames): a cliff and cove with a breaking wave, a stack and an arch, a cypress, a fog bank; a moonlit night. Life, plainly (tip `a1a1146`; one frame): large cells coloured by age on a dark field, ember trails. Rome (tip `d14663f`; two frames): ochre palazzi, a church with a clock, a fountain, a café, the dome and umbrella pines at golden hour; lamps at night. Burn-in margins are thin on rome (55–57%), big-sur (57%), high-country's spring and summer (57%) and tea-garden's summer (56%) against the 60% bar — for V2's soak. The default order is regrouped in `ambient.json` (seasons: valley, high-country, bonsai, tea-garden, wildflowers, city; water; places; black and white) and the order pins follow it |
| X1 | The clip writer (R-1035-6): `Sources/AmbientKit/Clip/` — frames to an .mp4, crisp pixels, pure planning rules pinned; new files only | Opus, `vx-1035/clip` | **MERGED to main `a827cca`** (tip `2a191fe`; six new files, nothing else). H.264, tagged BT.709, 8–80 Mbit/s by size; by default the movie is the scene's own shape at an integer multiple (the Pro's 576×373 gives 1152×746 under the 1080 target; "source × 3" or the 2160 target give bigger). For X2: a background render must NOT drive `AmbientEnvironment.shared` while the show is up (one clock for the process) |
| S3 | `rain` refined | Opus, `vx-1035/rain` | **MERGED to main `cd9970a`** (tip `b485162`; only its folder and test file). Orchestrator's look, one frame with the scripted pointer: the middle of the pane is calmer and the treeline now stands as a dark band against a glow, beads have rims; the top of the pane is still fairly stippled — hers to judge live. Bench 0.87 ms/frame where the old measured 1.52 on the same loaded machine; burn-in 41%. Its storm pin could not be run against the old code (new members); recorded |
| T1 | The closing test batch: VX-1003 and the registry-wide click-storm pin | Opus, `vx-1035/tests` | **MERGED to main `1e71ddb`** (tip `18adb73`; tests, README's Tests paragraph and its record only — nothing under `Sources/`). 738 tests green in release (735 + 3), 25.8 s on main. The pin (`ClickStormRegistryTests`, 1.1 s): all 23 scenes that take a click still answer one after 400 in 20 s, `koi` alone takes none (the set pinned), no scene floods (worst stormed step 12.5x its warm-up); `ClickStormMethodTests` shows the pin catches a list that fills and never empties. Its limit, said plainly: one state per scene — the valley's ice is still covered only by its own pin. VX-1003: the debug run 28 min 14 s → 5 min 39 s through one helper (`SoakLength`: release as written, debug a twentieth and the first of each list, length-dependent bars printed not asserted) and now GREEN — main's debug run had two failures nobody had seen (a flock hash taken from a release build; a clip-helper test starved under a saturated debug run). The two-minute target was NOT met: what remains is unoptimised scene code; the lever left is building `AmbientKit` optimised in debug (`Package.swift`), hers to choose. Noticed, left: the app reads the clip helper's progress at utility QoS (`ClipHelperRun.swift`), so on a saturated machine the progress bar can lag |
| V1 | The live look on the Pro's screen | orchestrator | **RUN 2026-11-22 16:37–16:42** under claim `vx-1035` from `nov22`, on the repo bundle (build 372, main `e423e55`) with a scratch config; results in §11. One FAIL (the row drag, V1-1) and two findings; everything else held. NOT run: VX-531's repro (nothing Variorum was allowed in the window), the click storm by her hand |
| V2 | The cold review ladder: the engine and app diff read whole (`REVIEW_PROMPT.md` as in the first effort); the scenes soaked (two simulated hours each, the scripted pointer, the click storm) | fresh reviewer | owed |
| V3 | Variorum side (rides VX-997's held branch `vx-997-ambient-app`): the coordinator skill's Ambient lines | orchestrator | DONE — Variorum commit `702781004` on the held branch (PR #8 still unmerged, at her word): twenty-four scenes in a set order, the new keys, the icon's alert that leaves by itself, and VX-1008's rider ("a change to Ambient shows on this road only after `bin/ambient install` has run"); P-997-4 no longer marked provisional (her word of 2026-11-19: "i guess that's fine, if it's in the coordinator skill") |
| V4 | Install each verified wave over `/Applications/Ambient.app` (R-1035-8) | orchestrator | build 372 at 16:42 (the app and the first scenes), build 476 at 17:25 (all twenty-four scenes; main `24da77f`), build 485 at 18:32 (the re-order fix; main `d89f8a5`), build 493 at 19:21 (saving a clip; main `ea28ab6`), build 525 at 21:27 (the ladder's fixes; main `3ac909e`). Owed once more only if the soak's findings are fixed |

## §9 Cast and sizing

- This run is far outside the sizing guidance (at most two phase-sized units a phase): about twenty acceptance units — two app units, nine scene reworks, eight new scenes. Said to her at kickoff. It runs as waves that each merge and can each be installed and watched: **A** the app (E1, A1) and the click fixes (S1); **B** the reworks (S2–S9); **C** the new scenes (N1–N8). Scene units are independent (their own folders), so the width is hers to set.
- Cast: the orchestrator never implements. Opus implements the engine, the app and the fixes; the art-led scenes may be Fable at her word (R-1035-2). One unit per agent, a fresh agent each.

## §10 Sittings and rulings

### The kickoff sitting, 2026-11-22 (her answers, verbatim)

- **R-1035-5 Cast and width.** Asked how wide to run it and who builds the art: "honestly - you can do all of this simultaneously. my weekly limit runs out in 1 hour and i'm trying to use it up anyway". So for THIS hour every unit runs at once, Fable on the art-led scenes (R-1035-2). Her word is for the hour: when the limit has turned over, the standing rule is back (Opus, two at a time, a fresh agent adopting each branch per `notes/plan.md` §5a) until she says otherwise. Every agent is told the session can end without warning: push early, push after every piece, keep a STATUS block at the top of the scene's main file.
- **R-1035-6 The extras (§4.3).** Picked: "Save a clip to a movie file, R restarts the scene, Reopen where I left off". Not picked: the caption on changes, a year's length per seasonal scene. The clip writer is unit X1 (new files only, wired into the app by A1); R and reopening are A1's.
- **R-1035-7 Riders.** All four: "VX-1002 performance pass, VX-1003 slow debug tests, VX-1001 status bug, VX-531 activation declined". VX-1002 folds into S4 and S9; VX-1001 into A1; VX-1003 is unit T1 after the scenes merge (it edits every scene's test file); VX-531 is a live repro at V1. VX-1004 closes as obsolete with the ants (its work is on `scene/ants`).
- **R-1035-8 Installing.** "Install each wave (Recommended)": each verified wave is installed over `/Applications/Ambient.app`; `v1.0` is the road back.

### E1's PROVISIONALs, ruled by the architect (2026-11-22)

- **The cursor also follows a shuffle pick and `previous()` under shuffle**, so turning shuffle off goes on from the scene on screen. KEPT: it is the reading that never surprises her.
- **Mid-dissolve:** `next`, `previous` and `restart` are ignored (as Space always was); `go(to:)` replaces the incoming scene and takes its scene out of the queue; a queued scene it interrupts returns to the head of the queue; a rebuild mid-dissolve starts on a scene she pressed Play on. KEPT. To judge at the live look: whether stepping quickly through scenes with → feels held back by the three-second dissolve (if so: a second press finishes the dissolve at once).
- **A config change reacts only to scenes it turns from on to off**, so an off scene she asked for by name is not kicked off by an unrelated edit. KEPT.
- **At 1x:** a slow frame's catch-up is capped at 2/fps where it was 0.5 s (the plan's own rule); a plain launch opens on the first scene of the order (A1 then makes it the scene she left). KEPT.
- **Her order replaces the default's whole**; the default file's order is kept as `defaultOrder` and places the scenes hers does not name. KEPT (it is §3's rule).

### 2026-11-22, later — the Fable agents hand off to Opus successors (her word, verbatim)

- **R-1035-9.** "ok i want you to tell all the fable subagents to commit where they are, write a plan for an opus successor to follow on work, and wrap up / close and then you can launch a wave of an equal number of opus successors to pick up their work. do this now - the limit is about to run out."
- Done at once: each of the twelve Fable agents (lighthouse, shore, city, koi-color, reef, high-country, tea-garden, wildflowers, big-sur, starlings, life-clear, rome) was told to stop, make the tree compile if it can, write `notes/vx-1035/<unit>-handoff.md` on its branch — the brief it was given VERBATIM at the top, the design as it stands, what is built and looked at, what is half-built, what is not started, known problems, the next steps in order, the render commands — update its STATUS block, commit, push, report in five lines and end.
- Twelve Opus successors launched in the same breath (the orchestrator is on the same limit), one per unit, same worktree and branch. Each reads the plan first, touching nothing; adopts only once the handoff file is there and the tree is clean and pushed; and if the predecessor was cut off before writing one, saves what is there as a WIP commit and adopts cold per `notes/plan.md` §5a. From here the cast is Opus only; no further Fable subagents in this run without her fresh word.
- The seven Opus agents already running (clicks, life, rain, jellyfish, murmuration, clip, app) go on as they are.
- A session that finds this run mid-flight: `git fetch`, then for each `vx-1035/<unit>` branch read its handoff file and its tip; a branch with no agent reporting is adopted by a fresh Opus agent, two at a time, per §5a.

### The twelve handoffs as they landed (all pushed, every tree clean; each branch carries `notes/vx-1035/<unit>-handoff.md` with the brief verbatim at its top)

| Unit | Tip | Builds at the tip | Tests | What the successor meets first |
|---|---|---|---|---|
| lighthouse | `30d19ab` | not confirmed (constants changed after the last build) | 17 of 19 at the last run; burn-in red at 75%, the lamp pin at 46% — fixes committed, unverified | build, then those two pins |
| shore | `95355c8` | yes | 22 of 23 one commit earlier; a one-line fix unrun | run its tests, then the noon wave sequence |
| city | `3939854` | yes | not run since the rework; `theStreetTreesGoThroughTheirYear` red | the suite once, then the contact sheet: road snow reads as noisy streaks, the sky stays blue under snow |
| koi-color | `8dea14e` | yes | the rewritten test file never compiled | compile the tests; LOOK at every animal (none was ever seen in a frame); bench is over the bar |
| reef | `a0a82d1` | yes | no test file yet | the day render: 1,242 lines of animals were never seen, and the one render with them trapped on a NaN (guarded by reading, not re-run) |
| high-country | `664932e` | at `cff5697`; three later one-line edits unbuilt | never finished a run | the tests, then its 31-frame gallery: only four frames were ever looked at; bench over the bar at three of four points in the year |
| tea-garden | `c04667d` | not confirmed (one late edit) | 13 pins written, never compiled | build, tests; summer, dusk, night and every creature are unseen or unbuilt |
| wildflowers | `4622ec0` | yes | never compiled | the tests, then its `wildflowers-next.patch` (winter clicks strip the dry stalks) |
| big-sur | `a49fcd6` | at `d7a1ce3`; later small edits unbuilt | 13 of 14; burn-in red at 96% (the waterfall suspected) | build, then the burn-in line it now prints |
| starlings | `057f1f7` | at `3972e0e`; later edits uncompiled | never compiled | build, tests; the flock is `murmuration`'s own simulation embedded, nothing there edited |
| life-clear | `2dcc47a` | unknown (a `retire` rewrite uncompiled) | 30 of 31 earlier; the fleet act goes to chaos | make `retire` compile or restore it from `4a403f9` |
| rome | `cef60f9` | at `c3fe957`; the test file and later edits uncompiled | never produced a result | build, tests, then its frame writer: dawn, sunset, dusk, night and rain were never seen |

Twelve Opus successors are on these branches. Lesson for the briefs to come: agents shared one scratch folder and overwrote each other's logs — every agent writes its logs and frames in a folder of its own under its worktree's `.build/`.

### A1's PROVISIONALs, ruled by the architect (2026-11-22)

- **⌘, inside the panel turns it to Settings.** KEPT.
- **"Stay until Space" writes `rotateMinutes = 0`, so a scene with its own minutes still moves on.** NOT what VX-1008 asks ("choose whether the show moves on by itself or stays on the one picked"): FINDING A1-1, to X2 — "stay" holds every scene, its own minutes or not, and choosing "go to the next" brings each scene's minutes back as they were.
- **Thumbnails at utility QoS, off the main thread.** KEPT; the scene bar already forbids shared mutable state. The 16x soak (V2) runs with the panel's thumbnails rendering.
- **The remembered scene is the one on screen even mid-dissolve.** KEPT (minor); judged at the live look.
- **Log words changed** (`PANEL opened, scenes`; NEXT lines say `key, … to=X`). KEPT; the coordinator's trial note reads only the ON and OFF lines.
- **VX-1001's open edges** (an `on` while a refusal alert is still up reaches the alert's process; `install` no longer refuses while an alert is up). RECORDED; a ticket at closeout if the live look shows either.

**V1's walk script (the implementer's list, verbatim in substance):** Tab from the picture reaches the app; arrows, held ↑, `1` and R act and log; ⌘, in the panel turns to Settings · thumbnails arrive one at a time, crisp, and the show does not stutter while they render · a drag under All writes `order` to her config, Reset clears it, no handle under a chip · minutes fields, switches, Play and Next work inside the list; a double-click on a thumbnail plays and closes without starting a drag · "Queued 1", the footer's ✕, the footer live as the show moves on · the two choices write `rotateMinutes 0` and back, and `shuffle` · the speed row follows the keys with the panel open; the city's day runs fast at 8x and eases back at 1x · Esc closes the panel, Esc again ends the show, the next launch opens on the scene left · with a show up: `bin/ambient prev`, `scene city`, `queue rain`, an unknown name (logged, dropped) · under a walk's claim, the icon: `status` says OFF, `ambient.refusing` gone after OK · the panel (700×680) fits the Air's screen.

## §11 The live look (V1) — 2026-11-22 16:37–16:42, the Pro's built-in screen, claim `vx-1035` granted by `nov22`

The repo bundle (build 372) raised through `open` with `--command --allow-claimant vx-1035` and a scratch `--user-config`; keys posted as raw HID events by a throwaway instrument that refuses unless Ambient is frontmost; clicks by `cliclick`; window-scoped captures kept in the session's scratch folder. Her real config was never touched.

**Held:**
- Keys: → next (in order), ← previous, ↑ twice and held (2x … 32x), `1` back to 1x, `R` restart, each with its log line; Tab opens the panel on Scenes.
- The panel: thumbnails arrive within a couple of seconds; the row on screen is marked; **Next** queues ("Queued 1", the footer's ✕) and **Play** goes there with the panel staying open; a group chip filters and hides the handles; "stay until Space" and "shuffled" write `rotateMinutes 0` and `shuffle` sparse and clear again; the Settings tab's speed row writes `speed 8` and `status` says `speed=8x`, the 1x button clears it; a double-click on a thumbnail plays and closes the panel.
- The queue: Space played the queued scene, and Space again went on from where the order had been (city → rain → rome).
- Reopening: ended on jellyfish, the next launch said `opened=last`.
- The command road with the show up: `prev`, `scene city`, `queue rain`, and `scene nonsense` logged and dropped.
- Esc ends the show; focus back to Ghostty.
- VX-1001: with the icon door's alert up under the claim, `status` said OFF and `ambient.refusing` named the alert's process.

**Findings:**
- **V1-1, BLOCKER for her ask ("i also want to be able to re-order them").** Dragging a row does not re-order. A drag from a row's title starts a system drag: the window server shows it in an Ambient window at layer 500, beneath the show (1000) and the panel (1001), so nothing is seen moving, the list opens no gap, and the drop changes nothing (`config.json` stayed `{}`, no ORDER line). A drag from the ≡ handle does nothing at all. Ruling: re-ordering must not use the system drag — an in-panel gesture on the handle with the row following the pointer and the list opening a gap, the drop index a pure pinned rule, plus Move up / Move down / To top / To bottom on each row as the sure road; pinned in the rules and proven by a scripted drag at the next look. → X2a.
- **V1-2, seen once, not reproduced in two more tries.** During the first scripted title drag the show ended: `OFF lost focus to Ghostty (up 99.4 s)`. X2a traces what a system drag from the panel does to the app's active state; with the system drag gone the trigger goes too, and the next look tries to reproduce it.
- **V1-3.** The icon door's "The stage is in use" alert does not come to the front (Ghostty stayed frontmost) and stays until someone clicks OK: a walk or a capture can sit under it. She dismissed it herself at 16:41:44 ("i clicked \"ok\" on the stage is in use ambient popup that appeared just because I saw it"). → X2a: the alert takes the keyboard so Return dismisses it, and leaves by itself after a short while.
- **A1-1** (§10): "stay until Space" must hold every scene. → X2a.
- The version label still reads 1.0 on build 372. Hers to name.
- The orchestrator's own slip: a shell glob broke the first launch line, so five minutes of the window passed before the show came up; nothing reached the screen meanwhile.

**Installed (R-1035-8):** `/Applications/Ambient.app` build 372 from main `e423e55` — the app batch, the click fixes, rain, jellyfish, murmuration, life, reef, starlings, rome — Developer ID signed, `codesign --verify --deep --strict` OK. The later merges (shore, big-sur, city, wildflowers, life-clear, high-country, lighthouse, koi-color, tea-garden) went in at 17:25, at `nov22`'s word and without a claim (an install uses nothing on the stage): **build 476 from main `24da77f`, all twenty-four scenes**, signed, verified, nothing launched.

## §12 The second live look — 2026-11-22 18:29–18:32, claim `vx-1035` from `nov22`; the repo bundle (build 484, main `2c7e815` and a notes commit), a scratch config

**Held (X2a's walk script, the steps run):**
- **A** — a drag on the second row's handle, 90 pt down: the row lifted with an outline and followed the pointer, the rows below slid up to open a gap (captured mid-lift), the drop landed it two places down, `ORDER   hers (panel)`, `order` written to the config; no Ambient window at layer 500 during it. V1-1 is FIXED on the real screen.
- **F** — three scripted drags from a row's title: no system drag (no layer-500 window), Ambient frontmost throughout, the show up, no ORDER. V1-2 not reproduced; its trigger is gone.
- **G** — the "…" card opens inside the panel with its four items; Move to top moved the row and logged ORDER.
- **I** — a row selected by its title, option-down three times moved it three places, option-up one back, an ORDER line each.
- **H** — a right-click opened the card; Esc closed the card and left the panel open.
- **K** — Reset order: the config's `order` gone, `ORDER   the default (panel)`.
- **N (in part)** — "stay until Space" wrote `"advance": false` and logged `ROTATE  stays until Space (panel)`; "go to the next" cleared it. The wait with a six-second scene was not run in the window; its behaviour is pinned (`StayUntilSpaceTests`).
- **O** — the icon door under the claim, three times: each alert came to the front (Ambient frontmost, its window named "The stage is in use", ending "This closes by itself in a moment."), `status` said OFF and `ambient.refusing` named it; Return dismissed the first, Esc the second (`ALERT   dismissed`), the third left by itself after twenty seconds (`ALERT   closed by itself`); the mark file gone and focus back with Ghostty each time. V1-3 is FIXED.
- **P** — `bin/ambient on` under the claim without the self-test flag: one refusal line, no alert, Ghostty still frontmost.
- Esc closed the panel, Esc again ended the show, focus back to Ghostty.

**Failed:**
- **D — Esc during a lift does not put the row back.** With the handle held and the row lifted, a raw Esc left the panel open (right) but the release still dropped the row where it was and saved the order. MINOR; ticket **VX-1042** (Low, Bug). Not built into X2b (it must not change the Scenes tab); for the ladder's fix round.

**Not run in this window:** B (a drag upward), C (scrolling under a lift), E (a release outside the panel), J (no handles under a chip — seen at the first look), L and M (the rows' own controls and field text), N's timed wait. Hers to find by use, or the next look's.

**Installed:** build 485 from main `d89f8a5`, signed, verified, nothing launched.

### X2a's PROVISIONALs, ruled by the architect

- **The row menu drawn inside the panel** (a system menu opens at level 101, under the show). KEPT, and now a standing rule for this app: nothing in the panel may be a system menu, a system drag, or a system file panel — the source guard pins it.
- **"Go to the next" after a long stay moves a scene on at once if its minutes are already up.** KEPT (minutes count from when the scene arrived, as for any change of minutes).
- **"stay until Space" shown whenever nothing would move on by itself** (so her `rotateMinutes 0` file shows it). KEPT.
- **The edge-scroll zone and speed** are first guesses. Step C was not run; hers to feel.
- **Right-click's row mapping** and **Return reaching the alert**: both seen working (H, O).

## §13 The third live look — 2026-11-22 19:19–19:21, claim `vx-1035` from `nov22`; the repo bundle (build 492), a scratch config

**Held (X2b's walk script, the steps run):**
- **A** — the panel reads Scenes | Settings | Clips; the Clips tab draws: the scene buttons in play order with "On screen: Valley", length, speed, size with its pixels, frames a second, the summary line ("2 min of film showing 32 minutes of Valley"), Save clip.
- **C** — Save (valley, 2 min, 16x, Small): a progress bar with "Valley: 10%" and Cancel, the tab reading "Clips 10%"; `CLIP    started …` with the helper's pid; the helper ran from the bundle's `Contents/MacOS/AmbientRender` as the show's child at about half a core; two captures of the show a second apart differed (it kept moving); `CLIP    saved ~/Movies/Ambient/valley-….mp4` nine seconds later, 120 MB, no partial file left; the saved line and Reveal shown.
- **E** — Cancel two seconds into a 4K clip: `CLIP    cancelled`, the helper gone, no file and no partial.
- **D** — a 4K two-minute clip started, the panel closed with Esc: the show stayed up, and the clip finished by itself 46 seconds later (477 MB), its partial files gone.
- **F** — a clip started, Esc, Esc: `CLIP    cancelled (the show ended)` just before `OFF     esc`, the helper gone, no partial.

**Not run:** B's size and length readouts beyond what the captures show, G (Reveal — it brings Finder forward; left for her), H (the command road's `clip`, pinned in `CommandRoadClipTests`), J (the tab with no helper).

**Cleanup:** the walk's two clips deleted by name and the folder `~/Movies/Ambient`, which the walk had created, removed once empty.

**Installed:** build 493 from main `ea28ab6`; `Ambient` and the helper `AmbientRender` both signed with her Developer ID, `codesign --verify --deep --strict` OK, no prompt. The installed helper then wrote a valid movie headless into scratch (1152×746, 3.0 s).

### X2b's PROVISIONALs, for her (none blocks)

- The clip choices last for the session only.
- The default length is 15 s (30 s may suit social media better).
- Every clip starts the scene afresh from a new seed, so a seasonal scene starts at the top of its year.
- A 4K two-minute clip is about half a gigabyte and took 46 seconds; Large is the default.
- A clip caught at its very last instant when the show ends is still saved (the log then says it was asked to stop, not that it was cancelled).

## §14 The ladder (opened 2026-11-22, after the third look; main at `120f424`)

Scoped as the first effort's was (`notes/plan.md` §10), and for the same reason — the diff from `v1.0` to main is far more than one reviewer can read, most of it scenes:
- **Round 1, cold review (Opus; this repo has no editor seam, custody or `Sync/`):** everything that is NOT a scene, `v1.0..120f424` — `Sources/AmbientKit/*.swift`, `Sources/AmbientKit/Host/`, `Sources/AmbientKit/Clip/`, `Sources/Ambient/`, `Sources/AmbientRender/`, `bin/ambient`, `Package.swift`, `ambient.json`, `README.md` and their tests (43 files, about 4,900 lines added, plus the tests). The prompt is Variorum's `notes/REVIEW_PROMPT.md` — the author's sentence verbatim and its rules unchanged; only the standing-context anchors are this repo's (this plan, `notes/plan.md` and the README stand where AppSpec and the phase plan stand there). The reviewer works read-only in its own worktree.
- **The scenes** get the soak instead of a line review: every registered scene held alone for two simulated hours with the scripted pointer at the Pro's size and the Air's, a click storm, and a run at 16x — watching for a crash, memory growth and frame time (and update time at 16x, where `starlings` and the frozen `koi` are already known to be heavy). Results land in `notes/vx-1035/soak.md`.
- Findings and dispositions land in this section before any fix agent sees them. Known going in, not for re-finding: VX-1042 (Esc during a lift), VX-531 (not reproduced), VX-1003 (the debug test time, unit T1, after the soak).

### §14.1 Round 1 — findings and dispositions (Opus cold reviewer, 2026-11-22; main at `120f424`, the non-scene diff from `v1.0`)

Clean bill, in the reviewer's words: 723 tests green; nothing changed in the frozen scenes (Koi, night sky, snow pines, fireflies; the bonsai by its one `group` line; the valley by that line and `ValleyPond.swift` alone), `KoiUnchangedTests`, `StageClaimTests` or the fixtures; rails 3 and 4 hold in every added line (no network, posted event, tap, monitor or assertion); the scenes keep no shared mutable state the thumbnails could race; the Director read line by line against §3 and the E1/A1 rulings (order, cursor, queue, previous, go-to, restart, `rebuilt`'s three branches, one random draw per choice); speed, the cap and the real-time rotation pinned from 0.25x to 32x; the four config keys layered and saved sparse, her existing file loading and saving back as it is; `KeyRule` matching §4.2; the state, ask and last-scene files; the clip helper in its own process, leaving nothing on TERM, INT, HUP or a lost parent; the install signing the helper then the bundle; no suite touching the real HOME or `/Applications`.

| # | Sev | Finding | Disposition |
|---|---|---|---|
| M1 | MAJOR | Nothing reads `AmbientEnvironment.shared.realNow`: the city's billboard builds its time and date from `environment.now` (`CityScene.swift:159`), the scenes' sped-up clock — against §3 ("`realNow` is always the true time (the city's billboard shows it)"). At 8x for a minute it reads seven minutes ahead; at 32x for an hour, 31 hours and the wrong date; back at 1x the date snaps and the time glides. Every sped-up clip shows the same. | CONFIRMED (the orchestrator's own grep: `realNow` is read nowhere under `Sources/` but the environment and the render tool). The city was reworked on a branch cut before the engine's second edition merged. Fix: the billboard's time and date from `realNow`; the sky, lamps and seasons keep `now`; the header corrected. Pin, red today: `realNow = T`, `now = T + 3 h` → the billboard reads T, the sky follows `now`. |
| m1 | MINOR | The queue can hold a name twice: queue rain, Space (rain dissolving in, queue empty), Next on rain again, then Play another scene mid-dissolve — `go(to:)` re-inserts the interrupted scene unconditionally (`Scene.swift:451`); rain plays twice, the footer's ids collide, one ✕ removes both. Reproduced by the reviewer's probe. | CONFIRMED. Fix: the re-insert guarded as `rebuilt` already guards it; the pin on the letters catalog, red today. |
| m2 | MINOR | Right-clicks in the panel can still open a SYSTEM menu, which the standing rule of §12 forbids because it draws under the show: (a) off a row the event passes through, and a text field's editor keeps AppKit's default context menu (Settings' fields, the Clips seconds field); (b) `listFrame` is never reset, so on the Settings or Clips tab a right-click over the old list's rectangle opens an invisible row menu, and the next Esc closes that instead of the panel. The source guard is a regex and cannot see either. | CONFIRMED (mechanism traced in the code; not yet seen on a screen). Fix: every right-click in the panel is swallowed unless the Scenes tab is showing and the point is on a row — a pure rule (tab, filter, point → open a row's menu / swallow), pinned; `listFrame` cleared when the Scenes tab leaves; the field editor answers no menu. Checked at the next look by a right-click in a Settings field. |
| m3 | MINOR | README's scene-system paragraph says sixteen scenes, Seasons as valley and bonsai, the city in Places. | CONFIRMED. Fix the paragraph from `ambient.json`'s order. |
| m4 | MINOR, SPECULATIVE | Tooltips (`.help`) are system windows at an unconfirmed level; if below the panel they are never seen — including the only notice that Reveal ends the show. | ACCEPTED in part, without waiting for proof: the one hint that matters becomes visible text (the button reads "Reveal in Finder (ends the show)"). The level itself is read at the next look (a hover with the window list); the guard changes only if tooltips are seen to hide. |
| m5 | MINOR | `MovieWriter.swift`'s "how to call this" header still tells the app to render in the show's own process — the road X2b ruled out for the shared clock; `ClipPlan.simulatedSteps` is justified by the Director's old half-second cap and is called only by tests; `fillsBox` is reached by no road. | CONFIRMED. Fix: the header points at `ClipHelper` and `MovieRun`; `simulatedSteps` removed with its tests; `fillsBox` kept with one line saying no road uses it yet. |
| n1 | NIT | On a slow frame the scenes' clock and their simulation advance by different amounts (the clock's offset is uncapped, the simulation capped at `speed × 2 / fps`). | Fix: the clock's step capped by the same rule; pinned. |
| n2 | NIT | A TERM that lands while the writer is finishing saves the movie, though the show has logged "CLIP cancelled (the show ended)". | Fix the words: the log says "asked to stop (the show ended)"; README says a clip at its last instant may still be saved. Added to §13's list for her. |
| n3 | NIT | `AmbientRender --thumb` defaults to the show's size and 20 s; the browser's thumbnail is 288×187 at 40 s. | Fix: the tool defaults to `ThumbnailPlan`'s values. |
| n4 | NIT | `Package.swift`'s comment says a process named Ambient is always the show (rail 1 says otherwise) and omits the render tool's role as the clip helper. | Fix the comment. |
| n5 | NIT | README still says the banner check and the measurements are "owed at the live look". | Fix: say what the looks showed and what is still unmeasured. |
| n6 | NIT | `Host.swift` opens with three stacked agent STATUS blocks with stale claims. | Fix: one current header. |
| n7 | NIT | A `prev` asked mid-dissolve is taken and dropped with no log line, though the command printed "asked". | Fix: the log says it was ignored mid-dissolve. |
| n8 | NIT, SPECULATIVE | The icon door's silent "already running" is decided by bundle id, and the clip helper now lives in that bundle: if a running `bin/ambient clip` helper is listed under the app's id, a click on the icon during a clip does nothing. | CONFIRMED by the orchestrator's check (2026-11-22 19:57): with the installed helper rendering, `NSRunningApplication.runningApplications(withBundleIdentifier: "io.lduarte.Ambient")` returns one entry — the helper, pid and all, listed by LaunchServices as "Ambient", a UIElement, executable `…/Contents/MacOS/AmbientRender` — and none with nothing running. So while `bin/ambient clip` writes a clip, a click on the icon is refused "already running" in silence. Fix (into the round-1 batch): the instance check counts only a process whose executable is the app's own (`Ambient`), never the helper — a pure rule in `AmbientKit/Host/`, pinned red on old. |

Also into the fix round: **VX-1042** (Esc during a lift puts the row back; red-on-old in the gesture's pure rule where one can hold it).

Round 1 found a MAJOR, so a round 2 follows the fixes (a fresh reviewer over the fix commits). The fix batch is one Opus implementer, branch `vx-1035/fix-1`, spawned when `nov22`'s pause lifts.

### §14.2 Round 1's fixes — MERGED to main `6eea2ea` (branch `vx-1035/fix-1`, tip `32722dd`, an Opus fix agent; 735 tests green in release, a clean release build with no warning)

Every finding of §14.1 applied as dispositioned, one commit each. Red on old (each rule put back as the old code had it, the pins unchanged): M1 `3877460` (the whole board follows `realNow` — time, date and greeting; the sky keeps `now`), m1 `3e50203`, m2 `182d047` (the pure rule `BrowserRules.panelClick`, plus a source guard that the panel's field editor opens no menu), m4 `746060c` (a source guard that Reveal says on its face that it ends the show), n1 `0edd501`, n3 `8945c4b`, n8 `98322eb` (`InstanceRule`: a helper alone does not count), VX-1042 `98010d8` (`HandlePress`: an Esc during a lift holds the rest of that press; a put-back logs `LIFT    NAME put back (esc)`). Words only: m3, m5 (`simulatedSteps` removed; only tests called it), n2, n4, n5, n6. n7 `88fb429`, `2d83ba0`: a new rule with a pin, no red on old possible (the host writes the line).

The orchestrator's check before merging: the branch touches one scene file (`CityScene.swift`, the billboard's clock source and the header) and nothing else under `Scenes/`; no rail-breaking call in any added line; the M1 and m1 diffs read.

The agent's provisionals, ruled: a `next` asked mid-dissolve is also logged as ignored — KEPT; control-click is not treated as a right-click — KEPT (unchanged behaviour); a listed process whose executable cannot be read still counts as a running show — KEPT (refusing is the safe side). To see on a screen: VX-1042's six steps (the fix batch's record), a right-click in a Settings field (nothing may open), the row menu after a round trip through Settings, the tooltip's window level (m4), the billboard at 8x.

### §14.3 Round 2 — a fresh Opus reviewer over the fix commits `f095ef2..6eea2ea`

No BLOCKER and no MAJOR: **the ladder ends with this round**; its fixes are read by the orchestrator line by line against each finding. Clean bill, per round-1 finding, in the reviewer's words: M1 — `realNow` drives only the board (time, date, greeting), every other `clock.` read in the city still follows the scenes' clock, the pin red on old, sped-up clips show the true time too; m1 — the guard matches `rebuilt`'s, no other path makes a double; m2 — every right-button event swallowed, a row's menu only through the pure rule, the field editor answers no menu; m3, m4, m5 — as dispositioned; n1 — one static rule serves the step and the clock; n2–n7 — accurate; n8 — the rule correct and wired at its one call site; VX-1042 — the value sound; the rails hold; 735 tests green, the twelve new pins found and run by name.

| # | Sev | Finding | Disposition |
|---|---|---|---|
| R2-1 | MINOR, SPECULATIVE | The m2 fix zeroes `listFrame` on leaving the Scenes tab. If SwiftUI's `onGeometryChange` does not report a first value when the rebuilt tab appears (Apple's documentation does not say), then after Scenes → Settings → Scenes every handle drop is put back, every right-click on a row is swallowed and the edge scroll is dead — her re-order ask broken again on its main road. The zeroing adds nothing: the pure rule already refuses a stale frame off the Scenes tab (pinned), the Esc half is covered by `menuRow = nil`, and the panel's layout is fixed. | ACCEPTED: the zeroing goes, `menuRow = nil` stays. Not pinnable headless (it turns on SwiftUI's behaviour); proven at the last look by a handle drag and a row's right-click after a trip through Settings. |
| R2-2 | MINOR | VX-1042's "red on old" was shown against the old logic rewritten into the new `HandlePress` type, and its cause is an inference nobody observed; an Esc that never reaches the panel while the button is held fits §12's step D equally well. | ACCEPTED: the record says so (§14.2's "red on old" for VX-1042 reads as "red against the old rule rebuilt in the new type"), and VX-1042 stays OPEN until the look shows one `LIFT … put back (esc)` line followed by no ORDER. If no LIFT line appears, the Esc is not reaching the panel and the handle moves to AppKit mouse handling — a further ticketed batch, not this run's. |
| R2-3 | NIT | Three comments still say the clip helper "leaves nothing behind" when the show ends (`Host.swift:326`, its header, `ClipStore.swift:62`), against n2's corrected words. | Fix the comments. |
| R2-4 | NIT | §14.2 said "four steps" for VX-1042's walk; the record has six. | Fixed in place above, by the orchestrator (its own record). |
| R2-5 | NIT, SPECULATIVE, older than this round | After a trip through Settings the rebuilt list may not start at the scroll offset the model remembers, so a right-click could open the menu of a row one or more rows off until the first scroll. | Checked at the last look (scroll, Settings and back, right-click a row); a fix only if seen. |
| R2-6 | NIT | `CityScene.swift:166-168` reuses the scenes' clock value for the board when both clocks fall in the same second, before its light fields are set; harmless, but the comment does not say the board reads no light fields. | Fix: always build the board's clock from the true time (one line), no shortcut. |

Round 2's fixes (R2-1, R2-3, R2-6) go to one small Opus batch, branch `vx-1035/fix-2`.

### §14.4 Round 2's fixes — MERGED to main (branch `vx-1035/fix-2`, tip `dbb666d`; 735 tests green in release, no warning). THE LADDER IS CLOSED.

The orchestrator read the whole diff (four files, 18 lines in, 15 out) against each finding, the final round's rule: R2-1 `f370799` — `listFrame = .zero` is gone from `PanelModel.tab`'s didSet, `menuRow = nil` stays, the comment says why the frame is kept; R2-3 `109ebc3` — the three comments (`ClipStore.cancel`, `Host.swift`'s header and its `wrapUp` line) now say the helper is asked to stop and a clip at its last instant may still be saved, no code moved but one comment onto its own line; R2-6 `dbb666d` — `boardClock` is always `CityClock(date: real, …)`. Nothing else changed.

Noticed by the fix agent and left, recorded: `MovieWriter.swift:20` and README's two lines on the command line's Ctrl-C still say a cancelled render leaves nothing — true but for the same last instant; wording for the closeout's README pass.

## §15 The fourth live look — 2026-11-22 21:24–21:27, claim `vx-1035` from `nov22`; the repo bundle (build 525, main `3ac909e`), a scratch config

The five things the ladder left for a screen:
- **VX-1042, Esc during a lift — FAILED again, and now explained.** A row lifted by its handle, a raw Esc with the button still down, the drag carried on, the release: no `LIFT … put back (esc)` line, the panel still open, `ORDER   hers (panel)` logged and the order saved. The Esc is not delivered to the panel while the mouse button is held, so the gesture never hears it (R2-2's second reading). VX-1042 stays OPEN (Low, re-homed under VX-997) with this evidence; its next road is an AppKit-handled handle that reads key-downs during the drag, behind the same pure rules. Reset order, the row menu and the option-arrow keys are the ways back meanwhile.
- **R2-1, after a trip through Settings — HELD.** Scenes → Settings → Scenes, then a handle drag: it landed and logged ORDER; a right-click on a row opened its card, and Esc closed the card and left the panel open.
- **m2, a right-click in a Settings text field — HELD.** No window appeared but the panel and the show: no system menu.
- **m4, tooltips — NOT SEEN.** Three seconds of hovering a control raised no tooltip window at all. So the panel's hover hints are never seen; the one that mattered (Reveal ends the show) is already on the button's face. Ticket **VX-1043** (Low, Improvement, under VX-997): read the remaining hints and put what matters into visible text.
- **M1, the city's billboard at 8x — HELD.** After about eighty seconds at 8x (the scenes' clock some nine minutes ahead by then) the billboard read "9:26 PM, Sun Nov 22" at 21:26:29 real time, then "Good evening".

**Installed:** build 525 from main `3ac909e`, the helper signed inside, `codesign --verify --deep --strict` OK, no prompt, nothing launched. That closes this run's screen work.

The orchestrator's slip: its first command after the GO was refused whole by a tool safety check (it bundled a scratch-folder removal with the claim), so the stage was claimed three minutes late; nothing reached the screen meanwhile. Since then: the claim line alone, first; fresh scratch folders instead of removals.

## §16 The scenes' soak (an Opus agent, 2026-11-22 19:27–21:30, with two pauses for another session's timing runs; main at `987d5c2`; the file is `notes/vx-1035/soak.md`)

**No crash, no leak, no scene slowing with age.** 722 runs across the twenty-four scenes, every one exit 0: two simulated hours at the Pro's size and the Air's with the scripted pointer, ten minutes at both, 16x and 32x, and every size the pane can reach on both Macs with two seeds; the 438 tests of the scene suites green in release; every scene byte-identical for a seed across two processes. (The interim's "koi-color slows with age" was a number taken under load; the quiet curve is flat to four hours.)

Findings, all MINOR, and their dispositions:
- **Heavy at speed** (ms a frame offscreen at 16x / 32x): starlings 5.4 / 9.7 and murmuration 4.5 / 9.3 (one shared flock update at 0.23 ms a call), sand-garden 4.0 / 8.4, shore 2.0 / 3.5; just over 1 ms at 16x: koi, koi-ripple, rain, snow-pines, koi-color, valley. DEFERRED with an owner: ticket **VX-1044** (Low, Performance, under VX-997). Nothing breaks at 16x on the Pro, a saved clip is rendered offline and is unaffected, and the flock is shared with the 1-bit murmuration whose birds must not change.
- **Sand garden** is a hair over the rough 1 ms bar at 1x after two hours (1.07–1.09 ms) and its memory creeps about 0.16 MB an hour with no leak found. Into VX-1044.
- **Burn-in within five points of the bar:** high-country, big-sur and rome 57 of 60, tea-garden 56 of 60, night-sky 45 of 50. All pass; said to her in the handoff as the scenes to watch on the real panel.
- **No storm pin of their own:** bonsai and fireflies (untouched this run); snow-pines and night-sky pin only that their lists stay bounded. Answered by T1's registry-wide pin.
- **Not measurable headless:** cost on screen, her 30 fps setting, the Air on a calm machine. Left for use.
