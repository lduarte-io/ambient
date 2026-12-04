# Ambient

Welcome to Ambient! This is an app I made just for fun, to have up while my agents are toiling
diligently away. I put a version of it on my website at [stargazing.tech](https://stargazing.tech)
if you'd like to check the designs out. I hope you enjoy it — I've found it very pleasant to have
up on my screen, I have fun seeing what each click does, and sometimes I still catch a little
detail I had never noticed before. I think all the scenes are perfectly lovely, but my favorite is
starlings at dusk. If you make your own cool scene, I'm interested in adding a "community scenes"
element, so go ahead and open a pull request.

xx Lillian

---

Living pixel scenes for the Mac's built-in screen: a koi pond, and the scenes that join it. Full
screen, quiet, alive for hours. It is two things in one binary:

- **an app she opens from its icon** — `/Applications/Ambient.app` or the shortcut on the Desktop; and
- **the stage coordinator's screensaver** — `bin/ambient on` while the coordinator holds Variorum's
  stage and nobody is walking or testing.

**New here?** Ambient is a small Mac app that fills the screen with slow, living pixel art you can play
with by mouse: twenty-five scenes, from a koi pond to a city through the year. Its author built it for her
own Mac and for the coding agents that work on it; "she" in this README is her. To run it, see
"Installing" below; fifteen of the scenes also run in a browser in `Web/playground/` (its README says how
to serve it); to have your own coding agent put the show up while you are away and take it down before it
needs the screen, see [AGENTS.md](AGENTS.md). MIT-licensed: [LICENSE](LICENSE).

It grew out of Variorum's stage ambient (`Tools/StageAmbient`, VX-458) into its own repo (VX-997). It is
**not part of the Variorum app**: its own Swift package, Apple frameworks only (AppKit, SwiftUI, Core
Animation, Core Graphics, ImageIO, Foundation's URLSession for the optional weather). The plan and running
record is `notes/plan.md`.

## The keys and the mouse

While the show is up:

| | |
|---|---|
| **Esc** | ends the show (with the panel open, the first Esc closes the panel). Nothing else she does ends it (R-997-2). |
| **Space** or **→** | dissolves to the next scene: the head of the queue if there is one, else the next in the play order. |
| **←** | dissolves to the scene before in the play order (shuffled: the one shown before this one). |
| **↑** / **↓** | the scenes' own time one step faster or slower along ½× 1× 2× 4× 8× 16× 32×; held, they keep stepping. |
| **1** | back to 1×. |
| **Tab** or **G** | opens the panel on its Scenes tab (below). |
| **⌘,** or **S** | opens the panel on its Settings tab. |
| **R** | begins the scene on screen afresh, from a new seed: a new place, and a seasonal scene anywhere in its year (a clip, made from a fresh seed, likewise). |
| any other key | swallowed silently: no beep, no hint, nothing lands in an app hidden behind it. A held key never acts twice, but for ↑ and ↓. |
| brightness, volume, media keys | keep working — the system handles them before any app, and Ambient installs no event tap. (With "Use F1, F2, etc. keys as standard function keys" on, a bare F1 is an ordinary key and is swallowed; fn-F1 is still brightness.) |
| the mouse | plays with the scene (moves, drags and clicks reach it in scene pixels; a pointer still for four seconds has left). It never ends the show. The system cursor stays hidden; a scene that reacts to the pointer draws its own small stand-in. |

Three things end it besides Esc: a stage claim that is not the coordinator's `HOLD:` (rail 2, below);
`bin/ambient off` or a signal; and another app really taking the keyboard (⌘Tab, Spotlight, an app that
brings itself to the front) — the show covers the screen, so staying up would hide whatever she is now
typing into (R-997-8: that stands). That last one is decided a beat after the app loses focus, and never
fires for Ambient's own panel or a new pixel size, neither of which takes focus from the show; a
resign that does not end the show is logged (`FOCUS`).

Notification banners and alerts never draw over the show: Notification Center draws them in its own
full-screen window at layer 21, just above the Dock, and the show sits at the screen-saver level, 1000
(read from the window server on macOS 27.0.1). A banner that arrives during the show is drawn beneath
it and waits in Notification Center. What the looks saw: at the first live look (`notes/plan.md` §12) one
test banner was posted with the show up and no window sat over the show (front to back, Ambient at 1000,
nothing above it); whether the system drew that banner beneath the show or held it back was not
established, and none of the second effort's three looks (`notes/vx-1035-plan.md` §11–§13) posted one.
Still unseen: a banner (`osascript -e 'display notification "check" with title "Ambient"'`) found in
Notification Center after Esc, with no `lost focus` line in the log.

## The panel: Scenes, Settings and Clips

One small panel floats over the show, with three tabs (VX-1008, `notes/vx-1035-plan.md` §4.1, R-1035-6):
**Tab** or **G** opens it on **Scenes**, **⌘,** or **S** on **Settings**; **Clips** is reached by its tab
(it has no key of its own). The cursor shows while it is open. Its
close button, Esc or ⌘W dismisses it and the show goes on; Esc again ends the show (P-997-2). While the
panel has the keyboard the keys are its own (⌘, turns it to Settings); the show's keys work when the
picture has it (close the panel, or click the picture). It has no hover hints: a system tooltip draws
beneath the show, so none would ever be seen. What one said that the face did not is on the face — a
scene's summary on its row, a line under a group chip, a line under the Scenes tab's choices — and each
control's words are its accessibility hint, for VoiceOver (VX-1043; the wording PROVISIONAL, hers to
approve).

**Scenes** — every registered scene is a row, in the play order: a handle (≡), a small still picture of
the scene, its title and, under it, its group and what the scene is (its summary, two quiet lines at
most, cut short where it runs longer — `BrowserRules.caption`), its own minutes on screen (empty = the
usual time), its on/off switch, **Play**, **Next** and its menu (**…**). A click on a row's caption shows
the whole of it in place, the row growing to fit; a second click on it, or a click on another row's
caption, folds it back — one open at a time, never saved. That click does nothing else: it selects
nothing, plays nothing, opens no menu and lifts nothing (`CaptionFold`; `CaptionClick.swift` follows the
whole press to its release, as the handle does). A right-click's row, the menu's place and the scroll that
keeps a moved row in view read the rows as drawn, the open one taller (`ListPitch`): a right-click
anywhere on a row opens that row's menu, and the menu sits by it. A lift reads the list's pitch alone
(`RowLift`): a row lifted by its handle folds its own caption first, and another row's open caption stays
open — a row dragged past it is drawn up to the caption's extra height off the gap it will land in, and
lands where the gap is (PROVISIONAL, hers). A right-click on a caption opens the row's menu, as anywhere
on the row (PROVISIONAL, hers); a double-click on a caption opens and folds it, and under a group chip a
caption still unfolds (PROVISIONAL, hers).

- **Play** dissolves to that scene now — on or off, she asked for it — and the order goes on from it; the
  panel stays open. A double-click on the picture plays it and closes the panel (a quiet line under the
  tab's choices says so).
- **Next** queues it to play after the scene on screen (after any already queued); the row then says its
  place, "Queued 2", and pressed again it leaves the queue. A queued scene does not move the order: after
  it, the order resumes where it was. The queue is never saved.
- The row of the scene on screen is marked (at once for one she just pressed Play on, while it dissolves
  in).
- **Re-ordering**, three ways, all inside the panel (the live look's V1-1: a system drag draws its image
  beneath the show, so nothing is ever handed to one — `PanelReorder.swift`):
  - **the handle**: press ≡ and move — the row lifts and follows the pointer, drawn above the others with
    a soft shadow, and the other rows slide aside to open the gap where it would land; let go and it
    lands there. Esc, or letting go outside the list, puts it back; after Esc nothing more lifts or
    lands until the button is let go and pressed again, so the release changes nothing (VX-1042,
    `HandlePress`). Held near the list's top or bottom edge, the list scrolls under it. Half a row's
    travel moves it one place (`BrowserRules.landingIndex`, `RowLift`, pinned). The press is followed by
    AppKit itself (`RowHandle.swift`, `HandleTracking`): from the mouse-down to the release the handle
    reads the drags, the release and the key-downs from the app's own event queue — no tap, no monitor
    (rail 4) — and hands each key to the panel's own keys, so an Esc pressed mid-drag reaches the rule (a
    SwiftUI drag gesture lost it at two live looks). The log says `LIFT    NAME lifted` as a lift begins,
    `LIFT    key CODE down during the press` for each key-down while the press has lifted, and
    `LIFT    NAME put back (esc)`;
  - **the row's menu**: its **…** button, or a right-click on the row — **Move to top**, **Move up**,
    **Move down**, **Move to bottom**, each greyed where it cannot apply. It is drawn inside the panel (a
    system menu opens at layer 101, beneath the show); a choice, Esc, a click elsewhere in the list,
    scrolling or leaving the tab closes it. A right-click anywhere else in the panel — off the rows, under
    a chip, on Settings or Clips, in a text field — does nothing at all (`BrowserRules.panelClick`), and
    the fields' own editor has no context menu (cut, copy and paste are on their keys);
  - **the keys**: a click on a row selects it (outlined); **⌥↑** and **⌥↓** then move it, held they
    repeat — except while a minutes field is being typed in, where they are the field's.

  Each move saves her order, sparse (the order key only while it differs from the default), logs `ORDER`,
  and the footer's Up next follows. The group chips — **All · Seasons · Water · Places · Black & white** —
  filter the list, and re-ordering is offered only under All (a filtered list cannot say where a row
  lands among the rows it hides): no handle, no menu, no keys under a chip, and a quiet line beside the
  chips says so: "To change the order, go back to All." (PROVISIONAL, hers). **Reset order** returns to the default, grouped order.
- The last scene left on cannot be turned off; turning off the scene on screen moves on at once, and one
  turned off while it is dissolving in never lands (another is picked in its place).
- The footer says what is true now, live while the show runs behind: **Now**, **Up next** (what Space
  would bring) and the queue, each queued scene with a ✕ that takes it out. Below it, the two choices:
  **when a scene's minutes are up** — go to the next, or **stay until Space**, which holds every scene,
  one with its own minutes too, until Space, the queue, Play or the command road moves it (the config's
  `advance` set to false; no minutes are touched, so going to the next again brings each scene's minutes
  back exactly as they were; A1-1) — and **order**: in this order, or shuffled (the weighted pick). The
  first choice shows what is true now: a file from before `advance` whose usual minutes are 0, such as
  `{ "fps": 30, "rotateMinutes": 0 }`, stays and reads as staying; going to the next from there brings
  back her last usual minutes, else the default's.
- The pictures are made one scene at a time off the main thread (`Thumbnail.render` at utility priority,
  at the picture size the largest pixel size gives on this screen, from a fixed seed, about forty
  simulated seconds in), only while the panel is open, and kept for the session; a quiet placeholder
  stands in until each arrives. They are shown nearest-neighbour at a whole fraction of the screen's
  pixels (`ThumbnailPlan`). What every control does is `BrowserRules`, pinned.

**Settings**:

- **Timing** — the usual minutes on screen (0 keeps a scene until Space) and the dissolve, in seconds.
- **Speed** — ½× 1× 2× 4× 8× 16× 32×, with a **1×** button back to the default: it speeds up the scenes'
  own time (a year in the seasons scenes, a day in the others); minutes on screen stay real minutes. ↑ ↓
  and `1` are the same change from the keyboard.
- **Picture** (R-997-9) — the frame rate, 8 to 30 frames a second, and the pixel size, 2 to 6 points a
  pixel, with the picture's size in pixels beside it ("576 × 373" at 3 on the Pro). Each has a
  **Default** button, greyed while it already is the default.
- **Weather** — off by default; a latitude and longitude; °F or °C (below).

**Clips** — save a clip of a scene to a movie file, for sharing (R-1035-6, `notes/vx-1035/clip-ui-handoff.md`):

- **What a clip is**: the scene's own simulation — a fresh copy of the scene, from a fresh seed, run by its
  own Director exactly as the show runs it at the chosen speed (one movie frame is one ordinary step of
  the show's rule: the scenes advance `speed / fps` simulated seconds a frame in slices of at most 1/15 s,
  and the scenes' clock runs at the same speed) — drawn offscreen, each scene pixel a square block of
  movie pixels (crisp, never smoothed), into an H.264 `.mp4` (`Sources/AmbientKit/Clip/`). No screen
  recording, no cursor, no dropped frames.
- **Scene**: "On screen" (the scene on screen when Save clip is pressed — the default) or any scene by
  name, a choice of buttons inside the panel. **Length**: 15 s, 30 s, 60 s or 2 min, or any length in the
  field (1 s to an hour). **Speed**: the same ½× … 32× steps as Settings, following the show's speed until
  she picks one (**As the show** goes back to following it). **Size**: Small, Medium, Large or 4K, with the
  movie's size in pixels shown — Small, Medium and Large are ×2, ×3 and ×4 of the picture the show draws
  now (this screen at the pixel size in force), Large the default and the largest multiple up to ×4 that
  H.264 takes (2304 × 1492 on the Pro, 1960 × 1276 on the Air); 4K is the largest whole multiple inside
  3840 × 2160 (`ClipSize`). **Frames a second**: 30 or 60. One line says what will be made: "60 s of film
  showing 16 minutes of Valley".
- **Save clip** starts it; a progress bar with **Cancel** follows, then the saved path in one line with
  **Reveal in Finder (ends the show)**, which shows the file in Finder — Finder comes forward, so the show
  ends, by the standing focus rule, and the button says so on its face (no tooltip is ever seen over the
  show). One clip at a time.
- **It is written by a helper**, `AmbientRender --render-movie`, in a process of its own inside the bundle
  (`Contents/MacOS/AmbientRender`, beside the app's executable): the scenes read one process-wide clock, so
  a render inside the show would race it or drag its day along. The helper runs below the show's own
  priority and never touches the show; closing the panel lets it finish (the tab's label says "Clips 40%"
  meanwhile, from any tab); the show ending (Esc, a claim, any exit) asks it to stop, and the helper removes
  its partial file — though a clip at its very last instant, already finishing, may still be saved — and
  should the show go without a word, the helper notices it has lost its parent and stops the same way. A build with no helper beside the app says in one line that clips are unavailable.
- The choices last for the session; they are not saved to her config (PROVISIONAL).
- The log says `CLIP    started …`, `CLIP    saved PATH`, `CLIP    cancelled`, `CLIP    asked to stop (the
  show ended)` (written as the show goes, before the helper has; the movie is then gone, or — caught at its
  last instant — saved) and `CLIP    failed: …`.

Every change applies at once: the Director takes the scenes, timing, order, shuffle and speed (the scene
on screen keeps playing, on its new length); a new frame rate retimes the frame clock; a new pixel size
builds the picture anew at the new size in the same window — the scene on screen, from a new seed,
standing where it stood in its year and at its hour (a season scene keeps its season), unless she has
just turned that scene off, when another is picked in its place (`Director.rebuilt`, VX-1155) — with no
flash of the desktop, no picture of another season, and the show going on. A speed from the keys is the
same change as from the panel.
Each change is then saved to
`~/Library/Application Support/Ambient/config.json`, layered over the repo's `ambient.json` (the bundle
carries a copy for the icon door).

Her file is **sparse** (R-997-9, "saving settings shouldn't lock those in"): a save writes only what
differs from `ambient.json` — a key, a scene, and each field inside a scene's entry only when its value is
not the default's. Everything she has left alone, or set back to its default, is not in the file and keeps
following `ambient.json`, including when the defaults change later. A file written whole by the first
build still loads as it did; the values in it that equal the defaults stop being written at her next
change. Deleting the file returns everything to the defaults. The weather choices live beside it in
`weather.json`, and what the weather fetcher remembers in `weather-reading.json`.

## Weather (P-997-1)

Off until she turns it on and types her spot as a latitude and longitude ("40.7, -74.0"; "40.7N 74W" works
too). Nothing leaves the Mac before that. When on, Ambient asks Open-Meteo (no key, no account) for the
current temperature, and the request carries the latitude and longitude rounded to one decimal (about ten
kilometres), a fixed language (`en`) and the bare name `Ambient` as its own headers, and nothing else about
her or the Mac — not a place name, not her languages, not even her unit: the answer comes in °C and is
turned into °F on the Mac. Like any request, it comes from her internet address. The request is built
whole by `OpenMeteo.request`, pinned. It asks at most every fifteen minutes, counted across launches (the
coordinator turns the show on and off many times a night). A fresh answer for her spot reaches the scenes as
`AmbientEnvironment.shared.temperatureText` ("54°F"); an answer older than ninety minutes, or for another
spot, is no answer, and a scene shows the time alone. The panel's Settings tab says in one line what is true now. The
rules are `Sources/AmbientKit/Host/Weather.swift`, pinned in `WeatherTests` against fixture strings; the
one thing that touches the network is `Sources/Ambient/WeatherService.swift`.

## The two doors

**The icon** (Finder or the Dock, no arguments): the show starts at once — no idle gate, she is the one
asking. If a stage claim forbids it, one plain alert says who holds the stage ("vx-510 holds the stage:
the first-run walk"), and it exits. The alert comes to the front over other apps and takes the keyboard,
so Return, Enter or Esc dismisses it, and it goes by itself after about twenty seconds, saying so ("This
closes by itself in a moment.") — so a walk or a capture never sits under it (the live look's V1-3;
`RefusalAlert`, pinned). It is a non-activating panel at the modal-panel level, ordered front and made
key; it posts nothing and taps nothing. While it is up the process still marks itself refusing
(`ambient.refusing`, VX-1001) and exits with the refusal's code. The command road never shows it. When she ends the show, focus goes back to the app that was in front;
when a stage claim ends it, or another app takes the keyboard, focus stays where it went (rail 7).

**The command road**, `bin/ambient` (Variorum's `Tools/ambient` is a thin exec of it):

```
bin/ambient on [--scene NAME] [--stay] [--seed N] [--min-idle S] [--allow-claimant WHO] [--stage-dir DIR]
                          # idempotent; returns once the window is verified up
bin/ambient off           # synchronous; exit 0 once gone (or if it wasn't running)
bin/ambient status        # RUNNING scene=… pid=… since=… bundle=installed|repo|PATH [speed=8x]  |  OFF   (always exit 0)
bin/ambient next          # dissolve to the next scene now: the queue, then the order (SIGUSR1)
bin/ambient prev          # dissolve to the scene before (shuffled: the one shown before this one)
bin/ambient scene NAME    # dissolve to that scene now, on or off; the order goes on from it
bin/ambient queue NAME    # play that scene next, after any already queued
bin/ambient list          # the scenes in the play order: group, kind, weight, minutes, from the config on would run (named first) with hers over it
bin/ambient log           # why it came and went (the show's log, in Ambient's home; the ON line names the bundle)
bin/ambient build         # (re)build the repo's own bundle, .build/Ambient.app
bin/ambient which         # the bundle on would run — "installed PATH" or "repo PATH"; runs nothing
bin/ambient clip NAME [--seconds S] [--speed N] [--size small|medium|large|4k] [--fps 30|60]
                          # save a clip to ~/Movies/Ambient, no show needed; prints the saved path
bin/ambient install       # build, sign and install Ambient.app (below)
bin/ambient release [--dry-run] [--skip-tests]
                          # her attended road from merged main to the signed, notarized download (below)
```

`clip` is the Clips tab from the command line: it runs the clip helper directly — the one inside the
bundle `on` would run, when that bundle carries one, else this repo's own build — with no show up and
nothing on the screen. The picture is the one the show draws on this Mac's built-in screen at her pixel
size (her `config.json`), the speed hers unless `--speed` names one, the size Large unless `--size` says
otherwise (the same words, meaning the same sizes, as the panel's), 15 s and 30 frames a second unless
asked, from a fresh seed each time. The helper's `FRAME n/N` lines go to stderr as it writes; the one line
on stdout is the saved path. Ctrl-C cancels it and leaves nothing. A refusal is one line and exit 2.

`on` refuses (exit 1, one line) while a non-`HOLD:` stage claim exists or while someone is using the Mac
(HID idle under `--min-idle`, default 120 s) — checked before the launch and again just before it. The
claim is read in `~/.variorum/stage.d`, or in the lock `--stage-dir DIR` names, which `on` also hands to
the show it starts, made absolute, so the show watches the same lock (VX-1145); nothing else takes it. Which
bundle it runs is PROVISIONAL P-997-4 (`notes/plan.md` §11.4): the INSTALLED app, `/Applications/Ambient.app`,
whenever it is there and is ours (bundle id `io.lduarte.Ambient`) — the same bundle her icon opens, with
its own bundled config, so there is nothing to build and no SwiftPM lock to wait behind, and what runs
is what `install` or the download last put there; only when nothing of ours is installed does it build the package,
assemble `.build/Ambient.app` (ad-hoc signed) and run that, with the repo's `ambient.json`. Either way it
launches through LaunchServices with `--command`, so the show outlives the calling shell and knows which
door it came by. The show it then knows is the pid its state file names (Ambient's home, below; rail 1).
`on` says ON only once the app has written its state file, which it does only once it is truly up
(visible, active, cursor hidden); a show that never gets there is taken down and `on` exits 1. It refuses
while the old `StageAmbient` is up. Exit codes: `on` 0 up or already on, 1 refused, 2 usage; `off` 0, or 1
if it could not be stopped; `status` always 0. A usage error, on any verb that has one, is one line on
stdout naming the verb and what was wrong (`ambient on: unknown argument '--sene' (ambient help lists its
options)`), exit 2; the whole usage is printed only when asked for — `bin/ambient help`, `-h` or
`--help`, exit 0 — or after an unknown verb.

`prev`, `scene NAME` and `queue NAME` reach the running show by one line in `ambient.ask`, beside the
state file of the show the road found (Ambient's home, below), written whole — a temporary file moved into place — so the
show never reads half of one. The show looks for it where it looks at the stage claim, four times a
second, takes it (moved aside, read, removed) and does what it says; an unknown request or a scene no one
has is logged (`ASK`, `GOTO`, `QUEUE`) and dropped. A `prev` taken while a dissolve is under way (or,
shuffled, with nothing shown before to go back to) changes nothing, just as ← then would, and the log
says so — `PREV    ask: ignored, a dissolve to rain was under way` — as it does for a `next` sent
mid-dissolve (`NEXT    signal: ignored, …`). A request the show has not taken yet is given about a
second and a half before the next replaces it, so two in a row both land; with no show up nothing is
written, and one left from before a show came up is removed unread. A scene's name is one word (`ambient
list` names them); anything else is a usage error (exit 2). `next` stays the SIGUSR1 it always was. The
request's grammar is `AskFile`, pinned.

`status` adds ` speed=8x` (the state file's `SPEED=` line) only while the scenes run at another speed than
1×; at 1× its line is exactly what it always was.

**Ambient's home** (D4, `notes/vx-1152-plan.md`) is the one folder of the show's own four files: its log
`ambient.log`, its state file `ambient.state`, and beside the state file the road's request `ambient.ask`
and a refusal's mark `ambient.refusing`. On a Mac that has `~/.variorum` — the stage-claim convention's
folder (AGENTS.md, "Claims"): hers, or anyone's who set the convention up — it is `~/.variorum`, where
these files have always been. On a Mac without it, it is Ambient's own folder,
`~/Library/Application Support/Ambient/`, beside the config. The show decides once, at launch
(`AmbientHome`, pinned); `bin/ambient` keeps the same rule at every run. The folder can appear while a show
is up (someone sets up a claim, or a private token list for the pre-push guard, below), so from the next
launch the four files join it; meanwhile the road looks in both homes before it concludes no show is up,
writes a request beside the state file of the show it found, and reads the other home's log where this
one has none. A Mac that never had `~/.variorum` never gets it from Ambient. Two things never move with
the home: the default lock, `~/.variorum/stage.d` on every Mac (rail 2), and the config with its weather
files and `last.json`, which `--user-config` alone moves.

Files the show writes, and only these: `ambient.log` in Ambient's home (one line per start, scene change, move
— `NEXT`, `PREV`, `GOTO name`, `QUEUE name`, `UNQUEUE name`, `RESTART`, `SPEED 8x`, `ORDER`, `ROTATE`,
`LIFT name lifted`, `LIFT key 53 down during the press`, `LIFT name put back (esc)` — panel
open and close, weather answer, pause and exit, with the reason, and how a refusal's alert went (`ALERT
dismissed`, `ALERT closed by itself`); the ON line says `opened=last|asked|order`);
her own files in `~/Library/Application Support/Ambient/` (or the folder `--user-config` names) —
`config.json` when she changes a setting, `weather.json` when she changes the weather,
`weather-reading.json` when it asks for the weather she turned on (above), and `last.json`, the scene on
screen when the show last ended cleanly (below); the mark `first-open` in
`~/Library/Application Support/Ambient/` itself (never the folder `--user-config` names), only on a Mac
Ambient has never run on, until the first-open line has been shown (rail 5); `ambient.state` in Ambient's home (pid, scene, since, window
number, and the speed while it is not 1×; removed on exit only by the process its `PID=` line names — so
a second Ambient refusing "already running" leaves the running show's file alone — and never by
`bin/ambient` while the process it names is a live Ambient, since the old StageAmbient wrote the same
file too; `StateFile`); and `ambient.refusing` beside it (`PID=` of a process that is refusing to start — while
the icon door's one alert is up, say — so the road never takes it for the show; removed by that process
as it goes, VX-1001, `RefusalMark`). It reads and removes `ambient.ask` beside its state file, which
`bin/ambient` writes. Never `stage.log`, which is `Tools/stage`'s own. The icon door writes the same files. Its clip
helper writes `~/Movies/Ambient/` (made when the first clip is saved): one `<scene>-<yyyy-MM-dd-HHmmss>.mp4`
per clip, never over an existing file, and while it writes, a hidden partial file beside it, removed when
the clip is saved or cancelled (`ClipName`, `MovieWriter`).

**Reopen where she left off** (R-1035-6): when the show ends cleanly — Esc, `off` or a signal, a quit
request, a stage claim, another app taking the keyboard — the scene on screen is remembered in
`last.json`, and the next launch, by either door (the coordinator's `on` too), opens on it, the order
going on from there. Not when `--scene` names a scene, and not when the remembered one is no longer
registered or is turned off: then the show opens as it always did, on the first scene of the play order
that is on (`LastScene`, pinned). A refusal remembers nothing.
Variorum's `Tools/stage` hook stops either door's show, and the coordinator's checks see it (rail 2).

## Installing, on this Mac or a second one

**The download** (a Mac with Apple silicon, macOS 26 or later): `Ambient-<version>.dmg` (the version word
is the repo's `VERSION` file's — below, "The release"), from Ambient's page,
[stargazing.tech/ambient](https://stargazing.tech/ambient). It is signed with a Developer ID and notarized by
Apple, so macOS has no warning for it — only its usual question, the first time, for an app from the
internet: open the image, drag Ambient to Applications, and open it from there.
The first time it opens, one quiet line at the top of the picture says how to leave (rail 5). There is no
updater; a new version is found on the page.

**Building from source**, on a Mac with Xcode (Swift 6.2, macOS 26 or later):

```
git clone https://github.com/lduarte-io/ambient.git ~/dev/ambient
cd ~/dev/ambient
bin/ambient install
```

`install` builds release, draws the icon (`AmbientIcon` writes the iconset, `iconutil` packs it),
assembles `Ambient.app` (the icon, an Info.plist with bundle id `io.lduarte.Ambient` and `LSUIElement`, the
version word from the repo's `VERSION` file and the build number — both below, "The release" — the
default config, and the clip helper `AmbientRender` in `Contents/MacOS/` beside the app's executable),
signs it with a "Developer ID Application" identity when the keychain has one (the
first time, macOS may ask to let `codesign` use the key) and ad-hoc otherwise — the helper first, then
the bundle over it, so the whole verifies `codesign --verify --deep --strict` — verifies the signature,
copies it to `/Applications/Ambient.app` — replacing only an Ambient it put there, never another app of
that name — and makes `~/Desktop/Ambient`, a link to it, where nothing has that name or where it is a
link to the installed app or to nothing; anything else with that name (her own file, folder, or a link
somewhere else) is left alone. It refuses while Ambient is running. To update later:
`git pull && bin/ambient install`. On a Mac with no Variorum stage (the Air), the stage is simply free
and only Esc ends the show.

If you will push from your clone, turn on the pre-push guard once, in that clone: `bin/install-githooks`
(`--check` says whether it is on). Before every push it scans what the push would publish — the lines its
commits add, their messages, authors and new file names — with gitleaks (`brew install gitleaks`), and
with your own private token list when `~/.variorum/private-tokens.txt` exists (making `~/.variorum` for it
makes that folder Ambient's home too, above), and refuses a push that would publish a match. What the remote already holds is not judged again once your clone has fetched it:
the guard asks the remote itself at every push (a second connection after git's own) and leaves out the
history your clone shares with it. A clone behind its remote (another clone pushed, a pull request
merged) lacks the remote's newest commits, so the history under them is judged again, and a refusal then
names the remedy: `git fetch`, then push again. When the remote cannot be asked — no network, a login that
does not answer — the push refuses rather than go unchecked.
`bin/githooks/guard.py` says exactly what it reads, `private-tokens.example` beside it how to start a list,
and `bin/githooks/test.sh` tests it.

## The release (VX-1153)

`bin/ambient release` is her attended road from merged `main` to the download, `Ambient-<version>.dmg`.
The real run is hers; a session proves the road with `--dry-run` only. The version word lives in one
place, the repo's `VERSION` file (the Info.plist reads it there); the build number is 1000 plus the public
repo's commit count, so it never goes backwards past the builds of the private history (the last installed
from it was 627). `install` and `build` write the same two facts. Seven steps, each refusing in one line on
stdout with its own exit code:

1. **Preflight** (exit 3): on `main`; the tree clean; `HEAD` equal to `origin`'s `main` as the remote
   itself answers (`git ls-remote`, never a tracking ref); a "Developer ID Application" identity in the
   keychain; the notary credential answers — the keychain profile named by `AMBIENT_NOTARY_PROFILE` (made
   once with `xcrun notarytool store-credentials`; the name is hers and is never written into the repo);
   and no image of this version already in the output folder: a published name is never rebuilt over.
2. **Test and build** (4): `swift test -c release`, then `swift build -c release` — a release is cut from a
   green tree, and from the release build: the tests rebuild the same products with testing enabled, so the
   build comes after them and its products are what is assembled. `--skip-tests` skips the tests and says so
   in the result line.
3. **Assemble and sign for distribution** (5): the same `assemble` as `install` — the clip helper, then the
   app over it — with the hardened runtime and a secure timestamp. No entitlements.
4. **Notarize the app** (6): a zip made with `ditto`, submitted with `notarytool`, the wait, the staple, the
   validation. On a refusal, Apple's log is kept beside the run's other output and its issues are printed.
5. **The disk image** (7): plain `hdiutil`, read-only and compressed, the volume named Ambient, the app
   beside a link to `/Applications` — no Finder scripting, no background picture, nothing that needs the
   screen. Signed, notarized, stapled, validated.
6. **Verify as a stranger's Mac would** (8): Gatekeeper's verdict on the image and on the app inside it,
   mounted read-only and never browsed — both "accepted, source=Notarized Developer ID" —
   `codesign --verify --deep --strict`, the link, the version and the build; then a copy of the image
   given a quarantine mark, as a browser saves it, assessed again, and the app copied out of it, assessed
   again.
7. **The result**: only now is the image moved into `~/Library/Developer/Ambient/Releases/<version>/`, so a
   refusal leaves no image behind; every tool's output stays in the run's own folder beside it, and the work
   folder is removed (its app copies unregistered from LaunchServices first: they carry her app's bundle
   id). One line on stdout — the version, the build, the image's path, its size and its SHA-256 — then the
   next step in words: the upload, which is the site's own runbook, never this command's.

Progress goes to stderr. `--dry-run` asks nothing of Apple — no notarization, no staple, no secure
timestamp, no Gatekeeper verdict (on an unnotarized app that verdict is itself a question to Apple) —
says each check a real run's preflight would refuse and goes on, still signs with the Developer ID (so it
refuses without one), writes into a scratch folder under `$TMPDIR`, and says DRY RUN in its result line;
its image is for looking at only. Exit 0 done, 2 usage. On macOS 27, `hdiutil attach` and `detach` print a
notice that they are deprecated in favour of `diskutil image`; they work, the notice changes nothing, and it
lands in the run's `hdiutil-attach.txt`.

## The rails (README's eight, as amended by her rulings)

1. **Never "Variorum".** The process and app are `Ambient`, bundle id `io.lduarte.Ambient`, so
   `pgrep -lx Variorum` never sees it. The offscreen aids are separate executables with their own names
   (`AmbientRender`, `AmbientIcon`). The show is found by the pid its state file (`ambient.state`, in
   Ambient's home, above) names, while that pid is a live `Ambient`. A state file whose pid is no live `Ambient` or `StageAmbient` (a pid reused
   by another program after a crash or a reboot) is stale: it is as if there were none, and `on` and `off`
   remove it. Only with no state file that counts does `bin/ambient` fall back to the name, and then
   only to an `Ambient` running from one of the two bundles it launches itself, `/Applications/Ambient.app`
   or the repo's `.build/Ambient.app`, and never to one that a refusal mark (`ambient.refusing`) names: a
   process refusing to start, such as the icon door's "The stage is in use" alert, which runs from the
   installed bundle with no state file (VX-1001; `CommandRoadTests`, pinned). A bare `pgrep -x Ambient` can also see
   this package's own test stand-ins: processes named `Ambient` that `swift test` runs from a temporary
   folder, for a few seconds each and never more than 30 s, even if the test run dies. So a hit whose pid
   is not the state file's may be a stand-in: read `bin/ambient status`, not `pgrep`.
2. **Off whenever anyone else holds the stage.** The app polls `~/.variorum/stage.d/claim` four times a
   second, in every mode however it was launched, and quits itself on any claim whose reason does not
   start with exactly `HOLD:` (so the coordinator's `GO pending:` bridge ends it, and so does a
   `HOLD FOR <walk>` hold). A lock directory without its claim file, or a claim file without its fields,
   gets 0.5 s of grace and then counts as a claim; `Tools/stage` rewrites the file on every renew, so this
   keeps the coordinator's own renewals from ending it (`StageWatch`, pinned). Variorum's `Tools/stage claim`
   also stops the show before it returns, for any reason that isn't `HOLD:`, however it was opened: its hook
   stops the process `~/.variorum/ambient.state` names — the show's own state file, since a Mac with that
   tool has `~/.variorum` and so it is Ambient's home for any show started once the folder existed (a show
   already up when the first claim ever made the folder keeps its state in Ambient's own folder, where the
   hook does not look, and the poll alone ends it) — while that process is named `Ambient` (VX-459,
   VX-997, lduarte-io/Variorum#8) — TERM, and KILL about 3 s later if it is still there — sending TERM only
   once the claim is on disk, and the coordinator's checks look for `Ambient`. On a Mac without that tool,
   the poll is all that takes the show down (`AGENTS.md` has the claim convention for anyone writing a
   claim of their own). Going on a claim, the show leaves
   focus where it is: the walk's or the test's app has just come forward (rail 7) — and since it reads the
   stage as it leaves, that holds for the hook's TERM too (F2b). The claim is read as bytes and unquoted
   exactly as `Tools/stage` writes it (bash `printf %q`); `StageClaimTests` pins this, and the hook,
   against a vendored copy of the real tool (`Tests/Fixtures/stage`, refreshed by hand whenever Variorum's
   `Tools/stage` changes) under both locales.
3. **No screensaver machinery.** An ordinary borderless window at screen-saver level, so no
   password-on-wake can lock the screen. (That level is also what keeps notification banners beneath
   it, above.)
4. **No faked activity.** It posts no events, installs no event tap, and takes no power or user-activity
   assertion. The one thing it reads about input is the HID idle time, and only `bin/ambient on` reads it.
5. **Only Esc ends it** (R-997-2). The other keys that act are the table above (`notes/vx-1035-plan.md`
   §2, §4.2): Space and → the next scene, ← the one before, ↑ ↓ and `1` the speed, Tab, G, ⌘, and S the
   panel, R the scene afresh — none of them ends the show. One line says how to leave, once: the first time
   Ambient opens from its icon on a Mac it has never run on, "Esc ends the show · Tab for scenes" fades in
   at the top of the picture 1.5 s after the show is up, in the scenes' own pixel face, and is gone 8 s after
   the show came up — a layer above the picture, so in no clip and no thumbnail; it takes no click or key,
   and nothing waits on it (D3; `FirstOpen`, `FirstOpenLine`, pinned). A launch that finds none of
   Ambient's files writes the mark `first-open` in `~/Library/Application Support/Ambient/` before anything
   else; the icon shows the line while the mark is there, and the mark goes once the line has fully faded
   in — so the command road, a refusal or an Esc in the first seconds never uses the showing up. A Mac that
   has run Ambient before gets no mark and never sees it. Every other key is swallowed; the mouse plays with the scene. The HID-idle quit is retired. The
   decision is `KeyRule`, pinned across every key code and modifier; losing focus is `FocusRule`, pinned. `on`'s idle gate stays for the coordinator's road
   only; the icon has none.
6. **Light.** About 12 fps; the scene is a few hundred pixels across (576 × 373 on the Pro at 3 points a
   pixel, about 490 × 319 on the Air), scaled up nearest-neighbour by one Core Animation layer. Both are
   the defaults: she may change them in the panel (8–30 fps, 2–6 points a pixel; at 2 points the Pro's
   scene is 864 × 559, about 2.25 times the pixels). Each frame is copied into one of three reused pixel
   buffers, so no pixel memory is allocated per frame; it is still wrapped in a new small image and data
   provider over that buffer every frame, and the images are tagged sRGB rather than the screen's own
   colour space, so the window server may colour-match them. What that costs the window server is still
   unmeasured: at the first live look (`notes/plan.md` §12) its share was lost in a loaded machine's noise
   (15% with the show off, 8–11% with it on). It refuses to start on a display that is already asleep and
   pauses drawing while the display sleeps or the screen is locked. Measure before claiming (below).
7. **The cursor.** macOS only lets the active app hide the cursor, so the show counts as up — writes its
   state file, lets `on` say ON — only once it is active; if that hasn't happened within about 3 s, it
   refuses (exit 9; see VX-531 below). While up it is the frontmost app with the cursor hidden; the
   panel shows it while open. On every exit it controls (Esc, a claim, TERM/INT/HUP, a quit
   request, a refusal after the window opened) it shows the cursor again. It hands focus back to the app
   that was in front when she ended it (Esc, `bin/ambient off` or another signal, a quit request) and no
   stage claim stands at that moment; a stage claim leaves focus with the walk's or the test's app that has
   just come forward — whatever ended the show, the TERM of Variorum's stage hook included (it sends the
   same TERM as `off`) —
   and when another app takes focus it leaves focus there (`FocusRule.handsFocusBack`, pinned). A refusal hands focus back
   only on the command road, and only once it had taken it; on the icon door a refusal shows its one
   alert instead (none for "already running") — which comes forward, takes the keyboard and goes by
   itself after about twenty seconds — and goes, and the system picks what comes forward. A quit
   request (a logout or restart) lets the termination proceed and never cancels it. If the process dies
   outright, the window server restores the cursor. `--no-activate` is a dev aid: no keys, cursor visible.
8. **Burn-in safe.** Everything in a scene moves, and the whole picture orbits by up to 2.5 points.
   Every scene's tests sample it for 20 simulated minutes (`nothingBrightStaysStill`).

## The scene system

Twenty-five scenes, in four groups, here in the default play order (`ambient.json`): **Seasons** (valley,
high-country, bonsai, tea-garden, wildflowers, city), **Water** (koi-color, jellyfish, reef, shore,
big-sur, lighthouse), **Places** (planets, fireflies, starlings, rome, life-clear) and **Black & white** (koi,
koi-ripple, rain, snow-pines, night-sky, murmuration, sand-garden, life). `AmbientRender --order` prints
them as the show plays them, with their titles.

- `AmbientScene` (`Sources/AmbientKit/Scene.swift`, the contract of `notes/plan.md` §3.1 and
  `notes/vx-1035-plan.md` §3): `init(size:seed:)`, `update(dt:)`, and `draw(into: Canvas)` for a 1-bit
  scene (an intensity field the Director ordered-dithers, Bayer 4×4, to black and white) or
  `draw(into: ColorCanvas)` for a colour one (`static var isColor`). Optional `pointerMoved(x:y:)`,
  `pointerLeft()`, `pointerClicked(x:y:)`, in scene pixels. `static var group` (`SceneGroup`: seasons,
  water, places, blackAndWhite; by default `.places` for a colour scene and `.blackAndWhite` for a 1-bit
  one) and `static var title` (what the browser shows; by default the name with hyphens as spaces and a
  capital first letter, "koi-ripple" → "Koi ripple"). `update` may be called many times a frame at a high
  speed (below): a scene never counts frames and never reads the system clock, and a scene with seasons
  makes its year a pure function of the `dt` it has been given.
- `SeasonalScene` (`Sources/AmbientKit/SceneYear.swift`) is the one home of a scene's year, and every
  scene of the Seasons group conforms to it in its own folder: where it stands in its own year and in a
  day of its own (`sceneYear`, `sceneDay`), and `init(size:seed:year:day:)`, the same place built standing
  at a point of them. Its plain `init(size:seed:)` is that one asked for nothing, so the same seed builds
  the same place wherever it stands. A new pixel size, the web page's `remake` and its turn of the year read
  and place a year only through it (VX-1155; `SeasonRebuildTests`).
- `AmbientEnvironment.shared` carries what a scene may show: `now`, the scenes' wall clock, which runs at
  the show's speed (`ShowClock`: at 1× it is the true time; at 8× a scene that follows the time of day
  passes through its day eight times as fast; back at 1× it eases to the true time over ten seconds, the
  short way round the day); `realNow`, always the true time (a clock face); and the temperature.
- `SceneRegistry.all` names the scenes, one line each (the file merges by union). A registered scene plays
  at weight 1 unless a config says otherwise.
- The config: `{ fps, pixelScale, rotateMinutes, dissolveSeconds, advance, order, shuffle, speed, scenes:
  [{ name, weight, minutes? }] }`. `weight: 0` turns a scene off; `minutes` overrides `rotateMinutes` for
  that scene; 0 minutes keeps it. `advance` (default true) false keeps every scene until asked, whatever
  its minutes say (the panel's "stay until Space"). `order` is the play order by scene name; `shuffle` (default false) swaps it
  for the weighted-random pick; `speed` (default 1, from ¼× to 32×) is how fast the scenes' own time runs.
  Missing keys keep their defaults and unknown names are skipped. The repo's `ambient.json` is the default
  layer and carries the default order, grouped; her `config.json` (the panel's) goes over it, key by key
  and field by field: a scene entry in her file changes only the fields it has (no `weight` keeps the
  default's; `"minutes": null` hands the scene back to `rotateMinutes`), a scene it does not name stays
  as the default says, and an `order` in her file replaces the default's. The panel writes her file
  sparse (above), `advance`, `order`, `shuffle` and `speed` included.
- **The play order** (`AmbientConfig.playOrder`): the names her order gives, in her order (an unknown name
  dropped, a repeat ignored); then each scene her order does not name, placed right after the nearest
  scene before it in the default order — so a scene added to the defaults later lands beside its
  neighbours, not at the far end; then any scene no order names, in registry order. Scenes that are off
  keep their place and are skipped.
- **Moving on:** when a scene's minutes are up (unless `advance` is false: then never by itself), or at
  Space or →, `bin/ambient next` or SIGUSR1, the Director
  dissolves, pixel by pixel over `dissolveSeconds`, to the next scene: the head of the queue if there is
  one; else, in order, the next scene that is on after the order's cursor (wrapping); else, under shuffle,
  a weighted-random pick other than the current one. With one scene on, it dissolves into a freshly
  seeded copy. The Director also goes back (`previous()`: the scene before the cursor, or under shuffle
  the scene shown before), goes to a scene by name, on or off (`go(to:)`, which moves the cursor so the
  order goes on from there), queues scenes to play next (`enqueue`; a queued scene does not move the
  cursor, so the order resumes where it was after it), says what comes next (`upNext`) and starts the
  scene on screen afresh (`restart()`) — the ← key and `bin/ambient prev`, the panel's Play and `bin/ambient
  scene NAME`, its Next and `bin/ambient queue NAME`, and R. A new pixel size carries the cursor and the
  queue over, and the scene's place in its year and its hour (`rebuilt`: the scene it lands on — the one
  dissolving in when it lands on that one, else the one on screen — is built from a new seed standing
  where that one stood; the web page's `remake` is the same rebuild). A launch opens on the scene she left
  (above) unless `--scene` names one.
- **Speed:** the scenes advance by the real time × `speed`, in slices of at most 1/15 s — the same
  simulation, only more of it a frame — and at most `speed × 2 / fps` seconds a frame, so a slow frame
  cannot snowball. The rotation's minutes, the dissolve and the pointer's four-second rest stay real time:
  minutes on screen are minutes she waits.
- **To add a scene:** one type under `Sources/AmbientKit/Scenes/<Name>/` (declaring its `group`, and its
  `title` where the name is not it), one line in `SceneRegistry.all`, one test file; a scene of the Seasons
  group also conforms to `SeasonalScene`, beside its clock (`SeasonRebuildTests` fails until it does, and
  its year joins the rebuild's pins by one line of the oracle there). The roster and the
  bar every scene meets are `notes/plan.md` §4 and §6 and `notes/vx-1035-plan.md` §5 and §6;
  `bin/ambient list` shows what is registered now. A scene the default order does not name plays last
  until `ambient.json` places it. A scene that also goes on the web page binds more: its one line in
  `Sources/AmbientKit/Web/WebScenes.swift`, the 32-bit rules (`Int` is 32 bits there) and no trap at any size
  from 64 × 64 up, in any season — `Web/README.md`, "Adding a scene" and "32-bit rules for scene authors".

The first scene is the koi pond, seen from overhead: 5 to 9 koi, each a 14-joint spine that bends rather
than folds, in nine varieties drawn as dither densities inside a crisp outline; a wobbling caustic web,
lilypads on a slow current, a falling leaf every minute or two that a curious koi comes to nibble. It is
frozen: `koi` renders byte-identically for a given seed (`koiRendersAsItDidAtTheSeedCommit`).

## Dev aids (no window, no stage needed)

```
B=$(swift build -c release --show-bin-path)
$B/AmbientRender --render-gif out.gif --seconds 20 [--scene NAME] [--skip 30] [--seed N] [--size 576x373] [--scale 2]
$B/AmbientRender --frames dir/ --seconds 10 --every 12      # PNG snapshots, to look at
$B/AmbientRender --pointer wander …                         # a scripted pointer that roams and clicks
$B/AmbientRender --clock 21:30 --temperature 54°F …         # what the host would tell the scenes
$B/AmbientRender --speed 8 …                               # the scenes' own time at 8×, as the app runs it
$B/AmbientRender --bench --seconds 60                       # ms per frame, and ms per update call alone
$B/AmbientRender --list --config ambient.json [--user-config]
$B/AmbientRender --order --config ambient.json [--user-config]  # the play order: name, group, on or off, title
$B/AmbientRender --thumb NAME out.png [--size WxH] [--seconds 40] [--seed 1]
                                                            # one scene's still, as the browser makes it: by
                                                            # default its size on this screen, 40 s in, seed 1
$B/AmbientRender --render-movie [OUT.mp4|DIR/] --scene NAME [--seconds 15] [--speed N] [--movie-fps 30|60] \
    [--target x4|x2|x3|x5|1080|2160|small|medium|large|4k] [--size WxH] [--seed N] [--skip S] [--clock HH:MM]
                                                            # a clip (the Clips tab's helper): FRAME n/N, then
                                                            # SAVED path; OUT replaces a file there, DIR/ or none
                                                            # (~/Movies/Ambient) gets a free name; TERM cancels
                                                            # and leaves nothing (exit 3); a refusal exits 2
$B/AmbientRender --gallery koi.png                          # every koi variety, still
$B/AmbientIcon --png icon.png [SIZE]                        # the app icon, to look at
```

Self-test options on the window app, never on the coordinator's road: `--allow-claimant WHO` lets exactly
one named claimant's claim stand, for a session proving the show in its own stage window (any other claim
still ends it); `--user-config FILE` reads and writes a different config, and keeps its weather files and
`last.json` in that file's folder, so a probe never touches hers; `--regular` comes up as a regular app
with a Dock icon (VX-531's probe); `--first-open-line` shows the first-open line at this launch whatever the
disk says, reading and writing no mark (rail 5), for a look at it on a Mac that has run Ambient before.
`bin/ambient on --allow-claimant WHO` passes the first one through; the road never passes `--first-open-line`.
`--stage-dir DIR` watches a different lock; it is no longer the window app's test aid only:
`bin/ambient on --stage-dir DIR` reads that lock in its own gate and passes it through (above, "The two
doors"; AGENTS.md, "Claims").

Tests: `swift test -c release` is the loop — the one every closeout runs, and the only run that proves
the bars: the twenty-minute burn-in, the seasons' whole years, the hour-long runs, every seed and size,
and the registry-wide click storm (`ClickStormRegistryTests`: every scene still answers a click after
400 in 20 seconds; only the frozen `koi` takes none). About 30 seconds once built (it is the stage-claim
and command-road suites' real processes that take that long), and about three minutes with its build.
A plain `swift test` (debug) is a quick check that the machinery runs: the same tests through the same
code, compiled without optimisation, every long simulation at a twentieth of its length, its first seed,
size or season only, and every bar that depends on the length computed and printed but not asserted —
one rule in one place, `Tests/AmbientKitTests/SoakLength.swift` (VX-1003). It still takes five and a
half minutes (it took 28): unoptimised scene code runs some 75 to 130 times slower than release, worst
when every core runs it at once, and hundreds of tests whose scripts need their few seconds stay whole. The tests are headless — the scenes, the Director, the stage-claim probes against the
vendored `Tools/stage`, and the host's pure rules (keys, focus, pointer, settings, weather, the icon).

## VX-531: "activation was declined" from a background shell

Under macOS 14+ cooperative activation the show's request to become active is honoured when the launch is
hers (the icon) or comes from a terminal that is in front; read from the rules, a launch from a background
shell (ssh, a detached tmux) has nothing active behind it, so it might be declined, and the show would
then refuse (rail 7). Run live at VX-1152's first live look (2026-12-03), it did not reproduce: five arms —
the terminal in front, another app in front with the command from the same shell, from a new detached tmux
session, with the regular activation policy, and the icon door — each brought the show up, and VX-531 is
closed as not reproducing on the present app (a login with no GUI lineage at all, ssh outside tmux, was
the one road not run). The host still logs the system's own verdict on a second, cooperative request (a
`DECLINE` line), so a recurrence names its reason. The records: `notes/vx-531-activation.md` and the first
live look in `notes/vx-1152-plan.md`.

## Measured

The table is the old StageAmbient host's (the Pro, 2026-10-20, built-in display, 576 × 373 at 12 fps, the
koi scene). The new host's, at the first live look (`notes/plan.md` §12, 2026-11-16, build 262, on a
machine another session kept loaded, so they read high): CPU on screen, `ps` over 45–60 s, koi 4.2% of one
core (the old host 3.8%), city 5.5%, fireflies 7.0%, koi-color 8.7%, lighthouse 9.9%; RSS 77–86 MB; `off`
in 174–302 ms, five times; a non-HOLD claim's hook ended the show and left focus with the claimant. The
second effort's three looks (`notes/vx-1035-plan.md` §11–§13) measured none of these; the third saw the
clip helper run at about half a core beside the show while the show kept moving. Still unmeasured on
screen: the window server's share; every scene but koi and fireflies as it is now (the city, koi-color
and the lighthouse have been reworked since, and eight scenes are new); and any scene at 16× or 32×.

| What | Result |
|---|---|
| CPU on screen (90 s) | 3.8% of one core; RSS 50 MB |
| WindowServer CPU | 14.4% with it up vs 13.3% with it off (about +1 point) |
| Scene cost offscreen (`--bench`) | 0.40 ms per frame |
| Quit on a non-HOLD claim | gone 375 ms after the claim |
| `off` | 213–253 ms, four times |
| `kill -9` | gone 23 ms later; the window server restored the cursor |
| Cursor and focus after every exit | cursor visible, and the app in front before `on` back in front |
| Burn-in (`nothingBrightStaysStill`, koi) | the worst pixel lit in 37% of samples over 20 minutes, before the orbit |
