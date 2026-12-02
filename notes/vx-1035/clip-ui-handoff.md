# VX-1035 — X2b, saving a clip to a movie file: the unit's record

Branch `vx-1035/clip-ui`, worktree `~/dev/ambient-wt/v2/clip-ui`, cut from main `2c7e815` (X2a merged). One Opus implementer, headless throughout: the window app was never launched. The acceptance unit: "from the panel she saves a clip of a scene to ~/Movies/Ambient and gets a crisp, correctly sized movie; the same from the command line." Its proof on the real screen is the live look below (§8), which is the orchestrator's.

**Her words:** "i want a setting that also changes the speed at which the scene is progressed through - i love the seasons scenes, and their default time is actually good and should be kept, but i need to be able to speed it up to make screen recordings of it for social media easily and such." She picked "Save a clip to a movie file" (R-1035-6).

**State at the tip:** `swift build -c release` is clean from scratch with no warnings; `swift test -c release` is green, 723 tests in 67 suites (696 before this batch). No test wrote to her real `~/Movies/Ambient` (it did not exist after the full run). The STATUS block at the top of `Sources/Ambient/Host.swift` says the same in a few lines.

## 1. The tool: `AmbientRender --render-movie` (BUILT)

`AmbientRender --render-movie [OUT.mp4 | DIR/] --scene NAME [--seconds S] [--speed N] [--movie-fps 30|60] [--target 1080|2160|x1…x6|small|medium|large|4k] [--size WxH] [--seed N] [--skip S] [--clock HH:MM] [--parent PID]` — `Sources/AmbientRender/MovieRun.swift`, with its options in `main.swift`.

- **The simulation.** A real `Director` (`stay: true`, that scene) on `ClipHelper.config(config, for: plan)`: the clip's speed, and the frame rate set to the movie's, so ONE MOVIE FRAME IS ONE ORDINARY STEP OF THE SHOW'S OWN RULE — `step(dt: 1/fps)`, the scenes advancing `plan.simulatedSecondsPerFrame` (= speed / fps) in the Director's slices of at most 1/15 s, and the step's cap (`speed × 2 / fps`) never biting. The scenes' clock (`AmbientEnvironment.shared`, this process's own) runs at the same speed through main.swift's existing `advance` (`ShowClock`), exactly as `--speed` does for GIFs. `ClipPlan.simulatedSteps` (the pre-E1 road) is not used: the Director's speed rule is the show's.
- **Defaults:** 15 s (ClipPlan's), 30 fps, target x4 (Large, §2), speed the config's (`--speed` or, with `--user-config`, hers), seed 1 (the tool's standing dev-aid default; the panel and `bin/ambient clip` pass a fresh one).
- **Where it goes:** OUT replaces a file there (the caller named it — MovieWriter's header); a folder (a path ending in "/", or one that exists) or no OUT (`~/Movies/Ambient`) gets a free name (`ClipName`, never overwriting; the folder is made).
- **What it says:** `FRAME n/N` on stdout for the first frame, once a second of film, and the last; then `SAVED path`. Flushed per line (the panel reads it live). Grammar: `ClipLine`, pinned.
- **Refusals:** one line on stderr, `AmbientRender: …`, exit 2 (no scene, an unknown scene, `--movie-fps` not 30/60, a bad `--target`, a bad `--parent`). A movie that could not be written (a missing folder, the encoder, the disk): one line, exit 1. ClipPlan's clamping notes ("The length 0 s was raised to 1 s.") go to stderr as `AmbientRender: note: …`.
- **Cancel:** TERM, INT or HUP raise a flag read at every frame; the writer then removes its partial file and the scratch beside it; one line, exit 3 (`ClipLine.cancelledStatus`). `--parent PID`: the helper also stops that way once PID is no longer its parent (the show went without a word — a crash — and the helper was handed to launchd). SIGPIPE is ignored, so a reader that has gone cannot kill it before it tidies.
- `--user-config` now takes an optional FILE (Foundation finds her config from the account, not from `$HOME`, so `bin/ambient clip` names it from `$HOME`; bare `--user-config` is as before).
- `--size` now refuses a side below 1.

**Pins** (`Tests/AmbientKitTests/RenderMovieTests.swift` — the BUILT tool, run into a temporary folder; `swift test` relinks the tools, checked by mtime):
- `aClipIsTheSizeLengthAndFramesAsked` — exact stdout `["FRAME 0/60", "FRAME 30/60", "FRAME 60/60", "SAVED …"]`, empty stderr, no partial left; read back 288 × 188, 60 frames, 2 s, 30 fps.
- `aSpedUpClipIsTheShowsOwnSimulation` — the 8× movie's decoded luma against the show's own Director at 8× (mean error 0.0035 levels: bit-exact through H.264 at this rate) and against the same scene at 1× (15.4): the clip is the show's simulation at that speed.
- `aFolderGetsAFreeName`, `aRefusalIsOnePlainLineAndNothingIsWritten`.
- `aClipStoppedPartWayLeavesNothing` (TERM, INT, HUP) — **red on my own first build**: the signal handler was formed in a main-actor context, Swift's executor check trapped when it ran on the signal queue (exit 133, SIGTRAP), and the partial and its `.sb-` scratch were left. The handler is now set up in a nonisolated method (`StopFlag.listen`).
- `aClipWhoseShowIsGoneStopsAndLeavesNothing` — `--parent 1`: exit 3 after `FRAME 0/1800`, nothing left; its own parent named, it runs to the end.

## 2. The default size (BUILT, the ruling)

`ClipSize` (`Sources/AmbientKit/Host/ClipChoices.swift`): **Small** ×2, **Medium** ×3, **Large** ×4 — the largest whole multiple up to ×4 that H.264 takes (ClipPlan clamps `.sourceTimes(4)` down where it must) and **the default** — and **4K**, the largest whole multiple inside 3840 × 2160. The picture is the one the show draws now: this screen at the pixel size in force (`ShowGeometry.sceneSize`), so a clip looks exactly like the show.

| Picture | Small | Medium | Large | 4K |
|---|---|---|---|---|
| Pro 576 × 373 (3 pt) | 1152 × 746 | 1728 × 1120 | **2304 × 1492** | 2880 × 1866 |
| Air 490 × 319 | 980 × 638 | 1470 × 958 | **1960 × 1276** | 2940 × 1914 |
| Pro at 2 pt, 864 × 559 | — | — | 3456 × 2236 | 2592 × 1678 (smaller than Large here) |

**Pins** (`ClipChoiceTests`): `theSizesOnThePro`, `theSizesOnTheAir`, `everySizeAtEveryPixelSizeIsWholeAndTaken` (both screens, every pane pixel size: H.264 takes it, even sides, a whole multiple, Large always ×4), `theWordsAndTheTargets` (the words and `--target` values, both ways).

## 3. The helper inside the bundle (BUILT)

- **Layout:** `Ambient.app/Contents/MacOS/AmbientRender`, beside `Contents/MacOS/Ambient` (`bin/ambient`'s `assemble`, used by both `install` and `build`; the repo bundle's input stamp includes it). The app finds it with `ClipHelper.url(besideExecutable: Bundle.main.executableURL)`; where it is not there, the Clips tab says in one line that clips are unavailable and offers no Save button. (Under a bare `swift run` the tool IS beside the executable in the build folder, so clips work there too.)
- **Signing:** the helper is signed first, with the same identity (Developer ID with `--options runtime`, or ad hoc), then the bundle over it — inside out — and `install` now verifies `codesign --verify --deep --strict` (before and after the copy). The helper links only system libraries (`otool -L`; its only rpath is `@loader_path`).
- **Its name** is `AmbientRender`, never `Ambient`: `pgrep -x Ambient`, the state file and the road's fallback never see it.
- **The app runs it** through `ClipHelperRun` (`Sources/AmbientKit/Host/ClipHelperRun.swift`): `Process` at utility QoS (below the show's frames), stdout read line by line on a queue of its own, stderr to its end on another, `ended(status, stderr)` once both are done and it has exited; `stop()` is TERM. Its handlers are `@Sendable` and hop to the main queue themselves (§1's trap, avoided by construction). Arguments: `ClipHelper.arguments` — `--render-movie ~/Movies/Ambient/ --scene --seconds --speed --movie-fps --target --size <the show's picture> --seed <fresh> --parent <the show's pid>`.
- **Why a process** (the brief's ruling): the scenes read one process-wide clock; a render inside the app would race the live show or drag its day along. A process of its own has its own clock, cannot stutter the show, and is cancelled by ending it.

**Pins:**
- `ClipChoiceTests.theHelperIsBesideTheAppsExecutable`, `theHelpersArgumentsFromThePanelsChoices` (exact arrays), `theHelpersLines`, `aClipsDirectorRunsTheShowsOwnSimulation` (a probe scene: the clip Director gives exactly `frames × speed / fps` simulated seconds in slices ≤ 1/15 s, and stays on its scene with 0.06 s minutes), `thePanelsJobFromStartToEnd` (what the tab shows from the lines and the exit, incl. a cancel that came as the last frame was written: saved).
- `ClipHelperRunTests` — the panel's road, headless, against the built tool: `thePanelsRoadSavesAClip`, `thePanelsCancelLeavesNothing`, `aRefusingHelperIsAFailureInItsOwnWords`, `aMissingHelperCannotStart`.
- `CommandRoadClipTests` (an extension of `CommandRoadTests`, so it joins that serialized suite): `installPutsTheClipHelperInTheBundleAndItAllVerifies` — the real `bin/ambient install` into a throwaway HOME and prefix: the helper is there and executable, `codesign --verify --deep --strict` on the bundle and `--strict` on the helper pass, the Desktop link, and the bundled helper writes a movie.
  - **There were no install tests before** (the suite's header said it never runs `install`). Two hooks make one safe, set ONLY by these tests: `AMBIENT_TEST_BIN` (the build's products as `swift test` left them — no nested `swift build`, which would wait on the running test's own build lock) and `AMBIENT_TEST_APPLICATIONS` (the folder `install` puts Ambient.app in; then ad-hoc signing only — never her keychain — and no LaunchServices registration). The test was NOT run against the old script: it knows neither hook, so it would build and install into the real `/Applications`. By reading, the old bundle had no helper.
  - The Developer ID road (her keychain) is not exercised by any test; it signs in the same order. The orchestrator's next `bin/ambient install` is its proof (install itself refuses unless `--deep --strict` verifies).

## 4. The panel: the Clips tab (BUILT)

`Scenes | Settings | Clips` (`PanelTab.clips`; no key of its own — Tab/G and ⌘,/S are unchanged, `KeyRule` untouched). Files: `Sources/Ambient/ClipsTab.swift` (the face, 182 lines), `Sources/Ambient/ClipStore.swift` (the session's clip, 100 lines), wiring in `PanelModel.swift` (`clipPicture`, `clipScene`, `clipPlan`, `saveClip`), `Panel.swift` (the tab label), `HostPanel.swift`, `Host.swift`.

- **Scene:** "On screen: <title>" (the default: the scene on screen — or dissolving in — when Save clip is pressed) or any scene by name: a grid of buttons inside the panel, three columns, in the play order, the chosen one tinted. Not a menu.
- **Length:** 15 s · 30 s · 60 s · 2 min (segmented) and a field in seconds (1 s to an hour; nonsense changes nothing).
- **Speed:** the Settings tab's ½× … 32× steps (segmented), following the show's speed until she picks one; **As the show** returns to following (greyed while it already does; its help names the show's speed). Picking the show's own speed is "follow the show".
- **Size:** Small · Medium · Large · 4K (segmented), with the chosen movie's pixels beside the label ("2304 × 1492 pixels"). It follows the pixel size in force (change it in Settings and the Clips tab follows).
- **Frames a second:** 30 · 60.
- **One line** (the section's footer): "60 s of film showing 16 minutes of Valley" (`ClipChoices.summary`, pinned in `theLineSayingWhatWillBeMade`).
- **Save clip** → a progress bar, "Valley: 40%", **Cancel** → on success "Saved ~/Movies/Ambient/valley-2026-…mp4" (the full path in its help) and **Reveal** (help: "Shows the file in Finder and ends the show"); "Cancelled. Nothing was saved."; "Not saved: <the helper's own words>".
- **Reveal** calls `NSWorkspace.activateFileViewerSelecting`: Finder comes forward and the show ends by the standing focus rule. `FocusRule` is untouched.
- **The show is not disturbed:** Save starts the helper and returns; nothing activates, nothing touches the Director or the scenes' clock.
- **Closing the panel lets it finish:** `ClipStore` lives on the Host (like the thumbnails) and every panel opened later gets it back; the Clips tab's own label reads "Clips 40%" from whichever tab is open (`ClipJob.tabTitle`, pinned).
- **The show ending cancels it:** `Host.wrapUp` → `ClipStore.showEnded()` → TERM; the helper removes its partial. Logged at once (the show will be gone before the helper is). `--parent` covers a show that ends without a word.
- **One clip at a time:** Save is replaced by the progress row while one is written; the scene grid is disabled then.
- **Log lines:** `CLIP    started valley: 60 s at 16x, 2304x1492, 30 fps (helper pid N)`, `CLIP    saved PATH`, `CLIP    cancelled`, `CLIP    cancelled (the show ended)`, `CLIP    failed: …`.
- **No system window over the show:** no `Menu`, no menu-style picker, no file panel, no drag. The guard `NoSystemWindowsOverTheShowTests.nothingInTheAppStartsASystemDragOrOpensASystemMenu` now also forbids `NSSavePanel`/`NSOpenPanel`/`.fileExporter`/`.fileImporter`/`.fileMover`, and a new guard, `everyPickerDrawsInsideThePanel`, requires every `Picker(` in the app to carry a segmented or radio-group style (an unstyled Picker in a Form is a pop-up menu, at layer 101). Both green; nine pickers, all styled. The Scenes and Settings tabs are unchanged and their pins green.

## 5. `bin/ambient clip` (BUILT)

`bin/ambient clip NAME [--seconds S] [--speed N] [--size small|medium|large|4k] [--fps 30|60]` — no show needed. It runs the helper directly: the installed bundle's when `on` would run that bundle (P-997-4) and it carries one, else this repo's build (`build_products`), each with its own `ambient.json` and her config named from `$HOME` (her pixel size; her speed unless `--speed`). A fresh seed each time (bash `$RANDOM`). `--size` hands its word to the helper's `--target`, so the words mean exactly the panel's sizes (one mapping, `ClipSize`). FRAME lines go to stderr; the one stdout line is the saved path; the exit status is the helper's. Its own refusals (no name, a bad size word, a bad fps, an unknown flag) are one line and exit 2; the helper's (an unknown scene, a bad number) are its own one line and exit 2.

**Pins** (`CommandRoadClipTests`): `clipSavesAMovieWithNoShowUp` (a throwaway HOME whose config says pixel size 6: the movie is in that HOME's `Movies/Ambient`, exactly `ClipSize.small` of the picture the show draws on this screen at 6, 60 frames at 60; stderr exactly the two FRAME lines), `clipRefusesInOneLineAndWritesNothing` (eight refusals, exit 2, no Movies folder made).

## 6. README

The panel's three tabs; the Clips tab (what a clip is, each control, the helper and why, closing and quitting, the log words); `bin/ambient clip` and its paragraph; the helper inside the bundle and the signing order; `~/Movies/Ambient/` among the files written; `--render-movie` among the dev aids.

## 7. A real clip, rendered and looked at

`AmbientRender --render-movie … --scene valley --seconds 60 --speed 16 --seed 11` (the defaults otherwise: Large, 30 fps), on the Pro's own 576 × 373: **2304 × 1492, 1800 frames, 60.0 s, 113.5 MB, written in 14.7 s** (load average about 5). Decoded with AVFoundation and LOOKED AT: at 5 s a summer day — the tree in leaf, a rainbow, cumulus, the pond mirroring the sky; at 40 s (16 simulated minutes on) a snowy winter dusk — bare tree, frozen pond, falling snow, the fox at the bottom left. A 1:1 crop shows square 4 × 4 blocks, the dither intact and the fence posts' edges hard: crisp. The extractor was a throwaway in `.build/x2b/` (not committed).

## 8. THE WALK SCRIPT for the live look (the orchestrator's, under a held stage claim)

**Setup.**
- `bin/ambient build` from this branch (or main after the merge). Check the bundle first: `ls .build/Ambient.app/Contents/MacOS` → `Ambient AmbientRender`; `codesign --verify --deep --strict .build/Ambient.app && echo ok`.
- Raise it as at V1 (`--command --allow-claimant <claim> --user-config <scratch>/config.json`, scratch config `{}`), keys as raw key events. Tail `~/.variorum/ambient.log`. Note `ls -la ~/Movies/Ambient` before (it may not exist yet).
- Clips land in HER `~/Movies/Ambient` (Foundation's Movies folder is the account's, whatever `--user-config` says). They are hers; ask before removing any.

**A. The tab.** Tab (48) opens the panel; the segmented control reads `Scenes | Settings | Clips`. Click Clips. Expect, top to bottom: "Scene" — a tinted "On screen: <the scene on screen>" and 24 buttons in the play order, three columns; "The clip" — Length (15 s selected, the field 15), Speed (the show's speed selected, "As the show" greyed), Size (Large selected, "2304 × 1492 pixels" on the Pro at pixel size 3), Frames a second (30); the line "15 s of film showing 15 seconds of <title>"; then **Save clip**. Capture it. Note whether it fits in 700 × 680 or scrolls a little (the Form scrolls). No pop-up menu anywhere: click every control and check `CGWindowListCopyWindowInfo` shows no Ambient window at a layer below 1000 opening.

**B. The choices.** Click Valley; 60 s; 16× → the line reads "60 s of film showing 16 minutes of Valley". Click Small, Medium, Large, 4K: 1152 × 746, 1728 × 1120, 2304 × 1492, 2880 × 1866. Type 45 in the length field and Return: no length button selected, the line says "45 s of film …". Back to 60 s and Large. Click "As the show": the speed returns to the show's.

**C. Save, and the show undisturbed.** Choose Valley, 60 s, 16×, Large, 30. Save clip. Expect:
- the row becomes a moving progress bar, "Valley: N%" and **Cancel**; the tab label reads "Clips N%";
- the log: `CLIP    started valley: 60 s at 16x, 2304x1492, 30 fps (helper pid P)`;
- `pgrep -lx AmbientRender` shows P; `ps -o pid,ppid,pri,%cpu,comm -p P` names the bundle's `Contents/MacOS/AmbientRender` with the show as its parent;
- **the show keeps moving**: two or three captures a second apart while it writes, the picture changing smoothly; no `FOCUS`, `OFF` or `PAUSE` line; the show's own CPU (`ps -o %cpu -p <show pid>`) as before the clip;
- after about 15 s: "Saved ~/Movies/Ambient/valley-<yyyy-MM-dd-HHmmss>.mp4" and **Reveal**; the log `CLIP    saved /Users/…/Movies/Ambient/valley-….mp4`.
- Check the movie: `ls -la ~/Movies/Ambient` (the .mp4, about 100 MB, and NO hidden `.valley-….partial-…` files: `ls -la` shows dot files); `mdls -name kMDItemPixelWidth -name kMDItemPixelHeight -name kMDItemDurationSeconds <file>` → 2304, 1492, 60 (Spotlight may need a moment; else open it in QuickTime Player after the walk, or `bin/ambient`'s own tests' reader). Look at it: crisp square pixels, a year of the valley turning.

**D. Close the panel while it writes.** Choose Koi, 2 min, 32×, 4K; Save clip; at about 10% press Esc (the panel closes; the show stays). Wait 10 s; Tab, then the Clips tab: the label shows "Clips N%" (higher) or the saved line. The log ends with `CLIP    saved …koi-….mp4`.

**E. Cancel.** Start a 2-minute clip; at about 20% press Cancel. Expect "Cancelled. Nothing was saved.", the log `CLIP    cancelled`, `pgrep -x AmbientRender` empty within a second, and no new file and no partial in `~/Movies/Ambient` (`ls -la`).

**F. Esc ends the show mid-clip.** Start a 2-minute 4K clip; Esc (panel), Esc (show). Expect the log `CLIP    cancelled (the show ended)` just before `OFF     esc …`; `pgrep -x AmbientRender` empty within about a second; no partial file left.

**G. Reveal.** After a saved clip, hover Reveal: its help says "Shows the file in Finder and ends the show". Click it: Finder comes forward with the file selected; the show ends — the log `OFF     lost focus to Finder` — and focus stays with Finder (rail 7).

**H. The command road.** With no show: `bin/ambient clip valley --seconds 15 --speed 8` → `FRAME …` lines on stderr, then the path, the one line on stdout. `bin/ambient clip valley --size huge` → one line, exit 2. `bin/ambient clip valley --size 4k --fps 60 --seconds 5` → a 2880 × 1866 movie (on the Pro at her pixel size).

**I. The installed bundle (with V4's install).** `bin/ambient install` → "AMBIENT INSTALLED … signed with Developer ID"; `codesign --verify --deep --strict /Applications/Ambient.app && echo ok`; `codesign -dv --verbose=2 /Applications/Ambient.app/Contents/MacOS/AmbientRender` shows `Authority=Developer ID Application` and `flags=0x10000(runtime)`. From the icon, the Clips tab saves a clip (`ps -o comm= -p <helper>` is `/Applications/Ambient.app/Contents/MacOS/AmbientRender`).

**J. Optional — no helper.** A copy of the bundle with `Contents/MacOS/AmbientRender` removed (re-signed ad hoc: `codesign --force --deep --sign - <copy>`), raised the same way: the Clips tab shows "Clips are unavailable in this build: …" and no Save button.

## 9. PROVISIONAL, doubted, or for her

1. **The clip choices are for the session only** (the brief's PROVISIONAL): not in her config; they survive the panel closing, not the show ending. The tab's footer says so.
2. **The length's default is 15 s** (ClipPlan's default, the first button). For "social media", 30 s may be the better default — hers.
3. **A fresh seed for every clip** (the panel and `bin/ambient clip`), as the show takes one at every launch, so two clips of a scene differ. The tool's own default seed stays 1 (a reproducible dev aid).
4. **A clip starts from a fresh copy of the scene, at the true time of day**, not from the scene on screen as it stands, and not at the show's sped-up time of day: a seasonal scene starts at the beginning of its year — what "a whole year of the valley" wants. The other reading (continue the scene on screen) is not possible across processes without sharing state.
5. **"On screen" and the speed follow the show until she picks.** Once she picks a scene it stays picked for the session even as the show moves on.
6. **"Clips unavailable"** shows only where the helper is truly missing. Under a bare `swift run` it is beside the executable, so clips work there.
7. **"The footer or the tab shows it is still writing":** the tab's label ("Clips 40%"), visible from every tab. The panel's other footers are unchanged.
8. **A cancel in the last instant:** a TERM that lands while the writer is finishing (after the last frame) does not stop it — the clip is saved. At Cancel the tab then says Saved, rightly; at the show's end the log has already said `cancelled (the show ended)` and the movie is there.
9. **A helper killed outright** (SIGKILL) leaves its hidden partial file (`.<name>.partial-….mp4` and an `.sb-…` scratch) in `~/Movies/Ambient`. Nothing sweeps them. TERM, INT, HUP and a lost parent all clean up.
10. **The 4K size can be smaller than Large** at pixel size 2 (2592 × 1678 against 3456 × 2236): 4K means "fits a 4K frame". The pixels shown beside the size say what she will get.
11. **Whether the show truly never stutters** while a 4K clip writes is for the live look (§8 C). The helper takes one core for the scenes at utility QoS; the encoder is the hardware's.
12. **The Developer ID signing order** is unexercised by tests (§3); `install` verifies `--deep --strict` itself, so a failure would refuse, not install a broken app.
13. **Files outside the app agent's set, as the brief directed:** `Sources/AmbientRender/main.swift` (options) and the new `MovieRun.swift`. Nothing under `Sources/AmbientKit/Clip/` or `Scenes/` changed, nor `FocusRule`, `KeyRule`, the sparse-save rule or the rails. The new AmbientKit files are in `Host/`: `ClipChoices.swift`, `ClipHelper.swift`, `ClipHelperRun.swift`.
14. One doubt about the brief's words: "extend the existing install tests in CommandRoadTests" — there were none (above); the hooks are new.

## 10. Files this batch touched

- `Sources/AmbientKit/Host/`: new `ClipChoices.swift`, `ClipHelper.swift`, `ClipHelperRun.swift`.
- `Sources/AmbientRender/`: `main.swift`, new `MovieRun.swift`.
- `Sources/Ambient/`: new `ClipStore.swift`, `ClipsTab.swift`; `PanelModel.swift`, `Panel.swift`, `HostPanel.swift`, `Host.swift`.
- `bin/ambient`; `README.md`; this file.
- `Tests/AmbientKitTests/`: new `ClipChoiceTests.swift`, `RenderMovieTests.swift`, `ClipHelperRunTests.swift`, `CommandRoadClipTests.swift`; `BrowserRuleTests.swift` (the guard's file panels and the Picker-style guard).
