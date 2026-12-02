# Ambient — the plan and running record (VX-997)

**STATUS: OPEN — kicked off 2026-11-15 (Pro).** Umbrella ticket VX-997 (Linear, team VX). Sub-issues: VX-460 (the ten scene ideas), VX-531 (activation declined from a background shell). Orchestrator: the Fable session launched in `~/dev/variorum`. Stage coordinator: `nov12`.

This repo is the stage decoration grown into its own app. It began as Variorum's `Tools/StageAmbient` (seed commit `454d224`, from Variorum `5dde1bcf9`); `README.md` is still that package's contract and is REQUIRED READING for every agent (the rails, the scene system, the dev aids).

## §1 Her words (2026-11-15) and her rulings

The ask: a thorough upgrade of "the coordinator's screensaver" — "launchable from my desktop with an icon", "bring it over to my macbook air", "I also don't want one keystroke to clear it - I want to have to hit esc to clear it … that way I can change the brightness without it going away. and maybe a space to change scenes", "the current koi scene saved but I want another black and white one made that's interactive, where I can click to make ripples", "a colorful pixel version of the koi screen", "some of the other scenes to be in color", "a perpetually alive city that's pixelated and has cars passing, people walking, a cat on the rooftop, and it showed the temperature outside locally on one of the billboards and a time", "more of a GUI for being able to set how long a certain scene changes", "some more mouse interaction would also be cool - like the birds scattering away from your cursor".

Rulings (verbatim):
- R-997-1 Home: its own repo in `~/dev` — "i agree, but i do think that the thin tools/ambient command should take advantage of the new art scenes, even if there isn't mouse engagement. i want to be able to change the brightness without cancelling the animation while the coordinator is holding it, for example."
- R-997-2 Closing: "only esc - this is not for other people, this is just for me." Read (confirmed by her: "your read was correct on only esc"): ONLY Esc closes it; no on-screen hint; Space = next scene; brightness/volume and every other key, and the mouse, leave it up — under a coordinator hold too. A stage claim still takes it down.
- R-997-3 Koi: "i wanted the koi pond interactive and also a colorful koi pond" — the current koi stays untouched; plus a B&W interactive pond; plus a colour pixel pond.
- R-997-4 Name: "Ambient".
- R-997-5 Settings: "the settings pane should be something i can open and dismiss."
- R-997-6 Process, this bout: "use fable subagents for now", "use as many subagents as you want right now to make those 10 ideas", "no need for the design sheets - just go ahead and spawn subagents and make all of thse", "you can create the private github repo under my account", "start the phase now and most improtantly start all of the art now."

Rulings of 2026-11-15, evening (verbatim; first recorded here under the next day's date — corrected):
- R-997-7 Three more scenes: "I want you to make these (just 3, not the branching manuscript one) … snow on pines, an ant colony, waves on a shore). they can be in color or not."
- R-997-8 Focus: "losing focused ending the show is fine - but notifications shouldn't show up on top of the show, right? I don't want them to and i haven't seen notifications popping up above. command tab moving it si fine." So `FocusRule` stands as built; notification banners must never draw over the show (to be confirmed in the live look).
- R-997-9 Settings: "frame rate and pixel size sohuld be changable. saving settings shouldn't lock those in."
- R-997-10 Signing: "if you need me to allow codesign, tell me and I will get you access. I want you to have access to that."
- R-997-11 The cast: "i'm glad that you switched back to opus and two agents at a time rather than the fifteen-agent fable fan out. … i ended up using 20% of my weekly limit in half an hour. oops."

PROVISIONALs (mine, for her next sitting):
- P-997-1 Weather: the billboard's temperature comes from Open-Meteo (no key), and it is OFF until she turns it on in Settings and types her own place. Nothing leaves the Mac before that; a request carries only a latitude/longitude rounded to one decimal.
- P-997-2 Settings door: `⌘,` or `S` during the show opens the settings pane floating over it (cursor shown while open); the pane's close button or Esc dismisses it, and the show goes on. A second Esc closes the show.
- P-997-3 Which of the ten are colour: bonsai, valley, lighthouse, fireflies, jellyfish (and the city, the colour koi). 1-bit: rain, night sky, murmuration, sand garden, Life (and both B&W koi).

## §2 The rails that still bind (README's eight, as amended by her rulings)

1. The process and app are `Ambient` (was `StageAmbient`), bundle id `io.lduarte.Ambient` — NEVER "Variorum".
2. Off whenever a stage claim exists whose reason does not start with exactly `HOLD:` — in every mode, however it was launched. `StageClaim`/`StageWatch`/`LaunchRule` are untouched.
3. Never the screensaver mechanism. 4. Never posts input, never takes a power assertion.
5. AMENDED (R-997-2): only Esc ends it; Space = next. The HID-idle quit is retired. The `on` command's idle gate (refuse while she is at the Mac) stays for the coordinator's road only; a launch from the icon has no gate.
6. Light: ~12 fps, a few hundred pixels across; measure before claiming.
7. Cursor hidden while up, restored on every exit; focus handed back — except when the show leaves because of a stage claim, or while one stands, or because another app took focus: then focus stays where it is (F2, F2b, §10.1 and §11.2).
8. Burn-in safe: everything moves; nothing bright stays still.

## §3 Architecture

- `AmbientKit` — everything headless: canvases, the scene protocol, registry, config, Director, rails, scenes.
- `Ambient` (was `StageAmbient`) — the AppKit host: window, frame clock, keys, pointer, stage watch, the settings pane.
- `AmbientRender` — the offscreen aids (GIF/PNG/bench/list). Never opens a window.
- One binary, two doors: the icon (Finder launch, no arguments) and the `bin/ambient` command (the coordinator's road; Variorum's `Tools/ambient` becomes a thin exec of it in a later Variorum-side batch — NOT in this bout).
- State and log stay at `~/.variorum/ambient.state` and `~/.variorum/ambient.log` (Variorum's `Tools/stage` hook keys on the state file).

### §3.1 THE CONTRACT (the engine agent lands exactly this; scene agents write to exactly this)

```swift
public struct RGB: Sendable, Equatable {
    public var r: UInt8, g: UInt8, b: UInt8
    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8)
    public init(hex: UInt32)                      // 0xRRGGBB
    public func mixed(_ other: RGB, _ t: Float) -> RGB
    public var luminance: Float                   // 0…1
}

public final class ColorCanvas {                  // y down, origin top-left, like Canvas
    public let size: PixelSize; public var width: Int; public var height: Int
    public init(size: PixelSize)
    public func clear(_ c: RGB)
    public func color(_ x: Int, _ y: Int) -> RGB  // off-canvas reads black
    public func plot(_ x: Int, _ y: Int, _ c: RGB)                    // clipped
    public func blend(_ x: Int, _ y: Int, _ c: RGB, _ alpha: Float)   // over
    public func add(_ x: Int, _ y: Int, _ c: RGB, _ amount: Float)    // additive light, clamped
    public func fillRect(x: Int, y: Int, w: Int, h: Int, _ c: RGB)
    public func fillDisc(center: Vec2, radius: Double, _ c: RGB)
    public func line(from: Vec2, to: Vec2, _ c: RGB)
}

public protocol AmbientScene: AnyObject {
    static var name: String { get }
    static var summary: String { get }
    static var isColor: Bool { get }              // default false
    init(size: PixelSize, seed: UInt64)
    func update(dt: Double)
    func draw(into canvas: Canvas)                // 1-bit scenes implement this (default: no-op)
    func draw(into canvas: ColorCanvas)           // colour scenes implement this (default: no-op)
    func pointerMoved(x: Double, y: Double)       // scene pixels; default no-op
    func pointerLeft()                            // the pointer went still (~4 s) or left; default no-op
    func pointerClicked(x: Double, y: Double)     // default no-op
}

public final class AmbientEnvironment: @unchecked Sendable {   // what the host knows and scenes may show
    public static let shared: AmbientEnvironment
    public var now: Date                          // the wall clock (renders and tests may pin it)
    public var temperatureText: String?           // e.g. "54°F"; nil = unknown → show the time alone
}
```

- A 1-bit scene written BEFORE the contract lands simply declares `pointerMoved(x:y:)`, `pointerLeft()`, `pointerClicked(x:y:)` as plain public methods with these exact signatures; they become the protocol's witnesses when the contract merges.
- The Director renders every scene to a 32-bit frame (`frame32`): 1-bit scenes are dithered exactly as today (black/white), colour scenes are copied; the pixel dissolve works on the 32-bit frames; `director.pointerMoved/Left/Clicked` forward to the current scene.
- Config: `{ fps, pixelScale, rotateMinutes, dissolveSeconds, scenes: [{ name, weight, minutes? }] }`. A registered scene missing from the config plays with weight 1; `weight: 0` turns it off; `minutes` overrides `rotateMinutes` for that scene. The user's config is `~/Library/Application Support/Ambient/config.json` (the settings pane writes it); the repo's `ambient.json` is the default.
- Registry: `Sources/AmbientKit/SceneRegistry.swift`, one line per scene between the markers; the file merges by union.
- `AmbientRender` writes colour GIFs/PNGs, and gains `--pointer wander` (a scripted pointer that roams and clicks every few seconds) so interactive scenes can be watched offscreen.

### §3.2 File ownership (so parallel branches merge clean)

- ENGINE agent: `Sources/AmbientKit/` engine files (`Scene.swift`, new `ColorCanvas.swift`, `AmbientEnvironment.swift`, `FrameImage.swift`, config), `Sources/AmbientRender/`, `Tests/AmbientKitTests/SceneTests.swift`. Not the host, not `Package.swift`.
- APP agent: the host target (rename `Sources/StageAmbient` → `Sources/Ambient`), `Package.swift`, `bin/`, the install script, the icon, the settings pane, `README.md`. Not `Sources/AmbientKit/` engine files (it rebases onto the engine's merge and then wires to it).
- A SCENE agent: ONLY `Sources/AmbientKit/Scenes/<Name>/`, ONE test file `Tests/AmbientKitTests/<Name>Tests.swift`, and its ONE registry line. Nothing else — no `ambient.json`, no README, no engine file. If the engine lacks something, write a helper inside your own scene folder and say so in your report.
- The existing koi files (`Scenes/Koi/*`) are frozen: the `koi` scene must render byte-identically for a given seed. The only edit allowed there is loosening `private`/`fileprivate` to internal.

## §4 The scene bar (every scene)

- Movement comes from code, never a loop; the same seed builds the same scene; it must look right at any size from about 480×310 to 600×400 (the Pro is 576×373, the Air about 490×319).
- No asset files: every sprite, glyph and palette is code. Colour scenes are PIXEL ART: a small deliberate palette (roughly 16–32 colours), hard pixels, no smooth gradients (dither or band instead). A scene may draw at chunkier 2× blocks inside itself.
- Nothing bright stays still (burn-in): copy `nothingBrightStaysStill` from `SceneTests.swift` into your own test file (for colour, "bright" = luminance over 0.5; no pixel bright in more than ~60% of samples over 20 simulated minutes).
- Light: `AmbientRender --bench` at or under about 1 ms a frame offscreen at 576×373. No per-frame allocation in the hot path.
- Alive for hours: rare events, slow cycles (weather, time of day, visitors), so the tenth minute differs from the first.
- At least one pointer response where it suits the scene (R: "more mouse interaction"); the cursor itself is hidden, so an interactive scene draws its own small in-world stand-in near the pointer while it is moving.
- A scene that goes on the web page (VX-1099) also meets `Web/README.md`'s "Adding a scene" and "32-bit rules for scene authors": its line in `Sources/AmbientKit/Web/WebScenes.swift`, code right with a 32-bit `Int`, and no trap at any size from 64 × 64 up, in any season.
- LOOK AT YOUR WORK: render PNG frames (`AmbientRender --frames dir/ --scene NAME --seconds … --every …`) and open them with the Read tool, several times, and fix what looks wrong. A scene nobody looked at is not done. Before the contract lands, a 1-bit scene can exercise its pointer methods from its own test.

## §5 Agent rules (every agent, restated in every brief)

- Work ONLY in your own worktree (`~/dev/ambient-wt/<name>`), on your own branch. Never touch `~/dev/ambient` (main) or `~/dev/variorum`.
- Headless only: `swift build`, `swift test`, `AmbientRender`. NEVER launch the window app, never install anything, no network. The screen belongs to the stage; live proof is the orchestrator's, through the coordinator.
- Commit per piece, by explicit path (never `git add -A`), message `VX-997: <what>` — no trailers of any kind. `git push -u origin <branch>` after EVERY commit. Land a first rough-but-working commit EARLY, then refine: the session can end without warning, and only pushed commits survive.
- Finish with: `swift build -c release` and `swift test` green, pushed, and a report of at most 12 lines — branch, what it looks like, the pointer response, bench ms/frame, the burn-in number, anything you could not do.

### §5a Adopting a branch (every agent after 2026-11-15's first bout)

The first bout's agents were cut off mid-work by the weekly limit. Every branch was saved: its tip is a commit titled `VX-997: WIP as it stood when the weekly limit ended the session` — UNVERIFIED work, possibly not compiling, possibly unregistered, possibly with a scratch harness in `Tests/`. You are a fresh agent adopting that branch:
1. `git fetch origin && git merge origin/main` (merge, never rebase), then read every file the branch added before changing any — the previous agent's design is yours to finish, not to restart. Rewrite only what is wrong.
2. Make it build, register the scene (one line), and LOOK at frames (§4) before anything else; then bring it to §4's bar and the §6 row, with the test file §3.2 names (delete scratch harnesses).
3. §5 binds unchanged: your own worktree only, headless only, explicit-path commits `VX-997: …` with no trailers, push after every commit.

## §6 The roster

| # | Scene `name` | Kind | Brief |
|---|---|---|---|
| 0 | `koi` | 1-bit | BUILT. Frozen. |
| 1 | `koi-ripple` | 1-bit, interactive | The koi pond you can touch. Same koi, water and pads (reuse the Koi sim; do not fork what you can share). A click drops a stone: expanding ripple rings that rock the lilypads; koi within reach dart away, then circle back curious. A pointer resting still draws koi over to nose at it (they think it is food); a moving pointer is a water strider skating the surface with tiny wake rings. Also lands `KoiUnchangedTests.swift`: a frame-hash pin, taken from the seed commit, proving `koi` is byte-identical. |
| 2 | `koi-color` | colour pixel | The pond in colour pixel art: deep teal-green water with banded depth, caustic light in pale aqua, koi in true variety colours (kohaku red-on-white, sanke, showa, ogon gold, asagi blue, …) with dark outlines and soft drop shadows on the pond floor, pink and white lotus on green pads, a dragonfly. Same living behaviour as `koi`; clicks ripple here too. |
| 3 | `city` | colour pixel | A perpetually alive pixel city seen side-on at street level with rooftops above: cars and a bus pass, people walk (some with umbrellas when it rains), a cat lives on a rooftop (sits, washes, walks the ledge, watches birds), windows light and go dark, a train on an elevated line now and then, neon signs flicker. One BILLBOARD shows the wall-clock time and the local temperature (`AmbientEnvironment.shared.now` / `.temperatureText`; with no temperature it shows the time and rotates other ads). The sky follows the REAL time of day (dawn, day, dusk, night with stars and a moon). Weather passes. Clicking a window toggles its light; clicking the cat makes it look at you. |
| 4 | `bonsai` | colour glyphs | Hers. A bonsai grown from characters: trunk and branches of `/ \ | _ ~` in warm bark browns, the bark made of lines of real Swift source scrolling up the trunk like sap, leaves as clusters of `& * @ %` in greens that turn with slow seasons. It grows over minutes; now and then unseen shears prune a branch, the glyphs fall and scatter on the soil, and it regrows differently. A click prunes the nearest branch. A 5×7 pixel font drawn in code. |
| 5 | `valley` | colour glyphs/pixels | Hers. A year in a valley: hills, a lone tree, a pond. A year passes in about 20 minutes: spring blossom, summer heat shimmer and fireflies, autumn leaves drifting off, winter snow settling into drifts that melt. Day and night cross it. Birds lift from the tree when the pointer comes near. |
| 6 | `rain` | 1-bit | Rain on a window at night: drops bead, merge and run in streaks that leave fading trails; a blurred treeline and a streetlamp glow behind; heavier bursts come and go. The glass is fogged: the pointer wipes a clear trail through the fog that slowly mists over again. |
| 7 | `night-sky` | 1-bit | Night sky over a hill: stars wheel around the pole star, the moon crosses and changes phase, meteors now and then, a small observatory dome on the ridge that turns. A click sends a shooting star from that point. |
| 8 | `murmuration` | 1-bit, interactive | A few hundred starlings (boids) fold and swirl over a dusk horizon, settle on a wire, lift again. THE BIRDS SCATTER FROM THE POINTER (it is a hawk: draw a small hawk at the pointer while it moves) and re-form behind it; a click startles the whole flock off the wire. |
| 9 | `sand-garden` | 1-bit | A zen sand garden: an unseen rake draws rings around three stones and straight lines between, smooths them away, draws again. A leaf lands and the rake goes around it. A click sets down a small stone the rake will ring on its next pass (old ones are lifted away after a while). |
| 10 | `lighthouse` | colour pixel | Night coast: swells roll in to a rocky point and break, the beam sweeps and lights the spray and the fog, a ship's lights cross the horizon, gulls at dusk, the moon on the water. Weather builds and clears. The pointer is a small boat's lantern bobbing on the swell. |
| 11 | `fireflies` | colour pixel | A meadow at deep dusk: tall grass bends as gusts cross it in waves, fireflies blink in warm yellow-green and slowly fall into step across the field, then drift apart. They gather, curious, around a still pointer and scatter from a fast one. |
| 12 | `jellyfish` | colour pixel | Deep water: translucent jellies in cool glowing colours pulse upward with trailing tentacles, marine snow drifts down, a far whale shadow passes once in a long while. Jellies drift gently away from the pointer; a click sends a pulse of bioluminescence outward. |
| 13 | `life` | 1-bit | A Life garden: Conway's Life seeded as a garden of gliders, guns and oscillators, with age shown as dither density; when it stagnates it re-seeds with a dissolve. A click plants a glider (or an R-pentomino) there. |

| 14 | `snow-pines` | 1-bit | Snow settling on pines at night: a stand of pines on a slope, flakes of several sizes drifting on a wind that gusts and shifts, snow building up on the boughs until a bough sheds its load in a small cascade and springs back; drifts grow on the ground and are slowly swept; now and then the cloud thins and a moon lights the whole stand; a hare or a fox crosses and leaves tracks that fill in. The pointer is a breath of wind that stirs the flakes around it; a click knocks the snow off the nearest bough. Mind burn-in: settled snow is bright and still, so keep it sparse, let moonlight and shadow move over it, and let it shed and re-settle. |
| 15 | `ants` | colour pixel | An ant colony in cross-section, like an ant farm: a strip of surface with grass and a pebble or two under a sky that follows the real time of day, and below it earth in warm banded browns where the ants dig — tunnels and chambers that really grow over time from where the ants carry soil, a queen's chamber, a nursery, a food store. Ants walk the tunnels with purpose (foragers out and back with crumbs along pheromone trails, diggers carrying grains up to the mound, nurses moving eggs), meet and touch antennae. Rain sometimes floods a low tunnel and they repair it; after a long while the colony moves on and a new one starts in fresh earth. A click drops a crumb on the surface that foragers find and carry home; the pointer is a ladybird walking the grass. |
| 16 | `shore` | colour pixel | Waves on a shore, seen from above at a slant: deep water at the top through turquoise shallows to wet and dry sand at the bottom. Sets of waves roll in, break into foam lines that run up the beach, thin to lace and slide back leaving a dark wet sheen that dries; the tide creeps in and out over a long cycle; shells and seaweed are left and taken; sandpipers run along the edge chasing each retreating wave and fleeing each new one; a crab; gulls' shadows; the light follows the real time of day through to a moonlit night. A click on the sand leaves a footprint the next wave erases; the pointer scatters the sandpipers. |

## §7 Ledger (LIVE STATUS — the orchestrator keeps this)

| Row | Item | Owner | Status |
|---|---|---|---|
| L1 | Engine contract (§3.1) | engine agent, branch `engine` | the contract commit `2f274be` MERGED to main 2026-11-15 (build + 56 tests green after the fixture fix `4e5b949`); the rest of L1 (config, per-scene minutes, `--pointer wander`) still on the branch |
| L2 | The app: host, Esc/Space, pointer, settings pane, icon, install, `bin/ambient` | app agents (Fable, then Opus adopting), branch `app` | **MERGED to main `49c030e`** (117 tests green). Orchestrator's checks: the weather fetcher read line by line — off by default, gated on `enabled`, sends only latitude/longitude at one decimal to api.open-meteo.com, no identifiers; the icon looked at. NOT yet run on a screen: the keys, the cursor, the pane, the install (L5). Open for her: (a) the show still ends when another app takes focus (`FocusRule`) — a kept judgement beside her "only esc"; (b) the pane saves the whole config, freezing `fps`/`pixelScale` at that moment's defaults; (c) VX-531 traced by reading only (`notes/vx-531-activation.md`), one cooperative retry added, needs the live repro |
| L3 | 1-bit scenes 1, 6, 7, 8, 9, 13 | one agent each, branch `scene/<name>` | first bout cut off by the limit; all saved as WIP commits. **koi-ripple MERGED to main** (orchestrator's check: 88 tests green, the frozen Koi files untouched, frames looked at with the scripted pointer — rings, the strider — bench 0.37 ms/frame); **life MERGED to main** (an Opus agent rebuilt the board into a laid-out garden; orchestrator's check: 214 tests green in release, only its folder, its test file and the registry line touched, a frame looked at — hedged beds, the pond's glints, round blossoms ageing to rings and specks, the butterfly; bench 0.18 ms/frame, burn-in 39%). All six 1-bit scenes of L3 are now on main. **night-sky MERGED to main** (an Opus agent polished the WIP; orchestrator's check: 195 tests green in release, only its folder, its test file and the registry line touched, a frame looked at — the crescent with its halo, the Milky Way band, tiered pines, the dome; bench 0.35–0.76 ms/frame, burn-in 26%). **sand-garden MERGED to main** (an Opus agent finished it; orchestrator's check: 177 tests green in release, only its folder, its test file and the registry line touched, two frames across a cycle looked at — combed diagonal lines with rings round shaded stones, then the fading stage; bench 0.32–0.64 ms/frame, burn-in 42%; the fading stage with many pebble rings reads busier than the combed stage, and the leaf is weak). **rain MERGED to main** (an Opus agent kept the drop simulation and redrew it; orchestrator's check: 165 tests green in release, only its folder, its test file and the registry line touched, a frame looked at with the scripted pointer — the lamp, ringed drops with running trails, the wiped stroke with its drips; bench 0.45 ms/frame, burn-in 40%; the mist's grain is still fairly dense, hers to judge live). **murmuration MERGED to main** (an Opus agent finished the WIP's move onto a guided flock; orchestrator's check: 151 tests green in release, only its folder, its test file and the registry line touched, frames looked at with the scripted pointer — about 1,100 starlings in ribbons, the hawk at the pointer, the wires; bench 0.53 ms/frame, burn-in 43%). Its merge broke `nextDissolvesAndSettles` the same way as the dissolve pin; the orchestrator pinned the three remaining registry-dependent Director tests to a koi-only catalog (the ladder reads this) |
| L4 | Colour scenes 2, 3, 4, 5, 10, 11, 12 | one agent each, branch `scene/<name>` | first bout cut off by the limit. **koi-color MERGED to main** (an Opus agent adopted it; orchestrator's check: 127 tests green, frames looked at — teal banded water, nine varieties, lotus pads, the dragonfly; bench 0.84 ms/frame, burn-in 20%; its one frozen-file edit is `Water.glints` private→internal; the palette is 39 colours, over §4's rough 16–32, accepted). The merge exposed one engine pin (`aKoiToKoiDissolveIsAsItWasAtTheSeedCommit`) that assumed koi was the only registered scene — the orchestrator pinned its catalog to koi, a one-line test change for the ladder to read. **city MERGED to main** (an Opus agent wrote the scene around the WIP's palette, font and sprites; orchestrator's check: 143 tests green, only `Scenes/City/`, `CityTests.swift` and the registry line touched, frames looked at for noon, dusk and night with a pinned clock — the billboard's time and date, the rooftop cat, the lit windows; bench 0.08–0.20 ms/frame, burn-in 41%). **fireflies MERGED to main** (an Opus agent finished it; orchestrator's check: 261 tests green in release, only its folder, its test file and the registry line touched, a frame looked at — banded indigo sky, the moon with its halo, the treeline, a fox at the field's edge, glows lighting the grass; bench 0.84–0.89 ms/frame, the heaviest scene so far; burn-in 32%; palette 37 colours). **jellyfish MERGED to main** (an Opus agent kept the WIP's bells, tentacle chains and banded water and built the scene round them; orchestrator's check: 272 tests green in release, only its folder, its test file and the registry line touched, a frame looked at — banded deep blue, moon jellies, mauves, comb jellies with rainbow rows, a click's ring of light passing; bench 0.52–0.57 ms/frame, burn-in 12–18%; palette 39 colours); **bonsai MERGED to main** (an Opus agent kept the WIP's data model and wrote the growth, foliage, drawing and pruning; orchestrator's check: 247 tests green in release, only its folder, its test file and the registry line touched, two frames looked at — a summer tree with green glyph pads and real Swift up the trunk, and late autumn with gold glyphs falling to the soil; a blue glazed pot on a stand; bench 0.13 ms/frame, burn-in 26–31%; palette 37–53 colours, accepted as koi-color's was); **valley MERGED to main** (an Opus agent built it fresh; orchestrator's check: 285 tests green in release, only its folder, its test file and the registry line touched, a winter dusk frame and a summer day frame looked at — the lone tree bare with snow on its boughs and the pond frozen from its edges; the tree in leaf mirrored in the pond with the clouds; bench 0.34–0.48 ms/frame; burn-in 52%, the closest of any scene to the 60% bar, from the day sky and the snow field; palette 61 inks; the summer's small clouds read as a row of domes). **lighthouse MERGED to main** (an Opus agent built it fresh; orchestrator's check: 303 tests green in release, only its folder, its test file and the registry line touched, a frame looked at — the stone headland, the tower and cottage, the beam's shaft, the moon behind cloud, gulls, the boat's lantern at the pointer, the foghorn's ring; burn-in 35%; palette 40 inks. BENCH AT THE BAR: 0.75–1.0 ms/frame by the agent, 1.17 ms in the orchestrator's one run — both taken while another session's simulator tests held the Pro's load average over 100, so it wants re-measuring on a quiet machine, and on screen). All seven colour scenes of L4 are now on main |
| L5 | Live proof on the Pro (stage claim via nov12) | orchestrator | owed |
| L6 | Cold review ladder over the whole diff | fresh reviewer | owed (not in this bout) |
| L7 | Variorum side: `Tools/ambient` → thin exec; the skill and `Tools/stage` hook say `Ambient`; `Tools/StageAmbient` retired | Variorum branch `vx-997-ambient-app` (worktree `~/dev/variorum-vx-997`), here branch `l7` | BUILT 2026-11-16 (§11.2); the clone URL removed (`0286e0d00`); DRAFT PR lduarte-io/Variorum#8 opened and NOT merged (R-997-12); the trial note's path sent to `nov12`; an Opus cold review of both diffs running. Owed: the review's dispositions, piece 8 (this README) after `fix-1`, the coordinator's read, her word |
| L8 | The Air: clone + install | her hands / a session on the Air | owed |
| L9 | VX-531 (activation declined from a background shell) | app agent to trace; live repro needs the stage | open |
| L10 | Her rulings on P-997-1…3 | her | owed |
| L11 | VX-460's four further ideas from her note (a manuscript page whose sentences branch into takes and fade; snow settling on pines; an ant colony digging; waves on a shore) | — | not in this bout; a later batch at her word |
| L12 | The stage-claim probes run a vendored `Tests/Fixtures/stage` (Variorum `5dde1bcf9`); the Variorum-side batch (L7) adds the drift check | orchestrator (the move's own plumbing, `4e5b949`) | done; read by the ladder |

## §8 Merging (the orchestrator's, as branches finish)

Each branch merges to main with a merge commit (`git merge --no-ff`), build + tests run after each, then push. The registry file unions. Every agent pushes after every commit, so a branch whose agent died mid-run is still on `origin`: assess it (does it build, do its tests pass, has anyone looked at its frames) before merging, and re-brief a fresh agent from its last commit if not.

## §9 The second bout (after the limit reset)

Her "use fable subagents for now" and "as many subagents as you want right now" were said for the last hour of that week's limit (the fifteen agents used it up in about a quarter of an hour). With the limit reset the standing rules are back until she says otherwise: Opus agents, two at a time, each a fresh agent adopting a branch per §5a. Order: the app and koi-color; the city and murmuration; then rain, sand-garden, night-sky, life, bonsai, fireflies, jellyfish, valley, lighthouse. The orchestrator verifies (build, tests, frames looked at) and merges each branch as it finishes.
| L13 | Scenes 14–16 (R-997-7): snow-pines, ants, shore | one Opus agent each, fresh branches | **snow-pines MERGED to main** (orchestrator's check: 317 tests green in release, only its folder, its test file and the registry line touched, a moonlit frame and an under-cloud frame looked at; bench 0.65–0.74 ms/frame, burn-in 28–35%). The orchestrator's read: the weakest of the set in stills — the pines are dark on a dark sky and show only as thin snow strokes, clear enough in the moonlit lull, hard to read as trees under cloud; a polish pass (a faint sky glow behind the stand, fuller snow pillows) is a candidate after her live look. **ants MERGED to main** (the agent's last steps were cut off by a tool-checker outage, so the orchestrator verified the pushed tip `bcb55e6` itself: the diff is only `Scenes/Ants/`, `AntsTests.swift` and the registry line, no file, process or network API in it; a frame looked at — banded earth, the shaft and chambers, ants in the tunnels, the mound, the lamp at the pointer; bench 0.10–0.13 ms/frame, burn-in ≤30%. NOT merged: birds and a butterfly, written but untested, left uncommitted in `~/dev/ambient-wt/ants` beside an untracked scratch test). **shore MERGED to main** (frames at noon and night looked at — banded water to turquoise shallows, the wet band, sun glitter, castles on the sand, green phosphorescent foam at night; both frames fell in a lull between waves, so the foam run-up itself is unjudged; bench 0.64–0.76 ms/frame, burn-in 17%). 348 tests green in release. ALL SIXTEEN NEW SCENES ARE ON MAIN |
| L14 | Settings follow-up (R-997-9, R-997-8): frame rate and pixel size changeable in the pane and applied live; a save writes only what she changed (a sparse user config — nothing she did not touch is frozen); FocusRule stands; banners never over the show | one Opus agent, branch `app-2` | **MERGED to main** (228 tests green in release). Frame rate (8–30) and pixel size (2–6 points, the picture's size shown) in the pane with a Default each, both applied live; a save writes only what differs from the default layer; a later file's scene entry now changes only the fields it carries (a deliberate layering change, two old pins updated); FocusRule unchanged; banners reasoned to land beneath the show (Notification Center's window at layer 21, the show at 1000) — not yet seen live. Her call left open: a value set back to the default is not pinned. Live look owed: stepping pixel size with the show up, a frame-rate change, one banner posted during the show |
| L15 | The install on the Pro (R-997-10) | orchestrator | DONE from main `14145da`: `/Applications/Ambient.app` build 100, signed with her Developer ID (no keychain prompt appeared), `~/Desktop/Ambient` links to it; NOT launched — the first live look is hers from the icon. Re-run after each merge she wants to see |
| L16 | Test time: the full DEBUG `swift test` now takes about 8 minutes (the 20-minute burn-in runs per scene); release takes 15 s. A tidy to make the debug run short, or to make release the documented loop | — | owed, with the ladder |

## §10 The ladder (opened 2026-11-16, after the last scene merged)

The diff from the seed (`454d224`) to main is about 47,000 lines, most of it the sixteen scenes — more than one cold reviewer can read. So the ladder is scoped, and the scoping is recorded here rather than done silently:
- **Round 1, cold review (Opus; no editor seam, custody or `Sync/` exists in this repo):** everything that is NOT a scene — `Sources/AmbientKit/*.swift`, `Sources/AmbientKit/Host/`, `Sources/Ambient/`, `Sources/AmbientRender/`, the icon tool, `bin/ambient`, `Package.swift`, `README.md`, `ambient.json`, `notes/vx-531-activation.md` and their tests. The prompt is Variorum's `notes/REVIEW_PROMPT.md` — the author's sentence verbatim and its rules unchanged; only the standing-context anchors are this repo's (this plan and the README stand where AppSpec and the phase plan stand there).
- **The scenes** get the orchestrator's soak instead of a line review (they are leaf drawing code; what can hurt is a crash, a leak or a slowdown over hours): every scene run headless for two simulated hours with the scripted pointer at the Pro's size and the Air's, watching for a crash, memory growth and frame time. Results land here.
- Findings and dispositions land in this section before any fix agent sees them.

### §10.1 Round 1 — findings and dispositions (Opus cold reviewer, 2026-11-16; main at `9316588`)

Clean bill, in the reviewer's words: koi byte-identical (every pinned hash recomputed on an extract of the seed, release and debug); the vendored stage fixture identical to Variorum's; 348 tests green, no warnings; rails 3 and 4 hold (no taps, no assertions, no posted events; the network only in `WeatherService`; scenes use no file, network or `Date()` API); `KeyRule` pinned across 128 key codes; weather off by default, the URL pinned to the one-decimal spot, the 15-minute rule kept across launches; the sparse config round-trips; the Director's `frame32` bit-exact for 1-bit scenes; the live pixel-size swap's retains balance; the VX-531 note's SDK quotes match the headers; §3.1 implemented as written.

| # | Sev | Finding | Disposition |
|---|---|---|---|
| F1 | BLOCKER | The pane's pixel sizes (2–6) reach scene sizes no test covers (Pro 864×559…288×187, Air 735×478…245×160) and `ants` traps there: `AntColony.swift:152` "no ground for a nest" — 25 of 25 seeds at 245×160, 2 of 25 at 288×187. Setting pixel size 6 on the Air with ants up (or rotating into it) kills the show. The reviewer soaked all 17 scenes at every pane size on both screens: only ants fails. | CONFIRMED (the mechanism is traced and reproduced). Fix: a registry-wide pin — every registered scene built and stepped with the scripted pointer at every size the pane can reach on both screens (red on old); ants falls back to a smaller nest instead of trapping. |
| F2 | MAJOR | README rail 2 and "Variorum's `Tools/stage` hook stops an icon-opened show too" claim a synchronous stop that does not exist: the hook and the coordinator's pre-GO check look for `StageAmbient`; Variorum's legacy `Tools/ambient off` would say "wasn't running" and remove a live Ambient's state file. Ambient.app is already installed on the Pro, so an icon-opened show is invisible to the coordinator and goes only by its own 0.25 s poll, handing focus to the app that was frontmost before it. | CONFIRMED. README says what is true now (fix batch). L7 (the Variorum side) moves up: it is the next batch after the fixes, and the coordinator is told of the gap today. At L7 a `StageClaimTests` probe pins that `stage claim` stops a process named `Ambient`. Also for L7: on a stage-claim exit the show must not pull focus back (the walk's app keeps it). |
| F3 | MINOR | `refuse("already running")` clears the state file of the instance still running (`Host.swift:57`, inherited from the seed). | CONFIRMED. Fix: the state file is removed only by the process its `PID=` names; the rule moves into AmbientKit and is pinned. |
| F4 | MINOR | Turning OFF the incoming scene during a dissolve still lands it for its full minutes (`Host.swift:274`). | CONFIRMED. Fix in the Director (a config change re-picks when the current or incoming scene is no longer playable), pinned in `DirectorTests`. |
| F5 | MINOR | `Canvas.line` and `Canvas.ring` trap on non-finite input and spin on huge input; `ColorCanvas.line` guards both. | CONFIRMED. Fix: the same guards; finite inputs unchanged (the koi pins prove it); pinned. |
| F6 | MINOR | `rotationFiresOnTheClockButNotWhenStaying` and `aHugeGapIsCapped` still use the registered catalog at 144×94, where ants traps; the ledger's "the remaining registry-dependent Director tests were pinned" overstated it. | CONFIRMED (the orchestrator's own miss). Fix: `catalog: koiOnly`; after F1 the registry is safe at that size anyway. |
| F7 | MINOR | README rail 6: "nothing is allocated per frame and Core Animation never re-renders" does not hold — a `CGImage` and its provider are made per frame, and frames are now tagged sRGB, not the screen's space. Cost SPECULATIVE. | ACCEPTED as a wording fix now; WindowServer CPU is measured at the live look (L5) for one 1-bit and one colour scene, and the tagging is revisited only if it costs. |
| F8 | NIT | `bin/ambient install` replaces ANY symlink at `~/Desktop/Ambient`. | Fix: only when it points at the installed app or dangles. |
| F9 | NIT | Doc drift: `Rails.swift:46` comment; README's "files it writes"; rail 7's focus claim on icon-door refusals; the pane footer's "Space shows the next scene" while the pane holds the keys. | Fix the wording in each place. |
| F10 | NIT | `AmbientRender`: duplicated scene-size rule, a negative `--seconds` traps, the gallery's buffer never freed; `Director.frame` now only test-used; `Door` sits in `PaneRules.swift`. | Fix the first three; the last two recorded, left. |
| F11 | NIT | The icon door saves sparse over the bundle's `ambient.json`, the command road over the repo's; if they drift, a save from one door can drop a value set from the other. | Recorded, no change: both are the same file at install; revisit if the default ever changes between installs. |
| F12 | NIT | The pane says weather "sends nothing else", but URLSession's default headers (Accept-Language) go with the request. | Fix: a fixed `Accept-Language` so nothing about her Mac rides along, and wording that is exactly true; pinned on the request the rule builds. |

### §10.2 The scenes' soak (orchestrator, 2026-11-16; main at `9316588`, headless, the scripted pointer on)

Each scene held alone (`--stay`) at 576×373 for ten simulated minutes and again for two simulated hours; peak memory and frame time compared. (A first pass forgot `--stay`, so its "two-hour" runs rotated through every scene: 34 such runs at 576×373 and 490×319 — 68 simulated hours of rotation and dissolves — no crash, peak memory 23–29 MB.)

- **No crash** in any scene, either length. **No leak:** every scene's peak memory after two hours equals its ten-minute peak to the megabyte (12–20 MB), ants +1.
- **Frame time at two hours (ms, offscreen; the Pro's load average was still 7–25 from another session, so these read high):** city 0.12, ants 0.11, bonsai 0.13, life 0.26, koi 0.45, valley 0.46, jellyfish 0.51, rain 0.53, murmuration 0.57, shore 0.62, koi-ripple 0.65, snow-pines 0.67, sand-garden 0.68, night-sky 0.74, fireflies 0.91, lighthouse 0.92, **koi-color 1.22** (1.04 at ten minutes; its agent measured 0.84).
- **Read:** koi-color is the one scene over §4's rough 1 ms bar in these runs, with fireflies and lighthouse just under. None is alarming offscreen; rail 6 is about cost ON SCREEN, so the three are measured there at the live look (L5), and koi-color gets a performance pass if it shows.
- The reviewer's own soak (15 simulated minutes, two seeds, every pane size on both screens) is what found F1; after the fix its registry-wide size pin keeps that covered.

## §11 The overnight run of 2026-11-15 → 16 (PROVISIONAL-and-continue; she returns in the morning)

Her words at the sitting's end: "where are things at right now going into the overnight? are you going to ask the coordinator for more stages? is it an issue that the load average was high? I want the coordinator to be able to use and test this skill before it's merged / changed. i'm excited to see all of the items once I do watch it. run provisionally overnight - i'll return in the morning."

- R-997-12 (verbatim): "I want the coordinator to be able to use and test this skill before it's merged / changed." So the Variorum side (L7) is BUILT on its branch and a PR is OPENED, never merged overnight; the coordinator (`nov12`) trials it from the worktree; the merge is hers.
- The order: (1) round-1 fixes merge, then round 2 re-reads them; (2) L7 is built and cold-reviewed on `vx-997-ambient-app` (Variorum) and `l7` (here); (3) the live look (L5) under a stage window from `nov12`; (4) a polish pass on snow-pines (the orchestrator's read in L13) on its own branch, merged only if the frames are plainly better; (5) the morning handoff, `notes/handoff.md`. Held for her: the L7 merge, the Air, every taste call.

### §11.1 The L7 brief (one implementer, both repos, one acceptance unit: "the coordinator's road drives the new app")

Worktrees: Variorum `~/dev/variorum-vx-997` (branch `vx-997-ambient-app`); this repo `~/dev/ambient-wt/l7` (branch `l7`). Variorum's own rules bind there (its `CLAUDE.md`: commits `VX-997: …` with no trailers, the repo is PUBLIC so every word is public copy, the pre-push guard is never bypassed, nothing is pushed to `main`).

Variorum side:
1. `Tools/ambient` becomes a thin door: it finds the Ambient command (`$AMBIENT_HOME/bin/ambient`, default `~/dev/ambient/bin/ambient`) and execs it with its arguments, so `Tools/ambient on|off|status|next|list|log|build` keep working from `~/dev/variorum` exactly as the coordinator types them. Where the command is missing it prints one line saying where Ambient lives and how to get it, and exits non-zero (`status` prints `OFF` and exits 0, as ever). The header comment says what it now is.
2. `Tools/stage`: the ambient hook stops a process named `Ambient` (and a lingering `StageAmbient`, for the changeover) before a non-`HOLD:` claim returns. Its two guards stay: it acts only when `$HOME/.variorum/ambient.state` exists, and it always returns 0. Nothing else in `Tools/stage` changes.
3. `Tools/StageAmbient/` is removed (R-997-1: Variorum keeps only the thin command); the old record `notes/plans/fixes/vx-458-stage-ambient.md` stays as history.
4. `.claude/skills/stage-coordinator/SKILL.md`: every place that names the ambient now says what is true — the process is `Ambient` (`pgrep -x Ambient`); it no longer leaves at her touch: only Esc ends it, Space is the next scene, brightness and volume never end it (R-997-2); it still leaves by itself on any claim that is not `HOLD:`; `on` still refuses while she is at the Mac; there are seventeen scenes and a settings pane (`⌘,`). Keep the skill's voice and length; change only those lines.
5. The record `notes/plans/fixes/vx-997-ambient-app.md`, opening with FOR A LATER READER (the mechanism as settled, one pointer per piece, her rulings by id, the evidence lines, the open items), and `notes/plans/fixes/vx-997-coordinator-trial.md`: the steps the coordinator runs from the worktree to try it before the merge — `~/dev/variorum-vx-997/Tools/ambient status|on|off`, a claim through `~/dev/variorum-vx-997/Tools/stage` under a throwaway `HOME` to see the hook stop a fake `Ambient`, and what to report.
6. Any other place in Variorum that names `StageAmbient` or `Tools/StageAmbient` (grep) is updated or left with a reason; `Tools/canon-size` is not touched by this.

This repo's side (after `git merge origin/main`, so the round-1 fixes are underneath):
7. `Tests/Fixtures/stage` is refreshed from the Variorum branch's `Tools/stage`, and `StageClaimTests` gains the probe F2 asks for: under a throwaway `HOME` with a state file, `stage claim` with a non-`HOLD:` reason stops a stand-in process named `Ambient`, and a `HOLD:` claim leaves it alone. Red on the old fixture.
8. `README.md` says the synchronous stop is real once the Variorum PR merges, and names the PR.

Evidence the batch owes: `swift test -c release` green here; in Variorum, the hook proven with fakes under both `en_US.UTF-8` and `C` locales (the VX-458 lesson: bash 3.2's `printf %q`), `bash -n` on both scripts, and the trial note walked once by the implementer itself with fakes. Headless only: never launch the app, never claim the real stage, never run `bin/ambient on|install`.

### §11.2 L7 as built (implementer's report verified in part; the cold review reads the rest) and the orchestrator's rulings on its doubts

Built: Variorum `vx-997-ambient-app` — the thin `Tools/ambient` (`7ad00c352`), the hook (`b55eafd56`), `Tools/StageAmbient/` removed (`088938309`), the skill (`2fe2ddfa9`), the record and the coordinator's trial note (`541013a30`, `3412cdab0`); here, branch `l7` at `d536e63` — the fixture refreshed and seven hook tests (red on the old fixture: the four stop tests). Piece 8 (this README's line) held until `fix-1` lands, since both rewrite the same sentences.

- **The hook stops by PID, not by name** (the implementer's own choice): it ends only the process this HOME's `ambient.state` names, and only while that process is called `Ambient` or `StageAmbient`. RULED: kept. It is stricter than the brief's "a process named Ambient" and it is what keeps a throwaway-HOME probe from ending the real show.
- **The door's missing-command line printed the app repo's clone URL** into Variorum, which is public. RULED: no URL there — it says the app lives in `~/dev/ambient` (its own repo) and that `AMBIENT_HOME` points elsewhere. Sent back to the implementer.
- **The hook ends the show with TERM, which the app treats as `off` and so hands focus back** — against F2's "a claim leaves focus where it is". RULED: app-side, added to the round-1 fix batch as F2b: on TERM (or any exit) while a foreign claim stands, the show leaves without pulling focus. Sent to the fix agent.
- **L12's drift check is not built**, by decision: while the Variorum PR is open the fixture and Variorum main differ on purpose, so a check against main would be red for the wrong reason. The fixture is refreshed by hand whenever `Tools/stage` changes; the record says so.
- A stand-in that ignores TERM took about 4.5 s to clear on a loaded machine (the hook's KILL fallback). Recorded; the real app honours TERM in about 0.2 s.

### §11.3 The coordinator's trial (nov12, 2026-11-16 03:45–03:48, from `~/dev/variorum-vx-997`; steps 1–3 as written, step 4 at the live look's GO)

Its own hold and `stage.log` untouched throughout.
- **The door:** `status` → OFF, exit 0; `help` → Ambient's usage, exit 2; with `AMBIENT_HOME=/nonexistent`, `off` → the AMBIENT MISSING line, exit 1, and `status` → OFF, exit 0.
- **Real on/off under its `HOLD:`** (the first time the new app ran on the Pro's screen; nobody watching): `on` → "AMBIENT ON — RUNNING scene=valley pid=1282", about 51 s including the first build; `next` → dissolved to koi; `off` → "AMBIENT OFF (stopped pid 1282 in 383 ms)"; the log read `ON door=command stage=hold who=nov12 return-to=Ghostty · NEXT · SCENE koi · OFF signal TERM (up 15.8 s, return-to=Ghostty)`; a second `off` → "wasn't running", exit 0. So VX-531 did not bite from a coordinator's shell on this run (activation was granted with Ghostty frontmost).
- **The hook, sandboxed, both locales:** a `HOLD:` claim left the fake Ambient up; a walk's claim stopped it before returning.
- **Its read of the skill:** the changed lines match what it saw. Four suggestions, each taken into the L7 fix round:
  1. The pre-GO check should keep `pgrep -x StageAmbient` beside `pgrep -x Ambient` until the old `.build` is gone (the hook still handles both names).
  2. One clause saying the first `on` after a source change builds the app and can take about a minute.
  3. The road launches `~/dev/ambient/.build/Ambient.app`, her icon `/Applications/Ambient.app`; both run as `Ambient`. The skill's "the same process" must say same NAME and rules, not the same bundle.
  4. The touch-dismiss rule is gone (R-997-2): the coordinator can no longer read "she touched the Mac" from the show being gone. Fine as written; one line for her in the handoff.

### §11.4 L7's cold review (opus-reviewer, 2026-11-16; Variorum `0286e0d00`, here `l7` `d536e63`) — findings and dispositions

No BLOCKER, no MAJOR. Clean bill: the door probed under a throwaway HOME in both locales (arguments intact, exit codes passed through, the missing-command lines); the hook stops only the pid the state file names while it is called `Ambient`/`StageAmbient`, red on old reproduced by the reviewer, the claim always exits 0, a CRLF, garbage or dead pid stops nothing; the fixture byte-identical to the branch's `Tools/stage`; 355 tests green on `l7`, a trial merge of `l7` with `fix-1` clean; the trial note's step 3 run verbatim; no functional reference to `Tools/StageAmbient` left; the skill's lines checked against the app's code.

| # | Sev | Finding | Disposition |
|---|---|---|---|
| M1 | MINOR | The new tests' stand-ins are processes named exactly `Ambient` — the name every by-name road keys on. During a suite `pgrep -x Ambient` saw up to 8 of them (one for ~5 s): `on` says ALREADY ON, `off` can SIGKILL the tests' stand-ins, the coordinator's pre-GO check trips, README rail 1 is false. | CONFIRMED. Fix: stand-ins end on their own clock (seconds); `bin/ambient`'s `pid_of` trusts the state file's live pid first and falls back to the name only when there is no state file; README rail 1 and the skill's pre-GO line say a by-name hit that is not the state file's pid can be a test stand-in for a few seconds. |
| M2 | MINOR | The trial note's step 4 passes with or without the hook (the app's own poll quits it in ~0.4 s); and between step 2 and the merge, main's old `Tools/ambient off` would remove a live Ambient's state file. | CONFIRMED. Fix the note: the claim and the check in one command, the expected `OFF signal TERM` line and its race named, and "until the merge, every `off` of a real Ambient goes through the worktree's door". The coordinator is told before it runs step 4. |
| M3 | MINOR | Removing `Tools/StageAmbient/.gitignore` leaves the old `Tools/StageAmbient/.build/` (111 MB) untracked and UN-ignored on main after the pull: `release.sh` refuses a dirty tree, and a careless add would publish old binaries. | CONFIRMED. Fix: a root `.gitignore` line for `Tools/StageAmbient/` (a belt for every clone), AND the merge-in step removes that folder on the Pro before the pull, after checking no `StageAmbient` runs. |
| M4 | MINOR | `Tools/ambient on` now builds in `~/dev/ambient`, the clone where merges and suites run; SwiftPM's lock makes the coordinator's `on` wait silently behind any other build there. | CONFIRMED, and answered at its cause — PROVISIONAL **P-997-4**: the command road runs the INSTALLED app (`/Applications/Ambient.app`, when it is there and is ours) and builds from the repo only when nothing is installed or `build` is asked. One bundle for both doors (the coordinator's suggestion 3), no first-`on` build (its suggestion 2), no lock to wait on; what runs is what `install` last put there. |
| M5 | MINOR | F2b (the show reads the stage as it leaves) depends on the hook sending TERM only AFTER the claim is on disk; true today, stated nowhere. | CONFIRMED. A comment line in the hook naming the order and why, and a guard pin in `StageClaimTests` (a TERM-trapping stand-in asserts the claim was on disk) — a regression guard, green today, labelled so. |
| M6 | MINOR | The record lags two rulings (L12's hand refresh; F2b built on `fix-1`), and nothing in `Tools/stage` says where its only pin lives. | CONFIRMED. Update the record; one line in the hook comment naming Ambient's `StageClaimTests` and its vendored copy. |
| M7 | MINOR | The app repo's clone URL is gone from the branch tip but stays in seven pushed commits of a public branch (and in draft PR #8's refs); a merge commit makes them part of main's history. | HELD FOR HER (a history rewrite is author-only): accept it — it names her public handle and a repo name — or rewrite the unmerged branch before the merge. In the handoff. |
| N1 | NIT | "up to 3 s … then KILL" is 30 polls of `sleep 0.1` plus a `pgrep`; under load it stretched to 4.5 s. | Fix: a wall clock (`$SECONDS`), or the word "about". |
| N2 | NIT | The door's header lists `--allow-claimant` among what the coordinator types; the skill says it never does. | Fix: marked as the self-test flag. |

The coordinator's suggestions (§11.3): 1 taken (both names in the pre-GO line until the old build folder is gone); 2 and 3 answered by P-997-4, with the skill's words made exact; 4 goes in her handoff.

### §10.3 Round 1's fixes — MERGED to main `c74c35b` (branch `fix-1`, an Opus fix agent; 361 tests green in release, and in the agent's one full debug run)

Every finding of §10.1 applied as dispositioned, one commit each, the bug-class ones with a pin that was red (or trapped) on the old code: F1 `6fb03e4` (`SceneSizeTests.swift` — every scene at every pane size on both screens; ants plans a smaller nest on small pictures and falls back to a hand-built burrow instead of trapping; frames at the standing sizes byte-identical to before), F2 `aa81117`, F2b `5d7d562`, F3 `4d623b0`, F4 `2e8822c`, F5 `fab11cf`, F6 `52ecc0e`, F7 `3230278`, F8 `8edacf4`, F9 `60d0216`, F10 `9710359`, F12 `71a31cc`; F11 no change, as ruled. The orchestrator's check after the merge: the three sizes that trapped (245×160, 288×187, 144×94), three seeds each with the scripted pointer, all exit 0.

Noticed by the fix agent and not fixed (for round 2's batch): `bin/ambient`'s header comment still claims the hook stops the show synchronously (true only once L7 merges); `AmbientRender --skip inf` hangs; a pixel-size change during a dissolve away from a just-turned-off scene rebuilds on that off scene; the new size pin takes about 160 s alone in a debug run under load (L16).

### §10.4 Round 2 (a fresh Opus reviewer over `9316588..c74c35b`) — findings and dispositions. No BLOCKER and no MAJOR, so the ladder ends here; these fixes are read by the orchestrator line by line against each finding.

Clean bill, per round-1 finding: F1 red on old (the pin traps with the old ants swapped in), ants byte-identical at the standing sizes, no burrow at any real size across 300 seeds, no trap in any scene at eight further sizes; F2b reaches every exit; F3, F4, F5 pins red on old; F6–F12 as dispositioned; 361 tests green on an extract of the merge.

| # | Sev | Finding | Disposition |
|---|---|---|---|
| R2-1 | MINOR | A regression from F4's fix: she turns OFF the scene on screen, and within the dissolve steps the pixel size — the rebuilt Director starts on the off scene again and plays its full minutes (the host's old re-check after a rebuild was removed with F4). | CONFIRMED (the reviewer's probe: still on the off scene 300 s later). Fix: the rebuild rule in AmbientKit — a Director rebuilt for a new size starts on the current scene only if it is still on — pinned in `DirectorTests`, red today. |
| R2-2 | MINOR | `bin/ambient`'s header (printed by `help`) and README rail 7 still describe Variorum's hook and door as if L7 had merged. | CONFIRMED. The header is already reworded on `l7` (`0245e3d`); rail 7's sentence joins L7's own fix batch, since both live in files that branch rewrites. |
| R2-3 | NIT | README's "Files" paragraph reads as a guarantee, but until L7 merges Variorum main's old `Tools/ambient off` removes a live Ambient's state file. | Fix: one clause naming the gap until Variorum PR #8 merges. |
| R2-4 | NIT | `AmbientRender`: `--seconds 1e300` still traps; `--skip inf` loops forever. | Fix: both bounded (finite, not negative, at most a day) with the same refusal. |
| R2-5 | NIT | F12's code comment says the system adds "only" three headers, "the same from every Mac" — unverified. | Fix: the comment claims only what the pin proves. A capture of the real request is hers to ask for; none is made. |
| R2-6 | NIT | This plan's §2 rail 7 still read "focus handed back" without the F2/F2b exceptions. | Fixed in place above, by the orchestrator (its own record). |
| R2-7 | NIT | Round 1's clean bill said "no warnings"; a clean release build has one (`Scenes/Lighthouse/CoastSea.swift:428`, an unused `bay`). | Fix the warning; the record corrected here. |

### §11.5 L7's round 2 (a fresh opus-reviewer over the fix commits of both branches) — findings and dispositions. No BLOCKER and no MAJOR: L7's ladder ends here; these fixes get the orchestrator's line-by-line check.

Clean bill, per round-1 finding: M1 built (the four pins red with main's road swapped in); M2's step 4 is one command and its log lines match the app's formats; M3's ignore line confirmed by `git check-ignore`; P-997-4's `launch_choice`, `which` and `bundle=` built and pinned; M5's guard red with the hook's order flipped; M6 in the record, the fixture byte-identical; M7 held, no URL added; N1, N2 done; 380 tests green on `l7` in one full run.

| # | Sev | Finding | Disposition |
|---|---|---|---|
| L2-1 | MINOR | The script stand-ins race their own startup: `standIn` returns when `pgrep` sees the name, before bash has set its `trap`; a TERM that lands first kills it by default action — the M5 guard goes falsely red (seen once in 12 group runs under load), and the "ignores TERM" tests pass or fail for the wrong reason. | CONFIRMED (the reviewer's injection reproduces it). Fix: a readiness handshake — each script stand-in writes a marker after its `trap`, and `standIn` waits for it. |
| L2-2 | MINOR | The skill on the Variorum branch describes `l7`'s road (P-997-4), but `~/dev/ambient` is still on main's road, the coordinator's trial ran main's road, and nothing names the merge order. | CONFIRMED. `l7` merges to this repo's main FIRST (tonight, after these fixes); the order is named in the Variorum record, the trial note's "At the merge" and PR #8's body; the coordinator is asked to re-run trial steps 1, 2 and 4 on the merged road, expecting `bundle=installed` and no build. |
| L2-3 | NIT | With no state file, the road's fallback accepts ANY process named `Ambient` running from a path ending `Ambient.app/Contents/MacOS/Ambient` — including a test's sandbox bundle, for ~0.4 s per suite run; rail 1 and the skill word the stand-ins three different ways. | Fix: the fallback accepts only the two bundles the road itself launches (installed, repo); the tests reach their sandbox bundle through an explicit override; rail 1 and the skill line say one thing. Pinned (red today). |
| L2-4 | NIT | A stale state file naming a REUSED live pid (after a crash, the hook's KILL path or a reboot) is trusted forever and switches the fallback off; `on` can then report "it did not stay up" though the show comes up. | Fix: a state file counts only while its pid is a live `Ambient`/`StageAmbient`; the test that documented the opposite changes with it. Pinned. |
| L2-5 | NIT | `build` and `list` were not adjusted for P-997-4 (a wrong "in use" message; `list` reads the repo's config, not the installed bundle's that `on` runs). | Fix both: the in-use check asks which bundle is running; `list` reads the config `on` would run and says which. |
| L2-6 | NIT | Drift: the Variorum record's FOR A LATER READER (piece 8 still "HELD"; round 2's pieces missing; P-997-4 not marked PROVISIONAL); the `Tools/StageAmbient` removal step's reason is stale (the same merge brings the ignore line — the real reason is 111 MB of old binaries, and it is safer AFTER the pull); `Sources/Ambient/main.swift:7` still says a process named Ambient is always the show; the trial note's "(the first on builds Ambient)" and its step-4 order unexplained; this plan's §11 dates a day ahead; README rail 7 and the Files clause (R2-2, R2-3). | Fix each where it lives. The plan's dates are corrected above by the orchestrator (its own slip: the night is 2026-11-15 → 16). |

### §10.5 Round 2's fixes — MERGED to main (branch `fix-2`; 364 tests green in release, a clean release build prints no warning). THE APP'S LADDER IS CLOSED.

The orchestrator read the source diff line by line against each finding (the final round's rule): R2-1 `910fe76` — `Director.rebuilt` keeps the scene on screen only while the config still plays it, else picks from what is on, leaving it out; `Host.rebuildPicture` is one call to it; the pin was red on old (18 issues), with two neighbour pins (the incoming scene turned off; nothing off). R2-3 `ed421db` — the "Files" clause. R2-4 `5ea9625` — one helper bounds `--seconds` and `--skip` (finite, 0 to a day). R2-5 `9313b65` — the comment claims only the pinned request. R2-7 `cca89e4` — the unused `bay` gone, the lighthouse's frames byte-identical.

Noticed and left, recorded: README's pane paragraph still says a new pixel size keeps "the same scene" (now: unless she has just turned it off) — handed to L7's fix batch, which is editing README; one scene traps at 64×40 through `AmbientRender`, far below any size the pane or a screen can reach (the registry-wide size pin covers the reachable range) — not chased.

### §11.6 L7's round-2 fixes — `l7` MERGED to this repo's main `b0c5c17` (385 tests green in release, no warning; build 262 installed on the Pro). L7's LADDER IS CLOSED; Variorum's PR #8 stays a DRAFT, unmerged (R-997-12).

The orchestrator read the road's lookup and launch code on the branch before merging (`state_pid`, `pid_of`, `road_bundle`, `launch_choice`, `bundle_of`, the whole `on`): a state file counts only while its pid is a live `Ambient`/`StageAmbient` (L2-4); with none, only the installed app's or the repo bundle's executable counts (L2-3), the tests' sandbox bundle reached only through `AMBIENT_TEST_BUNDLE`; `on` runs the installed app when it is ours and builds the repo's only otherwise (P-997-4). L2-1 `8f5c657` (the readiness handshake; red on old by the reviewer's injection; the stage groups 15 runs green in a row), L2-3 `1844bd5`, L2-4 `070527c`, L2-5 `7faaceb`, L2-6 and R2-2 `d0628c4`; Variorum side `6497432d0`, `faa6c7d4d`, `383f88f0a`. After the merge: `bin/ambient which` → `installed /Applications/Ambient.app`. The merge order L2-2 asks for is now satisfied (this repo's main carries the road the Variorum skill describes) and is written into PR #8's body.

Noticed and left: README's "Files" sentence "never by `bin/ambient` while the process it names is alive" is loose since L2-4 (a state file naming another program is now removed); `Sources/Ambient/main.swift`'s header line about activation does not name the focus exceptions. Both wording, for the closeout's README pass.

## §12 The live look (L5) — 2026-11-16 05:40–05:50, the Pro's built-in screen, claim `vx-997` granted by `nov12`; main `4563b28`, the installed build 262

The orchestrator's own walk (the acceptance evidence for the app batch): the show raised through the command road with the self-test flag, keys and pointer posted as real HID events, window-scoped captures kept local (the session's scratchpad, outside every repo), nobody at the Mac.

**Held, as built:**
- **Up:** `bin/ambient on --allow-claimant vx-997 --min-idle 0 --scene koi-color --stay` from a background shell → `AMBIENT ON … bundle=installed` in 0.5 s; the window at layer 1000 over the whole screen, Ambient frontmost, the system cursor hidden (`CGCursorIsVisible` 0).
- **Keys (raw key events):** `a`, Tab, Return, `k` swallowed, the show up; Space dissolved koi-color → city although the show was started `--stay`; `S` and `⌘,` each opened the pane (a window at layer 1001, cursor shown); Space with the pane open changed nothing; Esc closed the pane and the cursor hid again; a second Esc ended the show — `OFF esc (up 229.4 s, return-to=Ghostty)`, cursor back, Ghostty frontmost.
- **Pointer:** a click at a screen point drew its ripple rings and the dragonfly exactly there, and the koi near it fled (the capture).
- **The pane on screen:** calm and native; scenes with minutes and switches; Picture (frame rate, pixel size with the picture's size); Weather off, "Off. Nothing leaves this Mac."
- **Live pixel size:** the stepper took it 3 → 4 (`PICTURE 4 points a pixel, 432x280, scene=koi-color afresh`) and back; the show never left the screen; her config file read `{ "pixelScale" : 4 }` and then `{}` — the sparse save, seen working. Nothing of hers was left changed.
- **The icon door under a walk's claim:** `open /Applications/Ambient.app` showed "The stage is in use — vx-997 holds the stage: … Ambient stays off until the stage is free." with the app's icon, logged `REFUSED stage claim who=vx-997`, and exited on OK.
- **Off:** `bin/ambient off` in 174–302 ms, five times.
- **The coordinator's road (nov12's re-run, 05:40):** `Tools/ambient on` from the Variorum worktree instant with `bundle=installed`; step 4 passed by the HOOK — `OFF signal TERM (… return-to=- (stage claim who=coord-for-vx997 …))` — so F2b's "no focus pulled back under a claim" is seen live too.
- **VX-531:** `on` from a background shell came up every time (five here, three in nov12's trial), Ghostty frontmost each time. The condition the bug was filed under — the Debug Variorum app frontmost with a sheet open — was not recreated, so the ticket stays open with this as evidence, not closed.

**CPU on screen (rail 6), `ps` cputime over 45–60 s, % of one core:** koi 4.2 (the old host measured 3.8) · city 5.5 · fireflies 7.0 · koi-color 8.7 · lighthouse 9.9; RSS 77–86 MB. Taken while another session's simulator and this effort's own render agent kept the load average between 4 and 68, so they read high, and the WindowServer column is noise (15% with the show OFF, 8–11% with it on). Read: every scene is under a tenth of one core; koi-color and the lighthouse are the two worth a performance pass, neither urgent.

**Not proven here, said plainly:**
- **Notifications:** one test banner was posted; no window sat above the show (front to back: Ambient at layer 1000, nothing over it). Whether the system actually drew that banner underneath, or suppressed it, was not established.
- **Brightness and volume keys:** synthetic media-key events left the show up; that the real keys change the brightness with the show up is hers to see (they are handled below the app, and nothing in the app taps them).
- **The refusal alert and the keyboard:** a Return meant for the alert did not dismiss it (the alert was not the key window; Ghostty was frontmost), and the click on OK did. Whether a hand at the keyboard can dismiss it with Return was not established.

**Found:**
- LIVE-1 (minor): while that refusal alert is up, `bin/ambient status` says `RUNNING scene=? pid=…` — the alert's process runs from the installed bundle with no state file, so the road's fallback takes it for the show. A ticket.
- LIVE-2 (walk tooling, not the app): cliclick's `kp:esc` is not seen by the app as Esc (three presses did nothing; a raw key code 53 worked at once). Walks drive this app with raw key events.
- LIVE-3 (the orchestrator's slip): that one Return was posted while Ghostty was frontmost and may have landed in a terminal as an empty Enter; the coordinator was told at release.
- The Weather section shows a default latitude/longitude (40.7, −74.0) while off; it is a placeholder, sent nowhere. Hers to replace with her own if she turns weather on.

### §11.7 The snow-pines polish — MERGED (branch `polish/snow-pines`, an Opus agent; 385 tests green in release)

The orchestrator looked at the agent's before-and-after sheet under cloud (three seeds, two sizes): before, scattered diagonal strokes; after, dark tiered pines with snow on every tier against a pale horizon glow — plainly better, the bar set for merging it. Changes: `SnowGlow.swift` (the overcast glows behind the stand, patches drifting with the cloud), fuller rounded snow on fewer, flatter tiers, the far ridge fading to grey in heavy snow, a wider slow camera swing, the cloud field sampled at a slant (the glow exposed dead-straight cloud edges). Burn-in 28–35% → 31–35% (the test's limit 50%); bench 0.65–0.74 → 0.62–0.72 ms/frame. One test changed, with reason: `theBreathStirsTheFlakesAroundIt` now waits until it is snowing (its seed used to open snowing by luck). To judge live: about 7% of pixels lit under cloud, up from 2.5% — a busier sky. Only `Scenes/SnowPines/` and its test file touched.

### §12.1 The night's crash reports, classified (the coordinator's sweep found 22 `AmbientRender-2026-11-16-*.ips`; the orchestrator read the trapping frames)

None is from the installed app or the live look; all are the headless dev tool, run by the reviewers and fix agents to prove findings:
- `AntColony.planNest … precondition failure` (02:01–02:14): round 1's reproductions of F1, fixed in `6fb03e4`.
- `Double value cannot be converted to Int` in `main` (04:46, 05:00:44): the `--seconds 1e300` probes of R2-4, fixed in `5ea9625`.
- `CityLayout.paintBuilding — Range requires lowerBound <= upperBound` (05:00:46): this is the "one scene traps at 64×40" of §10.5 — the city, at a picture smaller than anything reachable (the config clamps pixel size to 16, which is 108×70 on the Pro and 92×60 on the Air, and round 2's reviewer ran every scene clean at 92×60). Recorded, not chased.
- Three `Ambient-…-0324*.ips` "Code Signature Invalid": the first hook tests' unsigned stand-ins, before they were re-signed. Benign.

**2026-11-19 — the Variorum branch rewritten at her word.** She asked for the clone address to be fixed before the merge ("i feel like you should fix that"), so `vx-997-ambient-app` was rewritten and force-pushed: one line of `Tools/ambient` reworded in its seven early commits, the tip's tree unchanged. Every Variorum commit id cited in this file is now the rewritten one. Also hers the same day: "the weather source is fine" (P-997-1 stands).
