# VX-1152 — Ambient for everyone

**STATUS: BUILT 2026-12-04 — every unit verified, the ladder closed at round 2, five live looks green. THE MERGE IS HELD for her words (the handoff's checklist, `notes/vx-1152-handoff.md`); the publish is VX-1213.**

Branch `vx-1152-ambient-for-everyone` · worktree `~/dev/ambient-wt/vx-1152` · PR `VX-1152: …` into this repo's `main`. The site page (VX-1154) and the site's half of VX-1155 land in the site repo on a branch and PR of their own. Ticket: VX-1152 on the VX board, an umbrella; its members are its sub-issues. Written as public copy from the first line: this file ships with the repo.

## FOR A LATER READER (written at the 2026-12-04 closeout)

**What this was.** Her umbrella "Ambient for everyone" (2026-12-02): a Developer-ID-signed, notarized download (VX-1153), a page on her site (VX-1154, in the site repo), the season lost on a resize (VX-1155), and six small items (VX-531 · VX-1042 · VX-1043 · VX-1044 · VX-1144 · VX-1145). Cast her word: Opus for all of it; Fable orchestrated until her limit, then Opus.

**What was built, one pointer each.**
- **The season survives a rebuild** (Unit A): `Sources/AmbientKit/SceneYear.swift` (`SeasonalScene`, the six scenes conforming), `Director.rebuilt` carrying the year and the hour, the web's `show.remake` (`WebShow.swift`, `Web/js`, the `.d.ts`), `Web/playground/src/stage.ts` remaking the live show.
- **The command road and Ambient's home** (Unit B): one-line usage errors; `on --stage-dir`; `AmbientHome` (`~/.variorum` where it exists, else `~/Library/Application Support/Ambient`), the road reading both.
- **The panel** (Units C, C2): the handle's press followed in AppKit (`RowHandle.swift`, Esc puts a lifted row back); no hover hints; the row caption that unfolds on a click (`CaptionFold`, `CaptionClick.swift`).
- **The heavy scenes** (Unit D): the flock, the shore and the sand garden faster, every frame byte-identical.
- **The download** (Unit E): `VERSION` (1.0), build numbers from 1000; `bin/ambient release [--dry-run]`; the one-time first-open line (`FirstOpen.swift`, `FirstOpenLine.swift`).
- **F-A1:** the `.sharedEnvironment` test trait (the process-wide environment raced across suites).

**Her rulings, by id:** D1 (the download on her site) · D2 (1.0) · D3 (one line on the very first open) · D4 (strangers get Ambient's own folder) · S2-1 … S2-8 (R stays, the README corrected; the hour rides along; a new place in the same season; VX-531 closed; the Settings caption stays; the caption unfolds on a click; the chip line's words hers; the first-open line as built). The architect's: R-A1 … R-A9, R-E1 … R-E4, the dispositions of both ladder rounds.

**Evidence that matters:** 914 of 914 (`swift test -c release`, quiet machine, no warning); the speed work byte-identical (21,600 frames by the unit, 864 more by the architect); the release's dry run end to end; five live looks green; the ladder 0 BLOCKER and 0 MAJOR in both rounds.

**Open:** her words (the handoff's list); THE MERGE, held for them; VX-1213 (the release, the upload, the page, the installs — nothing has been sent to Apple yet); the site's draft PR (stargazing-tech #20, held for her description); VX-1224 (the valley's summer and autumn rebuild cost).

Everything below this section is the effort's working record, verbatim.

## Her ask (2026-12-02, verbatim, from the umbrella ticket)

> "I want a ticket made for turning it into a downloadable mac app, signed by my developerid, and a ticket made for putting a download button on my website and a simple page. for placeholder text, it can have the readme that I gave to you for the repo + before it goes live, I'll write a quick description of the app (a claude draft is fine to make though for me to look at), then I'll update that draft. i'm going to try to draft a blog post about it later this week, but just a description page for downloading it is all i need within that umbrella."

On the season bug (VX-1155):

> "bug fix: there's a bug presumably both here & in stargazing.tech's verison - whenever I resize the screen, it changes what season i was on. so i'd fix that."

On the small items and the cast:

> "also include fixing the other low items - might as well fix those in this effort too. opus subagents for all of it."

The blog post is hers and outside this umbrella.

## The members (the sub-issue listing, read 2026-12-03 — the roster is this listing, not the ticket's prose)

| Ticket | What | Kind · priority |
|---|---|---|
| VX-1153 | A downloadable Mac app: Developer ID signed, notarized, packaged for the download page | Feature · Medium |
| VX-1154 | The site: an Ambient page with a download button; her README note as placeholder, her description before it goes live | Feature · Medium |
| VX-1155 | Resizing changes the season: the scene's year starts over when the picture rebuilds (the app and the web page) | Bug · Medium |
| VX-531 | `on` refuses "activation was declined" when raised from a background shell | Bug · Low |
| VX-1042 | Esc while a scene row is lifted does not put it back | Bug · Low |
| VX-1043 | Tooltips never appear in the panel | Improvement · Low |
| VX-1044 | The starlings' flock, the sand garden and the shore are heavy at 16× and 32× | Improvement · Low |
| VX-1144 | The command road's usage errors: `clip`'s missing option values, the unknown argument's help dump | Improvement · Low |
| VX-1145 | Pass `--stage-dir` through `bin/ambient on` | Improvement · Low |

Riders check (2026-12-03): no other open ticket carries the Ambient label. Nothing further to offer.

## The survey (2026-12-03, the orchestrator's own reading — the facts the decisions rest on)

1. **The season bug's mechanism on the web, read from the code (the pin comes before the fix).** `Web/playground/src/stage.ts` `refit` → `build(scene, box)` makes a new show with `engine.createShow({ scene, width, height, fps, keepClear })` and carries over one thing, the speed. The old show's year is never read and the new show's year is never placed, so the new show starts wherever a fresh one starts. The engine already has both halves of a carry (`yearPhase()`, `seekYear(phase)`), but `seekYear` is a visible turn: the scene runs on unseen and the turned year dissolves in. A resize wants the new show BUILT at the phase, not turned to it afterwards. The site's `stage.ts` is byte-identical to this repo's, so one fix serves both pages; the site also carries its own copy of `Web/dist`.
2. **The same class on the Mac, found by reading — she has not reported it there.** "Here" in her report was most likely this repo's `Web/playground/` page, which she was looking at that day. The Mac app has one act that rebuilds the picture: a new pixel size in Settings ▸ Picture (`Host.rebuildPicture` → `Director.rebuilt(size:config:seed:)`), which by design starts the scene on screen afresh from a new seed (R-997-9) — and so at whatever point of its year that seed draws (corrected by Unit A's reading: a fresh seed opens a seasonal scene anywhere in its year, never "from the start"; the README's sentence about R says otherwise and is untrue today). The architect's reading: it is the same bug, and it is fixed the same way. A pixel-size change keeps the season; the fresh seed otherwise stands; **R** is not touched by this effort, and what R should mean for a seasonal scene is a question for her (the ruling on Unit A's proposal, R-A5).
3. **Which scenes keep a year.** On the web: tea-garden, bonsai, valley, high-country, city (`WebScenes`, each with a `WebYear` that knows how to read the scene's year and how to place it — the city is built at a phase, the other four run on to it). On the Mac the Seasons group also holds wildflowers, which is not on the web; whether it keeps a year of its own is Unit A's first read.
4. **The signed download: what exists.** `bin/ambient install` already assembles `Ambient.app` (the icon, the Info.plist, the default config, the clip helper inside), signs it inside-out with a "Developer ID Application" identity when the keychain has one, with the hardened runtime, and verifies it. A Developer ID identity is in the Pro's keychain, and the installed app (build 627) carries it. What a download still needs: a secure timestamp on the signature (the install road signs with `--timestamp=none`), notarization and stapling, a disk image, and a script that does all of it in one attended command. Variorum's release road (`Tools/Release/release.sh` in that repo) is the worked precedent for the notary step and the image.
5. **The version and the build number.** The Info.plist says `1.0`. The build number is the commit count, and the public repo began from one seed commit: a build from `main` today would call itself build 2, while her installed app is build 627. No tag exists in the public repo (the old `v1.0` tag, the return point to the seventeen-scene show, lives in the private archive).
6. **What a stranger meets on first open — two edges that were ruled when the app was hers alone.**
   - *Nothing says how to leave.* The show fills the screen, the cursor hides, and "no on-screen hint says how to close it" (rail 5). Her ruling then, in her words: "only esc - this is not for other people, this is just for me." The premise has changed: other people will now download it.
   - *A Variorum-named folder in their home.* The show writes `~/.variorum/ambient.log` and `ambient.state` wherever it runs. D4 of VX-1140 ruled "document only" when the question was a repo people clone and read; a download puts that folder in the home of someone who has read nothing.
7. **VX-1042 was fixed once in the rule and failed on the screen.** `HandlePress` (the pure rule, pinned) is right; the fourth live look (`notes/vx-1035-plan.md` §15) showed the Esc is never delivered to the panel while the mouse button is held, so the rule never hears it. The named next road is a handle AppKit handles itself, reading key-downs during the drag, behind the same rules. Its proof is a walk on the real screen (`notes/vx-1035/fix-1-handoff.md` has the six steps).
8. **VX-1043.** 26 hover hints (`.help(…)` and friends) in `Sources/Ambient/`. None is ever seen: a system tooltip draws beneath the show. Each either becomes visible text or goes; the wording of anything that becomes visible is hers.
9. **VX-531 is traced by reading and has never been reproduced.** `notes/vx-531-activation.md` names the arms of a live repro; it needs the screen. If no arm brings the show up from a background shell, what to do is a product call (keep refusing, or come up unfocused with the cursor showing) — hers, after the repro.
10. **VX-1044.** The numbers are `notes/vx-1035/soak.md`'s. One fix serves both flock scenes; the black-and-white murmuration's motion is pinned and must stay identical.
11. **VX-1144 and VX-1145** are bash on the command road with `CommandRoadTests` as the pin pattern.
12. **The site.** `src/pages/variorum.astro` with `DownloadButton.astro` and `src/data/variorum.json` is the download-page precedent; the DMG lives on the site's downloads host. The site's own rules bind there: every published word is hers, a placeholder is marked as one, one reviewer, deploy only at her word.
13. **Housekeeping found on the way:** `bin/githooks/__pycache__/` is untracked and not ignored in the main clone (a `.gitignore` line; rides Unit B).

## Decision points (sitting 1 — her rulings land here verbatim)

- **D1 — where the download lives** (named hers at kickoff by the ticket). (a) The site's downloads host, `…/ambient/Ambient-<version>.dmg` — the road Variorum's DMG takes; her download counts work as they do today; the repo's README and Releases page link to the page. (b) GitHub Releases on this repo — the DMG attached to a tagged release beside the source; counts come from GitHub. (c) Both. **RULING (2026-12-03, sitting 1, chosen from the presented options): (a) — her site.** So: `Ambient-1.0.dmg` under the site's downloads host's `ambient/` folder, a name that never changes once the page points at it; the page's button reads its facts from a small data file on the site, as Variorum's does.
- **D2 — the version word** (named hers at kickoff by the ticket). (a) 1.0 — the first version anyone else can get. (b) 1.1 — since 1.0 once named the seventeen-scene show. (c) 2.0. **RULING (2026-12-03, sitting 1): (a) — 1.0.**
- **D3 — does the app say how to leave?** (new ground on R-997-2, survey 6). (a) One quiet line on the very first open on a Mac, fading after a few seconds, never again. (b) The same line on every open from the icon (never on the command road). (c) Stay silent; the download page and the README say it. The line's wording is hers in every case. **RULING (2026-12-03, sitting 1): (a) — once, on the very first open.** The option as she chose it: "One quiet line (something like \"Esc ends the show · Tab for scenes\") fades in for a few seconds the first time Ambient ever runs on a Mac, then never again. Your Macs have already run it, so you never see it." The architect's reading of the edges, for Unit E's brief: the line belongs to the icon door — a first run by the command road neither shows it nor spends it — and a Mac that already holds any of Ambient's own files has already run it.
- **D4 — the files in a stranger's home** (new ground on VX-1140's D4, survey 6). (a) A Mac that already has `~/.variorum` (hers; anyone who set up the claim convention) keeps everything where it is; a Mac without it gets Ambient's own folder, `~/Library/Application Support/Ambient/`. No change to Variorum. (b) Keep as ruled: `~/.variorum` everywhere, documented. (c) Move it for everyone, hers included — a lockstep with Variorum's stage hook, its own effort. **RULING (2026-12-03, sitting 1): (a) — strangers get Ambient's own folder.** The option as she chose it: "A Mac that already has ~/.variorum (yours, or anyone who set up the stage-claim convention) keeps everything exactly where it is. A Mac without it uses ~/Library/Application Support/Ambient instead. No change to Variorum." This amends VX-1140's D4 for the Mac that has no `~/.variorum`; on one that has it, D4 stands untouched.

All four rulings were taken through the sitting's question dialog, each the recommended option; no free-text notes rode the answers. Her one word outside the dialog, at the kickoff: "the stage coordinator is named dec3".

Defaults taken unless she says otherwise (each the nearest precedent; none is built before she has seen this list):

- **The artifact is a disk image** (drag to Applications), signed, notarized and stapled — Variorum's shape, plainer.
- **Apple silicon, macOS 26 or later** — what the package builds and what both her Macs can prove. An Intel slice could be built but not run by anyone here.
- **Build numbers never go backwards:** a fixed base above every private-era build is added to the public commit count.
- **No updater.** The page is where a new version is found; `git pull && bin/ambient install` stays the road for people who build it.
- **The Mac's half of the season bug is fixed with the web's** (survey 2), and R stays as it is.
- **One branch and one PR here, one branch and one PR on the site.** The attended tail — the notarized release run from merged `main`, the upload, the installs on her Macs, the site deploy once her description is in — runs at her word after the merge, as VX-1140's flip did.
- **The cast is hers, from the ticket:** Opus subagents for all of it — `opus-implementer` per unit, `opus-reviewer` for the ladder. Fable orchestrates and never implements.

## Acceptance units (one implementer session each, strictly in sequence; the evidence is named before the first spawn)

The sizing, said plainly per the guidance: this is six small units under one theme, by her composition of the umbrella. None is phase-sized but the download, which is one road with a drill. The plan file stays readable whole only if each unit's record is kept lean.

| # | Unit | Members | Evidence that closes it |
|---|---|---|---|
| 0 | **The first live look** (the orchestrator's hands, a stage window by the coordinator's GO) | VX-531's repro arms | The arms of `notes/vx-531-activation.md` run and logged; either a road that works, or the product call brought to her |
| A | **The season survives a rebuild** | VX-1155 | Red-on-old pins: the Director's rebuild keeps the year for every scene that has one; a show built at a phase stands at it on its first frame; the page's refit carries the year. `swift test -c release`, the engine and page node tests, a headless-Chrome resize walk over all five web year scenes; the pixel-size change seen on the real screen at the second live look |
| B | **The command road and the files' home** | VX-1144 · VX-1145 · D4's rule (the show and the road agree on one home: `~/.variorum` where it exists, else Ambient's own folder) · VX-531's fix if the look finds one · the `.gitignore` line | `CommandRoadTests` pins red on old; `--stage-dir` end to end against a scratch lock directory; the home rule's edges enumerated on paper and ruled before the build, then pinned under a scratch HOME both ways; README and AGENTS.md say what is now true |
| C | **The panel** | VX-1042 · VX-1043 | The pure rules' pins; the six-step walk on the real screen; the hint table (each hint → visible text or dropped) approved by her for wording before it lands |
| D | **The heavy scenes** | VX-1044 | `AmbientRender --bench` at 16× and 32× before and after, on the same machine in the same hour; the murmuration's motion pin and the frozen koi untouched; the burn-in and year-long bars green |
| E | **The download** | VX-1153, with D1 and D2 as ruled, and D3's first-open line (its wording brought to her before it lands) | The drill: the release script run end to end in a dry mode that stops before Apple, then attended with her; the image carrying a quarantine mark assessed by Gatekeeper as notarized Developer ID, mounted, the app copied out and assessed again; the first open looked at on the real screen |
| F | **The site** (the site repo) | VX-1154 · VX-1155's site half | `npm run build` and the site's node tests; headless-Chrome stills of the page, phone and desktop; the resize walk on the site's playground; her preview. The page deploys only after her description replaces the draft |

Then one ladder over this repo's combined diff (`opus-reviewer`, fresh each round, the cap five), one reviewer sweep over the site's diff (the site's rule), the merge, and the attended tail.

## Cast and environment for this effort

Fable orchestrates (this session) and never implements; `opus-implementer` per unit, fresh per unit; cold review `opus-reviewer`, one ladder over the combined diff, Variorum's `notes/REVIEW_PROMPT.md` verbatim by its path in that repo. One agent at a time.

Traps, carried into every brief:

- **The stage.** Anything that puts a window on the Pro's screen — a show from this worktree's bundle, a walk, a look at the image's Finder window — waits for the stage coordinator's GO and runs under the claim it names. Headless work needs none: `swift build`, `swift test -c release`, the Web build, node tests, headless Chrome, `codesign`, `spctl`, `hdiutil` without a window.
- **Her installed Ambient is the coordinator's road.** `/Applications/Ambient.app` (build 627) is what the coordinator raises between sessions. Nothing here runs `bin/ambient install` before the attended tail; a look runs the worktree's own bundle (`bin/ambient build`), and only inside a stage window.
- **The process name.** A `pgrep -x Ambient` hit may be the coordinator's show or one of the test suite's few-second stand-ins. Read `bin/ambient status`; touch nothing whose pid is not yours.
- **`swift test -c release` is the loop** (debug takes minutes by design). It runs real processes for the claim and command-road suites; it is headless and needs no stage.
- **The Web build needs the swift.org wasm toolchain** (`Web/README.md`, "Building"). Unit A is expected to rebuild `Web/dist`; no other unit should, and one that thinks it must stops and returns to the architect.
- **Public copy.** Every commit, note and file name publishes on push. The pre-push guard is on for every worktree of this clone; a refusal is fixed in the commits, never bypassed. No account name, team identifier, credential name or home path goes into a record.
- **Signing and Apple.** Signing with the Developer ID may raise a keychain prompt (hers to answer). Notarization is attended: no session submits to Apple or uploads anything without her word in that moment.
- **The site repo** is another project with its own rules; its `CLAUDE.md` is read first by anyone who works there, and nothing deploys.
- Commit per piece, push after each; a LIVE STATUS section from the first commit; foreground waits only; no attribution trailer; never rewrite history.

## UNIT 0 — the first live look (the orchestrator's own hands; VX-531)

Run in a stage window on the coordinator's GO, under the claim it names, from the main clone (`~/dev/ambient`, which is `main`) so this worktree's build is never touched while an implementer works in it. The arms are `notes/vx-531-activation.md`'s, each with `--allow-claimant vx-1152` and `--min-idle 0`, the log read after each: the control (the terminal in front); the case (another app in front, the command from a background shell — a detached tmux and `ssh localhost`); the case with the regular activation policy; the case followed within two seconds by an Apple Event `activate`; the icon door. Every arm ends with `off` and a `status` that reads `OFF`. The record is a dated section here: one line per arm (what was in front, how it was launched, the exit code, the `DECLINE … retry-allowed=` line or `ON`). If an arm brings the show up from a background shell, that arm is Unit B's fix; if none does, the two product choices go to her.

## UNIT A BRIEF — the season survives a rebuild (one implementer session; VX-1155)

**Goal.** When the picture is rebuilt at a new size, the scene on screen keeps its place in its year. Three places rebuild a picture: the Mac's pixel-size change, this repo's page on a resize, and the site's page (the site is Unit F's — not touched here).

**Read first, whole:** this plan to the end of this brief; `README.md` (it is the contract: "The panel", "The scene system"); `Web/README.md`; `Web/playground/README.md`; `Sources/AmbientKit/Web/WebYear.swift` and `WebShow.swift`; `Sources/AmbientKit/Scene.swift` (the Director, `rebuilt`); `Sources/Ambient/HostPanel.swift` (`rebuildPicture`); `Web/playground/src/stage.ts`.

**What reading has established (verify it; say so if it is wrong):**
- The page: `stage.ts` `refit` → `build(scene, box)` → `engine.createShow({ scene, width, height, fps, keepClear })`, carrying the speed and nothing else. The new show's year is never placed.
- The Mac: `Host.rebuildPicture` → `Director.rebuilt(size:config:seed:)` → the scene on screen built afresh from a new seed, and so at the point of its year that seed draws (the first reading said "from the start of its year"; Unit A corrected it). She has not reported the Mac; it is the same class and is fixed here by the architect's ruling.
- Six scenes keep a year on the Mac (valley, high-country, bonsai, tea-garden, wildflowers, city); five of them are on the web. What knows how to read and place each one's year today lives web-side, in `WebYear`.

**The rules the fix must meet (the architect's; these are not the implementer's to trade away):**
1. **The year's phase is the contract.** After a rebuild the scene stands at the phase it stood at before, for every scene that keeps a year, at every size the scene supports. While a turn of the year is under way (`seekYear`), the phase carried is the one being turned to.
2. **No picture of another season is ever shown.** Building the new show at the start of its year and then turning it to the phase in sight is still the bug, smaller. The new picture first appears at the carried phase; until it can, the old picture stays (the page already stretches the old picture to cover the box; the Mac swaps in one transaction).
3. **Everything else about a rebuild stays as it is.** The Mac still builds from a fresh seed and still carries the cursor, the queue and the history; a scene she has just turned off is still not brought back. **R** is unchanged: R asks for a new beginning, a new size does not. (The words "from the start of its year" stood here and were wrong — R-A5 below.) `go`, `next`, `prev`, a dissolve between scenes: unchanged.
4. **One home for what a scene's year is.** How to read a scene's year and how to place it is known in exactly one place, which both the Director's rebuild and the web's seek and build use. The page-facing mapping (quarters from spring, the phases where each season reads as itself) stays the web's. No second per-scene table.
5. **The hour of a scene's own day** (the garden, the high country, the valley, wildflowers keep a day of their own): carried where the scene has a road that places it; where it has none, the rebuild lands by the rule the turn already uses (the middle of a day) and the record says so, scene by scene. PROVISIONAL — her report names the season; the hour riding along is the architect's call and is listed for her.
6. **The cost is measured before the road is chosen.** A run-on placement is simulation spent before the first frame. On the web no single step may exceed what a step may take today; on the Mac the swap happens on the main thread.

**The order of work, with ONE return to the architect in the middle (the implementer proposes, the architect rules):**

*Step 1 — pins, red on today's code, and no fix yet.* (a) A Director-level test: each of the six year scenes, run to a phase well inside a season that is not the opening one, then `rebuilt` at another size — the new Director's scene reads the same phase (state the tolerance and why). (b) A page-level test in `Web/playground/test/` against the stand-in engine: a refit that rebuilds carries the year. (c) An engine-level test in `Web/test/` for whatever the engine must newly promise — written against the proposed contract, so it may wait for step 2's ruling. Run them; record each as red on old, with the failing line.

*Step 2 — the proposal, returned BEFORE any fix is built.* A short section in this file, then stop and hand back: where the one home of a scene's year lives and its shape; how the Mac's rebuild places the year, with the measured wall time of a placement for each of the six scenes at 576 × 373 and 864 × 559 (release build; the worst case, a phase late in the year); how the page's rebuild gets a show that first appears at the phase — the engine's contract change, if any, in `ambient-engine.d.ts` terms — with the measured cost per step in the module and how rule 2 holds while it runs; what happens to a rebuild that arrives during a dissolve between scenes and during a turn of the year; the hour-of-day table for rule 5; anything the reading above got wrong.

*Step 3 — after the architect's ruling lands in this file:* build it; the pins go green; each pin's redness re-proved by a behavioural revert (commit first; the record names the revert before it starts and the restore is verified by `git diff`); `Web/dist` rebuilt with `Web/build.sh --opt --thumbs` exactly as the shipping build is made, and the committed page rebuilt through `Web/playground/build.sh`; README, `Web/README.md` and `Web/playground/README.md` corrected in place wherever this change makes a sentence untrue (the README's "newly seeded" passage and the Director's doc comment among them).

**Evidence (the unit closes on this):**
- `swift test -c release`: the count line, 0 failed. `node --test Web/test/` and `node --test Web/playground/test/`: the count lines. `Web/playground/build.sh --check`.
- A headless-Chrome walk on this repo's page with the real module, served from the worktree: for each of the five web year scenes, turn the year to autumn and then to winter by its glyph; at each, resize the window twice (wider, then to a phone's shape and back) and read the season before and after from the page's own state; a still before and after each resize. Then one resize in the middle of a turn, and one in the middle of a dissolve between two scenes. A table in the record: scene × season × resize → carried or not.
- For the Mac, without a window: a before-and-after still of a rebuilt Director for each of the six scenes at a phase in autumn (the offscreen aids or a test helper), looked at.
- No stage, no window, no `bin/ambient install`, no `bin/ambient on`. The site repo is not opened for writing. Chrome runs headless only.

**Record.** A `UNIT A — LIVE STATUS` section appended to this file at the FIRST commit and flipped with every piece (`DONE (hash)` · `IN-PROGRESS — exactly what remains` · `NOT-STARTED`; every unverified claim marked PENDING), then a closing record: the mechanism as traced, the ruling built to, the evidence lines, what is PROVISIONAL, and flags for the architect. Commit per piece and push after every commit; commits say `Part of VX-1155`; no attribution trailer; never `git add -A`. Waits are foreground only: an implementer that ends its turn "waiting on a run" has ended. The traps in "Cast and environment" bind.

## UNIT B BRIEF — the command road and the files' home (one implementer session; VX-1144 · VX-1145 · D4)

**Goal.** The command road's refusals are one line each; a lock directory of one's own works end to end; and on a Mac that has no `~/.variorum`, Ambient keeps its own files in its own folder.

**Read first, whole:** this plan through this brief; `README.md` ("The two doors", "The rails", "Dev aids"); `AGENTS.md`; `bin/ambient`; `Sources/Ambient/main.swift`; `Sources/AmbientKit/StageClaim.swift`; `Tests/AmbientKitTests/CommandRoadTests.swift` and `StageClaimTests.swift`; `notes/vx-1140-plan.md`'s "ROUND 1 FIX FLAGS" and Unit B's flag F-B1.

### Piece 1 — VX-1144: the usage errors

- `clip`'s `--seconds`, `--speed`, `--size` and `--fps` with a missing value give the one-line usage refusal and exit 2, through the `wants` helper `on` already uses.
- An unknown argument to any verb prints ONE line on stdout that names the verb and the argument, and exits 2. The whole header is printed only when it is asked for (`ambient help`, `-h`, `--help`) — exit 0 — or when the verb itself is unknown. Propose the line's words in the record; they are public copy in the road's own plain voice.
- Pins in `CommandRoadTests`, red on old: each of the four options without a value; an unknown argument to `on` and to `clip` (exactly one line on stdout, exit 2).

### Piece 2 — VX-1145: `--stage-dir` on the command road

- `bin/ambient on --stage-dir DIR` passes it to the app AND makes the road's own claim gate read `DIR` in place of the default lock. With it, the documented claim convention works end to end for someone whose lock lives elsewhere.
- Nothing else reads it: `off`, `status` and the asks find the show by its state file, as now.
- Pins, red on old: with a non-`HOLD:` claim in a scratch `DIR`, `on --stage-dir DIR` refuses and names the holder while the default lock is free; with a `HOLD:` claim there it does not refuse for the claim; an `on` without the option is unchanged by a claim in `DIR`.
- AGENTS.md and the README's "Dev aids" paragraph say what is now true (the option is no longer the window app's test aid only).

### Piece 3 — D4: the files' home (her ruling, sitting 1)

Her ruling, as she chose it: "A Mac that already has ~/.variorum (yours, or anyone who set up the stage-claim convention) keeps everything exactly where it is. A Mac without it uses ~/Library/Application Support/Ambient instead. No change to Variorum."

The architect's rules for the edges (decided here, on paper, before the build — if the code shows one of them cannot hold, STOP and return with what you found):

1. **What moves.** Exactly Ambient's own four files: `ambient.log`, `ambient.state`, `ambient.ask`, `ambient.refusing`. On a Mac with no `~/.variorum` they live in `~/Library/Application Support/Ambient/`, beside the config files already there.
2. **What never moves.** The default lock stays `~/.variorum/stage.d` on every Mac (or what `--stage-dir` names): on a Mac without the folder that path does not exist and the stage is simply free, exactly as today. So someone who adopts the claim convention creates `~/.variorum`, and from the next launch Ambient's files join it — the ruling's own words. Variorum's stage hook keeps reading `~/.variorum/ambient.state` and is right on every Mac that has a stage. The pre-push guard's private list (`~/.variorum/private-tokens.txt`) is a pusher's own file and is not part of this.
3. **One rule, one home.** "Which folder is Ambient's home" is decided in exactly one place for the app (a pure function of the home directory and whether `.variorum` is a directory there, pinned) and one for the road (the same rule in bash, pinned against the same cases). The show decides once, at launch; the road decides at each invocation.
4. **Read both, write one.** The folder can appear between a launch and a later command (someone sets up a claim while a show is up). So the road, finding no live show's state in the home it chose, looks in the other before it concludes none is up; a request to the show is written beside the state file of the show it found; `log` reads the chosen home's log and, where that has none, the other's. The show itself writes only where it decided at launch. `off`, `status`, `next`, `prev`, `scene`, `queue` must all work across that flip; pin it.
5. **`--user-config`** keeps meaning what it means (the config, the weather files and `last.json`); it does not move the four files.
6. **Her Macs are byte-for-byte unchanged.** With `~/.variorum` present every path, every log line and every refusal is what it is today. The existing suites run under a sandbox home that has `.variorum`; they must pass UNMODIFIED — zero edits to an existing test is the parity proof. The new cases are new tests under a sandbox home without it.

Docs: the README and AGENTS.md state the rule once, name the folder as "Ambient's home" there, and every other mention points at it rather than repeating two paths. AGENTS.md's heritage paragraph is rewritten to the truth: the name is Variorum's because the show began there; a Mac that never had it never gets it.

### Piece 4 — housekeeping

`__pycache__/` ignored (the guard's Python leaves one in `bin/githooks/`).

### VX-531

Nothing. The first live look (its dated record is in this file) found no failing case, so there is nothing to pin and nothing is built. The host's `DECLINE` line stays as it is.

**Evidence (the unit closes on this):** `swift test -c release` — the count line, 0 failed, and the statement that no existing test was edited (`git diff --stat` over `Tests/` showing only added files or added cases); each new pin's redness proved by behavioural revert (commit first; the record names the revert before it starts; the restore verified by `git diff`); a scripted run of the road under two scratch homes (one with `.variorum`, one without) using the test suite's stand-in show — never a real show — with the transcript in the record: where each of the four files landed, and the flip of rule 4. No stage, no window, no `bin/ambient on` against the real home, no `bin/ambient install`.

**Record.** A `UNIT B — LIVE STATUS` section appended to this file at the FIRST commit and flipped with every piece, then a closing record. Commit per piece, push after each; commits say `Part of VX-1144`, `Part of VX-1145` or `Part of VX-1152` (the home rule and the housekeeping) as fits; no attribution trailer; never `git add -A`. Foreground waits only. The traps in "Cast and environment" bind.

## UNIT C BRIEF — the panel (one implementer session; VX-1042 · VX-1043)

**Goal.** Esc really puts a lifted row back, and nothing in the panel promises a tooltip that can never show.

**Read first, whole:** this plan through this brief; `README.md` ("The panel"); `notes/vx-1035-plan.md` §12 (D), §14 and §15; `notes/vx-1035/fix-1-handoff.md` ("VX-1042 — Esc during a lift"); `Sources/Ambient/Panel.swift`, `PanelReorder.swift`, `SceneRow.swift`, `ScenesTab.swift`, `SettingsTab.swift`, `ClipsTab.swift`; `Sources/AmbientKit/Host/RowLift.swift`; `Tests/AmbientKitTests/BrowserRuleTests.swift`.

### Piece 1 — VX-1042: Esc while a row is lifted

What is established: the pure rule is right and pinned (`HandlePress`: Esc puts the row back and holds the rest of that press). On the real screen, twice, the Esc never reached the panel while the mouse button was held, so the rule never heard it (`notes/vx-1035-plan.md` §15). The handle today is a SwiftUI drag gesture.

The architect's rules:
1. **The handle's press is handled by AppKit, and the key is read where the drag is read.** The handle becomes a view that takes its own mouse-down and follows the press itself, reading the drag, the release AND key-downs from the application's own event queue for as long as the button is down — the classic tracking shape. The same pure rules decide everything (`HandlePress`, `RowLift`, `BrowserRules`); no rule is rewritten and no existing pin is edited.
2. **Nothing about input is added to the rails.** No event tap, no global monitor, no reading of key state from the system: rail 4 stands as written. If, built this way, a key-down still does not arrive during the press, that is the finding — the log must be able to say so (rule 3) — and the next road goes to her, because it would touch a rail.
3. **The log can tell the look what happened.** Besides `LIFT    NAME put back (esc)`: one line when a lift begins and one when a key-down is seen during a press that has lifted (its key code), so a walk can tell "the key never came" from "the key came and the row moved anyway".
4. **Everything else about the handle is unchanged:** the lift, the gap, the landing, the scroll near the edges, letting go outside the list, the menu and the option-arrow keys, only under All.

Pins: `BrowserRuleTests` unmodified and green. What can be pinned headlessly about the new handle (the sequence of calls a press, moves, an Esc, more moves and a release make into the model) is pinned through whatever seam the build exposes; say plainly in the record what only the screen can prove. The screen's proof is the six-step walk of the handoff named above, run by the orchestrator in a stage window after this unit's build; this unit closes only on it.

### Piece 2 — VX-1043: the hover hints

There are 26 `.help(…)` sites in `Sources/Ambient/`. None is ever seen: a system tooltip is drawn beneath the show.

The architect's rules:
1. **No `.help` remains.** A hint that can never show is not kept as a hint.
2. **What a hint told VoiceOver is not lost.** Where the words still help someone who cannot see the face, they become an accessibility hint or label on the same control. Nothing visible changes for these.
3. **A hint that says something the face does not becomes visible text** — a quiet caption or a word on the control, in the panel's own type — only where the panel has the room and only for something a person needs. Candidates by the architect's reading, to confirm or refute against the faces: the scene's one-line summary on its row; that a double-click on the picture plays and closes; why there is no handle under a group chip; that one scene always stays on; where a clip is saved; what leaving the minutes field empty means.
4. **The words are hers.** Build each visible line with a proposed wording, mark every one PROVISIONAL in the record, and list them in ONE table: the control, the old hint, the disposition (dropped · accessibility only · visible), the proposed visible words, and a still of the panel region where it shows. She approves or rewrites them before the merge; nothing else in the unit waits for that.
5. **The panel does not grow or reflow** beyond what a caption needs; every fixed-size text keeps a line limit. Stills of all three tabs before and after, at the panel's own size, made without a window if the build has a headless way to render the panel's views — and if it has none, say so and leave the stills to the orchestrator's look.

**Evidence (the unit closes on this):** `swift test -c release` — the count line, 0 failed, no existing test edited; the hint table complete (26 rows, every site accounted for); a grep showing no `.help(` left in `Sources/Ambient/`; README corrected in place where it speaks of tooltips or of the handle's mechanics; then the orchestrator's walk and look on the real screen. No stage, no window, no `bin/ambient on`, no `bin/ambient install` by the implementer.

**Record.** A `UNIT C — LIVE STATUS` section appended at the FIRST commit and flipped with every piece, then a closing record. Commit per piece, push after each; commits say `Part of VX-1042` or `Part of VX-1043`; no attribution trailer; never `git add -A`. Foreground waits only. The traps in "Cast and environment" bind.

## UNIT D BRIEF — the heavy scenes (one implementer session; VX-1044)

**Goal.** The flock (starlings and murmuration share one update), the sand garden and the shore cost less at 16× and 32×, and not one pixel of any scene changes.

**Read first, whole:** this plan through this brief; `notes/vx-1035/soak.md` (the method, the table, the MINOR items); `README.md` ("The scene system", "Dev aids", "Tests"); `Web/README.md` ("32-bit rules for scene authors"); the three scenes' sources and their test files.

**The numbers to beat (the soak's, offscreen, ms a frame at 16× / 32×, 576 × 373, 12 fps):** starlings 5.4 / 9.7; murmuration 4.5 / 9.3 (0.23 ms an update call); sand garden 4.0 / 8.4; shore 2.0 / 3.5. The sand garden is also just over 1 ms a frame at 1× after two simulated hours, and its footprint creeps about 0.16 MB an hour with no leak found.

The architect's rules:
1. **Pure speed. The picture is byte-identical.** For the same seed, size, clock and pointer script, every frame a touched scene renders after the change equals the frame it rendered before — at 1×, 16× and 32×, early and two hours in. This is stronger than the existing motion pin and it is the bar: her favourite scene is the starlings, and the black-and-white murmuration's birds are liked exactly as they are. Prove it with frame hashes from the offscreen aid, before and after, across several seeds and both screen sizes, and keep the comparison script's output in the record. If a byte-identical change cannot move a number meaningfully, return with the profile and the numbers; do not trade the look for speed.
2. **Measure first, on a quiet machine.** Before any change: the soak's own bench commands for the four scenes at 1×, 16× and 32×, one run at a time, load noted at start and end, re-run if the machine was busy. Then find where the time goes (a profile, or timed sections), and write the finding into the record before the first optimisation. After: the same commands, the same hour.
3. **The frozen and the pinned stay as they are.** `koi` renders as it did at the seed commit; the murmuration's motion pin, every burn-in bar, the year-long and hour-long runs, the click storms — all green, none edited.
4. **The web's rules bind shared code.** A touched scene that is one of the web's fifteen still obeys the 32-bit rules and traps at no size. If any touched scene is on the web, rebuild `Web/dist` the shipping way (`Web/build.sh --opt --thumbs`) as this unit's LAST piece and re-run both node suites; this is the one unit besides A that may rebuild it.
5. **The sand garden's creep:** find its cause if an hour of looking finds it, fix it only under rule 1, and otherwise record what was ruled out.

**Evidence (the unit closes on this):** the before and after table (scene × speed → ms a frame and ms an update, with the load at each run); the byte-identity proof of rule 1; `swift test -c release` — the count line, 0 failed, no existing test edited; the node suites if `Web/dist` was rebuilt. No stage, no window.

**Record.** A `UNIT D — LIVE STATUS` section appended at the FIRST commit and flipped with every piece, then a closing record. Commit per piece, push after each; commits say `Part of VX-1044`; no attribution trailer; never `git add -A`. Foreground waits only. The traps in "Cast and environment" bind.

## UNIT E BRIEF — the download (one implementer session; VX-1153, with D1, D2 and D3 as ruled)

**Goal.** One attended command turns merged `main` into `Ambient-1.0.dmg`: a Developer ID signed, notarized, stapled disk image that a stranger's Mac opens without a warning — and the app inside says, once, how to leave.

**Read first, whole:** this plan through this brief (D1–D3's rulings above all); `README.md` ("The two doors", "Installing", "The rails"); `bin/ambient` (`info_plist`, `assemble`, `install`, `build_number`, `developer_id`); `Sources/Ambient/main.swift`, `Host.swift`, `ShowWindow.swift`; Unit B's closing record (the files' home — the first-open rule reads it). For the shape of a notary run and a disk image, Variorum's public release road is the precedent to learn from, not to copy: `~/dev/variorum/Tools/Release/release.sh` and `make-dmg.sh` (read-only; another project).

### Piece 1 — the version and the build number

- The version word lives in ONE place the Info.plist reads (today `1.0` is typed inside `info_plist`). D2: it is `1.0`.
- The build number never goes backwards: a fixed base, above every build the private history ever made (the installed app is build 627; take 1000), plus the public commit count. Pinned where the road's tests can reach it.
- `bin/ambient install` and `build` use the same two facts; nothing else about them changes.

### Piece 2 — `bin/ambient release`

One verb on the road, attended by design. In order, each step refusing in one line with its own exit code and leaving nothing half-made:

1. **Preflight.** On `main`, the tree clean, `HEAD` equal to `origin/main` (asked of the remote, not of a tracking ref); a "Developer ID Application" identity in the keychain; the notary credential answers (`xcrun notarytool history` with the keychain profile named by `AMBIENT_NOTARY_PROFILE` — the name is hers and is never written into the repo; with none set the road says what to set and stops); no file for this version already in the output folder (a published name is never rebuilt over).
2. **Build and test.** `swift build -c release`, then `swift test -c release` — a release is cut from a green tree (`--skip-tests` exists and says in the result line that it was used).
3. **Assemble and sign for distribution.** The one `assemble` gains the distribution mode: the same inside-out order, the hardened runtime, and a SECURE timestamp (the install road's `--timestamp=none` is what notarization refuses). No entitlements unless a refusal from Apple proves one is needed — and then it is named in the record with the refusal's text.
4. **Notarize the app** (a zip made with `ditto`), wait, staple, validate. On a refusal, fetch Apple's log into the output folder and print its issues.
5. **The disk image.** Plain and headless: a read-only compressed image named `Ambient-<version>.dmg`, its volume named Ambient, holding the app and a link to `/Applications`. No Finder scripting, no background picture, no window that needs the screen. Sign the image, notarize it, staple it, validate.
6. **Verify as a stranger's Mac would.** Gatekeeper's verdict on the image and on the app inside the mounted image (read-only, not browsed), both reading notarized Developer ID; `codesign --verify --deep --strict`; the image detached. Then a copy of the image given a quarantine mark, assessed again.
7. **Result.** The artifacts and every tool's output land in `~/Library/Developer/Ambient/Releases/<version>/` (outside the repo). One result line: the version, the build, the image's path, its size and its SHA-256. Then the next step in words: the upload is the site's own runbook and is not this command's.

`--dry-run` runs everything but Apple: it signs, builds the image and verifies signatures, skips steps 4's and 5's submissions and staples, writes into a scratch output folder, and says `DRY RUN` in its result line. The implementer proves the road with `--dry-run` only. **No session submits anything to Apple, and none uploads anything: the real run is hers, attended, after the merge.** A keychain prompt for the signing key, if one appears, is hers to answer — stop and report rather than retry.

Tests: the preflight refusals and the option grammar under the road's existing stand-in pattern (a scratch home, a stand-in for the tools that would reach Apple or the keychain), each one line and its exit code; the version and build facts.

### Piece 3 — D3: the first-open line

Her ruling, as she chose it: "One quiet line (something like "Esc ends the show · Tab for scenes") fades in for a few seconds the first time Ambient ever runs on a Mac, then never again. Your Macs have already run it, so you never see it."

The architect's rules for the edges:
1. **Which opens.** The icon door only. The command road never shows it and never spends it: an agent's first `on` while its person is away must not use up the one showing.
2. **"Ever run on this Mac"** is a pure rule over what is on disk at launch, pinned: any of Ambient's own files in either home Unit B's rule can choose, or any of its files in `~/Library/Application Support/Ambient/`, means it has run. A Mac with none of them has not. The showing is spent only once the line has actually been on screen: a refusal, or a show that ends before the line appeared, spends nothing.
3. **How it looks** is the implementer's proposal, returned with stills BEFORE it is built in (the implementer proposes, the architect rules, and the words go to her): one line, small, in the picture's own idiom rather than system chrome; it fades in after the show is up, stays a few seconds, fades out; it never takes a click or a key and nothing waits on it; it sits clear of the orbit's travel and is gone long before burn-in is a question; it does not appear in a clip or a thumbnail.
4. **The words are hers.** Build with the ruling's own example, "Esc ends the show · Tab for scenes", marked PROVISIONAL, and list it for her.
5. **Rail 5 is amended in the README in place:** it still says only Esc ends the show; the sentence that no on-screen hint says how to close it becomes what is now true — one line, once, on the first open from the icon.
6. `--user-config` probes and every test run under a scratch home; nothing here ever writes into her real folders.

**Evidence (the unit closes on this):** `swift test -c release` — the count line, 0 failed, no existing test edited; a `--dry-run` end to end with its transcript and the verification lines in the record; the first-open rule's pins both ways; stills of the line (headless if the build can render the host's layers without a window; if it cannot, say so and the orchestrator's second live look takes them under a scratch home). README's "Installing" gains the download as the first way to get the app, with building from source after it; `AGENTS.md` unchanged unless a sentence in it is now untrue. No stage, no window, no `bin/ambient install`, nothing sent to Apple, nothing uploaded.

**Record.** A `UNIT E — LIVE STATUS` section appended at the FIRST commit and flipped with every piece, then a closing record that ends with the attended run's checklist for her: the one command, what it will ask of her, what it prints when it has worked. Commit per piece, push after each; commits say `Part of VX-1153`; no attribution trailer; never `git add -A`. Foreground waits only. The traps in "Cast and environment" bind.

## The ledger

| # | Item | Status |
|---|---|---|
| 1 | Preflight, the survey, the worktree and branch, this plan | DONE 2026-12-03 |
| 2 | Sitting 1: D1–D4 asked and RULED (all recommended options) | DONE 2026-12-03 |
| 3 | The stage coordinator (dec3) told of the effort and its forecast | DONE 2026-12-03 — acknowledged; both live looks logged as early requests, the post-merge install logged as hers to call. Claims are made with Variorum's `Tools/stage` by its absolute path, only on dec3's GO |
| 4 | Unit 0 — the first live look (VX-531) | DONE 2026-12-03 — did not reproduce on the present app, five arms; the record is its own section below; its disposition is hers |
| 5 | Unit A — the season survives a rebuild | BUILT and ORCHESTRATOR-VERIFIED 2026-12-03 (`41763e6` … `6d3539b`; the verification is the file's last section). Open: the pixel-size change seen on the real screen (the second live look) and one quiet-machine measurement (PENDING, instruments ready). For the ladder |
| 6 | Unit B — the command road and the files' home | BUILT and ORCHESTRATOR-VERIFIED 2026-12-03 (`6fc3a30` … `439aaa7`). Open: `--stage-dir` and the app's home seen end to end only on a screen (the second live look covers `--stage-dir`; the home without `~/.variorum` cannot be seen on her Macs). For the ladder |
| 7 | Unit C — the panel | BUILT and VERIFIED 2026-12-03 (`721d57f` … `05fb8dc`); VX-1042's walk HELD on the real screen at the second live look. Open: her wording of the three visible lines and her choice on the row caption's length (V1). For the ladder |
| 7a | F-A1 — `WebRemakeTests` races other suites on the process-wide environment (found by the architect's run; the section below) | FIXED and ORCHESTRATOR-VERIFIED 2026-12-03 (`4ede3b9` … `a3d950a`): test-side only, nothing under `Sources/`; the pin red on old three of three; the architect's own full run 873 of 873. For the ladder |
| 8 | Unit D — the heavy scenes | BUILT and ORCHESTRATOR-VERIFIED 2026-12-03 (`c4d9ce9` … `4516c8f`), byte-identity re-proved independently by the architect. Open: a quiet-machine figure (every after figure but one round was taken under load). For the ladder |
| 9 | Unit E — the download | BUILT and ORCHESTRATOR-VERIFIED 2026-12-03 (`4c9e333` … `a3ce650`); dry run only — nothing sent to Apple. Open: the third live look (the line on the real screen, the image's window); her words for the line; her attended release run |
| 10 | Unit F — the site | NOT STARTED |
| 11 | The second live look | DONE 2026-12-03 17:07–17:08, GREEN (its section below): VX-1042, the season at a new pixel size, `--stage-dir` end to end |
| 11a | The third live look | DONE 2026-12-03 22:52–22:53 (its section below): the first-open line on the real screen; the image's window |
| 11b | The fourth live look | DONE 2026-12-04 04:44–04:45 (its section below): the caption unfolds, scrolls, right-clicks and drags as built; one finding, L4-1 (a caption click selects its row), for round 2's fix session |
| 11c | The fifth live look | DONE 2026-12-04 05:45–05:46 (its section below): L4-1 fixed on the screen; R2-2 and R2-3(a) hollow on the screen too |
| 12 | The ladder | CLOSED at round 2 (round 1: 0 · 0 · 4 MINOR · 5 NIT, fixed; round 2: 0 · 0 · 3 MINOR · 4 NIT, to the last fix session, the orchestrator's line-by-line check and a fifth look) |
| 13 | The attended tail: the release run, the upload, the installs, the site deploy | HELD for her word — VX-1213 carries it; the handoff has the kickoff |
| 14 | Held for her next sitting: VX-531's disposition · what R means for a seasonal scene, and where a clip of one begins (R-A5) · the hour riding along with the season (R-A3, PROVISIONAL) · the Settings caption "A new pixel size starts the scene afresh.", which now says less than the truth (the place is drawn anew; the season and the hour are kept) — her words | SITTING 2 (2026-12-04) RULED the first three and VX-1127 (below); the caption and the other wordings are still hers |
| 15 | The valley's build cost by season | MINTED as VX-1224 (Low), its quiet figures in a comment; seated under the reopened residual umbrella VX-1143 |
| 16 | Watch: `ClipHelperRunTests.thePanelsRoadSavesAClip` lost once under load in a full run | DID NOT RECUR in the run's later full runs — no ticket |

## Appendix — the binding principles (the 13b constitution, carried per the /architect-phase skill; its worked examples are Variorum's — the rules bind here where they apply, and P-5 and P-7 are the live ones for this effort)

- **P-1 — One capability registry.** Every user-facing act is declared exactly once: verb, scope (block/take/post/book), per-mode availability rule, its doors (menu / context / bar / shortcut / palette), and its refusal copy. Surfaces render their doors FROM the registry; gating is data, never per-view if-statements. A registry-walk test asserts every declared door exists and every rendered door is declared. This kills the D3/D4 class structurally — the capability matrix stays green by construction instead of by audit.
- **P-2 — Fire-and-DO (R115).** A rendered door either performs the act — including any mode-switch choreography, done visibly for the user — or delivers the operations layer's real refusal. A door that can never act in its context isn't rendered. Lecture-and-redirect is retired.
- **P-3 — One text surface, one liveness authority.** ONE TK2 surface component (live + read modes; one measurement brain — the width-gated remeasure; the shared canary) that every pane composes; the live editor core's identity machinery (`BlockRangeIndex`, crystallization) becomes its live mode, not a sibling implementation. "What text does this pane show, and is it live" is answered by ONE pure, unit-tested authority (`PaneTextAuthority`); views never re-derive it. Its invariants stated as code: exactly one live pane; the live pane is buffer-authoritative; read panes are projection-authoritative once caught up.
- **P-4 — Broadcasts carry signals, never decisions.** NotificationCenter may announce that something happened (mode changed, post opened); no listener derives business state or availability from a broadcast, and no flow's correctness depends on broadcast ordering. Cross-feature flows route through composition. (Stage 0's survey enumerates today's notification bus; Stage 1 disciplines it.)
- **P-5 — The friction doctrine (R116).** Repeated pushback against a rule marks an under-architected feature. The response is never another patch: write the feature's DESIGN MEMO — intended behavior whole, edge cases enumerated on paper, refusal wordings, undo story — get the author's rulings on the product-flavored edges, then build to the memo. Happy path ships first, but the edges are *decided at design time*, not discovered by the author. First two memos owed: **merge** and **the W ceremony**.
- **P-6 — The tutorial is the executable spec (R113).** The guided tutorial flow is the contract for every happy path. It stays green — automated where the harness allows, screenshot-walked otherwise — and any change that breaks a tutorial step is a regression by definition.
- **P-7 — Find bugs before she does.** Every layer keeps a proactive harness: the ops-layer soaks (exist), the board/view-model invariant soak (Stage 1), the registry walk (P-1), the per-batch scripted screenshot walkthrough. Red-on-old stays absolute: no bug-class fix without a pin that fails on the pre-fix code.
- **P-8 — Standing law, consolidated.** P1–P3 performance invariants bind the rebuilt layer exactly as they bind the substrate (invalidation ∝ realized rows; one live editor; virtualized long views). Overlays, never rendering attributes. Chrome `fixedSize` texts always carry a `lineLimit` (the b6dae25 class). `Theme/VoiceControls.swift` is THE chrome vocabulary. Complexity lives in the store; restraint lives in the UI.
- **P-9 — No god objects in the frontend either.** A view model mixing board layout, text authority, and gesture routing splits by concern (`TakesViewModel` at 890 lines is the standing counterexample). Same hygiene rule as the substrate, applied where it was being waived.

## UNIT A — LIVE STATUS (the implementer's record; kept current in every commit)

This session runs the brief's steps 1 and 2 only and then stops for the architect's ruling. Nothing of the fix is built in it.

| Piece | Status |
|---|---|
| A1 — the Director-level pin (`Tests/AmbientKitTests/SeasonRebuildTests.swift`) | DONE — red on today's code (below) |
| A2 — the page-level pin (`Web/playground/test/playground-stage.test.mjs`, the stand-in engine) | DONE — red on today's page (below) |
| A3 — the engine-level pin (`Web/test/engine.test.mjs`, against the proposed contract) | DONE — red on today's module (below); reshaped if the ruling picks another contract |
| A4 — the measured costs (the Mac's placements; the module's builds) | DONE — in the proposal, P2 and P3 (scratch instruments, not committed; their method is stated there) |
| A5 — the proposal (`UNIT A — THE PROPOSAL`, below) | DONE — returned to the architect; this session stops here |
| Step 3 (the fix) | RULED (R-A1 … R-A8, below); built by a fresh implementer session, pieces S0–S9 in the table that follows |

**Step 3 — the fix, to the ruling (a fresh implementer session, from `1ceb1e1`).** Every claim not yet re-run in this session is PENDING.

| Piece | Status |
|---|---|
| S0 — the "before" baselines for the byte-identity proof (R-A1b, P6), taken on `1ceb1e1` before any source change: `AmbientRender --frames` of the six (three sizes × three seeds, and seed 7 under the wandering pointer; 1200 PNGs) and the native harness dumps (`spec-full`, `spec-tall-frame`, `spec-city-keepclear`, and two scratch specs that turn the year by both roads) | DONE — on `1ceb1e1`: 1200 PNGs (the six × 576 × 373, 195 × 422, 864 × 559 × seeds 1, 2, 7, 20 s, `--clock 16:30`, and seed 7 at 576 × 373 under `--pointer wander`) and 235 harness cases (`spec-full` 135, `spec-tall-frame` 24, `spec-city-keepclear` 36, the two scratch seek specs 20 + 20: the five web year scenes × seeds 1, 2 × 576 × 373, 293 × 633, the year turned at step 120 to 0.6 and to 0.85). Scratch, never committed |
| S1 — `SeasonalScene` in the core and the six conformances; the plain initialiser IS the placing one asked for nothing (R-A1a); `WebYear` keeps only what faces the page | DONE (`41763e6`) — `Sources/AmbientKit/SceneYear.swift`; each scene's `init(size:seed:)` now calls its `init(size:seed:year:day:)` with nil, nil (the valley's is new and draws exactly as before, the bonsai's `year:` and the wildflowers' `day:` are new, the city's forwards to its own `yearPhase:`); `WebYear` lost its `read` closures, `RunOn.yearSeconds`, `RunOn.sceneYear`, the landing closures and the city's builder: it keeps `toScene`/`toPage`, the season points and the road (`.fresh`, or `.runOn` with its landing span of the day). Byte-identical to `1ceb1e1`, verified: 1200 of 1200 PNGs (`cmp` of the sha256 lists) and 235 of 235 harness cases (`diff -rq`, 940 files: every step's hash and every checkpoint frame, both seek roads included). `WebGlueTests` 17 of 17; the A1 pin still red (36 issues), as it must be: S1 changes no behaviour |
| S2 — the Director's rebuild carries the year and the hour of the scene it lands on (R-A3, R-A4); the Swift pins added (the hour, P4's rows) | DONE (`9512d7c`) — `Director.Carry` gains `year`/`day`; `Director.init` builds a start scene through `SeasonalScene` when either is set (`Director.build`); `rebuilt` reads them from the scene it lands on (P4: the scene dissolving in when it lands on it by name — a fresh copy of the same scene included, but a QUEUED copy goes back to the queue, so it lands on the scene on screen — else the scene on screen; nothing when the next scene arrives because the old one went) and has an internal twin taking `turningTo`, for the web's turn of the year. `SeasonRebuildTests` 11 of 11 green (`swift test -c release --filter SeasonRebuildTests`): A1, and new — the hour (R-A3), five P4 rows (by the order, by `go`, mid-R, a queued copy, the scene on screen turned off mid-dissolve), and three guards (a scene that arrives because the old one went carries nothing; every Seasons scene and only those conform; R-A1a, the placing initialiser at the seed's own point builds the plain scene, its picture identical now and 30 and 60 s on). Red-on-old by revert: PENDING (S7). Doc comments made true: `rebuildPicture`, `LiveChange`, `rebuilt` |
| S3 — `remake` in the glue, the export, the loader and the `.d.ts` (R-A2, R-A6); the engine-level pin reshaped to `remake`; the glue's own pins | DONE (`920a750`) — `WebShow.remake(size:seed:keepClear:)` builds the new show by `Director.rebuilt` (its internal twin with `turningTo`: while `seeking`, the phase `yearPhase()` reads, at day 0.5), copying the show's `ShowClock`; the old show is untouched. `ambient_show_remake` (`Web/Engine/Exports.swift`), `show.remake({ width, height, keepClear?, seed? })` in the loader (a RangeError for a size, an Error on a destroyed show), the contract in `ambient-engine.d.ts`. `createShow` unchanged. New `Tests/AmbientKitTests/WebRemakeTests.swift`, 7 tests (at rest, the speed/frame rate/dissolve/scenes' clock, the old show untouched, mid-turn at three moments, a turn waiting on a dissolve, mid-`go` and mid-R, a refused size and determinism): `swift test -c release --filter "WebRemakeTests|WebGlueTests"` 24 of 24. `Web/test/engine.test.mjs`: the A3 pin reshaped to `remake` and three tests added (mid-turn and mid-dissolve; the clock at 8×; the old show, the box, the refusals) — 31 of 31 on S4's module (`node --test Web/test/`) |
| S4 — `Web/dist` rebuilt the shipping way (`Web/build.sh --opt --thumbs`) | DONE (`3e29d8d`) — `9f97dbf1…`, 6 433 460 B (gzip 2 395 481, brotli 1 717 030; `40d33e22…` was 6 431 758); built under a load of 70–90 from other sessions (258 s to compile, then `wasm-opt`). The 15 thumbnails and `scenes.json` came out byte-identical (unchanged in git). `node --test Web/test/` 31 of 31 |
| S5 — the page's `build()` asks the live show to `remake`; the stand-in keeps the contract (`remake`, and `yearPhase()` mid-turn — R-A8); the page's pins; the committed page rebuilt | DONE (`0e85178`) — `stage.ts` `build()`: `old ? old.remake({ width, height, keepClear }) : engine.createShow(…)`, the page's own speed carry gone (the remake carries it). `standin.ts`: `remake` (made by the engine's own `createShow`, so the same refusals and the live count), and `yearPhase()` reads `seekTo ?? year`. `engine-types.ts`: `RemakeOptions`. Pins: A2's capture hook reshaped (`watchRebuilds`: the old show's phase at the moment the stage makes the new one, by `remake` or by `createShow`); new — the page remakes the live show and never asks the engine for a new one in place of it (the speed carried); the stand-in reads the year being turned to mid-turn; the stand-in remakes as the engine does. `Web/playground/build.sh` rebuilt `playground.js` (`index.html` unchanged); `--check` clean; `node --test Web/playground/test/` 86 of 86 |
| S6 — README, `Web/README.md`, `Web/playground/README.md` and the doc comments made true in place (R-A5's limits kept) | DONE (`149b9e4`) — the list is the closing record's S6 line; `Web/playground/README.md` unchanged (nothing in it made untrue); the R line and the clips' sentence untouched (R-A5) |
| S7 — red-on-old for every pin by behavioural revert | DONE — **revert 1 (S2) DONE** on `9512d7c`, touching `Sources/AmbientKit/Scene.swift` only (`if start != nil {` → `if start != nil, false {`, so `rebuilt` fills no `carry.year`/`carry.day`): `SeasonRebuildTests` 4 of 11 pass, 140 issues — the seven pins red (A1 36 issues at `SeasonRebuildTests.swift:94`; the hour 24 at `:150`; by the order 20, by `go` 20, mid-R 20, a queued copy 10, the scene on screen turned off 10, each at `:173` (the year) and `:176` (the hour)); the three guards and the oracle's own test green, as guards are. Restored with `git checkout`; `git diff` over `Sources/` empty. NOW STARTING on `0e85178`, one at a time, each restored with `git checkout` and checked by `git diff` before the next: **revert 2 (S3)** — `Web/dist/ambient.wasm` and `ambient-engine.js` replaced by `1ceb1e1`'s, `node --test Web/test/engine.test.mjs`; **revert 3 (S5)** — `Web/playground/src/stage.ts` replaced by `1ceb1e1`'s (the page's createShow road), `node --test` over the stage and stand-in tests; **revert 4 (R-A8)** — `Web/playground/src/standin.ts`'s `yearPhase()` back to reading the year it stands at, the same tests. Results: **revert 2** (the module `40d33e22…`): `engine.test.mjs` 16 of 20 — the four new tests red at their own lines (`tea-garden 293 × 633: stood at 0.1205, remade at 0.8967`; `tea-garden, a turn running on: turning to 0.125, remade at 0.9798`; "the remade show's clock: 100.000% unlike the hour it should read, 26.5% unlike the true hour"; `a.remake is not a function`), the guard green; restored, `Web/dist` back to `9f97dbf1…`, `git diff -- Web/dist` empty. **revert 3** (`stage.ts` of `1ceb1e1`): stage and stand-in tests 67 of 69 — A2 red (`tea-garden, season 0, resize 1: stood at 0.1448, remade at 0.8581`) and the page-remakes pin red (creates, not remakes); restored, `git diff -- Web/playground` empty. **revert 4**: 66 of 69 — A2 red ONLY at its mid-turn line (`tea-garden: remade mid-turn at 0.9058, the year turning to 0.375`; every season case before it green), and the two stand-in tests red: the mid-turn case is green for R-A8's reason and no other; restored, diff empty. **revert 5 (S3, the glue)**: `Sources/AmbientKit/Web/WebShow.swift` only — `init(remaking:)` built a plain `Director(size:config:seed:start:stay:catalog:)` with the default web config and a fresh `ShowClock` (the page's road before VX-1155): `WebRemakeTests` 2 of 7, 98 issues — at rest 52, the speed/frame rate/dissolve/clock 7, mid-turn 24, a turn waiting on a dissolve 2, mid-dissolve 13; the old show untouched and the refusal/determinism guards green; restored by `git checkout`, `git diff` over `Sources`, `Tests` and the Web code empty. ALL FIVE REVERTS DONE |
| S8 — the evidence: the suites' count lines; P6's byte-identity proof; R-A7's re-measure; the headless-Chrome walk (R-A8's additions); the Mac's stills | DONE — the suites, P6 on the final code, the Mac's stills and R-A7's re-measure before the stop; the walk, the comparison and the sweep after R-A9 (W1, W2) |
| S9 — the closing record (`UNIT A — CLOSING RECORD`, below) | DONE — returned on R-A7, ruled R-A9, closed at W4 |
| W1 — after R-A9 (the same implementer, continued from `e4c4d9b`): the headless-Chrome walk, its table and stills | DONE (`7ab44b9`) — 36 rows, 36 carried; the table, the one row the driver mis-judged and why, and the stills' folder are the closing record's "W1" |
| W2 — the Mac-against-module comparison on `9f97dbf1…`, and the size sweep with a `remake` at each season of each of the five year scenes at every size it visits | DONE — the sweep DONE: `Web/tools/soak.mjs` gains `--remake` (each year scene turned to each of its four season points, remade at the sweep's size — built standing there — and run five seconds under a clicking pointer); `node Web/tools/soak.mjs --minutes 0.5 --sizes 64x64,80x64,64x80,96x64,64x120 --seeds 1,2,3,4,5,6,7,8 --remake`: "16 scenes × 8 seeds × 5 sizes … 0 traps, 160 s; 800 remakes"; `--sizes 576x373,480x300,288x187,195x422,293x633,574x144,282x130 --seeds 1,2,3 --remake`: "16 scenes × 3 seeds × 7 sizes … 0 traps, 241 s; 420 remakes". The comparison: five of six specs done — `spec-quick` 15 of 15, `spec-planets` 9 of 9, `spec-planets-secret` 9 of 9, `spec-tall-frame` 24 of 24, `spec-city-keepclear` 36 of 36 identical at every step, Mac against `9f97dbf1…`, and each byte-identical to `40d33e22…`'s own dump; `spec-full` 117 of 135 identical at every step, per scene exactly `Web/README.md`'s table (koi-color 2, koi-ripple 8, koi 8, starlings 0, every other scene 9 of 9: libm's last bit, as before), its dump byte-identical to `40d33e22…`'s too (all six specs, 915 files, `diff -rq`). DONE (`49658b7`, `cb3bbb3`): `Web/README.md`'s sentences on the module that ships made true in place |
| W3 — one quiet-machine measurement (load under 5): the valley's autumn build in the module at 576 × 373; the Mac's rebuild of the valley in autumn at 576 × 373 and 864 × 559 | WAITING ON A QUIET MACHINE — the instruments are ready: the module's, a scratch copy of R-A7's table 4; the Mac's, `AMBIENT_REBUILD_BENCH=1 swift test -c release --filter rebuildBench` (`RebuildStills.swift`, committed). Tried once under a load of 34–45 to prove it runs; those figures are noise (summer read dearer than autumn at 864 × 559) and are not kept. PENDING: the load never fell under 5 — 20 to 110 from 13:26 to the close, the last reading 39.8 at 13:55 (others' builds and suites); not waited on, as R-A9 says |
| W4 — the record's close: this table flipped, the closing record's first paragraph replaced by what is now true | DONE (`2b43dbf`) |

**A1, red on old.** `swift test -c release --filter SeasonRebuildTests` on `2e4bd8c` (the tree before any fix): `theOracleReadsEverySeasonalScenesYear` passes (the six Seasons scenes are exactly the six the oracle reads); `aNewPixelSizeKeepsTheScenesPlaceInItsYear` fails with 36 issues of 36 cases (6 scenes × 2 size pairs × 3 seeds), each `SeasonRebuildTests.swift:94: Expectation failed: Self.apart(before, after) <= Self.tolerance`. The lines name where the scene stood and where the rebuild put it, e.g. `valley 576x373 → 864x559 seed 3: stood at 0.06270370190646957, rebuilt at 0.9167321585736047`; `tea-garden 576x373 → 864x559 seed 1: stood at 0.6704117378738788, rebuilt at 0.2559523287965165`; `bonsai 576x373 → 288x187 seed 1: stood at 0.3189329878629607, rebuilt at 0.9885581616013163`. The tolerance is 1e-6 of a year (the test's header says why).

**A2, red on old.** `node --test Web/playground/test/playground-stage.test.mjs` on today's page: 15 of 16 pass, the new one fails — `not ok 16 - a refit that remakes the show keeps its place in its year, in every season and mid-turn (VX-1155)`, at `playground-stage.test.mjs:514`, `'tea-garden, season 0, resize 1: stood at 0.14284328263889187, remade at 0.1318397511428015'` (the stand-in seeds every show at random, so the numbers change from run to run; three more runs: `stood at 0.143… remade at 0.367…`, `… 0.949…`, `… 0.925…`). It covers the five web year scenes, every season, three boxes (a wide short window, a phone upright, a laptop) and a resize mid-turn, where the year carried must be the one being turned to. Note for step 3: the stand-in's `yearPhase()` returns the year it stands at even while a turn runs; the contract (`ambient-engine.d.ts`) says the phase being turned to. The mid-turn case goes green only once the stand-in keeps that part of the contract.

**A3, red on old.** `node --test Web/test/engine.test.mjs` on today's `Web/dist` (`40d33e22…`): 16 of 17 pass; `not ok 16 - createShow({ yearPhase }) builds a scene with a year standing at that phase, on its first frame (VX-1155)`, at `engine.test.mjs:354`, `'tea-garden 576 × 373, built at 0.125: stands at 0.7215776250494147'` — today's loader passes no such option to the module, so the show stands at its seed's own point. Test 17, two guards that the option changes nothing else (no option, `null`, `NaN` or a string all give the seed's own picture; a scene without a year ignores it), passes before and after by design: it is a guard, not a pin. The pin is written against the contract this file proposes below (`createShow`'s `yearPhase`); if the ruling picks another shape, it is reshaped to it in step 3.

## UNIT A — THE PROPOSAL (returned for the architect's ruling; nothing of it is built)

### What the reading got wrong (first, because two of the rules lean on it)

1. **A fresh seed does not start a scene at the start of its year.** Every one of the six draws its opening point from its seed (`rng.unit()`: the tea garden's `ys`, the high country's `y0`, the valley's `yearStart`, the bonsai's `year`, the city's `seeded`, the wildflowers' `chosen`), so a scene built from a new seed stands anywhere in its year. The rebuild today therefore puts the scene at a random point, not at spring — the pin's lines show it (rebuilt at 0.917, 0.989, 0.256, 0.075 …). **R** is the same road (`Director.restart` → `make` → the plain initialiser): restarted six times from one Director, the valley landed at 0.170, 0.442, 0.392, 0.746, 0.170, 0.867 and the high country at 0.671, 0.996, 0.116, 0.422, 0.661, 0.943 (a scratch measurement). So the README's R line ("a seasonal scene from the start of its year") is untrue today, and so is rule 3's premise about R. Its history: `notes/vx-1035-plan.md` §4.3 offered R "from the start of its spring — for starting a recording at the top of the year"; R-1035-6 picked "R restarts the scene"; nothing ever placed the year. The clips' PROVISIONAL in the same file ("a seasonal scene starts at the top of its year") is untrue for the same reason. None of this is Unit A's surface; it is listed under the rulings below.
2. **Where placing lives today.** Not web-side: placing lives in the scenes' own initialisers where one exists — the tea garden's and the high country's `init(size:seed:year:day:)`, the city's `yearPhase:`, the wildflowers' `init(size:seed:year:)` (the tests' and the renders' doors). The valley and the bonsai have no placing door at all. `WebYear` holds per-scene closures that READ the year (five scenes) and which road a turn takes; it builds at a phase only for the city (its fresh road). The wildflowers' year is known nowhere outside the scene.
3. **Adjacent, not her report:** on the web each show keeps its own scenes' clock (`ShowClock`, run ahead of the true time at a speed other than 1×). A show remade by a refit starts its clock on the true hour, so at 8× a resize moves the city's sky, the colour koi pond's light and the reef's back to the true hour. At 1× nothing moves. The Mac keeps one clock for the process, which a rebuild does not touch.

### P1 — The one home of a scene's year

A protocol beside `AmbientScene`, in a new core file (`Sources/AmbientKit/SceneYear.swift`, carried by the web build like `Scene.swift`), and each of the six scenes conforming in its own folder, next to its own clock:

```swift
/// A scene that keeps a year of its own: where it stands in it, and the same place built standing at a point of it.
protocol SeasonalScene: AmbientScene {
    /// Seconds of the scene's own time in one of its years.
    static var yearSeconds: Double { get }
    /// Where it stands in its own year, 0 ..< 1, on its own calendar (the bonsai's 0 is late winter).
    var sceneYear: Double { get }
    /// Where it stands in a day of its own, 0 ..< 1 (0.5 noon); nil where it keeps none.
    var sceneDay: Double? { get }
    /// This size and seed built standing at `year` of its own year and `day` of its own day (nil: the seed's own).
    /// Every draw is made as the plain initialiser makes it, so the same seed builds the same place.
    init(size: PixelSize, seed: UInt64, year: Double?, day: Double?)
}
```

The names avoid the scenes' own (`yearPhase`, `dayPhase`, `year`, `day`), which differ in type from scene to scene. The tea garden and the high country conform with the initialiser they have; the city forwards to its own; the wildflowers' gains `day:`; the bonsai's `init(size:seed:growAhead:)` gains `year:` (placed before its pregrowth, which reads the year); the valley gains a placing initialiser that draws exactly as its plain one does and overrides two numbers. Both the Director's rebuild and the web read and place only through it. `WebYear` keeps only what faces the page: the quarters mapping (`toPage`/`toScene`: the identity, and the bonsai's), the four season points, and which road a turn takes with its landing window. Its `read` closures, `RunOn.yearSeconds`, `RunOn.sceneYear` and the city's builder closure go. *Not proposed:* moving `WebYear`'s closures into one core table keyed by type, with the wildflowers added. It would be one table, but it keeps each scene's fields known outside the scene, and the valley and the bonsai would still need placing doors in their own files.

### P2 — The Mac: the rebuild builds the scene standing where it stood

`Director.Carry` gains `year` and `day` (the scene's own). The `Director` initialiser builds its start scene through the protocol when either is set, and through the plain initialiser otherwise. `rebuilt` reads them from the scene it starts on: the scene dissolving in when that is the start scene by name, else the scene on screen (P4). It draws exactly as today, so the seed, the cursor, the queue, the history, the off-scene rule and `stay` are untouched. The swap stays one transaction with its first frame (`rebuildPicture`), so the first picture is at the carried phase and no other season ever shows (rule 2).

Measured (release, this Mac, an M3 Pro at a load of 3.7 to 4.0 on 12 cores; two runs, their medians within 0.4 ms of each other; scratch instruments, not committed). The act on the main thread is a new Director on the scene, which is what `rebuilt` builds, plus its first frame (`step(dt: 0)`). It was measured at five Director seeds per scene whose scene opens at 0.91 to 1.00 of its year: today's own code, standing late in the year. Each figure is the median of 15, with the maximum in brackets, in ms:

| scene | 576 × 373 | 864 × 559 | the same act at any point (576 / 864) | the road not taken: run on 0.95 of a year, no drawing (576 / 864) |
|---|---|---|---|---|
| valley | 8.4 (9.2) | 17.4 (17.7) | 10.4 / 21.0 | 110 / 155 |
| high-country | 15.4 (15.7) | 32.8 (33.8) | 15.5 / 33.2 | 61 / 81 |
| bonsai | 3.3 (4.2) | 5.9 (6.1) | 4.2 / 5.4 | 29 / 47 |
| tea-garden | 11.5 (11.7) | 24.7 (25.1) | 11.4 / 24.5 | 34 / 33 |
| wildflowers | 4.1 (4.7) | 6.6 (7.2) | 1.2 / 2.0 | 44 / 61 |
| city | 1.7 (1.8) | 3.3 (3.4) | 1.6 / 2.9 | 37 / 36 |

For the four scenes that can be placed today, placed at 0.95 against their plain initialiser at the same seeds (576 / 864, median ms): tea-garden 10.8 against 10.7 / 23.1 against 23.0; high-country 14.8 against 15.0 / 31.5 against 32.2; city 0.7 against 0.7 / 1.2 against 1.1; wildflowers 3.6 against 2.1 / 5.6 against 3.3. A placement costs what a build costs today, because the warm-up is the same whatever the point. The one exception is the wildflowers, whose bed is grown up from the start of its year, so late in the year is its dearest point (at most 7.2 ms). The worst act, the high country at 2 points a pixel, is 34 ms, inside one frame at 12 fps (83 ms), as today's rebuild already is. Running on instead costs 3 to 13 times as much, all of it simulation on the main thread before the first frame. A first run under a load of 11 to 19 (another session compiling) read up to twice these figures; it is not used.

### P3 — The page and the engine: the new show is built at the phase

**The contract, recommended (W1′), additive, in `ambient-engine.d.ts` terms:**

```ts
createShow(o: {
  // … as now, and:
  /** A scene with a year: built standing at this point of it (0 … 1, as `yearPhase()` reads it), its first frame
   *  already there — what a page hands the show it makes in place of one at another size (VX-1155). A non-number,
   *  or none, is the seed's own point; a scene without a year ignores it. The same seed, size, box and phase make
   *  the same scene. */
  yearPhase?: number | null;
  /** A scene with a day of its own (the tea garden, the valley, the high country): built at this hour of it
   *  (0 … 1, 0.5 noon, as `dayPhase()` reads it). A non-number, or none, is the seed's own hour (by day); any other
   *  scene ignores it. */
  dayPhase?: number | null;
}): AmbientShow;

// AmbientShow:
/** 0 … 1 through the scene's own day (0.5 noon), or null where it keeps none — the city (its sky is the visitor's
 *  hour), the bonsai, every scene without a year. While a turn of the year has not yet arrived, the hour it will
 *  land at: the middle of a day. */
dayPhase(): number | null;
```

Under it: `ambient_show_create` takes two more numbers (NaN for none) and `ambient_show_day_phase` is new (-1 for none). The loader passes a value only when it is a finite number, so a `null` never becomes 0. `WebShow.init` maps the page phase to the scene's own through `WebYear.toScene` and hands both to the `Director` as its `Carry`, the same door the Mac's rebuild uses. The page's change is in `build()`, for a show remade in place of a live one of the same scene: `createShow({ …, yearPhase: old.yearPhase(), dayPhase: old.dayPhase() })`. `yearPhase()` already answers with the phase being turned to while a turn runs (rule 1). The stand-in learns both options, `dayPhase()`, and the part of the contract it does not keep today (A2's note). The site's `stage.ts` is byte-identical, so Unit F takes the same lines and the rebuilt `Web/dist`.

**Rule 2 while it runs.** The refit stays one task: `createShow` (the scene built standing at the phase, its warm-up included), one step, the old show destroyed, the new frame painted. Until that task, the old picture stays, stretched to cover the box as today. No frame of another season exists to be painted. If `createShow` refuses (a size), the old show stays (today's rule).

**The cost, measured in today's module** (`40d33e22…`, Node 22, this Mac, the same minutes, a load of 3.9). Build is the refit's one task, `createShow` plus its first step: 7 seeds, median with the maximum in brackets, in ms. A step is the median of 60 ordinary steps after it, at 576 × 373. The run-on road is the alternative, a show turned on unseen 0.9 of a year at the page's 6 ms budget, at 576 × 373:

| scene | build 576 × 373 | 480 × 300 | 288 × 187 | 293 × 633 | a step | run on instead |
|---|---|---|---|---|---|---|
| tea-garden | 22.5 (35.8) | 13.4 (14.4) | 5.6 (6.3) | 17.8 (18.8) | 0.82 | 9 more steps, 55 ms, the longest 6.3; 0.30 s at 30 steps a second |
| bonsai | 4.9 (6.4) | 3.8 (5.0) | 2.6 (3.9) | 4.0 (5.2) | 0.25 | 8 steps, 46 ms, 6.2; 0.27 s |
| valley | 13.2 (17.4) | 8.6 (12.5) | 4.6 (6.4) | 14.4 (24.5) | 0.37 | 29 steps, 182 ms, 7.3; 0.97 s |
| high-country | 23.8 (33.3) | 15.2 (19.6) | 6.7 (8.3) | 20.5 (29.0) | 0.84 | 16 steps, 95 ms, 6.2; 0.53 s |
| city | 3.4 (3.8) | 1.8 (2.1) | 1.1 (1.2) | 2.0 (2.1) | 0.55 | 1 step, 3 ms (its turn builds afresh) |

The build column is what a refit costs today. A build at a phase runs the same warm-up, so it costs the same. P2 shows this natively: placed against plain, equal within noise. The steps after it are untouched, so no step exceeds what one takes today (rule 6). PENDING: the placed build is re-measured on the rebuilt module in step 3, against this column.

**Alternatives, for the ruling:**
- **W1, minimal:** `yearPhase` only. The hour is the seed's own, and every web scene with a day opens by day (0.30 to 0.62 of it), so a resize at night brings morning or noon. It adds one field and no reader.
- **W1c:** `show.remake({ width, height, keepClear }): AmbientShow`. The engine carries the scene, its year, its hour, the speed and the scenes' clock (reading 3), from a fresh seed; the page knows nothing of years. `WebShow` reuses `Director.rebuilt` outright, the Mac's own road. It is a second way to make a show, and the contract describes what carries.
- **W2, run on behind the old show (not proposed):** the new show is built, then turned unseen while the old one keeps playing, and shown once it arrives. It costs the build plus 8 to 29 steps of 6 to 9 ms, with two shows alive for up to a second (the valley). It lands a little after the phase (at the next midday), not at it.

I recommend W1′. It adds options to the one constructor every show already comes through (one way to make a show, the loader's handles, finalizer and box kept in one place), in the vocabulary the contract already has (`yearPhase()` and `seekYear`). The hour then carries on the web as it does on the Mac. If the ruling wants the scenes' clock carried too (reading 3), W1c is the shape that carries everything without the options growing one by one.

### P4 — A rebuild during a dissolve, and during a turn of the year

The rule: the rebuild carries the year (and the hour) of the scene it lands on. That is the scene dissolving in, when the rebuild lands on it by name; otherwise the scene on screen. Which scene it lands on is unchanged (the R2-1 rules). A scene that arrives because the old one went is a new scene and carries nothing of the old.

| moment | the Mac (`Director.rebuilt`) | the page (refit → `createShow`) |
|---|---|---|
| at rest | the scene on screen: its year and hour | the same |
| dissolving to another scene by the order (Space, →, a rotation, the queue) | lands on the scene on screen (today's rule: the dissolve is dropped) and carries its year | n/a: every move on the page is a `go` |
| dissolving by `go` (Play, `scene NAME`; the page's next, previous and strip) | lands on the incoming scene (today's rule) and carries the point of its year it was dissolving in at | `show.scene` is the incoming scene; `yearPhase()` and `dayPhase()` read it (today's contract) |
| dissolving into a fresh copy of the same scene (R; a rotation with one scene on) | carries the INCOMING copy's year, so R's new beginning is kept, not undone | R on the page: the same |
| the scene on screen just turned off | unchanged: the incoming scene, or what `next()` chooses; nothing carried from the scene that went | n/a |
| a turn of the year under way (running on, the city's fresh build, the turned year dissolving in, a turn waiting on a dissolve) | n/a: the Mac never turns | the phase being turned to (rule 1; `yearPhase()` already says so) and the hour the turn lands at, the middle of a day (`dayPhase()` answers 0.5 until the turned year arrives); the new show stands there at once and nothing is left turning |

### P5 — The hour of a scene's own day (rule 5; PROVISIONAL, for her)

| scene | its day | a road that places it today | the Mac, proposed | the web, proposed (W1′) |
|---|---|---|---|---|
| tea-garden | 96 s (`dayPhase`) | `init(size:seed:year:day:)` | carried exactly | carried through `dayPhase` |
| high-country | 90 s (`dayPhase`) | `init(size:seed:year:day:)` | carried exactly | carried |
| valley | 90 s (`dayPhase`) | none (drawn in the plain initialiser) | the placing initialiser adds `day:` → carried exactly | carried |
| wildflowers | 150 s (`day`) | none (`year:` only) | `day:` added → carried exactly | not on the web |
| city | none of its own: its sky is the scenes' clock | — | nothing to carry (the process's clock goes on) | nothing to carry at 1×; at another speed reading 3 |
| bonsai | none | — | — | — |

With the doors above, every scene with a day has a road that places it. The turn's rule (the middle of a day) applies only on the web, to a rebuild mid-turn, where that is the hour the turn was going to land at.

### P6 — What step 3 adds, once ruled

- Pins beside A1–A3: the hour carried, if ruled (the Mac within 1e-6, the page through the stand-in, the engine through `dayPhase`); each row of P4's table, on the Mac and on the page; the stand-in keeping the contract mid-turn.
- The proof that nothing else moved. With no placement asked, every scene is what it was: `AmbientRender --frames` of the six at 576 × 373 and 195 × 422 (seed 7, 20 s, `--clock 16:30`), and the native harness dump of the five web year scenes (`spec-full.json`), each byte-identical before and after. `SeasonRebuildTests` keeps its own oracle, never the protocol it pins.
- Words made true in place: the README's "newly seeded" passage, the Director's and `LiveChange`'s doc comments, `rebuildPicture`'s, the R line as ruled, `Web/README.md`'s contract and seasonal tables, `Web/playground/README.md` if any line there changes.

### For the architect to rule

1. **The one home:** P1's protocol (recommended), or `WebYear`'s closures moved into one core table.
2. **The web's contract:** W1′ (recommended), W1, or W1c.
3. **The hour:** carried on both (recommended; free on the Mac, one option and one reader on the web), or the year alone. PROVISIONAL either way, for her (rule 5).
4. **During a dissolve:** P4's rule (recommended), in particular that R's fresh copy, caught mid-dissolve, keeps R's point rather than the old scene's.
5. **R (reading 1):** (a) leave R as it behaves, a new seed anywhere in its year, and correct the README's R line in step 3; or (b) make R begin at the top of its year, as §4.3 first offered (one line through the one home, but R is its own act, so it is her word and its own ticket). Recommended: (a) in this unit, with (b) offered to her as a ticket. The clips' "top of its year" sentence goes the same way.
6. **The scenes' clock on a web refit at speed (reading 3):** left as it is under W1 and W1′ (a new show runs on the true hour, as a new page does), listed for her; carried only under W1c.

## UNIT 0 — THE FIRST LIVE LOOK (2026-12-03 11:18–11:20, the Pro, the coordinator's GO, claim `vx-1152`; the installed app, build 627, macOS 27.0.1)

**VX-531 did not reproduce.** Every arm that could be run brought the show up. Each was launched with `--allow-claimant vx-1152 --min-idle 0`, ended with `off`, and read `OFF` afterwards; the screen had been idle 47 minutes.

| # | In front before | Launched from | Result | The log's line |
|---|---|---|---|---|
| 1 | the terminal app | the orchestrator's shell (a tmux pane; the tmux server was started from the terminal app) | `AMBIENT ON`, exit 0, Ambient in front | `ON … door=command stage=allowed who=vx-1152 return-to=Ghostty` |
| 2 | Finder | the same shell | `AMBIENT ON`, exit 0, Ambient in front | `ON … door=command … return-to=Finder` |
| 3 | Finder | a new detached tmux session | `AMBIENT ON`, exit 0 (inner exit 0), Ambient in front | `ON … door=command … return-to=Finder` |
| 4 | Finder | a shell with no GUI lineage | **NOT RUN** — `ssh localhost` has no key on the Pro, and a job in the user's background launchd domain could not be started from this session (`Bootstrap failed: 5`) | — |
| 5 | Finder | the icon door (`open` with no `--command`) | up, Ambient in front | `ON … door=icon stage=allowed who=vx-1152 return-to=Finder` |
| 6 | Finder | the same shell, `--regular` | `AMBIENT ON`, exit 0, Ambient in front | `ON … door=command … return-to=Finder` |

No `DECLINE` line was written by any arm, so the Apple Event arm (an `activate` sent within two seconds of a decline) had nothing to follow and was not run. `off` took 165–175 ms each time. Her remembered scene is unchanged (the shows opened on it and ended on it). Nothing was built or installed.

**What this establishes.** The road the ticket is about — a coding session's shell raising the show while another app is in front — works on the present app, three ways. The failure was seen once, on 2026-10-23, on the old stage ambient that Variorum carried, before this repo's host and its LaunchServices launch existed; it has not been seen since.

**What it does not establish.** A shell with no GUI lineage at all (an ssh login outside tmux). Her own sessions never run that way: the tmux server on the Pro is started from the terminal app by convention. Running that arm takes one command from her other Mac.

**Disposition (the architect's, for her word):** no fix is built — there is no failing case to pin, and a fix without a traced, reproduced mechanism is not a fix. The host's `DECLINE` line stays, so a recurrence names the system's own verdict. Recommended to her: close VX-531 as not reproducing on the present app, with this table as the reason; or, if she wants the last road seen first, the one command from her other Mac. Unit B carries nothing for VX-531.

One side effect of the look, for the record: the failed `ssh localhost` attempt added `localhost` to the Pro's `~/.ssh/known_hosts`.

## UNIT A — THE ARCHITECT'S RULING ON THE PROPOSAL (2026-12-03)

The proposal is accepted in its substance; one choice goes the other way (R-A2). Step 3 builds to this section. Where it and the proposal differ, this section wins; where it is silent, the proposal stands as written.

**First, the correction the proposal earned.** The architect's reading that a rebuild and R start a seasonal scene "from the start of its year" was wrong: it repeated the README's sentence instead of reading the scenes. A fresh seed opens each of the six anywhere in its year. The survey and the brief are corrected in place above.

- **R-A1 — the one home is P1's protocol.** `SeasonalScene` in the core, each of the six scenes conforming in its own folder; the Director's rebuild and the web both read and place a year only through it; `WebYear` keeps what faces the page. Two conditions. (a) For each of the six, the plain initialiser and the placing one are ONE road — the plain one is the placing one asked for nothing — so the two cannot drift apart. (b) With no placement asked, every one of the six renders byte-for-byte what it rendered before this unit, at every seed and size tried: P6's proof is required evidence, not an extra.
- **R-A2 — the web's contract is W1c: `show.remake`, not options on `createShow`.** The reason is the bug's own class. Today the page's rebuild carries the speed, the Mac's carries the cursor, the queue and the history, and neither carried the year: each host kept its own list of what survives a rebuild, and each list forgot something. Two options on `createShow` would add the year and the hour to the page's list and leave the next thing — the proposal's own third reading, the scenes' clock at a speed — to be forgotten the same way. So what survives a rebuild is decided in ONE place, `Director.rebuilt`, and both hosts go through it. The contract:
  - `remake({ width, height, keepClear?, seed? })` on a show returns a NEW show at the new size. The show it was asked of is untouched and stays alive until its page destroys it, so a refusal (a size the engine will not take) leaves the old show standing, as today.
  - What carries, said once in `ambient-engine.d.ts`: the scene the rebuild lands on (R-A4), its place in its year, its hour where it keeps a day, the speed, the frame rate, and the scenes' clock. A turn of the year under way is finished by the remake: the new show stands at the phase being turned to, at the middle of a day, with nothing left turning. The seed is fresh unless one is given (tests give one).
  - `createShow` gains nothing and loses nothing; a show made by it is byte-for-byte what it is today (the harness dump proves it). No `dayPhase()` reader joins the public contract: the hour is the engine's own business.
  - The page's `build()` asks the live show to `remake` when it is replacing one, and calls `createShow` only when there is none. The page learns nothing about years.
  - The engine-level pin (A3) is reshaped to `remake`, red on the old module for the same reason; its guards stay guards.
- **R-A3 — the hour rides along, on both hosts.** PROVISIONAL, for her: her report names the season, and the hour is the architect's call (it is free on the Mac and comes with `remake` on the web). Pinned like the year.
- **R-A4 — P4's table is the rule for a rebuild during a dissolve and during a turn,** row for row, each row pinned on the host it applies to. In particular R's fresh copy caught mid-dissolve keeps R's own new point.
- **R-A5 — R, and where a clip begins, are held for her.** The README says R starts a seasonal scene from the start of its year, and the clips' note says a clip of one starts at the top of its year; neither has ever been true, and which should be true is hers to say. This unit changes neither R's behaviour nor those two sentences. The README's passage on a new pixel size is rewritten to what is now true — the scene keeps its place in its year and its hour; the seed is otherwise fresh — without leaning on what R does.
- **R-A6 — the scenes' clock at a speed survives a web resize.** It comes with R-A2. Pinned at the engine (a remade show's clock reads what the old one's read, at 8×) and looked at in the walk (the city's sky does not jump).
- **R-A7 — the costs.** The Mac places the year inside the rebuild's one transaction: it costs what a rebuild costs today (the worst measured, 34 ms, the high country at 2 points a pixel). On the web, `remake`'s one task is measured again on the rebuilt module against the proposal's build column; if it stands above that column by more than the runs' own noise, stop and return with the numbers before anything ships.
- **R-A8 — step 3's evidence** is the brief's, P6's, and three additions: the hour read before and after in the walk's table; one resize at 8× on the city; and the stand-in engine keeping the contract it broke (`yearPhase()` mid-turn), with the mid-turn case green for that reason and no other.

**Verified by the architect before ruling:** the four commits are on the branch and the tree was clean; `node --test Web/playground/test/playground-stage.test.mjs` re-run — 15 of 16, the new one red with a "stood at … remade at …" line; `node --test Web/test/engine.test.mjs` re-run — 16 of 17, the new one red ("built at 0.125: stands at 0.72…"); the Swift pin's oracle read — it reads each scene's own fields and never the code under test. The Swift pin's red line and the measured tables are the implementer's, not re-run.


## UNIT A — CLOSING RECORD (step 3, built to R-A1 … R-A8; stopped on R-A7, ruled R-A9, closed)

**Not done, first:** one figure is PENDING: R-A9's quiet-machine measurement (the valley's autumn build in the module at 576 × 373, and the Mac's rebuild of the valley in autumn at 576 × 373 and 864 × 559). The load never fell under 5 in the session: it stood at 20–110 from other sessions' builds and suites from 11:52 to the close (the last reading is in W3's row). The instruments are ready and named there. The long soak was not run again (R-A9: not needed). The second live look is not this unit's. Nothing of R changed, and neither did the README's R line, the clips' "top of its year" sentence (R-A5) or the Settings caption (hers). Everything else the brief, P6, R-A8 and R-A9 name is done and listed below. The stop on R-A7 came between the build and the walk; the walk, the comparison and the sweep ran after R-A9.

**The mechanism, as traced.** The Mac: `Host.rebuildPicture` → `Director.rebuilt(size:config:seed:)` → a new `Director` on the scene by name → `type.init(size:seed:)` from a new seed, whose first draws place the year (the valley's `yearStart = rng.unit()`, the tea garden's `ys`, the high country's `y0`, the bonsai's `year`, the city's `seeded`, the wildflowers' `chosen`) — so the rebuilt scene stood anywhere in its year, and at the seed's own hour (by day). The page: `stage.ts` `refit` → `build()` → `engine.createShow` from a new seed: the same, carrying the speed and nothing else. Each host kept its own list of what survives a rebuild, and neither list held the year (R-A2's reading).

**What was built, to the ruling (one pointer each):**
- S1 `41763e6` — `Sources/AmbientKit/SceneYear.swift` (`SeasonalScene`), the six conformances in their own folders (every plain initialiser now the placing one asked for nothing: R-A1a), `WebYear` facing the page only.
- S2 `9512d7c` — `Sources/AmbientKit/Scene.swift`: `Director.Carry.year`/`day`, `Director.build`, `rebuilt` reading the place of the scene it lands on (P4's table; a queued copy of the scene on screen goes back to the queue, so it lands on the scene on screen), and its internal twin taking `turningTo`. Doc comments: `rebuilt`, `rebuildPicture`, `LiveChange`.
- S3 `920a750` — `WebShow.remake` (`Sources/AmbientKit/Web/WebShow.swift`), `ambient_show_remake` (`Web/Engine/Exports.swift`), `show.remake` (`Web/js/ambient-engine.js`), the contract (`Web/js/ambient-engine.d.ts`). `createShow` unchanged.
- S4 `3e29d8d` — `Web/dist` rebuilt the shipping way: `9f97dbf1…`, 6 433 460 B; the thumbnails and the catalog byte-identical.
- S5 `0e85178` — `Web/playground/src/stage.ts` `build()` remakes the live show; `standin.ts` keeps the contract (`remake`, `yearPhase()` mid-turn); `playground.js` rebuilt.
- S6 `149b9e4` — README ("Every change applies at once", "Moving on", `SeasonalScene` under "The scene system", "To add a scene"), `Web/README.md` (the contract's `remake`, the additions, the seasonal scenes' paragraph, "Adding a scene", the module that ships now, the engine's tests, Sizes, "What is left"); `Web/playground/README.md` has no sentence this change makes untrue. The env-gated aid `Tests/AmbientKitTests/RebuildStills.swift`.

**The evidence:**
- **P6's byte-identity (R-A1b), against `1ceb1e1`:** after S1, 1200 of 1200 PNGs and 235 of 235 harness cases identical (S1's line above). **On the final code (`0e85178`'s Swift, run after the stop): 1200 of 1200 PNGs (`cmp` of the sha256 lists) and 235 of 235 harness cases (`diff -rq`, 940 files) identical to `1ceb1e1`** — with no placement asked, every one of the six renders what it rendered before this unit, and `createShow`'s road (the native glue the module compiles) is byte-for-byte what it was, both seek roads included.
- **Pins, and each one's red-on-old by behavioural revert (S7's line above):** `SeasonRebuildTests` 11 of 11 (A1 and the hour and five P4 rows red on revert 1, 140 issues; three guards green both ways); `WebRemakeTests` 7 of 7 (five red on revert 5, 98 issues — at rest 52, the clock 7, mid-turn 24, a turn waiting 2, mid-dissolve 13; two guards green); `Web/test/engine.test.mjs` 20 of 20 (four red on revert 2, the old module); the page's A2 and the page-remakes pin red on revert 3; A2's mid-turn case and the two stand-in tests red on revert 4, every other case green (R-A8: green for that reason and no other).
- **The walk, the comparison, the sweep (after R-A9):** the walk 36 rows, 36 carried (W1, below); Mac against `9f97dbf1…`, every harness spec as before and its dumps byte-identical to `40d33e22…`'s; the size sweep with a remake at each season of each year scene at every size: 0 traps in 976 cases and 1220 remakes (W2's row).
- **Suites:** `swift test -c release` on the final code: **854 tests in 80 suites passed, 0 failed** (59.5 s, at 13:54 under a load of 38–40; 853 before the env-gated `rebuildBench` joined, likewise all green). `node --test Web/test/` 31 of 31; `node --test Web/playground/test/` 86 of 86; `Web/playground/build.sh --check` clean (all three again at the close).
- **The Mac, without a window (`AMBIENT_REBUILD_STILLS`, stills in `notes/vx-1152-unit-a-screens/mac/`, local):** each of the six standing in autumn at 576 × 373, rebuilt at 864 × 559, and the old road from the same seed — the valley's and the tea garden's looked at (autumn at night before; autumn at night rebuilt, a new place; the old road a winter noon for the valley):

  | scene | before (year, hour) | rebuilt | the old road |
  |---|---|---|---|
  | valley | 0.5827, 0.8337 | 0.5827, 0.8337 | 0.9167, 0.5764 |
  | high-country | 0.5817, 0.9113 | 0.5817, 0.9113 | 0.7068, 0.5416 |
  | bonsai | 0.6230, — | 0.6230, — | 0.9774, — |
  | tea-garden | 0.5820, 0.0498 | 0.5820, 0.0498 | 0.5379, 0.4533 |
  | wildflowers | 0.5933, 0.6332 | 0.5933, 0.6332 | 0.4359, 0.9158 |
  | city | 0.5818, — | 0.5818, — | 0.6140, — |

### W1 — the headless-Chrome walk (after R-A9)

Chrome 158 headless (a throwaway profile), driven over its DevTools protocol by a scratch script (never committed), on this repo's page served from the worktree's root by `python3 -m http.server`, the real module `9f97dbf1…`. The page's own state was read each time: the lit season glyph (`aria-pressed`), the show's year through the module's own `ambient_show_year_phase` (the export `show.yearPhase()` calls), `seeking`, `dissolving`, the speed, the picture's size, and its mean light (whole, and the top third). A resize is `Emulation.setDeviceMetricsOverride`: wider (1720 × 430 @2), a phone upright (390 × 844 @3, mobile) and back (1440 × 900 @2). Each row is read just before the resize and again once the stage has remade the show; the stills (`<row>-before.png`, `<row>-after.png`, 72 of them, with `walk.json`) are in `notes/vx-1152-unit-a-screens/walk/` (local). A row is carried when the year after is within 2 × 10⁻³ of the year before — the half second between the reading and the remake at 1×, about 4 × 10⁻⁴ of a 1200 s year (1 × 10⁻² for the city at 8×, where that half second is about 3 × 10⁻³); a year from a fresh seed is anywhere in it. The page logged nothing: no exception, no console error or warning, no failed or 4xx load.

**36 rows, 36 carried.**

| row | to | year before → after | the glyph | speed | carried |
|---|---|---|---|---|---|
| `tea-garden-autumn-wider` | 1720×430@2 | 0.62147 → 0.62175 | autumn → autumn | 1 → 1 | yes |
| `tea-garden-autumn-phone` | 390×844@3 | 0.62192 → 0.62220 | autumn → autumn | 1 → 1 | yes |
| `tea-garden-autumn-back` | 1440×900@2 | 0.62236 → 0.62264 | autumn → autumn | 1 → 1 | yes |
| `tea-garden-winter-wider` | 1720×430@2 | 0.86156 → 0.86186 | winter → winter | 1 → 1 | yes |
| `tea-garden-winter-phone` | 390×844@3 | 0.86200 → 0.86231 | winter → winter | 1 → 1 | yes |
| `tea-garden-winter-back` | 1440×900@2 | 0.86247 → 0.86285 | winter → winter | 1 → 1 | yes |
| `bonsai-autumn-wider` | 1720×430@2 | 0.60434 → 0.60486 | autumn → autumn | 1 → 1 | yes |
| `bonsai-autumn-phone` | 390×844@3 | 0.60509 → 0.60548 | autumn → autumn | 1 → 1 | yes |
| `bonsai-autumn-back` | 1440×900@2 | 0.60576 → 0.60636 | autumn → autumn | 1 → 1 | yes |
| `bonsai-winter-wider` | 1720×430@2 | 0.80694 → 0.80771 | winter → winter | 1 → 1 | yes |
| `bonsai-winter-phone` | 390×844@3 | 0.80808 → 0.80898 | winter → winter | 1 → 1 | yes |
| `bonsai-winter-back` | 1440×900@2 | 0.80942 → 0.81018 | winter → winter | 1 → 1 | yes |
| `valley-autumn-wider` | 1720×430@2 | 0.62194 → 0.62228 | autumn → autumn | 1 → 1 | yes |
| `valley-autumn-phone` | 390×844@3 | 0.62243 → 0.62270 | autumn → autumn | 1 → 1 | yes |
| `valley-autumn-back` | 1440×900@2 | 0.62285 → 0.62313 | autumn → autumn | 1 → 1 | yes |
| `valley-winter-wider` | 1720×430@2 | 0.84694 → 0.84729 | winter → winter | 1 → 1 | yes |
| `valley-winter-phone` | 390×844@3 | 0.84744 → 0.84769 | winter → winter | 1 → 1 | yes |
| `valley-winter-back` | 1440×900@2 | 0.84783 → 0.84810 | winter → winter | 1 → 1 | yes |
| `high-country-autumn-wider` | 1720×430@2 | 0.81099 → 0.81132 | autumn → autumn | 1 → 1 | yes |
| `high-country-autumn-phone` | 390×844@3 | 0.81146 → 0.81171 | autumn → autumn | 1 → 1 | yes |
| `high-country-autumn-back` | 1440×900@2 | 0.81189 → 0.81217 | autumn → autumn | 1 → 1 | yes |
| `high-country-winter-wider` | 1720×430@2 | 0.87756 → 0.87783 | winter → winter | 1 → 1 | yes |
| `high-country-winter-phone` | 390×844@3 | 0.87798 → 0.87823 | winter → winter | 1 → 1 | yes |
| `high-country-winter-back` | 1440×900@2 | 0.87837 → 0.87865 | winter → winter | 1 → 1 | yes |
| `city-autumn-wider` | 1720×430@2 | 0.60278 → 0.60311 | autumn → autumn | 1 → 1 | yes |
| `city-autumn-phone` | 390×844@3 | 0.60326 → 0.60357 | autumn → autumn | 1 → 1 | yes |
| `city-autumn-back` | 1440×900@2 | 0.60374 → 0.60402 | autumn → autumn | 1 → 1 | yes |
| `city-winter-wider` | 1720×430@2 | 0.82278 → 0.82306 | winter → winter | 1 → 1 | yes |
| `city-winter-phone` | 390×844@3 | 0.82320 → 0.82348 | winter → winter | 1 → 1 | yes |
| `city-winter-back` | 1440×900@2 | 0.82363 → 0.82391 | winter → winter | 1 → 1 | yes |
| `valley-mid-turn-to-spring-wider` | 1720×430@2 | 0.12000 → 0.12003 | spring → spring | 1 → 1 | yes — see below (the driver's tolerance) |
| `tea-garden-next-mid-dissolve-wider` | 1720×430@2 | 0.05702 → 0.05754 | winter → winter | 1 → 1 | yes (lands on bonsai, the scene dissolving in) |
| `tea-garden-night-wider` | 1720×430@2 | 0.67510 → 0.67538 | autumn → autumn | 1 → 1 | yes; the night kept |
| `valley-night-wider` | 1720×430@2 | 0.86990 → 0.87018 | winter → winter | 1 → 1 | yes; the night kept |
| `high-country-night-wider` | 1720×430@2 | 0.66185 → 0.66216 | autumn → autumn | 1 → 1 | yes; the night kept |
| `city-at-8x-wider` | 1720×430@2 | 0.69025 → 0.69247 | autumn → autumn | 8 → 8 | yes (8× kept) |

- **The row the driver flagged, and why it is carried.** `valley-mid-turn-to-spring-wider` was given a tolerance of 10⁻⁶ in the driver, on the reasoning that a turn under way reads its target exactly — which forgot that the stage's `build()` steps every new show once (1/30 s) before its first frame and that the page goes on stepping it before it can be read. Re-run alone at full precision: before, `seeking` true and the year exactly 0.12 (the valley's spring point); after, not seeking, at 0.1200541 — 0.065 s of scene time past the target at 1×, the build's own step and one more frame. The stills show it: the held winter picture before, while the turn ran on unseen; the remade show at the spring point at midday after, blossom out, nothing left turning (`valley-mid-turn-to-spring-wider-before.png`, `-after.png`). The page-level pin allows the same step (its 10⁻³); the engine and native pins hold the remake itself to 10⁻⁶ and 10⁻⁹.
- **The hour (R-A3, R-A8):** the tea garden, the valley and the high country run into the night at 32×, back to 1×, then resized: the sky read 117.0 / 150.8 / 127.6 by day, 45.9 / 54.4 / 43.9 at night before the resize and 38.8 / 46.6 / 35.4 after — the night kept on all three (a fresh seed opens each by day).
- **The city at 8× (R-A6, R-A8):** from 16:00, run at 32× for a minute, down to 8×, then resized: the speed 8× on both sides, the year carried, both pictures late afternoon with the windows lit. The new seed drew overcast weather, which mutes the golden light, so by eye the clock's carry cannot be told from the weather; its proof is the engine pin, whose figures, printed by a scratch copy of it: a koi pond run 4.08 h ahead at 8× and remade is 0.000 % unlike a show made fresh at the hour its clock should read, and 100.0 % unlike one at the true hour (the native pin: the remade `ShowClock` equal to the old one).
- **Mid-dissolve:** the tea garden, the page's next pressed, resized 0.3 s into the dissolve: the remade show stands on the bonsai (the scene dissolving in) at the point of its year it was dissolving in at, not dissolving.

**R-A7 — the stop (ruled R-A9: the cost stands).** `remake`'s one task (`remake` + its first step) on `9f97dbf1…`, Node 22, this Mac, against `createShow` + its first step on the same module in the same runs (interleaved, so both share the load; scratch instruments in the session's scratchpad, never committed). Medians of 7 seeds, max in brackets, ms. Other sessions were compiling and running suites throughout; the load is given with each.

1. *Remake from one live source per scene (seed 11), against `createShow` at seeds 1 … 7* (load 15.9 → 15.6): equal within noise for the tea garden, the bonsai, the high country and the city; **the valley about twice**: 576 × 373 19.8 (34.3) against 35.3 (71.5); 480 × 300 12.9 (19.0) / 27.2 (57.0); 288 × 187 6.4 (11.3) / 15.3 (17.9); 293 × 633 27.7 (36.6) / 46.8 (71.6). The proposal's build column for the valley: 13.2 (17.4), 8.6 (12.5), 4.6 (6.4), 14.4 (24.5) at a load of 3.9.
2. *Like for like — a source made with seed k, remade with seed k (the same scene, a 30th of a second on), against `createShow(seed k)`* (load 14.8): **equal within noise for all five at all four sizes**, the valley included: 576 × 373 17.4 (38.3) / 16.8 (38.5); 480 × 300 12.1 / 12.2; 288 × 187 6.9 / 6.6; 293 × 633 22.2 / 22.8. `remake` adds nothing to a build.
3. *By the point it stands at — each season (a seek lands at midday), then the same into the night, 576 × 373* (load 14.2): no scene costs more at night. **The valley's build depends on its season**: spring 18.3, summer 18.6, **autumn 34.9 (44.8)**, winter 12.8 (13.5); the tea garden 19.9–24.2 and the high country 22.3–25.2 in every season. Seed 11's valley stood at 0.40 of its year, near its turning: the doubling in table 1 is the valley's autumn, not `remake`.
4. *The valley's autumn, both ways — seeds whose valley opens in autumn* (another session's suite ran at 600 % CPU during it, so its absolute figures are void): `createShow` 144.9 (151.1) against `remake` 144.1 (220.5) — the same.

So `remake` costs what a build costs at the same point; but a remake of the valley in autumn stands above the proposal's valley column by far more than the runs' noise, because that column (7 seeds) did not sample the valley's autumn. Before VX-1155 a refit's new seed fell in the valley's autumn a quarter of the time; now a refit in autumn always builds an autumn valley. Not this session's call (R-A7): whether that cost stands, or the valley's autumn warm-up is made cheaper (byte-identical, a Unit D-shaped change), or something else. The Mac's rebuild of the valley in autumn was not re-measured natively (the proposal's P2 had the valley at 10.4 / 21.0 ms "at any point", 576 / 864).

**PROVISIONAL (listed for the architect; the first is hers):**
1. The hour rides along (R-A3): the Mac's four scenes with a day, the web's three.
2. `remake` on a destroyed show throws an Error (the contract's other calls do nothing after `destroy`, but `remake` must return a show; `createShow` throws when it cannot make one).
3. `remake` carries the dissolve's length with the frame rate and the speed (the show's own config, all three); its `keepClear` is none unless given (a box is for one size).
4. A queued copy of the scene on screen, caught mid-dissolve by a rebuild, goes back to the queue (R2-1, unchanged), so the rebuild lands on the scene on screen and keeps that one's place — the ruling's rule applied to a row P4 did not name.

**Flags for the architect:**
1. R-A7, above: the one decision this record waits on.
2. The panel's visible caption, `SettingsTab.swift`: "A new pixel size starts the scene afresh." Still true of the seed (the place is drawn anew), but it now keeps its season and hour; visible words are hers, so it is untouched and listed. The journal's `PICTURE … scene=NAME afresh` line is untouched too.
3. What R-A9 left — the walk, the comparison and the sweep — is done (W1, W2); R-A9's quiet-machine figure is PENDING (W3).
4. Unit F takes `stage.ts`'s `build()` lines and the rebuilt `Web/dist`; the site's stand-in, if it carries one, needs `remake` too.

## UNIT A — THE ARCHITECT'S RULING ON R-A7'S STOP, AND THE DISPOSITIONS (2026-12-03)

The stop was the right act: the number stood above the column, and the session returned before shipping, as R-A7 says.

- **R-A9 — the cost stands; the column is corrected.** What R-A7 guarded was that carrying the year must not make a rebuild dearer than building the same scene. It does not: like for like, `remake` and `createShow` cost the same at every size (table 2). What the tables found instead is a fact about the valley that the proposal's seven seeds never sampled — its build costs about twice as much in its autumn — and that cost was already paid by every valley a fresh seed opened in autumn, a first load included, a quarter of the time. The fix moves no cost onto the page; it makes the cost follow the season the visitor is in. One task of that size on a resize the page already debounces is accepted. The proposal's build column is therefore read with the closing record's table 3 beside it: the valley's build is 12.8 to 34.9 ms by season at 576 × 373 (taken under load; a quiet figure is owed, below).
- **The valley's autumn warm-up is not Unit D's.** Unit D is VX-1044's three scenes at speed. This finding is recorded here and minted as its own Low ticket at the closeout (the ledger's row 15).
- **The four PROVISIONALs.** 1 (the hour) stays PROVISIONAL, hers. 2 (`remake` on a destroyed show throws), 3 (the dissolve's length carries with the frame rate and the speed; `keepClear` is none unless given) and 4 (a queued copy of the scene on screen goes back to the queue, so the rebuild lands on the scene on screen): ACCEPTED as built — each is the nearest existing rule applied, and each is pinned or stated in the contract.
- **Flag 2, the Settings caption** ("A new pixel size starts the scene afresh."): visible words, hers; untouched, and added to the list held for her. The journal's `PICTURE … afresh` line is a log line and stays.
- **Flag 4** goes to Unit F's brief: the site's stand-in, if it carries one, learns `remake` with the page.

**What remains of Unit A, in this order (the same implementer, continued):**
1. The headless-Chrome walk, as the brief and R-A8 name it, with its table and stills in the record.
2. The Mac-against-module comparison on the new module, and the size sweep with one addition: a `remake` at each season of each of the five year scenes at every size the sweep visits, so "no trap at any size, in any season" covers the placed build too. The hour-long soak is not needed: a show made by `createShow` is proven byte-identical and a remade one steps the same code.
3. One measurement on a quiet machine, when one comes (the load under 5; if none comes within the session, say so and leave it PENDING with the load named): the valley's autumn build in the module at 576 × 373, and the Mac's rebuild of the valley in autumn at 576 × 373 and 864 × 559.
4. The record's close: the LIVE STATUS flipped, the closing record's first paragraph replaced by what is now true.

## UNIT A — THE ARCHITECT'S VERIFICATION (2026-12-03, by the orchestrator's own hands, after the implementer's close)

- The tree clean and pushed at `6d3539b`. `swift test -c release` re-run: **854 tests in 80 suites passed** (under a load of 21). `node --test Web/test/` 31 of 31; `node --test Web/playground/test/` 86 of 86; `Web/playground/build.sh --check` clean.
- The walk's data read (`walk.json`, 36 rows, every one carried) and four of its stills looked at by eye: the valley in autumn on a wide window and again after the resize to a phone's shape — the tree in full autumn colour in both, a new valley around it; the tea garden at night in autumn before and after a resize to a wide short window — night, the red maples and the lit window in both, the autumn glyph lit in both.
- What this does not cover, and where it goes: the Mac's pixel-size change on the real screen (the second live look); the quiet-machine figure for the valley's autumn build (PENDING — the machine ran at a load of 20 to 110 all afternoon; `AMBIENT_REBUILD_BENCH=1 swift test -c release --filter rebuildBench` is the Mac's instrument).

Unit A's record is closed for the ladder.

## UNIT B — LIVE STATUS (the implementer's record; kept current in every commit)

Built to the brief's four pieces. Every claim not yet re-run in this session is PENDING.

| Piece | Status |
|---|---|
| B4 — housekeeping: `__pycache__/` ignored | DONE (`6fc3a30`) — `.gitignore`; a scratch `bin/githooks/__pycache__/` read `!!` (ignored) in `git status --ignored`, then removed |
| B1 — VX-1144: the usage errors (`clip`'s missing values through `wants`; an unknown argument one line, exit 2; the header only for `help`, `-h`, `--help` (exit 0) and an unknown verb) | DONE (`f15e639`) — `bin/ambient` (`header`, `unknown`, `clip`'s four options through `wants`); new `Tests/AmbientKitTests/CommandRoadUsageTests.swift`, four tests, 4 of 4 green (`swift test -c release --filter` the four, 14:11); README's exit-codes paragraph and AGENTS.md's opening line of "The command road" made true. Red-on-old: DONE (B5) |
| B2 — VX-1145: `on --stage-dir DIR` (passed to the app; the road's own gate reads DIR) | DONE (`ff0f64a`) — `bin/ambient` `on`: `--stage-dir` through `wants`, made absolute against the road's folder, `LOCK` set to it and `--stage-dir` passed to the show; new `Tests/AmbientKitTests/CommandRoadStageDirTests.swift`, five tests (a non-`HOLD:` claim in DIR refuses and names the holder, DIR given absolute, relative, and relative from another folder; a `HOLD:` there does not refuse for the stage; a guard: without the option a claim elsewhere is nothing; the missing value; the show handed the same absolute DIR, seen by an `open` stub first on PATH that starts nothing), 5 of 5 green (14:18); AGENTS.md ("The command road", "Claims") and README ("The two doors", "Dev aids") say what is now true. Red-on-old: DONE (B5) |
| B3 — D4: Ambient's home (the app's pure rule and the road's bash rule; read both, write one; the docs) | DONE (`ea38a99`) — the app: new `Sources/AmbientKit/Host/AmbientHome.swift` (the pure rule `folder(home:variorumIsDirectory:)`, the disk's answer `variorumIsDirectory(home:)`, the four names), `Sources/Ambient/main.swift` `Options.home` decided once at launch, the log and the state file in it (the ask and the mark already sit beside the state file). The road: `bin/ambient` decides by `[ -d "$HOME/.variorum" ]` at each run; `counts`, `state_pid`, `state_file_of`, `pid_of`, `refusing_pid` and `clear_stale_state` read both homes (this run's first); a request is written beside the found show's state file (a show found by name, with none yet, is asked in this run's home); `log` reads the other home's where this one has none; the lock untouched. Pins: new `AmbientHomeTests` (3 tests, 8 cases: the rule both ways; the disk over six shapes of `.variorum`; the lock never moves — a guard) and `CommandRoadHomeTests` (6 tests, 11 cases: the road agrees with the app over the same six shapes; no `.variorum` — every verb finds the show in Ambient's own folder and `.variorum` is never made; the flip — `status`, `next`, `prev`, `scene`, `queue`, `log`, `off` after `.variorum` appears; a refusal mark in the other home; a stale file in either home; a request never makes `.variorum`). `swift test -c release --filter "AmbientHomeTests|CommandRoadTests"`: 42 tests in 2 suites passed (14:33), the existing `CommandRoadTests` among them unmodified. Docs: README ("Ambient's home" stated once in "The two doors"; every other mention points at it — the usage block, `on`, the asks, the files, rails 1 and 2, the guard's private list) and AGENTS.md ("The files": the table, the rule once, the heritage paragraph rewritten); doc comments in `StateFile.swift`, `AskFile.swift`, `StageClaim.swift`, `main.swift`. Red-on-old: DONE (B5) |
| B5 — red-on-old for every new pin, by behavioural revert | DONE — **revert 1 (B1) DONE** on `f15e639`, touching `bin/ambient` only (replaced by `6fc3a30`'s, the road before VX-1144): the four tests 1 of 4 pass, 41 issues — `anOptionOfClipWithNoValueIsAOneLineUsageError` 24 (each of the 12 cases `exited 1` with nothing on stdout, at `CommandRoadUsageTests.swift:36` and `:38`), `anUnknownArgumentIsOneLineNamingTheVerbAndTheArgument` 14 (all seven cases: the line, then the header, at `:63` and `:64`), `helpPrintsTheHeaderAndExitsZero` 3 (`help exited 2`, `-h`, `--help`, at `:77`); `anUnknownVerbSaysSoThenPrintsTheHeader` green, as a guard is. Restored with `git checkout`; `git diff` empty (0 bytes). **Revert 2 (B2) DONE** on `ff0f64a`, touching `bin/ambient` only (replaced by `13cd858`'s: VX-1144's road, before `--stage-dir`): the five tests 1 of 5 pass, 12 issues — every case answered `ambient on: unknown argument '--stage-dir' (ambient help lists its options)`, exit 2: names the holder 6 (three DIR forms, at `CommandRoadStageDirTests.swift:58`/`:59`), not refused for a `HOLD:` 2 (`:73`/`:74`), the missing value 2 (`:96`), handed to the show 2 (`:120` exit, `:121` the stub never ran — no launch was reached); the guard (`onWithoutAStageDirIsUnchangedByAClaimElsewhere`) green, as a guard is. Restored with `git checkout`; `git diff` empty (0 bytes). **Revert 3a (B3, the road) DONE** on `ea38a99`, touching `bin/ambient` only (replaced by `1cc2dd0`'s: VX-1144's and VX-1145's road, every file in `~/.variorum`): `AmbientHomeTests` green (they pin the app, untouched); the six `CommandRoadHomeTests` all red, 29 issues — the road agrees with the app 4 (the four shapes that are no directory: `.none`, `.file`, `.linkToFile`, `.linkToNothing` read "(no ambient log yet)"; the directory and the link to one green — parity, as they must be), no `.variorum` 7 (`status` OFF, `next` and `scene` found no show, the ask never landed, `off` stopped nothing), the flip 11, the refusal mark in the other home 3 (`status` RUNNING of the alert, `off` sent it TERM), a stale file in either home 2, a request never makes `.variorum` 2 (the old road made `~/.variorum/ambient.ask`). Restored with `git checkout`; `git diff` empty (0 bytes). **Revert 3b (B3, the app's rule) DONE** — named in the record at `071528e` (committed before either revert began), touching `Sources/AmbientKit/Host/AmbientHome.swift` only (`folder(home:variorumIsDirectory:)` answering `~/.variorum` whatever the disk says — the app before D4): 14 issues — `theRuleIsVariorumWhereItIsADirectoryElseAmbientsOwnFolder` 1, `theDiskAnswersAsBashsDashDDoes` 4 (the four shapes that are no directory), `theRoadAgreesWithTheAppOnTheHome` 4 (the same four: the app and the road now disagree), `withNoVariorumEveryVerbFindsTheShowInAmbientsOwnFolder` 1 (its `#require` that the app's rule names its own folder), the flip 4 (the show placed where the app's rule says, `~/.variorum`, before the folder exists); green as they must be: `theDefaultLockNeverMoves` (a guard) and the three road tests that never consult the app's rule. Restored with `git checkout`; `git diff` empty (0 bytes). ALL REVERTS DONE |
| B6 — the evidence: `swift test -c release`; the two-homes transcript; `git diff --stat` over `Tests/` | DONE — the closing record's evidence lines (the suite 872 of 872 at 14:59; the transcript; the stat) |
| B7 — the closing record | DONE (this commit) |

## UNIT B — CLOSING RECORD (built to the brief's four pieces; closed 2026-12-03)

**Not done, first.** Nothing was built for VX-531 (the brief: no failing case). Nothing ran on a screen: no stage, no window, no `bin/ambient on` against the real home, no `bin/ambient install`. So two things are proven only short of the screen: (1) `--stage-dir` end to end is proven to the launch line — the road's gate reads DIR, and the show is handed the same absolute DIR (seen through an `open` stub that starts nothing) — while the show watching DIR is the app's existing `--stage-dir` (`Options.parse` → `StageClaim.read`), unchanged and not seen live; (2) the app's side of the home — `main.swift`'s `Options.home`, decided once at launch, the log and the state file in it — is proven by its pure rule's pins, the build, and reading: no show was launched, and a show on a home without `~/.variorum` cannot be seen on either of her Macs without moving her folder, which no one does (flag 4). Everything else the brief names is done and listed below.

**What was built (one pointer per piece):**
- B4 `6fc3a30` — `.gitignore`: `__pycache__/`.
- B1 VX-1144 `f15e639` — `bin/ambient`: `header` (printed for `help`, `-h`, `--help`, exit 0, and after an unknown verb, exit 2), `unknown` (one line naming the verb and the argument, exit 2), `clip`'s four options through `wants`. README's exit-codes paragraph; AGENTS.md's "The command road" opening line.
- B2 VX-1145 `ff0f64a` — `bin/ambient on --stage-dir DIR`: through `wants`, made absolute against the road's folder, `LOCK` set to it for the gate, `--stage-dir` passed to the show. AGENTS.md ("The command road", "Claims") and README ("The two doors", "Dev aids").
- B3 D4 `ea38a99` — the app: `Sources/AmbientKit/Host/AmbientHome.swift` (the pure rule, the disk's answer, the four names), `Sources/Ambient/main.swift` (`Options.home`, decided once at launch). The road: `bin/ambient` (`[ -d "$HOME/.variorum" ]` at each run; `counts`, `state_pid`, `state_file_of`, `pid_of`, `refusing_pid`, `clear_stale_state` over both homes, this run's first; the request beside the found show's state file; `log` falling back to the other home). README ("Ambient's home", stated once in "The two doors"; every other mention points at it) and AGENTS.md ("The files": the table, the rule once, the heritage paragraph rewritten to the truth); doc comments in `StateFile.swift`, `AskFile.swift`, `StageClaim.swift`.
- The record: `13cd858`, `1cc2dd0`, `071528e`, `bb1d419` and this commit.

**The evidence:**
- `swift test -c release` at the close (14:59, load 14–35): **872 tests in 81 suites passed, 0 failed** (Unit A closed on 854 in 80; the 18 new are this unit's: 4 usage, 5 stage-dir, 3 home rule, 6 road-and-home, in one new suite and three new files extending `CommandRoadTests`).
- **No existing test was edited** — `git diff --stat 479e145 -- Tests/` shows only added files, and `--diff-filter=M` over `Tests/` shows none:

  ```
  Tests/AmbientKitTests/AmbientHomeTests.swift       |  78 +++++++++
  Tests/AmbientKitTests/CommandRoadHomeTests.swift   | 178 +++++++++++++++++++++
  .../AmbientKitTests/CommandRoadStageDirTests.swift | 142 ++++++++++++++++
  Tests/AmbientKitTests/CommandRoadUsageTests.swift  |  93 +++++++++++
  4 files changed, 491 insertions(+)
  ```

  The existing `CommandRoadTests` run under sandboxes that have `.variorum` whenever they place a state file, a mark, a lock or an ask; those without it (`withNoStateFile…`, `theRoadsOwnFallback…`, `withNoShowNothingIsAsked`) find no show by any file either way. All pass unmodified: rule 6's parity proof.
- **Red-on-old, every new pin, by behavioural revert** (B5's line in the live status has the lines): revert 1 (the road before VX-1144) — 3 of 4 usage tests red, 41 issues, the unknown-verb guard green; revert 2 (the road before `--stage-dir`) — 4 of 5 red, 12 issues, the "without the option" guard green; revert 3a (the road before D4) — all 6 road-and-home tests red, 29 issues, `AmbientHomeTests` green (they pin the app); revert 3b (the app's rule before D4) — 14 issues across the rule, the disk, the agreement, the no-`.variorum` and the flip tests, the lock guard and the three road-only tests green. Each restored by `git checkout`, `git diff` 0 bytes.
- **The two-homes transcript** — the real `bin/ambient` under scratch HOMEs, a stand-in show made as the suite makes one (a copy of `/bin/bash` named `Ambient`, ignoring USR1, living at most 60 s), the road held to the sandbox by `AMBIENT_TEST_BUNDLE`; the show's own writes at launch (its log line and its state file) placed where `AmbientHome`'s rule says. The script is scratch, never committed; its output, paths in `~` form:

  ```
  == HOME with-variorum (the app's rule: ~/.variorum)
    Ambient's files under ~: ~/.variorum/ambient.log ~/.variorum/ambient.state 
    ~/.variorum: exists
  $ ambient status
    RUNNING scene=valley pid=76187 since=2026-12-03T15:00:00Z bundle=~/stand-ins/bash/Ambient
  $ ambient next
    AMBIENT NEXT — dissolving (pid 76187)
  $ ambient scene city
    AMBIENT SCENE city — asked (pid 76187)
    Ambient's files under ~: ~/.variorum/ambient.ask ~/.variorum/ambient.log ~/.variorum/ambient.state 
    ~/.variorum: exists
  $ ambient log
    2026-12-03 15:00:00.000  ON      scene=valley door=command (the stand-in)
  $ ambient off
    AMBIENT OFF (stopped pid 76187 in 41 ms)
    Ambient's files under ~: ~/.variorum/ambient.ask ~/.variorum/ambient.log 
    ~/.variorum: exists
  == HOME without-variorum (the app's rule: ~/Library/Application Support/Ambient)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.log ~/Library/Application Support/Ambient/ambient.state 
    ~/.variorum: absent
  $ ambient status
    RUNNING scene=valley pid=76318 since=2026-12-03T15:00:00Z bundle=~/stand-ins/bash/Ambient
  $ ambient next
    AMBIENT NEXT — dissolving (pid 76318)
  $ ambient scene city
    AMBIENT SCENE city — asked (pid 76318)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.ask ~/Library/Application Support/Ambient/ambient.log ~/Library/Application Support/Ambient/ambient.state 
    ~/.variorum: absent
  $ ambient log
    2026-12-03 15:00:00.000  ON      scene=valley door=command (the stand-in)
  $ ambient off
    AMBIENT OFF (stopped pid 76318 in 48 ms)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.ask ~/Library/Application Support/Ambient/ambient.log 
    ~/.variorum: absent
  == HOME the-flip: a show up from a home without ~/.variorum; then the folder appears (a claim is set up)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.log ~/Library/Application Support/Ambient/ambient.state 
    ~/.variorum: absent
    (mkdir ~/.variorum/stage.d, a HOLD: claim; the road now chooses ~/.variorum)
  $ ambient status
    RUNNING scene=valley pid=76450 since=2026-12-03T15:00:00Z bundle=~/stand-ins/bash/Ambient
  $ ambient next
    AMBIENT NEXT — dissolving (pid 76450)
  $ ambient prev
    AMBIENT PREV — asked (pid 76450)
  $ ambient scene city
    AMBIENT SCENE city — asked (pid 76450)
  $ ambient queue rain
    AMBIENT QUEUE rain — asked (pid 76450)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.ask ~/Library/Application Support/Ambient/ambient.log ~/Library/Application Support/Ambient/ambient.state 
    ~/.variorum: exists
  $ ambient log
    2026-12-03 15:00:00.000  ON      scene=valley door=command (the stand-in)
  $ ambient off
    AMBIENT OFF (stopped pid 76450 in 48 ms)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.ask ~/Library/Application Support/Ambient/ambient.log 
    ~/.variorum: exists
  == HOME refusing, without ~/.variorum: an Ambient refusing to start (the icon door's alert) marks itself
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.refusing 
    ~/.variorum: absent
  $ ambient status
    OFF
    (then ~/.variorum appears)
  $ ambient status
    OFF
  $ ambient off
    AMBIENT OFF (wasn't running)
    Ambient's files under ~: ~/Library/Application Support/Ambient/ambient.refusing 
    ~/.variorum: exists
    (the alert's stand-in ended by this script)
  ```

  Read: with `~/.variorum`, every file in it as before. Without it, all four land in `~/Library/Application Support/Ambient/` and `~/.variorum` never appears. Across the flip, `status`, `next`, `prev`, `scene`, `queue`, `log` and `off` all reach the show in the home it decided on, and every request lands beside its state file. A refusal's mark in the other home still hides the alert's process. (`ambient.state` is gone after `off` because the stand-in, unlike the show, does not remove its own: the road removed it as stale. The ask stays because no stand-in takes it.)

**The proposed refusal wordings (public copy, for the architect; each one line on stdout, exit 2):**

| case | words |
|---|---|
| `clip` option without a value | `ambient clip: --seconds needs a number` · `ambient clip: --speed needs a number` · `ambient clip: --size needs small, medium, large or 4k` · `ambient clip: --fps needs 30 or 60` (the old `${2:?…}` messages' own words, now on stdout) |
| unknown argument to `on` or `clip` | `ambient on: unknown argument '--sene' (ambient help lists its options)` · the same shape for `clip` |
| an argument to `prev` | `ambient prev: unknown argument 'now' (prev takes none)` (was "ambient prev: takes no arguments" and the header) |
| a second word to `scene` or `queue` | `ambient scene: unknown argument 'rain' (scene takes one scene's name)` · the same for `queue` (was "ambient scene: one scene's name" and the header) |
| `on --stage-dir` without a value | `ambient on: --stage-dir needs a directory` |

`help`, `-h` and `--help` now exit 0. An unknown verb keeps its words and its header, exit 2.

**Readings and PROVISIONALs (for the architect):**
1. **"An unknown argument to any verb"** is read as every verb whose documented exits include a usage code: `on`, `clip`, `prev`, `scene`, `queue`. `off`, `status`, `next`, `list`, `log`, `build` and `install` keep ignoring extra words, as today: their documented exits have no 2 (`status` "always 0", `off` "0 · 1" — README and AGENTS.md), and an `off` that refused on a stray word would leave the show over a screen an agent needs. `which` takes an optional path (its own tests). PROVISIONAL; the other reading is a one-line `unknown` arm per verb.
2. **Stale files are tidied in both homes** (`clear_stale_state`, on `on` and `off`). Rule 4 names the reads and the request's write; a stale state file or mark is no one's, so the road removes it in either home as it always removed it in the one. On her Macs the other home never holds one. Pinned (`aStaleStateFileInEitherHomeIsAsIfThereWereNone`).
3. **A show found by its name alone** (up, no state file yet) is asked in this run's home: rule 4 says "beside the state file of the show it found", and with none yet, that is the home it is writing by the same rule. Pinned (`aRequestNeverMakesVariorum`).
4. **`.variorum` as a link to a directory** counts as having it; a file, a link to a file and a link to nothing do not — bash's `[ -d ]` and `FileManager.fileExists(atPath:isDirectory:)` agree; pinned on both sides over all six shapes.
5. **`--stage-dir` relative** is made absolute against the road's folder before it is handed on (the show starts in `/` under LaunchServices). Pinned. With `--allow-claimant` the allowed claimant applies to DIR's claim as to the default's (by reading; not separately pinned).

**Flags for the architect:**
1. Reading 1 above.
2. **`on`'s "its log:" suffix** reads this run's home's log. If `~/.variorum` appears in the instant between the road's choice and the show's own launch, the show writes its first lines in the other home and the suffix can miss them; the refusal and its exit are unaffected. A race, not pinned.
3. **The pre-push guard's starter** (`bin/githooks/private-tokens.example`: `mkdir -p ~/.variorum && cp …`) makes `~/.variorum` on a contributor's Mac and so moves Ambient's four files there from the next launch — the ruling's own consequence, and rule 2 keeps the list out of this; the README says so in one parenthesis. The example's pointer (AGENTS.md, "The files") still lands on the heritage paragraph.
4. **The app's side of the stranger's path is not seen live.** Her Macs both have `~/.variorum`, so the second live look sees parity only. Seeing a show write into `~/Library/Application Support/Ambient/` would take a macOS user account without the folder (or a Mac without it); it is hers to say whether that look is wanted. Unit E's first-open rule reads both homes through `AmbientHome.variorumFolder` / `ownFolder`.
5. **Two homes, one source of the home directory each:** the road reads `$HOME`, the app `FileManager.homeDirectoryForCurrentUser` — the same in every real launch (the existing code had the same split for the lock and the files).

## THE ORCHESTRATOR CHANGES MODEL (2026-12-03, afternoon)

The author's word, verbatim: "I've changed your model to opus because we hit the Fable limit - continue your work. Opus only reviews are fine." From here the orchestrator is Opus. The cast below it was already Opus (her ticket word, "opus subagents for all of it"), so the implementers and the `opus-reviewer` ladder are unchanged. Nothing in this effort touches a seam that would call for a Fable review.

## UNIT B — THE ARCHITECT'S VERIFICATION AND DISPOSITIONS (2026-12-03)

**Verified by the orchestrator's own hands:** the tree clean and pushed at `439aaa7`; `git diff --stat 479e145 -- Tests/` shows four added files and nothing else, and `--diff-filter=M` over `Tests/` lists nothing, so the existing suites pass unmodified (rule 6's parity proof); run by hand, `bin/ambient clip koi --seconds` gives `ambient clip: --seconds needs a number` and exit 2, `bin/ambient on --sene x` gives `ambient on: unknown argument '--sene' (ambient help lists its options)` and exit 2, `bin/ambient help` exits 0; the app's side (`Sources/Ambient/main.swift`, `Options.home`) read. `swift test -c release`: 872 tests in 81 suites, **1 issue** — `WebRemakeTests.theShowARemakeIsAskedOfIsUntouched` (Unit A's), F-A1 below; that suite alone passed five runs of five.

**Dispositions of Unit B's readings and flags:**
- Reading 1 (the verbs whose documented exits have no usage code keep ignoring extra words): ACCEPTED — an `off` that refused over a stray word would leave the show over a screen an agent needs.
- Readings 2–5 (stale files tidied in both homes; a show found by name gets its request in this run's home; a symlink to a directory counts as having `.variorum`; a relative `--stage-dir` made absolute): ACCEPTED as built and pinned.
- Flag 2 (a refusal's quoted log line can be missed if `~/.variorum` appears in the instant between the road's choice and the launch): ACCEPTED, unpinned; the refusal and its exit are right either way.
- Flag 3 (the guard's starter step creates `~/.variorum`, so a contributor's Ambient files move there from the next launch): ACCEPTED — that is the ruling working as she worded it ("anyone who set up the stage-claim convention"); the README says so.
- Flag 4 (the app writing into Ambient's own folder cannot be seen live on her Macs, both of which have `~/.variorum`): listed for her as optional — a macOS user account without the folder would show it; not owed.
- Flag 5 (the road reads `$HOME`, the app `homeDirectoryForCurrentUser`): ACCEPTED, pre-existing, and they agree in every real launch.
- The proposed refusal wordings: ACCEPTED as the road's own voice (they are a tool's usage lines, not her prose). Listed in the handoff for her look all the same.

## F-A1 — `WebRemakeTests` races other suites on the process-wide environment (2026-12-03)

**What happened:** the architect's full `swift test -c release` at `439aaa7` recorded one issue, `WebRemakeTests.swift:94`, in `theShowARemakeIsAskedOfIsUntouched` (two twin shows stepped side by side, their frames compared). Unit A's own full run and the architect's earlier one passed; the suite alone passed five times of five.

**The mechanism, traced by reading:** `WebShow.pinned` (`Sources/AmbientKit/Web/WebShow.swift`) writes the process-wide `AmbientEnvironment.shared` — `realNow`, `now`, the zone, the clock style — for the length of each step and lets it follow the machine again after. Swift Testing runs suites in parallel; `.serialized` orders tests only inside one suite. `SceneTests`, `WildflowersTests` and `BigSurTests` write the same shared object, and every Director-driven test reads it. A write from another suite in the middle of one twin's step makes the two twins read different clocks, and a scene that draws from the clock (koi-color's light, the city's sky and board, the valley's day) renders a different frame. In a browser the module is single-threaded and nothing else writes the environment, so this is a test-only race; but it makes the suite red at random, which will cost every later unit its evidence.

**Not yet known:** whether older suites that compare twin shows or pin the shared clock (`WebGlueTests` among them) carry the same race and have simply not lost it yet. The fix session's first act is that sweep.

**The fix goes to a small, separate implementer session** (one piece, not a unit), briefed by this section: first the class sweep (every test that reads or writes `AmbientEnvironment.shared`, directly or through a show or a Director, × whether it can lose to a parallel writer — a table, FIXED-with-pin or SAFE-with-mechanism); then a deterministic reproduction that is red on today's code (a test that writes the shared environment from another task while twins step, so the race is forced rather than waited for); then the fix, test-side unless the sweep shows a product path where two threads can step shows at once (none is known: the Mac host steps one Director on the main thread, the clip helper is its own process). The likely shape is one cross-suite serialization for every suite that touches the shared environment — the implementer proposes, and returns before building if the fix would touch `Sources/`. Evidence: the reproduction red on old and green after; then three full `swift test -c release` runs in a row, 0 issues, with the load named.


## F-A1 — LIVE STATUS (the fix session's record; kept current in every commit)

**Not done by this session, and not to be:** nothing under `Sources/`; no window, no stage claim; no Web build.

| piece | state |
|---|---|
| 1. the class sweep (below) | written by reading (commit 4ede3b9); the SceneSizeTests probe run (below); every LOSES row red on old (R1) |
| 2. the forced-writer reproduction | built: `SharedEnvironmentRaceTests` — green with the door, 1.27 s for its five cases (`--filter`, load 4.6); red on old (R1) |
| 3. the fix (test-side) | built: the `.sharedEnvironment` trait and its door (`SharedEnvironmentTrait.swift`), on the seven sites the sweep names |
| evidence: red on old by behavioural revert, green after | DONE (below): R1 red three runs of three, every case red in each; restored, `git diff` empty, green three of three |
| evidence: three full `swift test -c release` runs, 0 issues, load named | DONE: 873 tests in 82 suites, passed, three of three (the closing record) |

**The behavioural revert, named before it starts (R1, on `83d5d2f`):** `SharedEnvironmentDoor.hold` runs its body
without entering or leaving the door, so the door excludes nothing — today's behaviour, for every test the trait is on
and for the pin's two sides alike (`hasWaiters` then never sees anyone, so the pin's writer writes until the reader
ends). The pin runs under it with `--filter SharedEnvironmentRaceTests`, three times; then the line is restored,
`git diff` must be empty, and the pin runs again.

**R1's result** (`swift test -c release --filter SharedEnvironmentRaceTests`; issues per case, from the logs):

| run (load) | remakeTwins (`WebRemakeTests.swift:94`) | fixedSeedTwins (`WebGlueTests.swift:92`) | cityBillboard (`:137` …) | boxToKeepClear (`:392` …) | placingInitialiser (`SeasonRebuildTests.swift:350`) | total |
|---|---|---|---|---|---|---|
| R1 run 1 (2.34) | 37 | 72 | 2 | 21 | 16 | 149 issues, red |
| R1 run 2 (2.85) | 48 | 72 | 2 | 15 | 17 | 154 issues, red |
| R1 run 3 (3.27) | 48 | 48 | 4 | 19 | 17 | 136 issues, red |
| restored, run 1 (3.17) | 0 | 0 | 0 | 0 | 0 | passed, 1.44 s |
| restored, run 2 (13.02) | 0 | 0 | 0 | 0 | 0 | passed, 1.60 s |
| restored, run 3 (13.10) | 0 | 0 | 0 | 0 | 0 | passed, 1.37 s |

Every case red in every reverted run, at the very assertions that recorded the original failure (`WebRemakeTests.swift:94`)
and the ones the sweep named: the twins' frames, the billboard's hour and minute and the zone left behind (`:137`,
`:138`, `:139`, `:141`), the box (made with it, let go after the call, kept through the season, restarted, entered by
`go`: `:392`, `:393`, `:398`, `:401`, `:418`, `:427`, `:428`), the placing initialiser's pixels. Restored: the line put
back, `git diff` empty (0 lines), green three of three.

**What the fix is.** `Tests/AmbientKitTests/SharedEnvironmentTrait.swift`: a Swift Testing trait, `.sharedEnvironment`
(`TestTrait`, `SuiteTrait`, `TestScoping`, recursive), whose scope holds one process-wide door,
`SharedEnvironmentDoor` — one holder at a time, the rest suspended in arrival order (a lock-guarded flag and a queue of
continuations; waiting never blocks a pool thread). On a suite it scopes each test case, not the suite: a throwaway
probe confirmed it (a recursive scoping trait on a `.serialized` suite was called once per test case, `suite=false
case=true`, never for the suite). Where it went: `@Suite(.serialized, .sharedEnvironment)` on `WebGlueTests` and
`WebRemakeTests` (every test there makes show calls); `@Test(.sharedEnvironment)` on
`BigSurTests.theClockIsAPureFunctionOfAccumulatedTime`, `WildflowersTests.theYearIsAPureFunctionOfAccumulatedTime`,
`SeasonRebuildTests.thePlacingInitialiserAtTheSeedsOwnPointBuildsThePlainScene`, `WebHarnessTests.webHarnessDump` and
`WebSanitizerSweep.webScenesUnderTheSanitizer` (beside its `.enabled`). Nothing else changed in any existing test: no
assertion, no body.

**The pin.** `Tests/AmbientKitTests/SharedEnvironmentRaceTests.swift`, one parameterized test over the five LOSES rows:
each runs the very test (called directly, so no trait of its own applies) inside the door, while a detached task —
another suite — holds the door too and writes `AmbientEnvironment.shared` back to back as the other suites do:
`WebShow.pinned` with six other visitors (18:05 Los Angeles … 06:12 Los Angeles, four zones, both clock styles, the
glue suites' two boxes and none), and big-sur's bare pin of `now` with its let-go. The writer starts before the reader
and stops when the reader ends, or, with the door, the moment the reader waits at it, so with the door the reader runs
alone and without it the two overlap from the reader's first step to its last. The koi-only case (`aFixedSeed…`) runs
three times, since koi-color reads its clock once a second. The suite takes no trait itself (it would wait on itself).

### The mechanism, re-read

Confirmed by reading, as the section above traced it, with two corrections:

- **The writers in the test process** are: every `WebShow` call (`WebShow.pinned` pins `realNow`, `now`, the zone, the
  clock style and `keepClear` for the call and lets all five go after it) — `WebGlueTests`, `WebRemakeTests`, and the
  gated `WebHarnessTests.webHarnessDump` and `WebSanitizerSweep`; `BigSurTests.theClockIsAPureFunctionOfAccumulatedTime`
  (pins `now` twice, then `followWallClock()`); `WildflowersTests.theYearIsAPureFunctionOfAccumulatedTime` (pins `now`
  twice; its `defer` re-pins the value it read first rather than letting go). `SceneTests` does NOT write the shared
  environment: its `EnvironmentTests` works on a private `AmbientEnvironment()` and only compares
  `AmbientEnvironment.shared` with itself. The Ambient host (`Sources/Ambient`) and the clip helper
  (`Sources/AmbientRender`) also write it, but neither is in the test process (the test target depends on
  `AmbientKit` only; the render and clip suites run `AmbientRender` as a child process).
- **The readers** are four scenes, only when built on the shared road (their public or seasonal initialisers):
  `CityScene` (the zone, the clock style and `keepClear` at build; `now`, `realNow`, the temperature every update),
  `ReefScene` (the zone at build; `now` every two seconds), `ShoreScene` (`now` every update) and `KoiColorPond` (`now`
  and the zone at build and once a second, always the shared one, unless `hourOverride` is set). The valley reads
  none of it (the section above named "the valley's day"; the valley's day is its own), so in
  `theShowARemakeIsAskedOfIsUntouched` the valley's twins cannot part; koi-color's and the city's can.
- **A write lands inside another test's step** whenever a writer runs on another thread between a `WebShow`'s pin and
  a scene's read in that call, or between two Mac-road builds a test compares. Swift Testing runs suites in
  parallel; `.serialized` orders only the tests of one suite.

**Product path (the brief's gate for a `Sources/` fix):** none where two threads step shows at once. The Mac host
steps one Director on the main thread and advances the show clock beside it (`Sources/Ambient/HostFrames.swift`);
its thumbnails are rendered one at a time on a serial utility queue, which READS the environment but nothing on the
Mac pins or lets go per call (the Mac never makes a `WebShow`); the web module is one thread; the clip helper is its
own process with one Director. So the fix is test-side.

### The class sweep (piece 1)

Every test that reads or writes `AmbientEnvironment.shared`, directly, through a `WebShow`, or through a Director or
initialiser that builds one of the four reading scenes on the shared road. "Loses" = its assertion can fail when
another suite writes the environment during it; "makes others lose" = it writes.

| test (suite) | reads / writes | can it lose? | disposition |
|---|---|---|---|
| every test of `WebRemakeTests` | writes (every show call) | makes others lose | FIXED — the trait on the suite; held by the pin's writer side |
| `WebRemakeTests.theShowARemakeIsAskedOfIsUntouched` | twin koi-color and city shows, frames compared | LOSES (the recorded failure) | FIXED — the trait; pin `remakeTwins` (red on old PENDING) |
| every test of `WebGlueTests` | writes (every show call) | makes others lose | FIXED — the trait on the suite; held by the pin's writer side |
| `WebGlueTests.aFixedSeedIsDeterministicAndTwoShowsDoNotDisturbEachOther` | koi-color stepped alone, then again beside a city; frames compared | LOSES (by reading) | FIXED — the trait; pin `fixedSeedTwins` (red on old PENDING) |
| `WebGlueTests.theCityBillboardTellsTheVisitorsLocalTime` | the board's hour from `realNow` and the zone; `shared.timeZone == .current` after | LOSES (by reading) | FIXED — the trait; pin `cityBillboard` (red on old PENDING) |
| `WebGlueTests.aBoxToKeepClearReachesTheCityWheneverItIsBuilt` | `keepClear` read as each city is built; `shared.keepClear == nil` after | LOSES (by reading) | FIXED — the trait; pin `boxToKeepClear` (red on old PENDING) |
| `SeasonRebuildTests.thePlacingInitialiserAtTheSeedsOwnPointBuildsThePlainScene` | the city built twice on the shared road (box, zone, clock style, clock), pixels compared | LOSES (by reading) | FIXED — the trait; pin `placingInitialiser` (red on old PENDING) |
| `BigSurTests.theClockIsAPureFunctionOfAccumulatedTime` | writes `now`, then lets go | its own oracle cannot lose (big-sur reads no environment); makes others lose | FIXED — the trait on the test; held by the pin's writer side (its bare pin) |
| `WildflowersTests.theYearIsAPureFunctionOfAccumulatedTime` | writes `now`; re-pins on the way out | its own oracle cannot lose (wildflowers reads none); makes others lose | FIXED — the trait on the test (a bare pin of `now`, as the pin's writer makes) |
| the other `WebGlueTests` / `WebRemakeTests` tests | shows of scenes whose oracle is the scene's own year, day, seek state, pointer, catalog or config | SAFE as readers: the oracle is a field no environment value moves (a year or day advanced by `dt`, a show's own clock and config), or an inequality the pointer makes (`movesAndLeavingReachTheScene`), or twins of the valley or koi-ripple, which read nothing | under the trait as writers (row 1, row 3) |
| `CityTests`, `KoiColorTests`, `ReefTests`, `ShoreTests` `…ThroughTheDirector…` | a Director on the shared road | SAFE: the oracle is a colour count (or the name on screen) that holds for every clock, zone, clock style and box a writer can leave — the same values the Mac's wall clock at any hour, or the page, hands it | no change |
| `KoiColorTests.itIsRegisteredAsAColourScene` | builds koi-color on the shared road | SAFE: compares koi and pads, which the seed alone makes; the hour moves only the light | no change |
| `KoiColorTests` (the `pond` helper), `ClickStormRegistryTests` | koi-color with `hourOverride`; city, reef, shore on private environments | SAFE: koi-color's build reads the shared clock, then the override replaces the hour before any update or draw (nothing in the build reads the hour); the others never see the shared one | no change |
| `SceneSizeTests.everySceneBuildsAndRunsAtEverySizeThePaneReaches` (city, reef, shore, koi-color) | the shared road | SAFE: asserts only that nothing traps; the one web-only value a writer can leave is a box to keep clear, read by the city's layout — a throwaway probe (not committed) built the city on an environment holding each of the glue suites' two boxes, and none, at all ten pane sizes, seeds 1 and 2, ran it 16 s and drew it: 60 cases, no trap | no change |
| the other `SeasonRebuildTests` tests | Directors on the shared road, the city among them | SAFE: the oracle is each scene's own year and day; the city's year advances by `dt` alone | no change |
| `CityTests` (the `CityRig`), `ReefTests` / `ShoreTests` (`make`), `ShowClockTests.theEnvironmentsTwoClocks`, `EnvironmentTests` | private `AmbientEnvironment()`s (and `shared === shared`) | SAFE: never read the shared one's values | no change |
| `WebHarnessTests.webHarnessDump`, `WebSanitizerSweep.webScenesUnderTheSanitizer`, `RebuildStills` | gated by `AMBIENT_WEB_DUMP` / `AMBIENT_ASAN_SWEEP` / `AMBIENT_REBUILD_*`; the first two write (show calls) | SAFE today: off in a full run, and their documented roads run them alone (`--filter`, `Web/README.md`) | the trait on the two writers so the rule has no exception (no pin: gated); `RebuildStills` no change |
| `ClipTests`, `ClipChoiceTests`, `RenderMovieTests`, `ThumbnailTests`, `DirectorOrderTests` and every other scene suite | scenes that read no environment (valley, koi, test scenes …), or `AmbientRender` as a child process | not readers | no change |

Noted, not in this class (no parallel writer involved), for the architect: `WildflowersTests`' `defer` leaves `now`
pinned at the instant it read first, until the next show call or big-sur lets go — nothing reads `now` expecting the
wall clock, so it changes no oracle (recorded, not fixed). And `SeasonRebuildTests`' placing-initialiser test reads
the LIVE wall clock on both sides (plain, then placed, a few milliseconds apart): a minute turning between the two
would part the billboards. Never seen; not this race; not fixed here.

## F-A1 — CLOSING RECORD (2026-12-03)

**Not done, first:** nothing under `Sources/` (none was needed: no product path steps two shows on two threads);
`WildflowersTests`' `defer` that re-pins `now` on the way out is left as it is (it changes no oracle, below); the
placing-initialiser test's own read of the live wall clock is left as it is (not this race, below). No window, no
stage claim, no Web build.

**The mechanism, as confirmed.** `AmbientEnvironment.shared` is one per process. `WebShow.pinned` pins `realNow`,
`now`, the zone, the clock style and `keepClear` for each show call and lets all five go after it; big-sur's and
wildflowers' clock tests pin `now` themselves. City, reef, shore and koi-color, built on the shared road, read it while
they are built and stepped. Swift Testing runs suites in parallel and `.serialized` orders one suite's tests only, so
another suite's write lands between a show's pin and a scene's read (or between two builds a test compares), and twins
that read different moments part. Forced, it is red at every reader the sweep named, every time (R1); it needs no
product change, since only the test process has two threads writing it. Two corrections to the section that briefed
this: `SceneTests` does not write the shared environment (its `EnvironmentTests` uses a private one), and the valley
reads none of it (its day is its own), so of the recorded test's three scenes only koi-color's and the city's twins
could part.

**The sweep, final** (the full table, with each row's mechanism, is in the LIVE STATUS above):

| row | disposition |
|---|---|
| `WebRemakeTests` (all; writes) · `theShowARemakeIsAskedOfIsUntouched` (loses) | FIXED — the trait on the suite; pin `remakeTwins` |
| `WebGlueTests` (all; writes) · `aFixedSeedIsDeterministicAndTwoShowsDoNotDisturbEachOther` · `theCityBillboardTellsTheVisitorsLocalTime` · `aBoxToKeepClearReachesTheCityWheneverItIsBuilt` (lose) | FIXED — the trait on the suite; pins `fixedSeedTwins`, `cityBillboard`, `boxToKeepClear` |
| `SeasonRebuildTests.thePlacingInitialiserAtTheSeedsOwnPointBuildsThePlainScene` (loses) | FIXED — the trait on the test; pin `placingInitialiser` |
| `BigSurTests.theClockIsAPureFunctionOfAccumulatedTime`, `WildflowersTests.theYearIsAPureFunctionOfAccumulatedTime` (write; their own oracles cannot lose) | FIXED — the trait on each test; their kind of write is the pin's writer's |
| `WebHarnessTests.webHarnessDump`, `WebSanitizerSweep.webScenesUnderTheSanitizer` (write; gated, run alone by `--filter`) | SAFE today; the trait added so the rule has no exception |
| the other `WebGlueTests` / `WebRemakeTests` tests as readers | SAFE: oracles on fields no environment value moves, or twins of scenes that read none |
| the four scenes' Director tests, `KoiColorTests`, `ClickStormRegistryTests`, `SceneSizeTests`, the other `SeasonRebuildTests` tests, the private-environment tests, `RebuildStills` | SAFE: an oracle that holds whatever a writer leaves, an `hourOverride` or a private environment, or gated (the mechanisms in the table above; `SceneSizeTests`' city with the web boxes probed at all ten pane sizes, no trap) |
| every other suite | not a reader |

**What changed, one pointer each:**
- `Tests/AmbientKitTests/SharedEnvironmentTrait.swift` (new): the `.sharedEnvironment` trait and `SharedEnvironmentDoor`
  — one test case at a time, target-wide, among its holders; recursive, so on a suite each test case holds it for its
  own run (a throwaway probe confirmed the scope is per case, never the suite).
- `Tests/AmbientKitTests/SharedEnvironmentRaceTests.swift` (new): the pin, one parameterized test over the five rows
  that can lose.
- The trait at seven sites, each a one-word change to the attribute and nothing else: `WebGlueTests.swift:9` and
  `WebRemakeTests.swift:11` (`@Suite(.serialized, .sharedEnvironment)`); `BigSurTests.swift`, `WildflowersTests.swift`,
  `SeasonRebuildTests.swift`, `WebHarnessTests.swift` (`@Test(.sharedEnvironment)`); `WebSanitizerSweep.swift`
  (`.sharedEnvironment` beside `.enabled`). No assertion or body of any existing test changed.

**Evidence:**
- Red on old by behavioural revert R1 (named in the record at `bce201f` before it ran; the door's `hold` ran its body
  without entering or leaving): the pin red three runs of three, every one of its five cases red in each run, 149 ·
  154 · 136 issues (loads 2.34 · 2.85 · 3.27). Restored, `git diff` empty, the pin green three of three (loads 3.17 ·
  13.02 · 13.10; 1.37–1.60 s).
- Three full runs in a row on `684e700`, `swift test -c release`, nothing re-run:
  - run 1 (load 11.78 at start, 14.99 at end): `✔ Test run with 873 tests in 82 suites passed after 45.723 seconds.`
  - run 2 (load 14.99, 15.68): `✔ Test run with 873 tests in 82 suites passed after 41.028 seconds.`
  - run 3 (load 15.68, 11.90): `✔ Test run with 873 tests in 82 suites passed after 36.343 seconds.`
  0 issues and 0 known issues in each (873 = Unit B's 872 and the pin). The door does not lengthen the run: its
  holders' suites finished by 24 s in run 3 (`SeasonRebuildTests` 23.9 s, `WebGlueTests` 20.5 s, `WebRemakeTests`
  17.6 s, the pin's suite 17.0 s — each including its waits at the door), while `CommandRoadTests`, the run's
  critical path, took 36.3 s.

**For the architect:**
1. The rule a later test must keep (the trait's doc says it): a test that writes `AmbientEnvironment.shared`, or makes
   show calls, or whose oracle depends on what city, reef, shore or koi-color read from it on the shared road, takes
   `.sharedEnvironment`; a holder never takes the door again inside itself. A new scene that reads the shared
   environment widens the class (the sweep's reader list).
2. `WildflowersTests.theYearIsAPureFunctionOfAccumulatedTime`'s `defer { AmbientEnvironment.shared.now = before }`
   leaves `now` pinned at the instant it first read, until the next show call or big-sur lets go. Nothing reads `now`
   expecting the wall clock, so no oracle can see it: recorded, not fixed (a change here would have no red pin).
3. `SeasonRebuildTests.thePlacingInitialiserAtTheSeedsOwnPointBuildsThePlainScene` builds and advances the city twice
   on the live wall clock, a few milliseconds apart; a minute turning between the two would part the billboards. Never
   seen, not this race, no pin: recorded only. Pinning the shared clock for that test (inside its door) would close it,
   if it ever shows.

## F-A1 — THE ARCHITECT'S VERIFICATION (2026-12-03)

The tree clean and pushed at `a3d950a`. `git diff bd04e7c -- Sources/` is empty. Over `Tests/`, beside the two new files (the trait and the pin), every change is one word added to an attribute (`.sharedEnvironment`) on seven places — no assertion and no test body changed, read line by line. `swift test -c release` re-run by the orchestrator: **873 tests in 82 suites passed**, 0 issues, load 10.4. The fix session's two corrections to the finding's text (`SceneTests` writes only a private environment; the valley reads none of it) are accepted; the finding's text above is left as written and this section corrects it. Its two recorded-not-fixed items (wildflowers' `defer` leaves `now` pinned until the next writer; the placing-initialiser test could see a minute turn between two city builds) are accepted as recorded: neither fails, neither has a red pin, both are named for the ladder.

## UNIT C — LIVE STATUS (the implementer's record; kept current in every commit)

**Not done by this session, and not to be:** no window, no stage claim, no `bin/ambient on` or `install`, no Web build. The six-step walk on the real screen is the orchestrator's, after this build.

| Piece | Status |
|---|---|
| C1 — VX-1042: the handle's press followed by AppKit (a tracking loop reading the drag, the release and key-downs from the app's own queue), behind the same rules; the two new log lines; the headless pins | DONE (`bfecbbf`) — `swift build -c release` clean, no warning; the new pins and `BrowserRuleTests` / `NoSystemWindowsOverTheShowTests` green by `--filter` (33 tests in 4 suites). What only the screen can prove: PENDING, the orchestrator's walk |
| C2 — C1's pins red on old by behavioural revert | DONE (`a30f4a0`) — R1 and R2 red as named, restored, `git diff` empty, green again (below) |

**C2 — the reverts, named before they run (on `bfecbbf`, both in one experiment build; the two touch different targets and each pin can only fail for its own):**
- **R1 — the press does not hear its keys** (the looks' failure as the test's stand-in models it: the stand-in routes the press's `.key` act to the rule, so there the key never reaches it. In the app R1 drops only the `LIFT key 53` line: the app hands every key-down of the press on whatever the act says, so the Esc still reaches `Panel.handled`. What R1 proves is the stand-in's routing and the log line; the app's own routing is pinned by the source guard, narrowed to the `.keyDown` case's body in round 1's F2, and was proven on the real screen at the second live look). `HandleTracking.keyDown(_:)` returns `.none` in place of `.key(code:)`. Expected red: `HandleTrackingTests.escapeWithTheButtonHeldPutsTheRowBackAndTheReleaseLandsNothing` (no put-back, no key logged, the release lands the row) and the two key lines of `thePressReadsItsMovesItsReleaseAndItsKeys`.
- **R2 — the handle is the SwiftUI drag gesture again.** `Sources/Ambient/SceneRow.swift` put back as it was at `52c6588` (its one call to the renamed `handleGestureGone` spelled `handlePressLost`, so it builds) and `Sources/Ambient/RowHandle.swift` moved aside. Expected red: `HandleFollowsItsOwnPressTests.theHandleReadsItsOwnPressKeysIncluded` (a drag gesture found; no press reads its keys). `nothingTapsMonitorsPostsOrReadsTheKeyboardFromTheSystem` is green on both sides by design: it guards what must not change (rail 4).
- The restore: `git checkout -- Sources/` (which brings `RowHandle.swift` back), then `git status --short` and `git diff` both empty, then the pins green again.

**C2 — the result** (`swift test -c release --filter 'HandleTrackingTests|HandleFollowsItsOwnPressTests'`, load 13.4 at the start, 14.1 at the end):
- Reverted (R1 + R2): `✘ Test run with 5 tests in 2 suites failed after 1.759 seconds with 12 issues.` R1: `escapeWithTheButtonHeldPutsTheRowBackAndTheReleaseLandsNothing` 8 issues — among them `HandleTrackingTests.swift:81` `model.putBacks == 1`, `:83` `model.keysLogged == [KeyRule.escape]`, `:94` `model.landed.isEmpty` (the row landed after the Esc: the looks' ORDER); `thePressReadsItsMovesItsReleaseAndItsKeys` 2 issues (`:121`, `:122`, the two key lines). R2: `theHandleReadsItsOwnPressKeysIncluded` 2 issues (`:178` a drag gesture found, `:182` no press reads its keys). `aKeyIsLoggedOnlyDuringAPressThatHasLifted` and `nothingTapsMonitorsPostsOrReadsTheKeyboardFromTheSystem` green on both sides, by design.
- Restored: `git checkout -- Sources/`; `git status --short` empty, `git diff` 0 bytes, `RowHandle.swift` byte-identical to the copy moved aside. Then `✔ Test run with 5 tests in 2 suites passed after 1.266 seconds.` (load 13.8 → 12.7).
| C3 — VX-1043: every hover hint dispositioned (dropped · accessibility only · visible), no `.help` left; the hint table | DONE (`6c40572`) — the table below; the three visible wordings PROVISIONAL, hers to approve before the merge |
| C3b — C3's pins red on old by behavioural revert | DONE (this commit) — R3 and R4 red as named, restored, `git diff` empty, green again (below) |
| C4 — the full `swift test -c release`, the grep, the closing record | DONE (this commit) — the closing record below |

**C3 — the hint table (VX-1043).** The 26 sites are the 26 lines `git grep -nw help 52c6588 -- Sources/Ambient/` finds: twenty `.help(` calls, the four calls that hand a hint to a helper (`help:`), and those two helpers' `help:` parameters. "Accessibility" means the hint's words, verbatim, moved to the same control's `.accessibilityHint` — the attribute VoiceOver reads for help on macOS — so nothing visible changes and nothing VoiceOver was told is lost. Stills: `notes/vx-1152-unit-c-screens/{before,after}/` (gitignored), the panel's own size (700 × 680 points, at 2×), rendered with no window (below, "The stills"). Every visible wording is **PROVISIONAL — hers to approve or rewrite before the merge.**

| # | Site at `52c6588` | The control | The old hint | Disposition | Proposed visible words (PROVISIONAL) | Still |
|---|---|---|---|---|---|---|
| 1 | `SceneRow.swift:29` | a row's picture | "Double-click to play ‹Title› and close this panel" | **visible** (one line for the tab) + accessibility | under the tab's two choices: **"Double-click a picture to play its scene and close this panel."** | `after/region-footer.png` (before: `before/region-footer.png`) |
| 2 | `SceneRow.swift:40` | a row's title and group | the scene's summary | **visible** — the row's caption | the group line becomes **"‹Group› · ‹the scene's own summary›"** (e.g. "Seasons · A year in a valley: a lone tree, a pond, …"), two lines at most, cut short at the end. The summary's words are the scenes' own; the new words are only the composition. See V1 below: as built, 3 of the 25 summaries show whole | `after/region-rows.png` (before: `before/region-rows.png`); the tab whole: `after/scenes-all.png` |
| 3 | `SceneRow.swift:49` | a row's minutes field | "Minutes on screen for ‹Title›. Leave it empty for the usual time." | accessibility | — (the empty field already shows the usual minutes as its greyed placeholder; candidate 6 refuted, V4) | — |
| 4 | `SceneRow.swift:56` | a row's switch | "One scene always stays on." / "Turn ‹Title› off" / "Turn ‹Title› on" | accessibility | — (the last scene on has its switch greyed; candidate 4 refuted, V4) | — |
| 5 | `SceneRow.swift:59` | Play | "Play ‹Title› now" | accessibility | — | — |
| 6 | `SceneRow.swift:68` | Next / Queued N | "Play ‹Title› after the scene on screen" / "‹Title› is number N in the queue. Press again to take it out." | accessibility | — (the face says "Queued 2"; the footer's ✕ takes it out) | — |
| 7 | `SceneRow.swift:77` | … (the row's menu) | "Move ‹Title›: to the top, up, down or to the bottom" | accessibility | — (the menu says its four moves) | — |
| 8 | `SceneRow.swift:98` | ≡ (the handle) | "Drag to move ‹Title› in the order (Esc puts it back)" | accessibility (on the glyph, under the AppKit handle of C1) | — | — |
| 9 | `ScenesTab.swift:89` | Reset order | "Back to the default order, grouped." / "The scenes are in the default order." | accessibility | — (greyed while the order is the default) | — |
| 10 | `ScenesTab.swift:100` | a group chip | All: "Every scene. Drag a row by its handle, or use its … menu, to change the order." / a group: "Only ‹Group›. Choose All to change the order." | **visible** under a chip + accessibility | beside the chips, only while a group chip is chosen: **"Choose All to change the order."** | `after/region-chips-under-a-chip.png` (before: `before/region-chips-under-a-chip.png`); the tab whole: `after/scenes-chip.png` |
| 11 | `ScenesTab.swift:126` | ✕ beside a queued scene | "Take ‹Title› out of the queue" | accessibility | — | — |
| 12 | `SettingsTab.swift:47` | 1× (Speed) | "This is the default." / "Back to the default, 1×" | accessibility | — (greyed at 1×) | — |
| 13 | `SettingsTab.swift:64` | Default (frame rate), the hint handed in | "Back to the default, 12 fps" | accessibility, through row 16 | — | — |
| 14 | `SettingsTab.swift:73` | Default (pixel size), the hint handed in | "Back to the default, 3 points" | accessibility, through row 16 | — | — |
| 15 | `SettingsTab.swift:124` | `defaultButton`'s `help:` parameter | (carries rows 13–14) | renamed `hint:` | — | — |
| 16 | `SettingsTab.swift:128` | Default (both) | "This is the default." / the handed-in hint | accessibility | — (greyed at the default) | — |
| 17 | `ClipsTab.swift:36` | the length field | "Any length from 1 second to an hour" | accessibility | — | — |
| 18 | `ClipsTab.swift:49` | As the show | "The clip runs at the show's speed, ‹N›×." / "Back to the show's speed, ‹N›×" | accessibility | — (greyed while following the show) | — |
| 19 | `ClipsTab.swift:90` | the "On screen: ‹Title›" chip, the hint handed in | "The scene on screen when you press Save clip" | accessibility, through row 22 | — | — |
| 20 | `ClipsTab.swift:93` | a scene's chip, the hint handed in | "A clip of ‹Title›" | accessibility, through row 22 | — | — |
| 21 | `ClipsTab.swift:99` | `chip`'s `help:` parameter | (carries rows 19–20) | renamed `hint:` | — | — |
| 22 | `ClipsTab.swift:107` | every scene chip | the handed-in hint | accessibility | — | — |
| 23 | `ClipsTab.swift:122` | Cancel | "Stops writing; nothing is saved" | accessibility | — (the face then says "Cancelled. Nothing was saved.") | — |
| 24 | `ClipsTab.swift:127` | Save clip | "Writes ‹15 s› of ‹Title› to ~/Movies/Ambient" | accessibility | — (candidate 5 refuted, V4) | — |
| 25 | `ClipsTab.swift:139` | the saved line | the file's full path | **dropped** | — (the line already says "Saved ~/Movies/Ambient/‹file›", and VoiceOver reads it whole) | — |
| 26 | `ClipsTab.swift:142` | Reveal in Finder (ends the show) | "Shows the file in Finder and ends the show" | accessibility | — (the button's face says it, pinned since VX-1035) | — |

Counts: **visible 3** (rows 1, 2, 10 — rows 1 and 10 keep their words as accessibility too) · **accessibility only 20** · **renamed parameters 2** (they carry their callers' words) · **dropped 1**. `git grep -n '\.help(' -- Sources/` finds nothing.

**V1 — the summary on the row, measured.** The row's text column is about 227 points at the panel's size (the stills; the minutes field, the switch and three buttons take the rest), and a caption line at the panel's caption size (10 points) holds about 45 characters. The summaries are written as long one-liners (64–172 characters; the group and its dot add 8–16). Measured with the system's text metrics (a scratch instrument, not committed): **3 of the 25 captions show whole in two lines as built; 7 of 25 would with the summary alone** (no group). Most are cut before their last clause, which is often what a click or the pointer does ("…birds lift as you come near", "…a click plants a seed"). Her options, for the wording sitting: (a) as built; (b) the summary alone in the two lines, the group dropped from the row (the chips still name the groups); (c) a short line per scene written for the panel — her words, none drafted here; (d) no caption — the summaries stay VoiceOver's and the README's.

**V2 — the line under the choices** costs the list one caption line of height (about 21 points of 680); the panel does not grow, and every new text has a line limit (the caption 2, the two new lines 1).

**V3 — under a chip** the line stands in the chips row's free space, left of Reset order; nothing moves.

**V4 — the architect's candidates refuted, each offered to her as an option:** that one scene always stays on (the only scene on has its switch greyed, which says it cannot go off; a rare state); where a clip is saved (the Clips tab's own footer names `~/Movies/Ambient` — below the fold at the panel's size, one scroll down — and the saved line names the file the moment it is written); what leaving the minutes field empty means (the empty field shows the usual minutes as its greyed placeholder).

**The stills.** The build has no headless way to render the panel, so a scratch instrument (in the session's scratch folder, never committed) compiled the panel's own sources — `Panel`, `PanelModel`, `PanelReorder`, `SceneRow`, `ScenesTab`, `SettingsTab`, `ClipsTab`, `ClipStore`, `Thumbnails`, `Journal`, `ShowWindow` (and `RowHandle` after), as at `52c6588` for "before" and as built for "after" — with a stand-in main that builds a `PanelModel` over the repo's `ambient.json` at the Pro's screen (1728 × 1117 points, 2×), lets the thumbnails render, and draws `PanelView` through `NSHostingView.cacheDisplay` with no window. The dark appearance and the window's background are supplied by the instrument (the real panel's window draws its own), so the stills are the panel's content, not its title bar. Settings and Clips are byte-identical before and after (SHA-256 `6c20bbfa…` and `a8f13fc0…`): nothing visible changed there, as rule 2 asks. The Clips states with a saved line, Cancel and Reveal were not rendered (accessibility-only there, and the dropped row 25 draws nothing).

**C3b — the reverts, named before they run (on `6c40572`, one experiment build):**
- **R3 — the hover hints back.** `SceneRow.swift`, `ScenesTab.swift`, `SettingsTab.swift` and `ClipsTab.swift` put back as they were at `52c6588` (the old `SceneRow`'s one call to `handleGestureGone` spelled `handlePressLost`, so it builds). Expected red: `NoHoverHintsTests.nothingInTheAppPromisesATooltip`, naming the four files and their twenty `.help(` sites (SceneRow 8, ClipsTab 7, ScenesTab 3, SettingsTab 2). (C1's guard goes red too under this revert, by R2's mechanism; the run is filtered to C3's suites.)
- **R4 — the row says only its group again.** `BrowserRules.caption(_:)` returns the group's title alone, as the row's second line did. Expected red: `PanelHintTests.aRowsCaptionIsItsGroupAndThenWhatTheSceneIs`.
- The restore: `git checkout -- Sources/`, `git status --short` and `git diff` empty, the two suites green again.

**C3b — the result** (`swift test -c release --filter 'PanelHintTests|NoHoverHintsTests'`, load 21.9 at the start, 15.2 at the end):
- Reverted (R3 + R4): `✘ Test run with 2 tests in 2 suites failed after 0.006 seconds with 28 issues.` R3: `NoHoverHintsTests.nothingInTheAppPromisesATooltip` — `hover hints, never seen over the show: ["SceneRow.swift: 8", "ScenesTab.swift: 3", "SettingsTab.swift: 2", "ClipsTab.swift: 7"]`, the twenty sites. R4: `PanelHintTests.aRowsCaptionIsItsGroupAndThenWhatTheSceneIs` 27 issues (`PanelHintTests.swift:14` and `:15`, and `:19` once for each of the 25 registered scenes).
- Restored: `git checkout -- Sources/`; `git status --short` empty, `git diff` 0 bytes. Then `✔ Test run with 2 tests in 2 suites passed after 0.008 seconds.` (load 13.5 → 11.5).

## UNIT C — CLOSING RECORD (2026-12-03)

**Not done by this session, first:** nothing was run on a screen — no window, no stage claim, no `bin/ambient on` or `install`. **VX-1042 is not closed by this record:** it closes only on the six-step walk on the real screen (the orchestrator's, below). The three visible wordings of VX-1043 wait for her approval before the merge. No VoiceOver or Accessibility Inspector read was made (the panel's accessibility tree is empty when it is drawn without a window, so the hints' arrival could not be checked headlessly). No Web build; nothing outside `Sources/Ambient/`, `Sources/AmbientKit/Host/`, two new test files, the README and this file.

**What was built, one pointer per piece:**
- **VX-1042 — the handle's press is AppKit's** (`bfecbbf`, comment `be4dbcb`). `Sources/Ambient/RowHandle.swift`: a transparent AppKit view over the ≡ glyph (only under All: its `hitTest` answers nothing under a chip, its cursor rect is the open hand) whose `mouseDown` follows the press to its release, reading `.leftMouseDragged`, `.leftMouseUp` and `.keyDown` from the app's own queue (`NSApp.nextEvent(matching:…, inMode: .eventTracking)`), handing each key-down to the application exactly as any key-down goes (`NSApp.sendEvent` → `Panel.handled` → `BrowserRules.panelKey`, then `KeyRule.pane`), and ending the press without a release if the panel closes or its Scenes tab goes under it. `Sources/AmbientKit/Host/HandleTracking.swift`: what each event of the press means — the old gesture's 3-point threshold, the travel since the press, a release or a click, the key handed on — and `logsKey(during:)`. `Sources/Ambient/PanelReorder.swift`: `keyDownDuringPress`, the lift's log call, `handleGestureGone` renamed `handlePressLost`. `Sources/Ambient/HostPanel.swift`: the two new lines, `LIFT    NAME lifted` and `LIFT    key CODE down during the press`. `Sources/Ambient/Panel.swift`: `panelPoint` reachable by the handle and placing an event of another window, or of none, through the screen. `Sources/Ambient/SceneRow.swift`: the glyph with the AppKit view over it; no SwiftUI drag gesture is left in the app. `HandlePress`, `RowLift` and `BrowserRules` are untouched; no existing pin was edited.
- **VX-1043 — no hover hints** (`6c40572`). The four tab files; `Sources/AmbientKit/Host/BrowserRules.swift` (`summary`, `caption`). The table is in the live status above (26 rows).
- README: the panel's opening paragraph (no hover hints, and where their words went), the Scenes row, the double-click, the chip line, the handle paragraph (its mechanics and the three `LIFT` lines), the log list, Reveal's line.

**Evidence:**
- `swift test -c release` on the final tree (`05b37bb` + the comment-only `be4dbcb`, load 8.5 at the start, 7.8 at the end): `✔ Test run with 880 tests in 86 suites passed after 38.577 seconds.` — 0 issues (873 before this unit; 7 new tests in 4 new suites). `git diff 52c6588 --diff-filter=M --name-only -- Tests/` lists nothing: no existing test was edited; two test files were added.
- `swift build -c release`: clean, no warning.
- `git grep -n '\.help(' -- Sources/` finds nothing (exit 1); the guard `NoHoverHintsTests` keeps it so.
- Red on old by behavioural revert, each named in the record before it ran, restored with `git diff` empty: R1 + R2 (C2) — 12 issues across the three pins of C1, the row landing after the Esc among them (`HandleTrackingTests.swift:94`); R3 + R4 (C3b) — 28 issues, the guard naming the twenty sites by file.
- Stills, before and after, at the panel's own size: `notes/vx-1152-unit-c-screens/{before,after}/{scenes-all,scenes-chip,settings,clips}.png` and the three regions (`region-rows`, `region-chips-under-a-chip`, `region-footer`). Settings and Clips byte-identical before and after.

**PROVISIONAL — hers:**
- The three visible wordings: "‹Group› · ‹summary›" as the row's caption; "Choose All to change the order."; "Double-click a picture to play its scene and close this panel." With V1's numbers: as built, 3 of the 25 summaries show whole in the row's two lines (7 of 25 without the group) — her options (a)–(d) in V1.
- The candidates refuted (V4): one scene always stays on; where a clip is saved; what an empty minutes field means — each offered as an option.
- The two log lines' wording (`LIFT    NAME lifted`; `LIFT    key CODE down during the press`) — the log's own voice, like `put back (esc)`.

**What only the screen can prove — the walk (the six steps of `notes/vx-1035/fix-1-handoff.md`, repo bundle, scratch config `{}`, tail Ambient's log and the config):**
1. Step 1 (press row 2's handle, 60 points down): the log reads `LIFT    <name> lifted`, and the capture shows the row following the pointer — that SwiftUI redraws while AppKit's tracking loop runs is itself unproven until seen.
2. Step 2 (a raw Esc, key code 53, the button held): expect `LIFT    key 53 down during the press` and then `LIFT    <name> put back (esc)`, the row back, the panel open.
3. Steps 3–4 (30 points more, release): no `ORDER` line after the put-back; the config still `{}`; no second `lifted` line.
4. Step 5 (a fresh press, 60 points, release): `LIFT    <name> lifted`, then `ORDER   hers (panel)`. Reset order afterwards.
5. Reading the log if it fails: no `lifted` line at step 1 — the AppKit handle never got the press (the hosting view kept the click: hit-testing, not the key); a `lifted` line but no `key 53` line — **the window server did not deliver the key-down to the app while the button was held**, which is the finding rule 2 names: the next road touches rail 4 and goes to her; a `key 53` line but no `put back` — the key came and the panel's routing did not act on it (a bug in this build, mine); a `put back` followed by `ORDER` — something outside `HandlePress` lifted the row again.
6. Worth a glance in the same window, none of it in the six steps: under a chip the handle takes no click (the row is selected instead); a plain click on the handle selects its row; the open-hand cursor over the handle; held near the list's bottom edge the list scrolls under a lift; let go outside the panel, the row goes back; the panel's three visible lines in the real panel (the stills were drawn without the panel's window).

**Flags for the architect:**
1. **Keys during a press now reach the panel's own keys whatever the lift state.** While a row is lifted nothing changes (every key but Esc waits, `panelKey`). But a key during a press that has not lifted, or after Esc put the row back, now goes where any key goes: a second Esc in the same held press closes the panel, ⌘, turns it to Settings — and the press then ends without its release (`handlePressLost`, nothing lands). The SwiftUI gesture lost these keys. Same rules as outside a press; built so on purpose; listed.
2. **Events the press does not read wait for the release** — key-ups, modifier changes, the right button, the app's activation events: a ⌘Tab with the button held is acted on when it comes up (the classic tracking loop's behaviour; the FocusRule then hears it as before).
3. **A plain click on the handle selects its row** explicitly (`HandleTracking.Act.clicked` → `select`): the AppKit view takes the click that SwiftUI's row tap used to see, and the README says a click on a row selects it.
4. **The old hint ran the summary through `SceneTitle.from(name:)`** (hyphens to spaces, a capital first letter); the caption shows each summary verbatim (Rome's "first-floor" keeps its hyphen).
5. **The accessibility half rests on Apple's documented behaviour, unverified here:** SwiftUI's `.help` configured the view's accessibility hint as well as its tooltip, and `.accessibilityHint` sets the same; an Accessibility Inspector read of one control at the look would settle it.
6. **A headless still of the panel is possible** — `NSHostingView.cacheDisplay` with no window draws the panel's SwiftUI face, AppKit controls included (the instrument above, never committed). If a dev aid is wanted for later looks, that is the road; not built here.

## UNIT C — THE ARCHITECT'S VERIFICATION (2026-12-03, headless)

- The tree clean and pushed at `05fb8dc`; `git diff --diff-filter=M 52c6588 -- Tests/` lists nothing (no existing test edited); `grep -rn '\.help(' Sources/Ambient/` counts 0.
- `swift test -c release`, two full runs by the orchestrator: the first **880 tests, 5 issues, all in `ClipHelperRunTests.thePanelsRoadSavesAClip`** (load 29); the second **880 of 880 passed** (load 110). That suite alone: three runs of three green at a load of 100 to 108. The clip code is untouched by this branch (`git diff b95ffe2 -- Sources/AmbientKit/Clip Sources/AmbientRender Sources/Ambient/ClipStore.swift` is empty). Read as a pre-existing timing-sensitive test — a real helper process given a 60 s patience — losing once under a heavy load from other sessions; it is recorded here and minted as a Low ticket at the closeout if it recurs on this branch (ledger row 16).
- The stills read by eye (`notes/vx-1152-unit-c-screens/`, drawn without a window): Scenes under All, before and after — every row gains its group and the scene's own summary under the title in the row's quiet type, cut to two lines; the footer gains "Double-click a picture to play its scene and close this panel."; Scenes under the Seasons chip — no handle and no menu, "Choose All to change the order." beside the chips. The list shows a little less than a row fewer at the panel's size, from the footer's added line.
- Dispositions: the six-step walk is owed and is the second live look's first item; the caption's length (only 3 of 25 whole in two lines) and the three visible wordings are hers (V1 of the closing record), held; the keys a held, not-yet-lifted press now reaches (a second Esc closes the panel; ⌘, turns it to Settings) — ACCEPTED, the same rules as outside a press; events the tracking loop does not read waiting for the release (a ⌘Tab with the button held acts at the release) — ACCEPTED, the standard AppKit tracking shape; a click on the handle selecting its row — ACCEPTED; summaries shown verbatim — ACCEPTED; VoiceOver's reading of the moved hints — an Accessibility read at the live look if the window allows it, otherwise listed.


## UNIT D — LIVE STATUS (the implementer's record; kept current in every commit)

**Not done by this session, and not to be:** no window, no stage claim, no `bin/ambient on` or `install`; nothing in `.build/Ambient.app`; the valley not touched. Every unverified claim below is PENDING.

**The instruments (scratch, never committed):** the base commit `20ca622` exported with `git archive` into a scratch folder and built there in release (`swift build -c release --product AmbientRender`, 359 s under a load of 17 → 70), so the before and the after run side by side, interleaved, in the same hour. The byte-identity proof compares frame hashes made by that base build's `AmbientRender --frames` against the worktree build's, run for run.

| Piece | Status |
|---|---|
| D0 — the instruments (the base build beside the worktree's; the comparison script) | DONE — the matrix below; the base's 108 runs complete (18 before the quiet window, 90 after it) |
| D1 — the "before" numbers: the soak's bench commands for the four scenes at 1×, 16× and 32× (and the sand garden two hours in), one at a time, load at start and end | DONE — a first pass under a load of 17 to 70 (below), then taken again interleaved with the after (D5) |
| D2 — the profile: where the time goes, written here before any optimisation | DONE (below) |
| D3 — the optimisations, one commit per finding, each under rule 1's proof | DONE — D3a the flock's grid and walk and the 1-bit sky at draw (`02376c4`, `843666a`), D3b the shore (`358a76c`, fixed `348c316`, the wet rows `c8a14bc`), D3c the leaf (`85c49a8`, pin `d4eaf7b`, `afe3d03`), D3d the sand's owed shading (`56b3c31`, reworked `77a8ad3`), D3e the birds' noise lattices (`02b20d8`, kept), D3f the walk in grid order (`6202319`); each proved by the matrix and its suites (the entries below) |
| D3e — the flock's own noises: each bird's four noise lattices keep their two hashed values between calls (`Murmuration.birdNoise`, the same value `Noise.smooth` gives; hashed again only when the noise moves into the next lattice cell) | DONE, KEPT — proved with D3a–D3d (the matrix at 18:47); its own effect not isolated: in the after-profile the birds' noises are 3–5 % of `steer`, where `Noise.smooth` was 7.5 % of the frame |
| D4 — the sand garden's creep: an hour of looking | DONE (below) — the creep is the allocator's free-but-unreturned memory, not anything the garden keeps; not fixed |
| D5 — the "after" numbers, interleaved with the base build's | DONE, under load — the closing record's table; one round at a load of 4.5–7, the rest paired under 12–90 |
| D6 — `Web/dist` rebuilt the shipping way (starlings and the sand garden are among the web's fifteen) and both node suites | DONE (`484367c`) — below |
| D7 — the closing record | DONE (below) |

**The byte-identity matrix (D0).** Per run, `AmbientRender --config ambient.json --scene S --stay --seed N --size WxH --speed X --skip K --seconds T --every 1 --scale 1 --pointer wander --clock 12:00 --frames DIR/`, then one SHA-256 per frame, in frame order; the base build's list against the worktree build's, run for run (`cmp`). 108 runs, every frame kept: the four scenes × seeds 1, 2, 7 × 576 × 373 (the Pro) and 490 × 319 (the Air) × 1×, 16×, 32×, from the start, 20 s (240 frames); and "two hours in" read as two hours of the scene's own time — `--skip 7200` at 1×, `450` at 16×, `225` at 32× — 10 s (120 frames), seed 1 at both sizes and seed 2 at 576 × 373. `--clock 12:00` is today's date, so each base/after pair is run on the same day. A trial pair (shore, seed 1, 576 × 373, 32×, 36 frames, the two builds of the same code) gave 36 of 36 equal, every frame distinct.

**D1 — the first "before" pass** (base build `20ca622`, the soak's commands: seed 1, 576 × 373, `--clock 12:00`, `--pointer wander`, 60 s; 1× with `--skip 600`; ms a frame · ms an update; the 1-minute load at start → end). Taken under other sessions' load; these figures are noise-limited and are re-taken interleaved with the after (D5):

| scene | 1× (10 min in) | 16× | 32× |
|---|---|---|---|
| starlings | 1.280 · 0.399 (59 → 66) | 8.993 · 0.346 (66 → 68) | 14.117 · 0.261 (68 → 70) |
| murmuration | 0.561 · 0.258 (70 → 60) | 4.793 · 0.254 (60 → 56) | 9.724 · 0.251 (56 → 52) |
| sand garden | 0.757 · 0.189 (52 → 49) | 4.503 · 0.158 (49 → 46) | 8.630 · 0.155 (46 → 42) |
| shore | 0.530 · 0.080 (42 → 36) | 1.970 · 0.076 (36 → 36) | 3.552 · 0.080 (36 → 36) |

The sand garden two hours in (`--skip 7200`): 1.144 ms a frame · 0.512 ms an update (load 36 → 17).

**D2 — the profile (the finding, before any change).** `sample` of the base build's `AmbientRender --bench` at 32× (12 s each; the sand garden also at 1× during its two-hour skip), main-thread samples by top of stack, under a load of about 20 to 35 — the shares are what counts:

- **The flock** (murmuration; starlings the same simulation): `Murmuration.steer` 55 % (the per-bird body, inlined: each bird's place in the body, the frights, the elbow-room walk over the grid); `Flock.buildGrid` 13 % — every steer zeroes and prefix-sums all ~15,600 grid cells (the canvas and its margin at the separation radius) for ~1,100 birds, with a store-to-load chain through the array; `pow` 11 % (two a bird a steer); `Noise.smooth` 7.5 % (four a bird, not inlined); `sin` 4.7 %; Swift's dynamic exclusivity checks 3 % (class properties read inside the per-bird loop); `integrate` 1.5 %; the 1-bit sky's repaint in every `update` 0.8 % (a pure function of the time, read only when drawing); drawing about 3 %. Starlings: `steer` 50 %, `buildGrid` 13.5 %, `pow` 9 %, `sin` 5 %, `Noise.smooth` 4.6 %, and its own sky's backdrop repaint 10 % (from 16× on every row of the sky is repainted every frame — drawing, not the simulation).
- **The sand garden**: `Sand.shadeRow` 90 % at 32×. Each row is re-shaded about once a simulated second, and the shading also ages the grooves (`soften`). At 16× each row is shaded ~1.3 times per drawn frame, at 32× ~2.7 times: the earlier shadings of a row are overwritten before any frame shows them (about a quarter of the shading work at 16×, three fifths at 32×), while their softening of the grooves is real state. At 1× two hours in, the fallen leaf is about half of the frame (`leafShape`: per pixel of its box, five lobes × `cos`/`sin` of constant angles and a `pow`, plus Swift's array checks on every write to its scratch tile), `shadeRow` about a third, the Director's dither a tenth.
- **The shore**: stepping the waves 31 % (`writeFoam`, the depth, `sqrtf`); `measureEdges` 25 %, nearly all of it retain/release — its per-column loop walks the live waves' array, retaining and releasing each wave once per column; `decay` 25 % — the foam's fade (a byte table lookup over every foam row, 12 %), the sand's drying (8 %) and the glassy moment (4 %), three byte loops the compiler left scalar and branchy (read in the disassembly); `spreadBreak` 4 %; `absorb` 2 %.

What can move without moving a pixel, by construction — the same operations on the same values in the same order, or work whose result is never read: the flock's grid built over the occupied cells only (integer counts, identical arrays wherever they are read); class properties read once outside the per-bird loop; the 1-bit sky's repaint moved from `update` to `draw` (its state is a pure function of the time); the shore's edge pass with its two loops swapped (each column still meets the waves in the same order); its three byte loops as branchless 16-byte vector code computing the same bytes (the fade table replaced by the arithmetic it was built from); the leaf's constant trigonometry computed once, its `pow` skipped only where a bound proves the lobe cannot win, its scratch tile written through raw buffers; and the sand garden's overwritten shadings never computed (the softening still applied at once; a row's shading computed when it can next be seen). `pow`, `sin` and the noise cannot be made cheaper without changing their results: they stay.

**HOLD — the quiet window (from 17:20, the architect's word).** Another session's merge gate needs the machine quiet for about 70 minutes: no bench, no `swift build -c release`, no `swift test`, no Web build, no soak, until "QUIET OFF". In flight when it came, and stopped: the base build's frame-hash matrix (18 of 108 runs done and kept: starlings, seeds 1, 2, 7, from the start, all six of seed 1's and 2's and 7's speed-and-size runs; the three two-hours-in runs in flight killed and their partial output deleted) and the worktree's release build of D3a. **What runs next, in this order, at "QUIET OFF"** (D3a–D3e all written by then, unbuilt): (1) the worktree's `swift build -c release --product AmbientRender`; (2) the base matrix's remaining 90 runs and the worktree's 108, then `cmp` run for run; (3) `swift test -c release --filter` over the four scenes' suites and the two new ones (`ShoreBytePassTests`, `LeafMarginTests`), and `LeafMarginTests` in debug too; (4) `sample` of the worktree build at 32× (does D3e pay?); (5) the A/B numbers, base and worktree interleaved, three rounds; (6) D4, the creep watch; (7) the native harness dump (`webHarnessDump`, all six specs) before and after; (8) `Web/build.sh --opt --thumbs`, both node suites, the module's harness over all six specs against the kept copy of the shipping module (`9f97dbf1…`), `Web/README.md`'s module sentences made true; (9) the full `swift test -c release`; (10) the closing record.

**After QUIET OFF (18:10) — the proof and the pins on D3a–D3e (`afe3d03`).** The worktree's release build: clean, no warning. **Rule 1's matrix: 108 runs of 108 identical, 21,600 frames** — every frame of every run, the worktree build's SHA-256 equal to the base build's (`20ca622`), the four scenes × seeds 1, 2, 7 × 576 × 373 and 490 × 319 × 1×, 16×, 32× from the start, and two hours of each scene's own time in (seed 1 at both sizes, seed 2 at 576 × 373), the wandering pointer clicking throughout, `--clock 12:00` today (18:16–18:47, both builds the same evening). `swift test -c release --filter 'MurmurationTests|StarlingsTests|SandGardenTests|ShoreTests|ShoreBytePassTests|LeafMarginTests'`: `✔ Test run with 65 tests in 6 suites passed after 32.799 seconds.` — the murmuration's motion pin prints `257d0b5da90ae178` (its fixed hash), the burn-in bars read as the soak's (starlings 53 %, sand garden 42 %, murmuration 43 %, shore 37 / 37 / 25 %). The two new pins in debug too (`swift test --filter 'LeafMarginTests|ShoreBytePassTests'`): 4 tests in 2 suites passed — so the leaf's table equals the old in-loop `cos`/`sin` whether or not the compiler fuses them (the check owed in D3c, settled). The first build of the leaf pin failed (no `import Foundation`; fixed in `afe3d03`).

**D3b, fixed and extended (`348c316`, then the wet rows).** The first after-profile of the shore (32×) showed the byte passes *slower* than the old loops — `drySand` and `dimGlass` were the two hottest symbols: the disassembly showed a vector compared against a lone number (`v .> 238`), and a select of two computed vectors, each compiled lane by lane through the stack. Rewritten with every comparison vector to vector and every select between constant vectors, each pass is now a few NEON instructions per sixteen bytes (`cmhi`/`bsl`/`uqsub`, read in the disassembly). The same profile showed the edge pass's other half — painting each column's swash wet, 255 a byte down the column — as a third of the shore's update (strided stores); it now records each column's covered rows and paints them row by row, sixteen columns at a time (`ShoreSea.wetCovered`; the same bytes set to 255, nothing read in between). The shore's 27 hash runs again identical to the base's (5,400 frames, 19:31–19:34), `ShoreTests` and `ShoreBytePassTests` 27 tests in 2 suites passed.

**D5, the first quiet numbers (19:27–19:31, load 4.5 → 12; base `20ca622` against the worktree, interleaved, the soak's commands).** Round 1 at a load of 4.5–6.6, round 2 at 6–13 (round 2's sand garden 16× and 32× base runs read high, 7.8 and 16.9: the load was climbing; not used). The table in the closing record takes each figure's lower of the two rounds.

**D3f, the flock's walk in grid order.** The after-profile put the elbow-room walk's gathering pass at the head of `steer`: each candidate read through `order[q]` into the position fields, and four doubles stored a candidate. Now the sort also lays the birds aloft's positions out in `order`'s order (`Flock.gridX/Y/Z`, copies), the walk reads them one after another and keeps only each near bird's place (`Flock.near`, an `Int32`), and the summing pass recomputes the offset from the same copies — the same values, the same order. At a load of 19–41 the flock at 32× read 7.10 / 7.87 ms (murmuration / starlings, the lower of three) against 7.27 / 8.12 for the gathering pass it replaces: inside the noise, so it stays as the leaner of the two (one store a candidate, not four). The flock's 54 hash runs again identical to the base's (10,800 frames, 19:44–19:48); `MurmurationTests` and `StarlingsTests` 21 tests in 2 suites passed, the motion pin `257d0b5da90ae178`.

**D4 — the sand garden's creep (19:49–19:55, load about 20).** Four runs side by side: the base build and the worktree's, with the wandering pointer and without, each `--speed 32` for 3,600 s of show time (32 simulated hours, flat out, about 390 s of wall time), the process's malloc zones read every 10–12 s with `vmmap -summary` (34 readings a run). What the readings say, the same in all four: **the live bytes do not grow** — the base's 8.45–8.52 MB from the first reading to the last, with the pointer or without (the worktree's 9.51–9.65 MB: the owed-shading buffers, a fixed 1.1 MB at 576 × 373, below); **what grows is malloc's fragmented free space** (`FRAG SIZE`: the base without the pointer 2,591 → 3,023 KB in the first 4–5 simulated hours, about 0.1 MB an hour), and **it is given back when the system wants it**: at about 100 s of wall time (memory pressure from other sessions) every run's footprint fell by 4 MB at once (16.5 → 12.2 MB, the base without the pointer) and its fragmentation to about 2.0 MB, then crept again at the same pace (to 2.48 MB by the end). So the soak's 0.16 MB an hour is allocator behaviour — freed blocks held in place, returned under pressure — and nothing the scene accumulates (its lists are capped: waiting, mends, pebbles, specks, leaves). The churn that leaves the holes was not pinned to one allocation in the hour: the candidates are the pebbles' and the moved stones' sprites (five arrays each, 3–30 KB, made and freed as the hand sets pebbles down and the stones are rearranged) and the small arrays the rake's ring stamps make every step (`neighbours`, the reaches). Not fixed: any change would only reshape allocations, its benefit could not be shown inside the hour, and the footprint is already reclaimed by the system. **Flag:** D3d adds a fixed 1.1 MB to the sand garden at 576 × 373 (the depths and shadow marks of owed rows, `width × height × 5` bytes).

**D6 — the module (20:13–20:36).** `Web/build.sh --opt --thumbs` (366 s to compile under a load of 45–86, then `wasm-opt`): `ambient.wasm` `47cba092…`, 6 439 487 B (gzip 2 397 667, brotli 1 718 235; `9f97dbf1…` was 6 433 460); the 15 thumbnails, `scenes.json`, the loader and its `.d.ts` byte-identical (`diff -rq` against a copy of the shipping `Web/dist`: only `ambient.wasm` differs). The module's harness, all six specs, on the old module and the new: **every dump byte-identical** (`diff -rq`, 228 cases, 915 files: `spec-quick` 15, `spec-planets` 9, `spec-planets-secret` 9, `spec-tall-frame` 24, `spec-city-keepclear` 36, `spec-full` 135). The Mac's native `spec-full` dump (`webHarnessDump`) against the new module: 117 of 135 identical at every step, `Web/README.md`'s table case for case (starlings drifting from steps 152–322 at 1.9–3.34 %, koi-color 29.41 % at its worst case — libm's last bit, as before). `node --test Web/test/`: 31 of 31; `node --test Web/playground/test/`: 86 of 86; `Web/playground/build.sh --check`: clean (the page reads `Web/dist`, nothing to rebuild). `Web/README.md`'s module sentences and its sizes row made true in place.

## UNIT D — CLOSING RECORD (2026-12-03)

**Not done, first:** no figure was taken on a quiet machine throughout — the load stayed between 5 and 90 all evening; one interleaved round ran at a load of 4.5–7 (19:27), the rest are base-and-after pairs under a load of 12–90, so the table gives the quiet round and the median of the pairs, and every figure names its load. The sand garden's two-hours-in figure at 1× is not clean (two pairs under a load of 15–27, one each way). The sand garden's creep was found and not fixed. No screen, no stage, no `bin/ambient on` or `install`, nothing in `.build/Ambient.app`; the valley untouched.

**What changed, one pointer each** (`Sources/AmbientKit/Scenes/`):
- **The flock** (murmuration, and starlings through it): `Murmuration/Flock.swift` `buildGrid` sorts the birds aloft over the stretch of grid a bird can read only (the occupied cells and one row round them) with a running total held in a register, and lays their positions out in the sort's order (`gridX/Y/Z`); `Murmuration/Flight.swift` `steer` walks the near cells reading those copies, keeps each near bird's place branch-free (`near`), then sums the pushes in the walk's order; `Murmuration/Murmuration.swift` `birdNoise` keeps each bird's four noise lattices' hashed values between calls; the 1-bit sky (`DuskSky.update`, a pure function of the time) is worked out in `draw` (`Plumage.swift`, `skyAt`) instead of every step, so `Starlings.stepFlock` is now the murmuration's own `update`.
- **The sand garden**: `SandGarden/Sand.swift` `refresh` — the once-a-second row refresh ages the grooves at once and owes the row its shading (the depths it read, where the stones' shadows fell, the light, the time, in buffers made with the sand); `settle`/`settleAll` work an owed row out when a frame is drawn or anything else shades in the row; a row refreshed again first is never shaded for the earlier refresh. `SandGarden/Litter.swift` `leafMargin`: the lobes' directions from a table worked out once (`lobeTurn`), the taper's `pow` skipped where the untapered width already cannot beat the best margin; the leaf's scratch tile in raw buffers; the shading read once a leaf.
- **The shore**: `Shore/ShoreSea.swift` `measureEdges` walks each wave once a step (waves outer, columns inner: no retain per column) and paints the swash wet row by row, sixteen columns at a time (`wetCovered`); `decay`'s three byte passes (`fadeFoam`, `drySand`, `dimGlass`) sixteen bytes at a time, every comparison vector to vector.
- **Pins (new, no existing test edited):** `Tests/AmbientKitTests/ShoreBytePassTests.swift` (the three byte passes against the old table and loops, every byte value in every lane); `Tests/AmbientKitTests/LeafMarginTests.swift` (the old `leafMargin` word for word as the oracle, bit for bit over the leaf's whole box at seven radii, green in debug and in release).
- **The module**: `Web/dist/ambient.wasm` rebuilt (`47cba092…`); `Web/README.md`'s module sentences and sizes row.

**Rule 1 — the byte-identity proof.** The base commit `20ca622` built beside the worktree in a scratch folder; per run `AmbientRender --frames` with every frame kept (`--every 1`), one SHA-256 a frame, the two builds' lists compared with `cmp`. **108 runs of 108 identical, 21,600 frames**: starlings, murmuration, the sand garden and the shore × seeds 1, 2, 7 × 576 × 373 and 490 × 319 × 1×, 16× and 32× from the start (240 frames each), and two hours of each scene's own time in (`--skip 7200` at 1×, `450` at 16×, `225` at 32×; seed 1 at both sizes and seed 2 at 576 × 373; 120 frames each); the wandering pointer clicking throughout, `--clock 12:00`. Taken on D3a–D3e at 18:16–18:47, again for the shore after each of its fixes (27 of 27 twice) and for the flock after D3f (54 of 54); and **the final tree's own full run, 20:46–21:01: 108 runs of 108 identical, 21,600 frames** (the worktree's release build of `6202319`, the last source change; base lists from the same evening). The web: the module's dump of all six harness specs byte-identical to the shipping module's (228 cases, 915 files), the thumbnails byte-identical; the Mac's `spec-full` against the new module the same table as before, case for case (117 of 135).

**The numbers** (`AmbientRender --bench`, the soak's commands: seed 1, 576 × 373, `--clock 12:00`, the wandering pointer, 60 s; 1× with `--skip 600`; ms a frame; the base build `20ca622` and the worktree's, interleaved). "Quiet round" is 19:27–19:31 at a load of 4.5–7 (the flock's after figures there are D3a–D3e, before D3f); "pairs" is the median, over every base run followed straight by an after run on the final code, of after ÷ base (5–8 pairs a row, under a load of 12–90):

| scene · speed | the soak (2026-11-22) | base, quiet round | after, quiet round | pairs: after ÷ base (median, range) |
|---|---|---|---|---|
| starlings 1× | 0.58 | 0.588 | 0.534 | 0.93 (0.76–1.03) |
| starlings 16× | 5.37 | 5.318 | 4.569 | 0.93 (0.87–1.88) |
| starlings 32× | 9.74 | 9.755 | 8.123 | 0.79 (0.54–1.10) |
| murmuration 1× | 0.50 | 0.497 | 0.474 | (too noisy: 0.42–5.59) |
| murmuration 16× | 4.54 | 4.486 | 3.440 | 0.75 (0.42–0.79) |
| murmuration 32× | 9.26 | 9.419 | 7.811 | 0.77 (0.49–1.31) |
| sand garden 1× | 0.69 | 0.722 | 0.509 | 0.72 (0.53–1.35) |
| sand garden 16× | 4.03 | 4.262 | 3.633 | 0.89 (0.72–2.18) |
| sand garden 32× | 8.44 | 8.878 | 5.579 | 0.61 (0.50–0.71) |
| shore 1× | 0.52 | 0.544 | 0.487 | 0.88 (0.79–0.92) |
| shore 16× | 1.98 | 1.979 (round 2, load 12) | 1.214 (load 12) | 0.61 (0.55–0.77) |
| shore 32× | 3.52 | 3.514 (round 2, load 12) | 2.003 (load 12) | 0.54 (0.39–0.65) |

An update call alone (the bench's second figure, the quiet round): starlings 0.230 → 0.192 ms, murmuration 0.245 → 0.192, the shore 0.0835 → 0.0417 (round 2); the sand garden 0.161 → 0.064 — but its shading now waits for the frame, so for the sand garden only the frame figure compares. The sand garden two hours in at 1×: base 1.114 (load 15 → 23) and 1.477 (22 → 21), after 1.017 (23 → 22) and 2.457 (21 → 27) — not clean. The profile at 1× during the two-hour skip shows the leaf's share of the frame (`leafShape` with its `pow`, trigonometry and array checks) down from about 6,200 samples to about 2,500 (D2's and the after's 15-s samples).

**The flock, plainly:** about a fifth off at speed (the update call 17–22 % cheaper, the frame at 32× 0.77–0.79 of the base's). What is left of `steer` is the elbow-room walk over every bird in the 3 × 3 cells round each bird, and `pow`/`sin` (about 15 % of the frame); neither moves without moving a pixel — the walk's order is the order the pushes are summed in, and the grid's cells fix it.

**The sand garden's creep (D4):** the allocator's free-but-unreturned memory, not anything the garden keeps — live bytes flat over 32 simulated hours, the fragmentation growing about 0.1 MB an hour and given back at once under memory pressure. Candidates for the churn: the pebbles' and moved stones' sprites, the ring stamps' small arrays. Not fixed.

**Suites:** `swift test -c release` on the final tree (19:56, load about 21): `✔ Test run with 884 tests in 88 suites passed after 48.598 seconds.` (880 in 86 before; the 4 new tests in the 2 new suites). `git diff --diff-filter=M 20ca622 -- Tests/` lists nothing. The motion pin prints `257d0b5da90ae178`; koi untouched. `node --test Web/test/` 31 of 31; `node --test Web/playground/test/` 86 of 86.

**Flags for the architect:**
1. **Memory:** the sand garden carries a fixed 1.1 MB more at 576 × 373 (the owed rows' depths and shadow marks, `width × height × 5` bytes).
2. **The bench's update figure for the sand garden** no longer contains its shading (moved to the frame); read its ms a frame.
3. **A Swift trap worth knowing:** a `SIMD16<UInt8>` compared against a lone number (`v .> 238`), or a select between two computed vectors, compiled lane by lane through the stack — slower than the scalar loop it replaced (caught by the after-profile, `348c316`). Vector-to-vector comparisons and selects between constant vectors compile to single NEON instructions.
4. **Not touched, and heavy at 1×:** the Director's 1-bit dither (`Canvas.dither`) is about a tenth of the sand garden's 1× frame — shared by every 1-bit scene, outside this unit.
5. **`Web/README.md`'s timing tables** (Node, per step at 1×, and per new show) were not taken again; starlings and the sand garden are cheaper on the page than they say (by these figures, a little at 1×).
6. **`Starlings.stepFlock`** is now `sim.update(dt:)` — the same calls, since the murmuration's update no longer repaints its sky.

## THE SECOND LIVE LOOK (2026-12-03 17:07:38–17:08:50, the Pro, the coordinator's GO, claim `vx-1152`)

Two shows. The first: the worktree's own bundle (`.build/Ambient.app`, build 56, ad-hoc), opened by the icon door with `--allow-claimant vx-1152 --user-config <scratch>/config.json` (`{}` at the start) and `--scene valley --stay`, so her config and her `last.json` were never read or written by it. The second: the worktree's road `bin/ambient on --stage-dir <scratch>/lock`, which runs her installed app (build 627) with her own config, as the first live look did. Pointer and keys by `cliclick` (`dd`/`dm`/`du`, `c`) and a raw Esc (a CGEvent, key code 53, posted at the HID tap by a scratch tool). The stills are local, in the session's scratchpad.

**VX-1042 — Esc while a row is lifted: HOLDS on the real screen** (the handoff's six steps, on row 2, "Seasons in the high country"):

| Step | What was done | What the log and the screen said |
|---|---|---|
| 1 | Press row 2's handle, move 60 points down in 10-point steps | `LIFT    high-country lifted`; the still shows the row lifted and outlined, below Bonsai, which had slid up to open the gap |
| 2 | Raw Esc, the button still held | `LIFT    key 53 down during the press`, then `LIFT    high-country put back (esc)` one millisecond later; the still shows the row back in its own place, the panel open |
| 3–4 | Move 30 points further, release | No further `LIFT` line, no `ORDER` line; the scratch config still `{}` |
| 5 | A fresh press on the same handle, 60 points down, release | `LIFT    high-country lifted`, then `ORDER   hers (panel)`; the scratch config holds the new order (valley, bonsai, high-country, …) |

So the key-down IS delivered during a press handled by AppKit's own tracking loop, and the same pure rules act on it. VX-1042 is fixed.

**The panel's three new visible lines, in the real window:** the group and the summary under each title, cut at two lines; the footer's "Double-click a picture to play its scene and close this panel."; the Settings tab's caption still reads "A new pixel size starts the scene afresh." (hers, held). The chip note was not looked at live (it is in the headless stills).

**VX-1155 on the Mac — a new pixel size keeps the season and the hour: HOLDS.** The valley at 3 points a pixel stood in summer on a rainy night: full green tree, rain, a dark sky. One click on the stepper's up arrow (to 4 points): the log said `PICTURE 4 points a pixel, 432x280, scene=valley afresh`; the picture was chunkier, a different valley (the tree in another place, other clouds — the fresh seed), and still a full green summer tree on a rainy night.

**VX-1145 — `--stage-dir` end to end: HOLDS.** `bin/ambient on --stage-dir <scratch>/lock --allow-claimant vx-1152 --min-idle 0` with no lock there: `AMBIENT ON`, exit 0, the log's line `stage=free`, and the running show's own arguments carry the same absolute `--stage-dir`. A non-HOLD claim written into the scratch lock with the AGENTS.md convention (`printf 'WHO=%q\nREASON=%q\n'`): the show was gone 0.53 s later, its log line `OFF     stage claim who=probe reason=vx-1152 stage-dir arm`. With that claim still standing, `on --stage-dir` refused: `AMBIENT REFUSED — stage held by 'probe': vx-1152 stage-dir arm`, exit 1. The real lock (`~/.variorum/stage.d`, which held the orchestrator's own claim) played no part in either.

**Afterwards:** `ambient status` OFF, no Ambient process, no state file, the terminal in front, the stage released. The second show used her config: it opened on her remembered scene (tea-garden) and ended on it, so her `last.json` reads as it did.

**Not looked at:** VoiceOver's reading of the hints moved to accessibility (no Accessibility read was taken in the window); a click under a chip, edge-scrolling during a lift and letting go outside the panel (the closing record's extras); the first-open line and the disk image (Unit E, not built yet — a third look).

## UNIT D — THE ARCHITECT'S VERIFICATION (2026-12-03)

- The tree clean and pushed at `4516c8f`; `git diff --diff-filter=M 20ca622 -- Tests/` lists nothing. `swift test -c release` re-run by the orchestrator: **884 tests in 88 suites passed** (load 5.9).
- **Rule 1, re-proved independently.** The tree before the unit (`20ca622`) was built in a scratch worktree (removed afterwards) and its `AmbientRender` compared with the final tree's, frame by frame (SHA-256 of every PNG), at a combination the unit's own matrix did not use: seed 5, 735 × 478 (the Air's pixel-size-2 picture), the clock at 21:30 (night), the wandering pointer, at 1× from the start, 8× after 300 s and 32× after 60 s of skip, 72 frames each. **12 runs of 12 byte-identical, 864 frames**, for starlings, murmuration, the sand garden and the shore.
- The before/after table is the closing record's; one interleaved round ran at a load of 4.5 to 7, the rest under 12 to 90, each figure carrying its load. The improvement is real but modest for the flock (about a fifth at speed; the remaining cost is fixed by the order the pushes are summed in, which rule 1 forbids changing) and larger for the shore and the sand garden (about 40 to 45% at 32×).
- **Dispositions:** flag 1, the sand garden's extra 1.1 MB for its deferred shading buffers at 576 × 373 — ACCEPTED (a fixed size, allocated once); flag 2, the bench's per-update figure no longer includes the sand garden's shading — ACCEPTED, noted in its record; flag 3, the SIMD trap caught by the after-profile — a lesson, recorded; flag 4, the shared 1-bit dither at about a tenth of the sand garden's 1× frame — left alone, out of the unit's three scenes; flag 5, `Web/README.md`'s timing tables not re-taken — ACCEPTED, they describe the module's measurements and still read as dated; the creep's finding (malloc's free space, not live bytes; the system takes it back under pressure) — ACCEPTED as the answer to rule 5, nothing to fix.

## UNIT E — LIVE STATUS (the implementer's record; kept current in every commit)

**Not done by this session, and not to be:** nothing sent to Apple and nothing uploaded, in any mode; no window, no stage claim, no `bin/ambient on` or `install` against the real home, nothing written in `/Applications`. The first-open line's look is proposed with stills and returned to the architect before it is built. Every unverified claim below is PENDING.

| Piece | Status |
|---|---|
| E1 — the version word in one place (`VERSION`, D2: `1.0`) and the build number (1000 + the public commit count); `build` and `install` use both | DONE (`4c9e333`) — `VERSION`; `bin/ambient` (`version_word`, `BUILD_BASE`, `build_number`, `info_plist` reading both, `assemble`/`build`/`install` refusing a missing or malformed word); new `Tests/AmbientKitTests/CommandRoadVersionTests.swift` (2 tests). `swift test -c release --filter CommandRoadTests`: 41 tests passed (21:25, load 13). Red-on-old: NOT-STARTED (E3) |
| E2 — `bin/ambient release` (preflight · build and test · assemble and sign for distribution · notarize the app · the disk image · verify as a stranger's Mac would · the result) with `--dry-run` and `--skip-tests`; its pins | DONE (`3bc73f2`) — `bin/ambient`: the `release` verb and its helpers (`release`, `release_refuse`, `release_cleanup`, `release_mount`/`release_unmount`, `signed_for_distribution`, `gatekeeper_accepts`, `notarize`, `staple`), `assemble`'s third argument (`secure` → `--timestamp`; `install` unchanged, `--timestamp=none`), the header's usage; new `Tests/AmbientKitTests/CommandRoadReleaseTests.swift` (5 tests: every preflight refusal in a real run, one line, exit 3, nothing past the preflight asked, no output folder made; the published name never rebuilt over; a dry run asks nothing of Apple, says what a real run would refuse and goes on to the build, with the same version word and build number, leaving no image and no work folder; a dry run without the identity refuses; `release`'s own options only). `swift test -c release --filter CommandRoadTests`: 46 tests passed (21:35, load 4). README: "The two doors" usage, "Installing" (the download first, building from source after it), a new "The release"; the P-997-4 sentence in README and `bin/ambient` and AGENTS.md's "Which app `on` runs" made true (the installed app may now come from the download). Red-on-old: below (E3). The dry run end to end: E4 |
| E3 — red-on-old for every new pin, by behavioural revert | DONE — **revert 1 (E1) DONE**, as named at `2d1bb59` before it ran: `bin/ambient` alone replaced by `d9f6771`'s, `VERSION` and the tests as committed — `✘ Test run with 2 tests in 1 suite failed … with 4 issues`: `CommandRoadVersionTests.swift:55` (`CFBundleVersion` → `"80"`, the bare commit count, where 1080 was expected) and `:56` (the line said `build 80`), `:64` and `:65` (`<string>1.0</string>` typed into the road). Restored with `git checkout HEAD -- bin/ambient`; `git diff` 0 bytes. **Revert 2 (E2), named before it runs:** `bin/ambient` alone replaced by `4c9e333`'s (E1's road, before `release`), the tests as committed; expected red: all five `CommandRoadReleaseTests` (the old road answers `release` as an unknown command: its header, exit 2); restored with `git checkout HEAD -- bin/ambient`, `git diff` empty. **First run (21:37): the pins went red, but the process died** — `aReleaseRefusesInOneLineAtEachPreflightCheck` 25 issues (`:132`–`:134`, all eight cases: `ambient: unknown command 'release'` and the header, exit 2; `:142`), `aReleaseNeverRebuildsOverAnImageOfItsVersion` 2 (`:155`, `:156`), `aDryRunAsksNothingOfAppleAndSaysWhatARealRunWouldRefuse` 11 (`:172`–`:186`), then that test indexed its empty scratch listing after an `#expect` and the test process exited on signal 5, so the last two tests never ran. Restored, `git diff` 0 bytes. A red pin must fail, not crash: the listing is now a `#require` (the test's own fix, `c263734`). **Revert 2 again DONE** (21:38–21:42, named at `c263734` before it ran): `✘ Test run with 5 tests in 1 suite failed … with 44 issues` — the preflight refusals 25, the published name 2, the dry run 11, the dry run without the identity 2, `release`'s own options 4 (each answered `ambient: unknown command 'release'` and the header, exit 2); no crash. Restored with `git checkout HEAD -- bin/ambient`; `git diff` 0 bytes. **E3 DONE**: every new pin of E1 and E2 red on old |
| E4 — the dry run end to end, its transcript and verification lines | DONE (`277a58b`) — `bin/ambient release --dry-run` on `2c29b15`, 21:42–21:49 (7 min 34 s, the suite inside it under a load of 9–30): exit 0, no keychain prompt; the transcript and the independent checks below. One fix it showed: the scratch path printed `T//` (`$TMPDIR` ends in a slash) — now stripped (`277a58b`; `CommandRoadTests` 46 of 46 after it, 21:51) |
| E5 — D3's first-open line: THE PROPOSAL, with stills, returned before it is built | DONE (`e13621d`) — "UNIT E — THE FIRST-OPEN PROPOSAL" below; stills drawn without a window (scene frames from `AmbientRender`, the line composited by a scratch instrument never committed) in `notes/vx-1152-unit-e-screens/` (local, ignored). Nothing of D3 was built before the ruling. RULED at `3ddf308` (R-E1 … R-E4) |
| E6 — D3 built to the ruling; README's rail 5 and "Installing" | DONE (`37833f2`) — the rule and the mark: new `Sources/AmbientKit/Host/FirstOpen.swift` (`decide`, the pure rule; `read`, the disk; `atLaunch`, the act that writes the mark first; `spend`); the look: new `Sources/AmbientKit/Host/FirstOpenLine.swift` (the words, R-E4 PROVISIONAL; the bonsai's face copied byte for byte; the raster with its outline; the timeline and its keyframes; the placement on the picture's grid; the image); the host: `main.swift` decides before the journal makes any folder, `--first-open-line` (R-E3) skips the decision, `Host.swift` carries the decision and the layer, new `Sources/Ambient/HostFirstOpen.swift` (the layer above the picture, Core Animation's fades, the spend at `fullyIn` unless finished, `HINT    first open: shown`, the layer gone at 8 s). Pins: new `Tests/AmbientKitTests/FirstOpenTests.swift`, 12 tests in 2 suites — the rule both ways, the disk over ten shapes, the sequence under a scratch home, her Macs never marked, the host deciding first and spending only when fully in (read from its source), the timeline, the raster, the placement at both Macs' screens and five pixel sizes, the image, a guard that nothing but the show's window draws the line, a guard that the road never passes the aid. `swift test -c release --filter "FirstOpenTests|onNeverPassesTheFirstOpenAid"`: 12 tests in 2 suites passed (22:10). README: rail 5, "Installing" (the link to `https://stargazing.tech/ambient` and the first open), the files list, the dev aids, `hdiutil`'s notice; AGENTS.md's files table. `swift build -c release`: clean, no warning. Red-on-old: E3b |
| E3b — red-on-old for E6's pins, by behavioural revert | DONE — named at `d45561c` before either ran. **Revert 3 (R-E2's rule):** `FirstOpen.swift` alone, `decide` answering the brief's first sentence alone — no mark ever written, the line shown only on an icon launch whose disk is fresh (`Decision(writeMark: false, showLine: door == .icon && !disk.hasRun && !disk.owed)`); expected red: `theLineIsOwedOnlyToAMacAmbientHasNeverRunOn` and `aLaunchWritesTheMarkFirstAndTheIconShowsTheLineUntilItIsSpent`; restored with `git checkout HEAD -- Sources/AmbientKit/Host/FirstOpen.swift`, `git diff` empty. **Revert 4 (the host's sequence):** `main.swift` with the decision moved below `let journal = Journal(…)` (the journal makes Ambient's own folder first), and `HostFirstOpen.swift` spending the mark as the line is scheduled, before the `fullyIn` wait; expected red: `theHostDecidesBeforeItWritesAnything` and `theHostSpendsTheShowingOnlyOnceTheLineIsFullyIn`; restored with `git checkout HEAD -- Sources/Ambient/`, `git diff` empty. Geometry oracles (the timeline, the raster, the placement, the image) and the three guards (her Macs, nothing else draws the line, the road never passes the aid) are not bug-class pins: green on both sides by design. **Revert 3 DONE** (22:12–22:15): `✘ Test run with 12 tests in 2 suites failed … with 7 issues` — `theLineIsOwedOnlyToAMacAmbientHasNeverRunOn` 3 (`:51` a fresh icon launch wrote no mark, `:52` nor a fresh command-road launch, `:53` an owed icon launch showed nothing), `aLaunchWritesTheMarkFirstAndTheIconShowsTheLineUntilItIsSpent` 4 (`:90` no mark after an agent's first `on`, `:93` and `:94` so her first open and the one after an early Esc showed nothing, `:107` a first open that refused spent it); the other ten green. Restored with `git checkout`; `git diff` 0 bytes. **Revert 4 DONE** (22:16–22:18): `✘ Test run with 12 tests in 2 suites failed … with 3 issues` — `theHostDecidesBeforeItWritesAnything` 1 (`:150`, the decision after the journal), `theHostSpendsTheShowingOnlyOnceTheLineIsFullyIn` 2 (`:165` the spend before the wait, `:167` and before the aid's branch); the other ten green. Restored with `git checkout HEAD -- Sources/Ambient/`; `git diff` 0 bytes |
| E2b — the release shipped the test build (found by this session's second dry run, 22:20) | FIXED (`e9cc0a4`) — **the mechanism:** step 2 ran `swift build -c release` and then `swift test -c release`; the test run rebuilds the SAME products (`.build/out/Products/Release`) with testing enabled, and step 3 assembled from that folder — so E4's dry run image carried the test build: its `Ambient` 13,513,216 bytes and `AmbientRender` 12,152,368, with 57,245 external symbols in `Ambient`, where the release build's are 8,348,280 and 7,179,888 with 25,967 (both images mounted read-only and read by hand; the second dry run, `--skip-tests` after a standalone suite, assembled the release build and its image was 5,845,478 bytes against E4's 9,344,042). **The pin** (`aReleaseBuildsAfterItTestsSoTheTestBuildIsNeverShipped`: a stand-in `swift` that passes `test` and fails `build`; the trace must show the test, then the build) **red on the pre-fix road** (22:24, 2 issues: `:215` the build was the only `swift` called, `:216` the tests never ran); **the fix:** step 2 tests first, then builds, then assembles the build's products (`bin/ambient`, README's step 2); the pin green — `CommandRoadTests` 48 of 48 (22:27). `aDryRunAsksNothingOfAppleAndSaysWhatARealRunWouldRefuse` now runs with `--skip-tests`, so its stand-in `swift build` is still what stops it (the unit's own pin, not an existing test). E4's line "the app 25 MB" read the test build |
| E7 — the closing record, ending with the attended run's checklist | DONE (this commit) — "UNIT E — CLOSING RECORD" below; the standalone full suite 904 of 904 on `e9cc0a4` (22:32–22:35) and the final dry run, tests included, on the same tree |

### E4 — the dry run, end to end (2026-12-03 21:42–21:49, the Pro, the tree at `2c29b15`)

`bin/ambient release --dry-run`, run from this worktree with her own HOME (`release` writes none of Ambient's home files; the signing reads her keychain as `install` does), `AMBIENT_NOTARY_PROFILE` unset. Paths below are shown from `$TMPDIR`; nothing is elided but the scratch folder's random suffix. stderr, then stdout:

```
release: 1. preflight — DRY RUN: nothing is sent to Apple
release: DRY RUN — a real run would refuse here: not on main (HEAD is vx-1152-ambient-for-everyone): a release is cut from merged main
release: DRY RUN — a real run would refuse here: HEAD 2c29b15 is not origin's main b95ffe2, as the remote answers: push or pull first
release: DRY RUN — a real run would refuse here: AMBIENT_NOTARY_PROFILE is not set: set it to the name of your notarytool keychain profile (xcrun notarytool store-credentials makes one)
release: Ambient 1.0 (build 1084), commit 2c29b156b6fa; every tool's output: $TMPDIR/ambient-release-dry-run.…/run-20261204T044208Z
release: 2. build and test
release: the tests: ✔ Test run with 891 tests in 88 suites passed after 58.623 seconds.
release: 3. assemble and sign for distribution
release: signed: Developer ID Application, the hardened runtime, no secure timestamp (DRY RUN: that is a request to Apple) — the clip helper, then the app; codesign --verify --deep --strict: valid
release: the app: arm64, macOS 26.0 or later, Ambient 1.0 (build 1084)
release: 4. notarize the app — SKIPPED (DRY RUN): no submission, no wait, no staple
release: 5. the disk image
release: Ambient-1.0.dmg: read-only, compressed (UDZO), volume Ambient; signed (Developer ID Application, no secure timestamp — DRY RUN)
release: the image's notarization — SKIPPED (DRY RUN): no submission, no wait, no staple
release: 6. verify as a stranger's Mac would
release: Gatekeeper: not asked (DRY RUN — on an unnotarized image or app its verdict is a question to Apple)
release: mounted read-only, never browsed: Ambient.app and Applications → /Applications; the app verifies (--deep --strict), Ambient 1.0 (build 1084); detached
release: a quarantined copy of the image; the app copied out of it (carrying the quarantine mark) verifies
AMBIENT RELEASE DRY RUN — Ambient 1.0 (build 1084): $TMPDIR/ambient-release-dry-run.…/Ambient-1.0.dmg, 9344042 bytes, sha256 2458df8d74a4dc5229740b9dc5014b1c8e2ccc2c828c1ac06aaaa4c235ddd622; signed, not notarized: nothing was sent to Apple
Next: nothing. A dry run's image is for looking at only; it is never uploaded.
EXIT=0
```

The tree was clean, so no "uncommitted" line; the suite inside it, 891 of 891, is 884 (Unit D's close) plus this unit's 7.

**The independent checks** (by hand, after the run; identity names and hashes kept out):
- The scratch folder holds `Ambient-1.0.dmg` and one run folder of tool output (`assemble`, `build`, `test`, `icon`, `verify-app`, `hdiutil-create`, `sign-image`, `hdiutil-attach`, `verify-mounted-app`, `verify-copied-app`, `RELEASE-INFO.txt`); no `work` folder was left. LaunchServices: 0 registrations under the scratch folder that still point at anything.
- The image: `codesign --verify --verbose=2` — `valid on disk`, `satisfies its Designated Requirement`; `codesign -d` — `Format=disk image`, the chain `Developer ID Application: (hers)` → `Developer ID Certification Authority` → `Apple Root CA`, `Signed Time=` (no `Timestamp=`: no secure timestamp, as a dry run must); `hdiutil imageinfo` — `Format: UDZO`, `UDIF read-only compressed (zlib)`; `shasum -a 256` equal to the result line's.
- Mounted again by hand, read-only, unbrowsed: the volume named `Ambient`; at its root `Ambient.app` and `Applications -> /Applications`; `codesign --verify --deep --strict` valid; `flags=0x10000(runtime)` on the app and on `Contents/MacOS/AmbientRender`; the Info.plist `1.0`, `1084`, `io.lduarte.Ambient`; no entitlements (0 keys); the app 25 MB, the image 9.3 MB — the TEST build, as E2b below found: this run assembled the products `swift test` had just rebuilt; unregistered and detached.
- `hdiutil attach` and `detach` print on macOS 27: "deprecated. Please use 'diskutil image attach' / 'diskutil eject'". They work; the road keeps `hdiutil` (the brief's tool) and the warning lands in the run's `hdiutil-attach.txt`. Flagged below.

**What the dry run does not prove (the attended run's):** the secure timestamp (`--timestamp`), the two notarizations and staples, and every Gatekeeper verdict — each a request to Apple. The code for them is read, not run; the refusal paths of the notary step are not pinned (no stand-in reaches past the preflight).

## UNIT E — THE FIRST-OPEN PROPOSAL (returned for the architect's ruling; nothing of it is built)

**Headline.** One line in the picture's own pixels — the bonsai's 5×7 face, one font pixel to one picture pixel, warm white with a one-pixel dark outline — at the top centre, 20 picture pixels below the picture's top edge, on a layer of its own above the picture: it fades in 1.5 s after the show is up, holds 4 s, and is gone 8 s after the show came up. And one finding the ruling needs first: rule 2's two sentences cannot both hold as written; a small "owed" mark reconciles them (below, R).

The stills are drawn without a window: a scene's frame from `AmbientRender --frames` (576 × 373, the Pro's picture at the default 3 points a pixel; 490 × 319 for the Air), scaled ×3 nearest-neighbour to the screen's 1728 × 1119 points, the line drawn over it by a scratch instrument that reads the face's bytes from `BonsaiFont.swift`. All in `notes/vx-1152-unit-e-screens/` (local; the screens convention):

| still | what it shows |
|---|---|
| `g-proposed-valley.png`, `g-proposed-valley-crop.png` | **the proposal** over the valley — the scene a stranger's first open lands on (the play order's first; no last scene yet) |
| `h-proposed-valley-air.png` | the proposal at the Air's picture: the same 203 × 7 picture pixels, 41 % of its width |
| `e-legibility-outline-starlings.png` and the three `e-legibility-*-starlings-crop.png` | over the starlings' bright cloud: the drop shadow alone (weak on "Esc"), the outline (proposed), a dark band behind (most legible, reads as a caption bar) |
| `a-top-{valley,high-country,city,koi,starlings}.png` | the first draft (drop shadow only) over five scenes — night skies, the city at night, the 1-bit koi, the starlings at dusk |
| `f-white-outline-koi.png` | a 1-bit scene with white ink in place of the warm white |
| `b-bottom-valley.png` | the alternative place: bottom centre — it lands on the ground's detail and the reeds |
| `c-finer-2pt-valley.png` | the alternative size: 2 points a font pixel (406 × 14 points) — quieter, but its pixels are not the picture's |
| `d-fade-{0.25,0.5,1}-valley-crop.png` | the fade, at a quarter, a half and full |
| `scene-*-576x373.png` | the five frames as rendered, nothing drawn on them |

**L — the look, as proposed (the brief's rule 3, point by point):**
1. **One line, small, in the picture's own idiom.** The bonsai's 5×7 face (the classic character-LCD face; lowercase; 6-pixel advance), each font pixel one picture pixel — 3 points at the default size, which is what every first open has (a fresh Mac has no config). The middle dot is one pixel in the face's middle row. "Esc ends the show · Tab for scenes" is 203 × 7 picture pixels: 609 × 21 points, about a third of the Pro's width. The host carries its own copy of the face, as the wildflowers carry theirs, so the scenes stay independent.
2. **Ink.** Warm white (sRGB 0.957, 0.933, 0.875) at 92 %, with a one-pixel outline all round in black at 45 % — the outline, not a drop shadow (weak over a bright cloud) and not a band (a caption bar, heavier than "quiet"). One ink for every scene: a first open is always on the valley, a colour scene, so the 1-bit case (white ink, still f) arises only if the default order ever changes — not built unless ruled.
3. **Place.** Top centre, its top 20 picture pixels (60 points) below the picture's top edge — where a full-screen video says "Press Esc to exit full screen", and over sky in nearly every scene; the bottom lands on each scene's busiest ground (still b). It sits well inside the picture, so the orbit's 2.5 points of travel never carry the picture's edge under it, and it does not orbit itself (it is up for seconds).
4. **Timing.** It appears 1.5 s after the show is up (the `ON` line), fades in over 1 s, holds 4 s, fades out over 1.5 s: gone 8 s after the show came up. The fades are Core Animation's on the layer's opacity, so the frame clock does nothing for it. Burn-in is a question of minutes; this is seconds.
5. **It takes nothing and nothing waits on it.** A layer, not a view: no click, no key, no responder; every key works from the first frame (Esc during the line ends the show as always). The panel, a window above the show, may cover it; the line keeps its own clock under it.
6. **Never in a clip or a thumbnail, by construction.** It is a layer of the show's window, never drawn into the Director's frame: a clip is the clip helper's own render in its own process, a thumbnail is drawn offscreen from the scene, and neither knows the line exists. The scene's pixels are untouched.
7. **The log** says it once: `HINT    first open: shown` when it is spent (the look can tell from the log alone).

**R — rule 2, as written, cannot hold both ways (found by reading; the architect's to rule).** Its first sentence: any of Ambient's own files in either home, or any file in `~/Library/Application Support/Ambient/`, means it has run. Its second: a refusal, or a show that ends before the line appeared, spends nothing — and rule 1: the command road never spends it. But every launch writes Ambient's own files before the line could appear: the show's log opens at the top of `main` (`Journal` makes the folder; the `ON`, `REFUSED` or `CONFIG` line follows), a refusal writes its log line and its mark, an early Esc writes the log and `last.json`, and a command-road show writes all of them. So under the first sentence alone, an agent's first `on`, a refusal, or an Esc in the first second would each spend the one showing. **Proposed reconciliation:** an *owed* mark, `first-open` in `~/Library/Application Support/Ambient/` (one fixed place, whichever folder is the home). (1) A launch by either door that finds none of Ambient's files writes the owed mark before anything else is written — the first sentence decides exactly this, and nothing more. (2) An icon launch shows the line while the mark is there; the command road never shows it and never removes it. (3) The mark is removed — the showing spent — at the end of the fade-in, when the line has been fully on screen; an Esc, a refusal, a scene change or a panel before then leaves it. (4) A Mac that already holds any of Ambient's files and no mark — both of hers — never gets one, so never sees the line. The decision is a pure function of the door, whether any of the files are present, and whether the mark is; pinned both ways. "Any file" counts every non-hidden file in the own folder but the mark itself, and the four files in `~/.variorum`. Options, if not this: (b) keep the first sentence as written and accept that a refusal, an early Esc or an agent's first `on` spends it (simplest; against rule 1 and rule 2's second sentence); (c) count only `last.json` as "has run" — it fails too (an early Esc and a command-road show both write it).

**One dev aid, proposed with it:** `--first-open-line` on the window app, a self-test option like `--allow-claimant` (never on the command road): the line shows at this launch whatever the disk says, and nothing is written or spent. The third live look can then see the line on her Mac, under a scratch `--user-config`, with her real folders untouched; without it the look needs a whole scratch home for the app.

**For the architect to rule:**
1. The look: L1–L7 as proposed, or the alternatives (bottom centre; the 2-point face; a band behind; a drop shadow only).
2. R: the owed mark (proposed), or (b), or another reading of rule 2.
3. The dev aid `--first-open-line`: yes or no.
4. The words: "Esc ends the show · Tab for scenes" is built as the ruling's own example, PROVISIONAL, and listed for her.

**Built after the ruling (E6), as the brief says:** the pure rule and the timeline in `AmbientKit/Host/` with their pins (both ways, red on old by behavioural revert), the layer in the host, README's rail 5 corrected in place and a sentence in "Installing", then the closing record ending with the attended run's checklist.

## UNIT E — THE ARCHITECT'S RULING ON THE FIRST-OPEN PROPOSAL (2026-12-03)

The stills were read by eye (`g-proposed-valley.png` and its crop, `e-legibility-outline-starlings-crop.png`): one line in the scenes' own pixel face, warm white with a one-pixel dark outline, at the top centre over the sky, legible on the night valley and on the starlings' dusk, and quiet — it reads as part of the picture, not as system chrome.

- **R-E1 — the look: L1–L7 as proposed.** The bonsai's 5 × 7 face at one font pixel to one picture pixel, warm white with a one-pixel dark outline, on a layer of its own above the picture, 20 picture pixels below the top edge, centred; in 1.5 s after the show is up, held 4 s, gone 8 s after the show came up; no click, no key, nothing waits on it; never in a clip or a thumbnail; one log line, `HINT    first open: shown`. The alternatives (bottom centre, the 2-point face, a band behind, a shadow only) are not taken.
- **R-E2 — rule 2's edge: (a), the "owed" mark.** The session found that rule 2's first sentence cannot hold as written — every launch writes Ambient's own files before the line could appear, so "any file means it has run" would let an agent's first `on`, a refusal or an early Esc spend the one showing, against rule 1 and rule 2's second sentence. So: a launch by either door that finds none of Ambient's files in either home (Unit B's rule) and no Ambient folder in Application Support writes the mark `first-open` in `~/Library/Application Support/Ambient/` FIRST, before anything else is written; the icon door shows the line while the mark is there; the mark is removed only once the line has fully faded in. A command-road launch, a refusal, or an Esc before the line was fully in leaves the mark, so the next open from the icon shows it. Her Macs never get a mark and never see the line. Pinned both ways under scratch homes: the decision is a pure rule, and the write-first ordering is pinned where the host's launch sequence can be reached.
- **R-E3 — the dev aid `--first-open-line`: yes.** A self-test option on the window app, in the README's list beside `--user-config` and `--stage-dir`, never passed by the command road: it shows the line at this launch and reads and writes no mark. The third live look uses it on her Mac.
- **R-E4 — the words:** built as the ruling's own example, "Esc ends the show · Tab for scenes", PROVISIONAL and listed for her.
- **The readings of the dry run: ACCEPTED** — it skips the secure timestamp and every Gatekeeper verdict as well as the submissions (each would be a request to Apple), and it says the branch, clean-tree, remote and profile checks as "would refuse" and goes on, still requiring the signing identity.
- **The README's download link** points at the page's own address, `https://stargazing.tech/ambient` (Unit F's path), not the site's root. It is live only once the page deploys; the attended tail runs the merge, the release, the upload and the page's deploy in one sitting at her word, so the link waits minutes, not days. Recorded in the handoff.
- **`hdiutil`'s deprecation notice** on macOS 27: kept, noted in the release section of the README as a known notice that changes nothing.

**What remains of Unit E (the same session, continued):** piece 3 built to R-E1 … R-E4, with its pins and their red-on-old proofs; the README link corrected; then a standalone full `swift test -c release`, and the closing record — LIVE STATUS flipped, the attended run's checklist for her at its end (the one command with the profile variable, what it will ask of her, what it prints when it has worked), and what only the third live look can show (the line on the real screen through `--first-open-line`, the image's window).

## UNIT E — CLOSING RECORD (2026-12-03)

**Not done, first.** Nothing was sent to Apple and nothing was uploaded, so four things have never run: the secure timestamp, the two notarizations and their staples, and every Gatekeeper verdict (each is a request to Apple; her attended run is their proof). The notary step's refusal paths are read, not pinned: no stand-in reaches past the preflight. Nothing ran on a screen: the first-open line has not been seen live, nor the image's window in Finder — both are the third live look's (below). No `install`, nothing written in `/Applications`, her folders untouched (every test of the first-open rule runs under scratch homes). The README's link, `https://stargazing.tech/ambient`, is live only once Unit F's page deploys.

**What was built, one pointer per piece:**
- **E1 — the version and the build number** (`4c9e333`): `VERSION` (`1.0`, D2), the one place the Info.plist reads; `bin/ambient` `version_word`, `BUILD_BASE=1000`, `build_number` (1000 + the public commit count), `info_plist`; `build` and `install` refuse a missing or malformed word.
- **E2 — `bin/ambient release [--dry-run] [--skip-tests]`** (`3bc73f2`, the scratch path's slash `277a58b`, the order `e9cc0a4`): seven steps, each refusing in one line on stdout with its own exit code — 3 preflight (on `main`, clean, `HEAD` equal to `origin`'s `main` as `git ls-remote` answers, the Developer ID identity, `AMBIENT_NOTARY_PROFILE` set and `notarytool history` answering, no image of this version already made), 4 test then build, 5 assemble and sign (the hardened runtime, inside out, the secure timestamp: `assemble`'s third argument; `install` unchanged), 6 the app's notarization (`ditto` zip, `notarytool --wait`, Apple's log kept and its issues printed on a refusal, staple, validate), 7 the image (`hdiutil` UDZO, volume Ambient, the app and a link to `/Applications`, signed, notarized, stapled, validated), 8 the verification (Gatekeeper on the image and the mounted app, `codesign --verify --deep --strict`, the link, the version and build; a quarantined copy and the app copied out of it, assessed again). The image moves into `~/Library/Developer/Ambient/Releases/<version>/` only after every check; the work folder is removed whatever happens, its app copies unregistered from LaunchServices first. `--dry-run` asks nothing of Apple (the readings, ACCEPTED). README: the usage, "Installing" (the download first), "The release".
- **E2b — the release shipped the test build, found and fixed** (`e9cc0a4`): step 2 had built and then tested; `swift test -c release` rebuilds the same products with testing enabled, and those were assembled (13.5 MB and 57,245 exported symbols against the release build's 8.3 MB and 25,967). Now it tests, then builds, then assembles. Pinned, red on the pre-fix road.
- **E6 — D3, the first-open line** (`37833f2`), to R-E1 … R-E4: `Sources/AmbientKit/Host/FirstOpen.swift` (the rule, the disk, the owed mark written first, the spend); `Sources/AmbientKit/Host/FirstOpenLine.swift` (the words, the bonsai's face copied byte for byte, the raster and its outline, the timeline and its keyframes, the placement on the picture's grid, the image); `Sources/Ambient/main.swift` (the decision before the journal makes any folder; `--first-open-line`); `Sources/Ambient/Host.swift` and new `Sources/Ambient/HostFirstOpen.swift` (the layer above the picture, Core Animation's fades, the spend at 2.5 s unless the show has finished, `HINT    first open: shown`, the layer gone at 8 s). README: rail 5 in place, "Installing" (the page's address; the first open; the download's honest first-open question, corrected in this commit), the files list, the dev aids, `hdiutil`'s notice. AGENTS.md: the files table, and "Which app `on` runs" (E2).

**The evidence:**
- `swift test -c release`, standalone, on the final tree `e9cc0a4` (22:32–22:35, load 6.6 → 5.2): **`✔ Test run with 904 tests in 89 suites passed after 37.590 seconds.`** (884 at Unit D's close; this unit's 20: 2 version, 6 release, 12 first-open). The same suite inside the final dry run: 904 of 904.
- **No existing test was edited:** `git diff --diff-filter=M d9f6771 -- Tests/` lists nothing; three files added (`CommandRoadVersionTests`, `CommandRoadReleaseTests`, `FirstOpenTests`).
- **Red on old, every bug-class pin, by behavioural revert** (each named in a commit before it ran, each restored with `git diff` 0 bytes): revert 1 (the road before E1) — 4 issues; revert 2 (the road before `release`) — 44 issues across the five release pins (its first run crashed the test process and the pin was hardened, both recorded); E2b's order pin red on the pre-fix road, 2 issues; revert 3 (the rule without the owed mark) — 7 issues; revert 4 (the host deciding after the journal and spending at once) — 3 issues. Green on both sides by design: the geometry oracles (the timeline, the raster, the placement, the image) and the guards (her Macs never marked; nothing but the show's window draws the line; the road never passes the aid; an unknown verb's header).
- **The final dry run** (22:28–22:31, `e9cc0a4`, tests included, her HOME, the profile unset): exit 0; the three would-refuse lines (not on main; `HEAD e9cc0a4` not `origin`'s `main b95ffe2`; the profile not set); `Ambient 1.0 (build 1092)`; `the tests: ✔ Test run with 904 tests in 89 suites passed after 56.671 seconds.`; signed with the Developer ID and the hardened runtime, `codesign --verify --deep --strict: valid`; `arm64, macOS 26.0 or later`; the image UDZO, volume Ambient, signed; mounted read-only and unbrowsed, the app verifies at 1.0 (build 1092); the quarantined copy's app (carrying the mark) verifies; `AMBIENT RELEASE DRY RUN — Ambient 1.0 (build 1092): $TMPDIR/ambient-release-dry-run.…/Ambient-1.0.dmg, 5845477 bytes, sha256 b9b8771adace6afb41f8d4dad1221aea047a70b8409661bfe38112a974e420be; signed, not notarized: nothing was sent to Apple`. Read by hand afterwards: the image's `Ambient` 8,318,064 bytes and `AmbientRender` 7,156,400 (the release build, 25,967 exported symbols), `--first-open-line` and the mark's name in the binary, `--deep --strict` valid; no work folder left; 0 LaunchServices registrations left under the scratch folder. No keychain prompt in any of the three dry runs.
- **Stills** (`notes/vx-1152-unit-e-screens/`, local): the proposal's (E5), and `built-valley.png`, `built-valley-crop.png`, `built-starlings-crop.png` — drawn by the committed `FirstOpenLine.swift` itself, compiled unchanged beside a scratch `main` that places its image by its own `frame` over the scene's frame (the instrument is not committed): the line at 615 × 27 points (the raster, 205 × 9 picture pixels, outline included) at x 555, its ink 60 points below the picture's top.

**PROVISIONAL — hers:** the words, "Esc ends the show · Tab for scenes" (R-E4). The release's refusal lines are the road's own voice (a tool's usage lines), listed for her look all the same.

**Flags for the architect:**
1. **E2b** (above): found by this session's own second dry run, not by a pin; the first dry run's record (E4) is corrected in place where it read the test build's sizes.
2. **The built outline is lighter than the proposal's stills showed.** The stills stacked eight translucent copies, so overlapping cells darkened; the built raster draws each outline cell once at 45 %, as L2 says. Over the starlings' bright cloud "Esc" is the least legible stretch (`built-starlings-crop.png` beside `e-legibility-outline-starlings-crop.png`); over the night valley it reads as the proposal did. If the look wants the stills' weight, the outline's alpha is one constant (`FirstOpenLine.outlineAlpha`).
3. **"Opens without a warning"** was not quite true: macOS still asks its one question for any app from the internet (Open / Cancel) the first time, notarized or not — by reading; macOS 27's own wording is not seen here. README says so now.
4. **The quarantine mark on the copied-out app** is reported, not asserted: whether it comes from the mounted volume or from `ditto` copying it was not established.
5. **The line keeps its size and place for its eight seconds** if she changes the pixel size while it is up (it is placed by the pixel size at the moment it appears); the panel, a window above the show, may cover it (L5).
6. **The build number of the real release** is 1000 + `main`'s commit count after the merge — about 1100 by today's counts; computed at the run, never typed.
7. **"Has run"** counts Ambient's own folder existing at all (the ruling's words); only a running show makes that folder (the config, the last scene, the weather, the log), so a stranger's first launch is the one that writes the mark.

**What only the third live look can show:**
- **The line on the real screen,** through the aid: the worktree's bundle (`bin/ambient build`), opened by the icon door with `--first-open-line --user-config <scratch>/config.json --allow-claimant <claim>` under the coordinator's GO. Expect the show up, nothing for 1.5 s, the line fading in at the top centre, held, gone by 8 s; the log's `HINT    first open: shown (--first-open-line: no mark read or written)` at 2.5 s; no `first-open` file anywhere in her home afterwards. Worth a glance: an Esc during the line ends the show at once; Space during it changes the scene under it; Tab opens the panel over it; a capture of the line over the valley at the Pro's size.
- **The image's window:** the dry run's image (or the real one) opened by double-click in Finder — the volume's window with Ambient.app and the Applications link (no layout: Finder's default). **Never drag it onto `/Applications` in a look** (that replaces her installed app); drag it to a scratch folder if the copy is wanted.
- **The first open of a quarantined, notarized download:** only after her attended run — the question macOS asks, and the line on her first open from the icon (which her Macs never show without the aid: they have run Ambient).

**Her attended run — the checklist** (after the merge, at her word, on the Pro):
1. **Before:** in `~/dev/ambient`, on `main`, `git pull`; `git status` clean; nothing at `~/Library/Developer/Ambient/Releases/1.0/Ambient-1.0.dmg`. A notarytool keychain profile exists (`xcrun notarytool store-credentials NAME …` made once; Variorum's own profile serves if she chooses — its name stays out of the repo). The network is up. No stage claim is needed: nothing opens a window.
2. **The one command:** `AMBIENT_NOTARY_PROFILE=<her profile's name> bin/ambient release`
3. **What it will ask of her:** perhaps one keychain prompt, the first time, to let `codesign` use the Developer ID key (Always Allow), and nothing else. It runs the whole suite (a minute or two), builds, then waits on Apple twice — the app, then the image — usually minutes each; a first submission can take half an hour (Variorum's first did).
4. **What it prints when it has worked:** progress on stderr through `6. verify as a stranger's Mac would`, with `the image: Gatekeeper accepted, source=Notarized Developer ID`, the mounted app's and the quarantined copy's lines saying `Gatekeeper accepted it, source=Notarized Developer ID`; then on stdout, exactly two lines, exit 0:
   `AMBIENT RELEASE — Ambient 1.0 (build ‹N›): ~/Library/Developer/Ambient/Releases/1.0/Ambient-1.0.dmg, ‹bytes› bytes, sha256 ‹hex›` (the path printed in full)
   `Next: the upload, by the site's own runbook, under exactly this name; this command uploads nothing.`
5. **If it refuses:** one line, `AMBIENT RELEASE REFUSED — …`, its exit code naming the step (3 preflight, 4 test or build, 5 signing, 6 the app's notarization, 7 the image, 8 the verification) and the file with the tool's output; on an Apple refusal, Apple's log in that run's folder and its issues on stderr. A refusal leaves no image, so it is safe to run again once the cause is fixed.
6. **Then, in the same sitting:** the upload of `Ambient-1.0.dmg` under exactly that name (the site's runbook, Unit F), the page's deploy (the README's link goes live), and — her call — `bin/ambient install` or the download on her Macs (the installed app's build moves from 627 to the release's).

## UNIT E — THE ARCHITECT'S VERIFICATION (2026-12-03)

- The tree clean and pushed at `a3ce650`; `git diff --diff-filter=M d9f6771 -- Tests/` lists nothing; `VERSION` reads `1.0`. `swift test -c release` re-run by the orchestrator: **904 tests in 89 suites passed** (load 3.8).
- **E2b read in the code:** `bin/ambient release` now runs `swift test -c release` first, then `swift build -c release`, then assembles from the build's products (the comment at the step says why). The bug it closes was the session's own catch: the first dry run's image carried the test build (13.5 MB, 57,245 exported symbols) because the test run rebuilt the products after the build. A real release would have shipped it. Pinned red on the pre-fix order.
- **The built line looked at** (`built-starlings-crop.png`, drawn by the committed `FirstOpenLine.swift`): the ruled look, legible over the starlings' dusk; "Esc" over the bright cloud is its faintest stretch. The outline's weight is one constant (`FirstOpenLine.outlineAlpha`, 45% as ruled) — listed for her with the words.
- **Dispositions:** the release refusal paths at the notary step being read and not pinned (no stand-in reaches past the preflight into a submission) — ACCEPTED, her attended run is their proof; the quarantine mark's source on the copied-out app — not needed, the verification only needs it present; the README's correction that macOS still asks its one question the first time for any app from the internet — ACCEPTED.

## THE THIRD LIVE LOOK (2026-12-03 22:52:40–22:53:33, the Pro, the coordinator's GO, claim `vx-1152`)

**The first-open line, on the real screen: AS BUILT.** The worktree's own bundle (build 1094, ad-hoc) opened by the icon door with `--first-open-line --allow-claimant vx-1152` and a scratch `--user-config`, on the valley by day. Region captures of the top of the screen: at 0.5 s after the show was up, nothing; at 3.2 s, the line fully in — "Esc ends the show · Tab for scenes" in the bonsai's face, warm white with its dark outline, centred over a daylit blue sky, clearly legible; at 9.5 s, gone. The log: `HINT    first open: shown (--first-open-line: no mark read or written)`, 2.6 s after `ON`. Her `~/Library/Application Support/Ambient/` held `config.json` and `last.json` only, before and after (no `first-open` mark; `last.json`'s stamp predates the look). Ended by `bin/ambient off`.

**The disk image's window: AS BUILT.** The newest dry run's `Ambient-1.0.dmg` (5,845,477 bytes, unnotarized, a local copy) opened once by `open`: it mounted as `/Volumes/Ambient`, and Finder showed one window titled "Ambient" holding the app (the koi icon) and an `Applications` link, nothing else. The window opens wide with the two icons at its top left — the plain shape the brief chose (no Finder scripting, no background picture); a sized window with the two side by side is a taste item listed for her, not owed. Detached with `hdiutil`; nothing was dragged; `/Applications/Ambient.app` was not touched.

**Afterwards:** `ambient status` OFF, no Ambient process, no state file, no image attached, the terminal in front, the stage released.

## SITTING 2 — HER RULINGS (2026-12-04, just after midnight, through the question dialog; each the recommended option, no notes)

- **S2-1 — R in a seasonal scene: keep it; fix the README.** The option as she chose it: "R stays as it has always behaved: a new place, anywhere in its year. The README's sentence is corrected. Clips unchanged." So R-A5 closes: nothing about R or clips is built; the README's R line (and any README sentence saying a clip of a seasonal scene starts at the top of its year) is corrected to what is true. The dated records (`notes/vx-1035-plan.md`) stay as written. Owed to the ladder's first fix session (a documentation correction; no code).
- **S2-2 — the hour: keep it too.** "As built: a resize keeps both the season and the time of day in the scenes that have their own day." R-A3 is no longer PROVISIONAL.
- **S2-3 — after a resize: a new place, the same season.** "As built on both the Mac and the web. VX-1127 closes with this run's season fix." VX-1127 is marked done when Unit F2 lands the fix on the site.
- **S2-4 — VX-531: close it.** "Close as not reproducing on the present app; the app's diagnostic log line stays, so a recurrence would name the reason." Closed on the board the same hour, pointing at the first live look's record.

Still hers, in plain words rather than the dialog (they are wordings): the Settings caption; the panel's three visible lines and the row caption's length; the first-open line's words and the outline's weight; on the site, the playground row on `/ambient`, the doors, the handheld line, and her description.

## SITTING 2, CONTINUED — HER WORDS ON THE WORDINGS (2026-12-04, plain chat, verbatim)

> "1. i think that the scene afresh is fine hoenstly. it's not a big issue. a. i think the cutoff is fine ? can we make it so you can click on it to expand it? i don't know what choose all to change the order means. 3. that's fine i think. yes, i want the playground row under the download button. a link to /ambient should be beside the home page's playground row - that owuld make sense to me. where else is it right now? how would people find it? i don't know if the site's reviewer pass and the cold-review rounds are actually running - looks like they're not. make sure that my remaining work before putting it on my website is ticketed and ready for me at handoff, so i can run it in a new session."

Read against the list she was answering:
- **S2-5 — the Settings caption stays** ("A new pixel size starts the scene afresh."): "i think that the scene afresh is fine hoenstly. it's not a big issue."
- **S2-6 — the row caption: the cut-off stays, and a click expands it.** "i think the cutoff is fine ? can we make it so you can click on it to expand it?" — the question mark preserved: she leans to the cut-off as built and asks for a click that shows the whole caption. Built in a small batch (Unit C2, below), then reviewed with the rest.
- **S2-7 — "Choose All to change the order." is unclear to her:** "i don't know what choose all to change the order means." Its meaning (under a group chip the rows cannot be reordered, so the handles are gone; going back to All brings them back) and clearer wordings are put to her; the line is not final until she picks.
- **S2-8 — the first-open line as built** (words and outline): "that's fine i think."
- The footer line "Double-click a picture to play its scene and close this panel." was not mentioned; it stays as built, PROVISIONAL, and is named in the handoff.
- On the site (the site's record carries these too): the playground row stays under the download button; the door to `/ambient` goes **beside the home page's playground row**; the handheld line was not mentioned (still PROVISIONAL); her description replaces the draft when she writes it.
- **Her catch, recorded as she said it:** the site's reviewer pass and the ladder were not running when the orchestrator's message said "Meanwhile I'm going on with…". They had not been spawned — the orchestrator stopped to answer her. Started the same hour (below).
- **Her remaining work before the website is ticketed** (a Task ticket, minted the same hour) and the handoff will carry a paste-ready kickoff for a new session.

## UNIT C2 BRIEF — the caption that expands, and the README's R line (one small implementer session)

1. **The row caption expands on a click (S2-6).** Today each scene row shows "‹Group› · ‹the scene's own summary›" under its title, cut at two lines. A click on the caption shows the whole caption in place (the row grows to fit); a second click, or opening another row's caption, folds it back. Only one caption is open at a time. The click must not do anything else a click on the row does today (select it, play it, open its menu, lift it); the picture's double-click and the handle are unchanged. Nothing is saved; the panel's other faces and sizes do not move. The rule (which row is open; what a click on a caption does) is a pure value in `BrowserRules` or beside it, pinned, red on old by behavioural revert. Stills of a row folded and unfolded, drawn without a window the way Unit C's were.
2. **The README's R line (S2-1).** Every README sentence that says R begins a seasonal scene "from the start of its year", or that a clip of one starts at the top of its year, is corrected to what is true: R and a clip begin a new place from a fresh seed, anywhere in its year. The dated records under `notes/` are not edited.
3. **The chip line (S2-7)** only if her choice of words has landed in this file by the time piece 1 is done; otherwise leave it.

Evidence: `swift test -c release`, the count line, no existing test edited; the stills; the caption's own walk owed to the orchestrator if a screen window is cheap, else the headless stills stand. Record: a `UNIT C2 — LIVE STATUS` section and a closing record. Commits end "Part of VX-1043" (the caption) or "Part of VX-1152" (the README); push after each; no trailer; headless only.

## LADDER ROUND 1 (cold review, 2026-12-04)

A fresh `opus-reviewer`, Variorum's `notes/REVIEW_PROMPT.md` run verbatim (PHASE = VX-1152) over `git diff b95ffe2...76a6f2e`, read in a frozen detached worktree, with no summary of the work given. It ran during another session's quiet window, so it ran no test or build: every mechanism below is traced by reading. Its findings file, verbatim:

# VX-1152 round 1 — cold review findings

Checkout: ~/dev/ambient-wt/vx-1152-review-r1 (76a6f2e, detached); diff b95ffe2...76a6f2e.
Scope note: Ambient repo — no Variorum editor seam, custody/keychain code or `Sources/VariorumCore/Sync/`; an
`opus-reviewer` round is the right class. No tests or builds were run (the machine was held quiet for another
session's gate and no QUIET OFF arrived); every mechanism below is traced by reading, with file:line.

## Findings (severity-ranked)

### [MINOR] F1 · Sources/AmbientKit/Web/WebShow.swift:159-167 (remake; `turningTo` at :163) with :275-280 (yearPhase) and :285-295 (seekYear) · a remake while the turned year dissolves in, with a newer season asked, drops the newer ask

- What: `remake` computes `turningTo` from `yearPhase()`, which returns `seek.target` BEFORE `pendingSeek`.
  A season pressed while the turned year is still dissolving in (`seek == .landing(A)`, director dissolving)
  is parked in `pendingSeek = B` (seekYear :288-291) and `seek` stays `.landing(A)`. A resize in that window
  remakes at A, with nothing pending: the press for B is lost. Without the resize the old show would have
  gone on to B (step :193-196 starts the pending seek once the landing ends).
- Reachable from the page: `page.ts:332-342` calls `show.seekYear(target)` on every glyph click, seeking or
  not; the dissolve is 3 s by default (`WebShow.config`), and `stage.ts` refit (debounced) remakes the live
  show. Sequence: autumn glyph -> (turn lands, autumn dissolving in) -> winter glyph -> resize/rotate within the
  dissolve -> the remade show stands in autumn, not seeking; `sync` then clears winter's `is-seeking`.
- Contract not honoured: ambient-engine.d.ts `remake` says "A turn of the year under way (`seeking`) is finished by
  it: the new show stands at the phase being turned to" — the turn under way's final destination is B.
- Pin (red today): WebRemakeTests — city (fresh road, lands in one step) at seed k: `seekYear(0.6)`, `step` (now
  `.landing`, dissolving), `seekYear(0.82)` (pending), `remake(...)` -> expect `apart(r.yearPhase()!, 0.82) <= 1e-9`.
  Today it reads 0.6. (Also the page twin through the stand-in, which already reads `seekTo ?? year`.)
- Fix: in `remake`, take the latest ask — `let phase = pendingSeek ?? seek?.target ?? nil` when seeking — rather
  than `yearPhase()`'s precedence. (Flipping `yearPhase()`'s own precedence would also change what the page's
  glyph lights mid-landing: a product-visible change, so not proposed here.)

### [MINOR] F2 · Tests/AmbientKitTests/HandleTrackingTests.swift:17-55 (the stand-in), :63-110 and :173-183 vs Sources/Ambient/RowHandle.swift:85-87 · VX-1042's automated pins do not pin the app's key routing

- What: the app hands EVERY key-down of the press on unconditionally (`case .keyDown: if case let .key(code) =
  press.keyDown(next.keyCode) { model.keyDownDuringPress(code) }; NSApp.sendEvent(next)`); `HandleTracking.Act.key`
  decides only the log line. The test's `ModelStandIn.apply` instead routes `.key` to `BrowserRules.panelKey`. So:
  (a) revert R1 (`keyDown` -> `.none`) turns `escapeWithTheButtonHeldPutsTheRowBackAndTheReleaseLandsNothing` red in
  the stand-in, while in the app R1 only drops the `LIFT key 53` line — the Esc still reaches `Panel.handled` and puts
  the row back. The record's description of R1 as "the looks' failure: the key never reached the rule" is true of the
  stand-in, not of the product. (b) The source guard `theHandleReadsItsOwnPressKeysIncluded` matches lazily to the
  FIRST `NSApp.sendEvent(` after `nextEvent(matching:[…keyDown…])` — the one in the panel-gone guard (RowHandle.swift:
  64) — so deleting the `.keyDown` case's `NSApp.sendEvent(next)` (keys read but never handed on: the "key came,
  nothing happened" failure the record's step 5 names) leaves every automated pin green.
- Evidence: the regex at HandleTrackingTests.swift:180; RowHandle.swift:56-90 order of `NSApp.sendEvent` calls.
- Pin: a behavioural revert that removes `NSApp.sendEvent(next)` from the `.keyDown` case; today both suites stay green
  under it (the gap). The tightened guard (the `.keyDown` case itself must hand the event on) goes red under it.
- Fix: either let the pure value decide the routing (the view switches on the Act: `.key` -> `NSApp.sendEvent`), so
  the stand-in and the app share one decision, or tighten the source guard to the `.keyDown` case's body; and reword
  R1's line in the record to what it proves (the stand-in and the log line). The live walk (second live look) remains
  the product's proof and is solid.

### [MINOR] F3 · Tests/AmbientKitTests/CommandRoadVersionTests.swift:46 (`#expect(word == "1.0")`) and README.md:340 · a second home of the version word, which a version bump will trip inside `release`

- What: D2 / Unit E piece 1 say the version word lives in ONE place, `VERSION`. The test pins it to "1.0" and the
  README names `Ambient-1.0.dmg`. At the next version (1.1 in `VERSION` only), `bin/ambient release` step 2 runs
  `swift test -c release`, this test fails, and the release refuses with exit 4 "the tests failed" until a test is
  edited. Not a bug at 1.0; a trap at the first bump.
- Pin: set `VERSION` to `1.1` in a scratch copy -> `theBundleCarriesTheVersionWordAndABuildNumberThatNeverGoesBackwards`
  red at :46 though the road is right.
- Fix: drop the `== "1.0"` line (the plist-equals-VERSION and the format checks already pin the rule); have README name
  the image by `Ambient-<version>.dmg` or point at the page.

### [MINOR] F4 · Sources/AmbientKit/Host/RowLift.swift:99-106 (`HandlePress.gestureGone`) · a doc the diff falsifies

- What: "The gesture is over and its release never reached us (the system cancelled it)". After this diff no SwiftUI
  gesture exists in the app (pinned by `theHandleReadsItsOwnPressKeysIncluded`); the only caller is
  `PanelModel.handlePressLost` (PanelReorder.swift:99-107), reached when the panel closes or the Scenes tab goes under
  a press (RowHandle.swift:58-67). The HandlePress doc above it (:43-49) and RowLift's header (:3, "the gesture's whole
  state") carry the same retired vocabulary.
- Fix: doc only (no rule change, so the brief's "no rule is rewritten" holds): "The press ended without its release
  reaching the handle (the panel closed, or its Scenes tab went, under it): the row goes back…". A rename
  (`pressLost`) is optional.

### [NIT] F5 · Sources/AmbientKit/Scenes/Murmuration/Murmuration.swift:536-551 (`birdNoise`) · the cache ignores its own `seed` parameter

- What: the cached lattice values are keyed by `slot` and lattice cell only; `seed` is used only on a miss. Correct
  today because each slot is always called with the same seed (`seedWander` is a `let`, Murmuration.swift:85; the four
  call sites pin slot -> seed), but a future call that reuses a slot with another seed silently returns the other
  seed's noise. No pin is possible today (green both sides) — a hazard, not a bug.
- Fix: drop the parameter and derive the seed from the slot (slot & 3 -> seedWander, +1, +2), or say in the doc that a
  slot is bound to one seed for the flock's life.

### [NIT] F6 · README.md:317 · the first-open mark's folder under `--user-config`

- "the mark `first-open` in that same folder" follows "her own files in `~/Library/Application Support/Ambient/` (or the
  folder `--user-config` names)". The mark is always `FirstOpen.markURL(home:)` = Ambient's own folder
  (FirstOpen.swift:19-21); `--user-config` never moves it. Name the folder outright.
- Same class, FirstOpen.swift:25-26: `Disk.hasRun`'s doc says "or Ambient's own folder there at all" — "there" reads as
  `~/.variorum`; the code (:61) checks `~/Library/Application Support/Ambient`.

### [NIT] F7 · README.md:448-449 (rail 2) and Sources/AmbientKit/Host/StateFile.swift:7-8 · "a Mac with that tool has `~/.variorum` and so it is Ambient's home" holds only for a show launched after the folder existed

- A show that came up before the first `Tools/stage claim` on a Mac (the folder made by that claim) keeps its state
  file in Ambient's own folder (decided at launch, main.swift:48); the hook reads `~/.variorum/ambient.state`, finds
  none, and cannot stop it synchronously — the poll still ends it within ~0.3 s. Narrow (the first claim ever, with a
  show up); a qualifier ("once the folder exists when the show starts") makes the sentence true.

### [NIT] F8 · AGENTS.md:23-24 · "so does a usage error (exit 2)" — one line — is not true of an unknown verb, which prints its line and the whole usage (bin/ambient:945; README says so correctly).

### [NIT] F9 · Web/test/engine.test.mjs (the "untouched … refused … destroyed" test) · `a.remake({ width: 160, height: 104 }).keepClear` makes a show that is never destroyed (left to the FinalizationRegistry); the other tests destroy what they make.

## Tracked elsewhere, not new findings
- README.md:47, R's "a seasonal scene from the start of its year": untrue (Unit A reading 1); S2-1 rules the correction,
  owed to Unit C2 piece 2 (not in this diff).
- "Choose All to change the order." (ScenesTab.swift:87): S2-7, her wording pending; the expandable caption: S2-6 / Unit C2.
- W3's quiet-machine valley figure (PENDING) and ledger rows 15/16.

## Clean bill (checked and solid)
- `Director.rebuilt` (Scene.swift:304-349): every branch traced — at rest, by `go`, mid-R (fresh copy carries its own
  point), a queued copy (back to the queue, lands on the scene on screen), current turned off, start nil (nothing
  carried); `placed` applies the carry only to the start scene. On the web the config never changes, so the landing is
  always `sceneName` and `turningTo` lands on the scene whose year it was read from.
- The six `SeasonalScene` conformances: each plain init IS the placing init asked for nothing, every draw made whether
  or not placed (valley y0/d0, bonsai `drawn`, wildflowers `drawnDay`); the city's `.fresh` build goes through the same
  initialiser call as before (byte-identical by construction).
- `WebShow.remake`: `ShowClock` is a struct (a value copy, the two shows' clocks independent); the old show untouched;
  size refusals at glue and loader; `Web/js` and `Web/dist` loaders identical; `ambient.wasm` hashes to `47cba092…` and no
  web-compiled source changed after it (`build.sh:57` excludes `Host/`, where Units B/C/E's later Swift lives).
- `stage.ts` `build()`: its two callers (construct, refit); remake only on refit; a refusal keeps the old show.
- `Flock.buildGrid`'s partial sort: written range `lo-gw-1 … hi+gw+2` (≤ cells, inside the `cells+1` buffer) is exactly
  what `steer`'s 3×3 walk reads; index order within a cell kept; `near` bounded by count-1. `birdNoise` equals
  `Noise.smooth`; `DuskSky.update` is a pure function of time and the sim reads only `landTop` (a `let`).
- Shore: `measureEdges`' loop swap keeps each column's wave order; `wetCovered`'s UInt16 rows (≤ 4096) and `.max`
  sentinel; the three byte passes equal their scalar rules (and are pinned over every byte).
- Sand garden deferred shading: `owedAmp`/`owedShadow` captured at refresh; every field write (rake stamps, bake,
  unbake, init) is followed by a `shadeRect` covering the written pixels, so a settle's stale fields are always
  repainted; `shade` is read only in `draw`, after `settleAll`. The leaf's skip bound is sound (`hw ≤ widest`).
- D4: the Swift and bash rules agree over the six shapes; `Options.home` is decided before `FirstOpen` writes; no
  hard-coded `.variorum` path is left but the lock; the road reads both homes, writes a request beside the found state
  file, and never makes `~/.variorum`.
- D3: the decision table, the write-first order in `main`, the `||` short-circuit that keeps the aid from reading or
  writing a mark, the spend at `fullyIn` guarded by `finished`; the layer sits above `imageLayer` and `rebuildPicture`
  never reorders layers.
- VX-1042's tracking loop: the frame clock, the stage poll, auto-scroll and the main queue all run in `.common` modes,
  so nothing freezes in `.eventTracking`; nothing taps, monitors or posts (rail 4).
- `bin/ambient release`: test-then-build (E2b) so the release products are assembled; secure timestamp on the helper,
  the app and the image; the `signed_for_distribution` checks; the image moved out only after every check; the EXIT
  trap's cleanup; the nested release tests build their own environment, so her `AMBIENT_NOTARY_PROFILE` cannot leak
  into them during her attended run.
- F-A1's door: FIFO continuation hand-off, never blocks a pool thread; the race pin is deterministic both ways.
- Counts and greps: 904 `@Test` (the record's 904); no `.help(` left in `Sources/`; the only edited existing tests are
  F-A1's five one-attribute changes.

## ROUND 1 DISPOSITIONS (the orchestrator, 2026-12-04 — same-model ladder, nothing disputed; every finding gets a fix in one session)

No BLOCKER or MAJOR, so by the ladder's rule this round earns no round 2 for its own fixes. A round 2 runs all the same, because the same fix session also builds Unit C2 (new behaviour the ladder has not seen); round 2 reviews that session's whole diff.

| # | Severity | Disposition |
|---|---|---|
| F1 | MINOR | CONFIRMED — a season pressed while the last turn is landing is lost by a remake. Fix: `remake` carries `pendingSeek ?? seek?.target`; `yearPhase()` itself unchanged (the page's lit glyph mid-landing). The reviewer's pin, red on old. |
| F2 | MINOR | CONFIRMED — the automated pins do not reach the app's own key routing (`NSApp.sendEvent(next)` in the `.keyDown` case), and the source guard's regex stops at the panel-gone guard's `sendEvent`. Fix: the guard narrowed to the `.keyDown` case's body, red under the deletion the reviewer names; R1's sentence in Unit C's record corrected in place to say what it proves (the stand-in's routing, not the product's). The second live look remains the product's proof. |
| F3 | MINOR | CONFIRMED — the version word has second homes. Fix: the test drops its `"1.0"` literal (it checks the plist against whatever `VERSION` says); the README speaks of `Ambient-<version>.dmg` where it names the pattern. Pin: the reviewer's scratch `VERSION` of 1.1, red on old. |
| F4 | MINOR | CONFIRMED — comments in `RowLift.swift` still describe a SwiftUI gesture. Fix: the docs only; the rule untouched. |
| F5 | NIT | CONFIRMED — document that each `birdNoise` slot is bound to one seed (no code change; byte identity is the bar). |
| F6 | NIT | CONFIRMED — README:317 and `FirstOpen.swift:25`: where the mark lives, said exactly. |
| F7 | NIT | CONFIRMED — rail 2 and `StateFile.swift`: the qualifier for a show started before `~/.variorum` existed. |
| F8 | NIT | CONFIRMED — AGENTS.md: an unknown verb prints the usage. |
| F9 | NIT | CONFIRMED — the engine test destroys the show it made. |

## THE FIX SESSION'S BRIEF (round 1's fixes + Unit C2, one implementer)

Build, in one session, in this order: the nine dispositions above (F1–F9), each bug-class fix with its red-on-old pin by behavioural revert (F1, F2's guard, F3); then Unit C2 exactly as its brief above (the caption that expands on a click; the README's R line; the chip line only if her words have landed in this file). If any F-fix touches `Web/` sources compiled into the module (F1 does: `WebShow.swift`), rebuild `Web/dist` the shipping way (`Web/build.sh --opt --thumbs`) as the session's last piece and re-run both node suites. Record: a `ROUND 1 FIXES + UNIT C2 — LIVE STATUS` section and a closing record.

## ROUND 1 FIXES + UNIT C2 — LIVE STATUS (the fix session's record; kept current in every commit)

**Not done by this session, and not to be:** no window, no stage claim, no GUI launch, no `bin/ambient on`, `install` or `release`. The session began inside another session's quiet window: until the architect's "QUIET OFF" no build, test, Web build or node run is made, so the fixes and pins below are committed first and every run against them is PENDING until then.

| Piece | Status |
|---|---|
| F1 — a remake carries the last season asked (`WebShow.remake`: `pendingSeek ?? seek?.target`, `yearPhase()` unchanged); the pin `WebRemakeTests.aRemakeWithASeasonAskedWhileATurnLandsStandsAtTheNewerAsk` over the five year scenes; the contract's sentence in `ambient-engine.d.ts` (both copies, identical) and `Web/README.md` | DONE (`452b90a`) — green; red on old by RF1 (below) |
| F2 — the source guard narrowed to the `.keyDown` case's own body (`HandleFollowsItsOwnPressTests.handsItsKeysOn`); the stand-in's and the suite's docs say what each pins; R1's sentence in Unit C's record corrected in place | DONE (`e5e20d9`) — green; red on old by RF2, and the old guard green under the same deletion (below) |
| F3 — the version word's second homes: `theBundleCarriesTheVersionWordAndABuildNumberThatNeverGoesBackwards` drops its `#expect(word == "1.0")` (the plist is still checked against whatever `VERSION` says); README's `Ambient-1.0.dmg` becomes `Ambient-<version>.dmg` | DONE (`b2d4cc4`) — green under a scratch `VERSION` of 1.1; red on old by RF3 (below) |
| F4 — `RowLift.swift`'s docs (no gesture left): `RowLift`'s header, `HandlePress`'s doc, `gestureGone`'s doc (the name kept: a rename would edit existing pins); the same retired word in `BrowserRules.panelKey`'s doc ("mid-gesture" → "mid-press"). Docs only, no rule touched | DONE (`dcc25d3`) |
| F5 — `birdNoise`: a slot is bound to one seed, said in its doc, with the four call sites' slots (comment only; byte identity) | DONE (`96d327f`) |
| F6 — where the first-open mark lives: README names `~/Library/Application Support/Ambient/` outright (never the `--user-config` folder); `FirstOpen.Disk.hasRun`'s doc names the folder it checks | DONE (`5216fac`) |
| F7 — rail 2 and `StateFile.swift`: the qualifier for a show started before `~/.variorum` existed (its state file is in Ambient's own folder; the hook does not look there; the poll alone ends it) | DONE (`bc51374`) |
| F8 — AGENTS.md: an unknown command prints its line and then the whole usage (exit 2); `help` exit 0 | DONE (`f3e0a3f`) |
| F9 — the engine test destroys the bare remake it makes (`bare`, its `keepClear` assertion unchanged) | DONE (`85d681f`) — its run with the node suites, LAST |
| Red on old — F1, F2's guard, F3 (RF1–RF3), and C2's R5–R7, each by behavioural revert named below before it ran | DONE (`4b2a5c3`) — every expected line red, every restore `git diff` 0 bytes and green again (the results below) |
| C2 piece 1 — the caption that expands on a click: the pure value, its pin red on old, the face, stills drawn without a window | DONE — built and green, red on old by R5–R7, the stills drawn (below). The code and the pins: `CaptionFold` and `ListPitch` (`Sources/AmbientKit/Host/CaptionFold.swift`), `BrowserRules`' pitch-aware `panelClick` and `scrollToShow` (the old forms delegate, behaviour identical), the model's `captions`, `pitch`, `captionClicked`, `captionMeasured`, `CaptionClick.swift`, the row and the tab, README's Scenes paragraph; pins `CaptionFoldTests`, `ListPitchTests`, `CaptionClickTests`. Committed `410a9d6`. |
| C2 piece 2 — the README's R line (S2-1): "from the start of its year" → "a new place, and a seasonal scene anywhere in its year (a clip, made from a fresh seed, likewise)"; a grep of README, AGENTS.md, the Web READMEs, `Sources/` and `bin/` finds no other sentence saying R or a clip starts at the top of a year (the clip paragraph says only "from a fresh seed", true, left as it is); dated records untouched | DONE (`25e5186`) |
| C2 piece 3 — the chip line (S2-7), built PROVISIONAL on the architect's word below: "Choose All to change the order." → "To change the order, go back to All." beside the chips under a group chip, and the same words in that chip's accessibility hint ("Only ‹Group›. To change the order, go back to All.", so VoiceOver hears what the face says); README's sentence quotes the line, marked PROVISIONAL | DONE (`d755c37`) — the still under a chip drawn (`after-chip.png`) |
| The full `swift test -c release` | DONE — at the END, on `04d2332`'s tree (the rebuilt module in): `✔ Test run with 913 tests in 92 suites passed after 49.910 seconds.`, 0 issues, load 13.9 → 19.5. Earlier, on `bb8b68c`'s tree — `✔ Test run with 913 tests in 92 suites passed after 67.053 seconds.`, 0 issues (904 before this session; 9 new tests); load 28.3 at the start, 77.7 at the end (other sessions) |
| LAST — `Web/dist` rebuilt the shipping way (`Web/build.sh --opt --thumbs`; F1 changes `WebShow.swift`), both node suites | DONE (`04d2332`) — the engine's twin of F1's pin is in `Web/test/engine.test.mjs` (`17f120d`: "a remake with a season asked while a turn lands stands at the newer ask"; its record line rode `f04641d`, which by a refused edit carried no test), RED against the committed module by design until the rebuild; its red run against the module as committed: DONE — `not ok 29 - a remake with a season asked while a turn lands stands at the newer ask (VX-1155)`, "tea-garden: remade at 0.125; the newer ask 0.375, the landing turn 0.125", `# tests 32 # pass 31 # fail 1` (load 76.6 → 64.1). Then, after the third quiet window: `Web/build.sh --opt --thumbs` from the start (04:29–04:38, load 28.3 → 12.2): the module rebuilt, `ambient.wasm` `47cba092…` → `94e39a40…` (raw 6,439,447 B, brotli 1,717,951 B); the 15 thumbnails, `scenes.json` and the loaders byte-identical to the committed ones. `node --test Web/test/`: `# tests 32 # pass 32 # fail 0` (F1's twin `ok 29`); `node --test Web/playground/test/`: `# tests 86 # pass 86 # fail 0`; `Web/playground/build.sh --check`: "index.html and playground.js are what the build writes" (load 12.4 → 12.7) |

**The architect's note for piece 3 (received 2026-12-04, during the quiet window; written here at its request — it does not edit this file while the fix session works in it).** The author has gone to sleep; her words, verbatim (2026-12-04): "i'm going to sleep overnight. continue provisionally overnight and I will address all handoffs and issues in the morning." So the chip line no longer waits on her: build the architect's PROVISIONAL pick, option (a) of the three offered to her — replace "Choose All to change the order." with "To change the order, go back to All." — marked PROVISIONAL in this record, with her sentence above as the authority, and listed for her morning look beside the other wordings. Everything else in the brief unchanged.

**The reverts, named before they run** (each on a committed tree; the restore is `git checkout -- <the files>`, then `git status --short` and `git diff` empty, then the pin green again; R1–R4 are Unit C's, so C2's continue at R5):
- **RF1 — F1 undone.** In `WebShow.remake` the phase read back from `yearPhase()` (`if seeking, let year = webYear, let phase = yearPhase()`), as before F1. Expected red: `WebRemakeTests.aRemakeWithASeasonAskedWhileATurnLandsStandsAtTheNewerAsk`, at its `apart(p, newer)` line for each of the five year scenes (remade at the landing turn's phase); the suite's other tests green.
- **RF2 — the reviewer's deletion.** `NSApp.sendEvent(next)` removed from `RowHandle.swift`'s `.keyDown` case (keys read, never handed on). Expected red: `HandleFollowsItsOwnPressTests.theHandleReadsItsOwnPressKeysIncluded` at `readers == ["RowHandle.swift"]` (no reader). Then, with the deletion still in place, the guard as it was before F2 (`git show e5e20d9^:Tests/AmbientKitTests/HandleTrackingTests.swift`) run against it: expected GREEN — the gap the finding names.
- **RF3 — the version bumped, the literal back.** A scratch `VERSION` of `1.1`: first with the test as fixed, expected green; then with `#expect(word == "1.0")` put back, expected red at that line.
- **R5 — a click only ever unfolds.** `CaptionFold.clicked(_:)` sets `open = row`. Expected red: `CaptionFoldTests.aClickUnfoldsACaptionAndASecondClickFoldsIt` (the second click), and the last line of `onlyTheOpenRowsHeightCountsAndAFoldForgetsIt`.
- **R6 — the list read at its pitch alone, as before C2.** `ListPitch.init` keeps `extra` at 0. Expected red: `ListPitchTests.anOpenCaptionsRowIsTallerAndEveryPointFindsItsOwnRow` and `aRightClickAndAMovedRowsScrollReadTheListAsDrawn` (the row after's menu; the moved row's foot out of view); `withNothingOpenTheListIsItsPitch` green.
- **R7 — the caption's press handed on to the row.** `CaptionClickView.mouseDown` calls `super.mouseDown(with: event)`. Expected red: `CaptionClickTests.theCaptionsClickReachesNothingElse`.

**The reverts' results** (QUIET OFF at 02:28; `swift build -c release` first: complete in 233 s, no warning, load 21.5 at its start — other sessions busy; every run below `swift test -c release --filter …`, the load as `uptime` gave it at the start and end; logs in the session's scratch folder):
- The pins on the committed tree (`d755c37`), before any revert: `✔ Test run with 53 tests in 11 suites passed after 2.252 seconds.` (the filter: `WebRemakeTests`, `HandleTrackingTests`, `HandleFollowsItsOwnPressTests`, the two version tests, `CaptionFoldTests`, `ListPitchTests`, `CaptionClickTests`, `BrowserRuleTests`, `PanelHintTests`, `NoHoverHintsTests`; load 16.8 → 16.5).
- **A1 — a scratch `VERSION` of 1.1, the test as fixed:** `✔ Test run with 1 test in 1 suite passed` (`theBundleCarriesTheVersionWordAndABuildNumberThatNeverGoesBackwards`; the install wrote 1.1 and the test agreed; load 14.9 → 14.7).
- **A2 — + RF1, RF2, RF3:** `✘ Test run with 11 tests in 3 suites failed after 1.912 seconds with 7 issues.` RF1: `aRemakeWithASeasonAskedWhileATurnLandsStandsAtTheNewerAsk` 5 issues at `WebRemakeTests.swift:162`, one a scene, each remade at the landing turn — "tea-garden: remade at 0.125; the newer ask 0.375, the landing turn 0.125", bonsai 0.875 for 0.125, valley 0.625 for 0.875, high-country 0.375 for 0.625, city 0.875 for 0.125; the suite's other six tests green. RF2: `theHandleReadsItsOwnPressKeysIncluded` at `HandleTrackingTests.swift:185`, `readers == ["RowHandle.swift"]`. RF3: `CommandRoadVersionTests.swift:47`, `word == "1.0"` (load 14.2 → 16.0).
- **A3 — the guard as it was before F2 (`git show e5e20d9^:…/HandleTrackingTests.swift`), RF2's deletion still in:** `✔ Test run with 2 tests in 1 suite passed` — the old guard does not see a `.keyDown` case that never hands its key on: the gap F2 named, now closed (load 13.9 → 21.2).
- **Restore A:** `git checkout --` the five files; `git status --short` empty, `git diff` 0 bytes; `✔ Test run with 11 tests in 3 suites passed after 2.182 seconds.` (load 24.0 → 18.6).
- **B — R5 + R6 + R7:** `✘ Test run with 8 tests in 3 suites failed after 0.001 seconds with 13 issues.` R5: `CaptionFoldTests.swift:21` (`c.open == nil` after the second click) and `:53`. R6: `:96`, `:97` (the open row's height, the rows below it 30 further down), `:104`–`:106` (the open row's unfolded lines, the lower part of row 4, the scrolled point — each taken for the row after), `:123`–`:124` (the right-click opens the row after's menu), `:131`, `:134` (the moved row's foot left out of view); `withNothingOpenTheListIsItsPitch` green, as named. R7: `:170` (the mouse-down not empty) and `:176` (the `super.` door). `oneCaptionIsOpenAtATime` and `aLiftFoldsOnlyItsOwnRowsCaption` green under R5, as expected (load 16.5 → 14.0).
- **Restore B:** `git checkout --` the two files; `git status --short` empty, `git diff` 0 bytes; `✔ Test run with 8 tests in 3 suites passed after 0.002 seconds.` (load 13.6 → 13.5).

**A second quiet window: QUIET NOW at 03:04** (another session's merge gate, about 60–70 minutes). Nothing was in flight: the stills instrument (a scratch build, never committed: the panel's own sources — at `85d681f` for before, the worktree's for after — over the package's built `AmbientKit`) had just compiled. Held until QUIET OFF, in this order: the stills (the Scenes tab all folded, before and after, compared for byte identity; a row unfolded at the top of the list and one lower; the chip line under a chip); the full `swift test -c release`; LAST, `Web/build.sh --opt --thumbs` with the engine's twin of F1's pin run red against the old module first, then both node suites and `Web/playground/build.sh --check`.

**A third quiet window: QUIET NOW at 04:11** (another session's phone tests need the load under 10; about 30 minutes). Between the second window's end (04:06) and this one: the stills, the full suite, and F1's engine twin red against the committed module (all recorded above). In flight at 04:11: `Web/build.sh --opt --thumbs` — the module had built (81 s) and `wasm-opt` was running; stopped at once on the architect's word, no process of it left, and `Web/dist/ambient.wasm` (left as the unoptimised build) restored with `git checkout`, so the tree is HEAD's. Next, after QUIET OFF: the same build again from the start, then both node suites and `Web/playground/build.sh --check`, then the closing record's evidence.

## ROUND 1 FIXES + UNIT C2 — CLOSING RECORD (2026-12-04)

**Not done by this session, first:** nothing on a screen — no window, no stage claim, no GUI launch, no `bin/ambient on`, `install` or `release`; the caption's click, its unfolding in the real panel and scrolling with the pointer over a caption are seen only by the orchestrator's look (below). The three wordings it touches are PROVISIONAL and hers in the morning. No existing test's assertion was weakened: two existing tests changed (F2's guard, narrowed; F3's literal, dropped — each said below), one engine test (F9) now destroys what it makes; everything else is new.

**Per finding (the fix · its pointer · its pin · red on old):**
- **F1 — a remake drops a season asked while a turn lands.** `WebShow.remake` takes `pendingSeek ?? seek?.target`, not `yearPhase()` (which still answers the landing turn first: what the page lights mid-landing). `452b90a`; the contract's sentence in `ambient-engine.d.ts` (both copies) and `Web/README.md`. Pin `WebRemakeTests.aRemakeWithASeasonAskedWhileATurnLandsStandsAtTheNewerAsk` (the five year scenes). RF1: 5 issues at `WebRemakeTests.swift:162`, each scene remade at the landing turn (tea-garden 0.125 for 0.375, …). The engine's twin through the loader (`17f120d`): PENDING — red against the committed module, green after the rebuild.
- **F2 — the pins did not reach the app's own key routing.** The source guard (`HandleFollowsItsOwnPressTests.handsItsKeysOn`) reads the `.keyDown` case's own body, label to the next `case`/`default:`, for `NSApp.sendEvent(next)`; the old regex matched lazily to the panel-gone guard's `sendEvent`. What changed in the existing test: its one regex check became this narrower check, strictly stronger (whatever it accepts the old one accepted). The stand-in's and the suite's docs say what each pins; R1's sentence in Unit C's record corrected in place. `e5e20d9`. RF2 (the reviewer's deletion): red at `HandleTrackingTests.swift:185`; the old guard under the same deletion: green — the gap, closed.
- **F3 — a second home of the version word.** `theBundleCarriesTheVersionWordAndABuildNumberThatNeverGoesBackwards` drops `#expect(word == "1.0")` and keeps checking the plist against whatever `VERSION` says — what changed in the existing test, and why: that one literal line, which a bump would trip inside `release`'s own test step. README names `Ambient-<version>.dmg`. `b2d4cc4`. RF3: with a scratch `VERSION` of 1.1 the fixed test green; the literal put back, red at `CommandRoadVersionTests.swift:47`.
- **F4** — `RowLift.swift`'s docs (no gesture left; `gestureGone` is a press lost, its name kept so no pin is edited) and `panelKey`'s "mid-gesture". `dcc25d3`. Docs only.
- **F5** — `birdNoise`'s doc: a slot is bound to one seed for the flock's life. `96d327f`. Comment only; byte identity untouched.
- **F6** — where the first-open mark lives (README; `FirstOpen.Disk.hasRun`'s doc). `5216fac`.
- **F7** — rail 2 and `StateFile.swift`: the qualifier for a show started before `~/.variorum` existed. `bc51374`.
- **F8** — AGENTS.md: an unknown command prints its line, then the whole usage. `f3e0a3f`.
- **F9** — the engine test destroys its bare remake. `85d681f`.

**Unit C2:**
- **Piece 1 — the caption that expands on a click (S2-6).** `410a9d6`. The rule: `CaptionFold` (one open at a time; a second click or another caption folds it; only the open row's measured height counts; a row lifted folds its own) and `ListPitch` (the list as drawn, the open row `extra` taller), both in `Sources/AmbientKit/Host/CaptionFold.swift`; `BrowserRules.panelClick` and `scrollToShow` gain pitch-aware forms and the old forms delegate with no open row (`BrowserRuleTests` unchanged and green). The face: `CaptionClick.swift` (an AppKit view over the caption takes the press — the `RowHandle` precedent — so the row's tap never hears it), the row's caption unfolding (`SceneRow`), the open row's frame, measurement and the row menu's place (`ScenesTab`), the model's `captions`, `pitch`, `captionClicked`, `captionMeasured`, the reorder paths reading the pitch (`PanelReorder`). Pins: `CaptionFoldTests` (4), `ListPitchTests` (3), `CaptionClickTests` (1, a source guard: the click reaches nothing else). R5–R7: 13 issues, each line as named.
- **The stills** — `notes/vx-1152-unit-c2-screens/` (gitignored), the panel's own size (700 × 680 points at 2×), drawn with no window as Unit C's were: a scratch instrument (never committed) compiling the panel's own sources — at `85d681f` for before, the worktree's for after — over the package's built `AmbientKit`, a `PanelModel` over the repo's `ambient.json` at the Pro's screen (1728 × 1117 points; row pitch 59), all 25 thumbnails rendered, `PanelView` drawn by `NSHostingView.cacheDisplay`. **All folded, before and after: byte-identical** (`before-all.png` = `after-all.png`, SHA-256 `8537893c…`) — the folded panel does not move. `after-open-valley.png`: Valley's caption whole in three lines ("…birds lift as you come near"), its row 69 points (the measured `extra` 10), every row below 10 lower. `after-open-bonsai.png`: Bonsai's whole ("…unseen shears, regrowth"), the two rows above exactly where they stood, the rows below 10 lower. `before-chip.png` / `after-chip.png` / `after-chip-open-valley.png`: under the Seasons chip, "To change the order, go back to All." on one line beside the chips, clear of Reset order; an open caption under a chip as under All.
- **Piece 2 — README's R line (S2-1).** `25e5186`.
- **Piece 3 — the chip line (S2-7), PROVISIONAL.** `d755c37`: "To change the order, go back to All.", option (a), the architect's pick on her word "i'm going to sleep overnight. continue provisionally overnight and I will address all handoffs and issues in the morning."; the chip's accessibility hint says the same.

**Readings taken where the brief is silent — each PROVISIONAL, for the architect, then her:**
1. **An open caption and a lift.** The lift's arithmetic is the list's pitch (`RowLift`, pinned, not rewritten). A row lifted folds its own open caption (its top stays where it is; nothing jumps). Another row's open caption stays open: a dragged row at or past it is drawn up to `extra` off the gap it will land in until it lands (where it lands is unchanged and agrees with the gap). The roads not taken: (b) every lift folds every caption — the lifted row then jumps up to `extra` from under the pointer when the open row is above it; (c) `RowLift` learns the open row's height — a rewrite of a pinned rule.
2. **The right button on a caption** stays the row's menu door, as anywhere on the row: the brief's "the click" is read as the left button's click that unfolds. The other road: swallow a right-click on a caption (`Panel.handled` would need the caption's hit area; the row's menu would then open from every part of the row but its caption).
3. A double-click on a caption is two clicks: it opens and folds. No animation on unfolding; no cursor of its own over the caption. A caption that already shows whole "opens" with nothing to see. Under a group chip the caption still unfolds (reading, not re-ordering), and choosing a chip does not fold it.
4. VoiceOver reads the caption's whole text as before (the cut is visual); the click's AppKit view adds no element.

**What only the screen can prove (for the orchestrator's look):** that the caption's AppKit view takes the click before the row's tap (the handle's precedent says it does): a click on a caption unfolds it and does not outline the row; a click on the title still selects; scrolling the list with the pointer over a caption (the view forwards the wheel up the responder chain by NSView's default — unproven here); a right-click on a row below an open caption opens that row's menu, beside it; a drag past an open caption (reading 1).

**Evidence:**
- `swift build -c release`: complete, no warning (233 s at a load of 21.5 from other sessions).
- `swift test -c release`, the whole suite at the END, on `04d2332`'s tree: `✔ Test run with 913 tests in 92 suites passed after 49.910 seconds.` — 0 issues (load 13.9 → 19.5); and before the Web build, on `bb8b68c`'s: the same 913, 67.053 s, 0 issues; 904 before this session, 9 new (`WebRemakeTests` 1, `CaptionFoldTests` 4, `ListPitchTests` 3, `CaptionClickTests` 1); load 28.3 → 77.7 (other sessions).
- Existing tests changed: `HandleTrackingTests.swift` (F2: one regex check narrowed to the `.keyDown` case's body, plus docs), `CommandRoadVersionTests.swift` (F3: one literal line dropped, plus its doc), `Web/test/engine.test.mjs` (F9: the bare remake destroyed; and F1's twin, a new test); `WebRemakeTests.swift` only gained a test. No assertion weakened.
- Red on old by behavioural revert: RF1–RF3, R5–R7, each named before it ran and restored with `git diff` 0 bytes (the results, above); F1's engine twin red against the module as committed (`not ok 29 …`, "tea-garden: remade at 0.125; the newer ask 0.375").
- The stills: above. Redrawn at 04:39 on the architect's word (no panel source changed since): folded before = after again (`a8d5568b…`), and every image differs from the 04:07 set by 20 pixels only, all inside one thumbnail (x 108–113, y 389–390 points, in the City row — a scene that reads the clock): text and layout identical. The 04:07 set is the one filed.
- `Web/build.sh --opt --thumbs` (04:29–04:38): `ambient.wasm` `47cba092…` → `94e39a40…`; thumbnails, `scenes.json` and loaders unchanged byte for byte. `node --test Web/test/`: 32 of 32 (F1's twin red before the rebuild, green after); `node --test Web/playground/test/`: 86 of 86; `Web/playground/build.sh --check`: clean.

**For her morning (wordings, PROVISIONAL):** the chip line "To change the order, go back to All." (option (a) of S2-7, built on her word to continue provisionally; the chip's VoiceOver hint says the same); and, this session's sentences in README's Scenes paragraph about the caption's click. The other wordings named in her list (the row caption's composition, the footer line, the first-open line) are earlier units' and unchanged here.

**Flags for the architect:**
1. The three readings above (an open caption and a lift; the right button on a caption; the small edges) are mine where the brief is silent — each PROVISIONAL, each with the road not taken.
2. `ListPitch` and the pitch-aware `panelClick`/`scrollToShow` are more than "a pure value": they are what keeps the right-click, the row menu's place and a moved row's scroll true once a row can be taller than the pitch. Without them a right-click on the lower part of any row below an open caption opened the next row's menu (R6 shows it).
3. `f04641d` carried only its record line — the engine twin's edit had been refused because the file changed under my read; the test itself is `17f120d`. Nothing else was lost.
4. Three quiet windows (01:04–02:28, 03:04–04:06, 04:11–04:30): the build of 04:11 was stopped mid `wasm-opt` and its half-made `ambient.wasm` restored from HEAD before anything was committed; the module in the tree is the 04:29 build's, made from the start.
5. Loads were high through the night (other sessions); every timing in this record carries its load.

## ROUND 1 FIXES + UNIT C2 — THE ARCHITECT'S VERIFICATION AND RULINGS (2026-12-04, before dawn)

- The tree clean and pushed at `489597a`. `swift test -c release` re-run by the orchestrator: **913 tests in 92 suites passed** (load 18). The three existing tests the session changed (`CommandRoadVersionTests`, `HandleTrackingTests`, `WebRemakeTests`) are F3's dropped literal, F2's narrowed guard (strictly stronger) and F1's added pin, each named in its closing record.
- The stills looked at (`notes/vx-1152-unit-c2-screens/`): with Valley's caption open, its row grows by one line and shows the whole summary; nothing above it moves. Under the Seasons chip the line reads "To change the order, go back to All." (PROVISIONAL, option (a), on her overnight word).
- **Its four choices, ruled (each PROVISIONAL, listed for her):** (1) a drag past another row's open caption leaves that caption open, the dragged row drawn up to the caption's extra height from its gap until it lands, where it lands unchanged — ACCEPTED, better than the lifted row jumping away from the pointer; (2) a right-click on a caption opens the row's menu as anywhere on the row — ACCEPTED, "the click" in her ask is the ordinary one; (3) a double-click on a caption opens and folds it, no animation, no cursor of its own, unfolds under a chip too — ACCEPTED; (4) `ListPitch` and the pitch-aware `panelClick`/`scrollToShow` beyond "a pure value" — ACCEPTED, the session showed (R6) that without them a right-click below an open caption opened the next row's menu.
- **Owed to the screen (a fourth live look, requested of the coordinator):** the caption's click taking the press before the row's own tap (no outline on the row); scrolling with the pointer over a caption; a right-click below an open caption opening that row's menu; a drag past an open caption.
- Next: ladder round 2 over `26655af...489597a`.

## THE FOURTH LIVE LOOK (2026-12-04 04:44:54–04:45:56, the Pro, the coordinator's GO, claim `vx-1152`)

The worktree's own bundle (build 1123, ad-hoc, rebuilt from `6180fd3`) opened by the icon door with `--allow-claimant vx-1152` and a scratch `--user-config` (`{}`), `--scene valley --stay`; the panel opened with Tab. Pointer and clicks by `cliclick`; the scroll by a scratch tool posting line-scroll events at the HID tap; the raw Esc by the scratch key tool. Region captures are local, in the session scratchpad.

| What the fix session could not prove headless | What the screen showed |
|---|---|
| A click on a caption takes the press, so it does nothing a row click does (select, play, menu, lift) | **PARTLY.** The Bonsai caption unfolded in place (three lines, the whole summary, "…unseen shears, regrowth"); nothing played (no `GOTO`, no `ORDER` in the log); no menu opened; nothing lifted. **But the Bonsai row came out outlined — selected.** Before the click no row was outlined. Finding **L4-1** below. |
| Scrolling the list with the pointer over a caption still scrolls | **HOLDS.** Four line-scrolls with the pointer over the open caption moved the list (the Valley row went off the top, Reef came into view); four back restored it. |
| A right-click below an open caption opens THAT row's menu, beside it | **HOLDS.** A right-click on the lower part of the Tea garden row, just below Bonsai's open caption, opened Tea garden's menu (Move to top · Move up · Move down · Move to bottom) beside it, Tea garden outlined; a raw Esc closed the menu and the panel stayed open. |
| How a drag past an open caption looks (the fix session's choice 1) | **HOLDS.** The high country's handle, pressed and moved 133 points down past Bonsai's open caption: `LIFT    high-country lifted`; mid-drag the lifted row was drawn below Tea garden with the others closed up; on release `ORDER   hers (panel)`, the scratch config's order valley · bonsai · tea-garden · high-country · …, the row landed where it was drawn. |

**L4-1 (MINOR) — a click on a caption selects its row.** The brief (Unit C2, piece 1): "The click must not do anything else a click on the row does today (select it, play it, open its menu, lift it)." Selecting is the one that leaked; the outline and ⌥↑/⌥↓ then act on that row. Mechanism not yet traced (the likeliest reading: the panel's own mouse-down handling — `Panel.sendEvent` or the row's tap — runs before or beside the caption's AppKit view and selects the row under the pointer). It goes to round 2's fix session with a pin red on the old code if the selection can be reached headless, and the screen as its proof otherwise.

**Afterwards:** `bin/ambient off`, the stage released; `ambient status` OFF, no Ambient process, no state file, the terminal in front; her `~/Library/Application Support/Ambient/` unchanged (`config.json` and `last.json` with their earlier stamps).

## LADDER ROUND 2 (cold review, 2026-12-04)

A fresh `opus-reviewer`, the same prompt verbatim (PHASE = VX-1152), over `git diff 26655af...6180fd3` with the whole phase for context, in a frozen detached worktree, no summary of the work given. Its findings file, verbatim:

# VX-1152 round 2 — cold review findings

Checkout: ~/dev/ambient-wt/vx-1152-review-r2 (6180fd3, detached); diff 26655af...6180fd3 (the round-1 fix
session + Unit C2), the whole phase b95ffe2...6180fd3 read for context.
Scope note: Ambient repo — no Variorum editor seam, custody/keychain code or `Sources/VariorumCore/Sync/`;
an `opus-reviewer` round is the right class.

Runs made by this reviewer: `node --test Web/test/` 32/32 (F1's engine twin `ok 29` against the committed
module); `node --test Web/playground/test/` 85 pass, 1 skipped (esbuild not installed in this checkout — the
build-check test skips itself; environment, not a finding); `swift test -c release --filter` over the
round's suites — result below in the clean bill.

## Findings (severity-ranked)

### [MINOR] R2-1 · Sources/Ambient/ScenesTab.swift:9, Sources/AmbientKit/Host/ThumbnailPlan.swift:36-37, Sources/AmbientKit/Host/BrowserRules.swift:200-201, Sources/Ambient/ScenesTab.swift:40-41 and README.md:89-90 · comments and contract lines the C2 diff falsifies

- ScenesTab.swift:9: "The list is a plain scroll view of rows one pitch tall" — since C2 the open caption's
  row is taller (ScenesTab.swift:43-44, `frame(height: nil)` + `frame(minHeight:)`).
- ThumbnailPlan.swift:36-37: "Every row is this tall, so where a lifted row lands is a matter of arithmetic"
  — the same; and the lift's arithmetic is now right only because `RowLift` ignores the open row (reading 1).
- BrowserRules.swift:200-201, `rowIndex(atY:scroll:rowHeight:count:)`: "(a right-click opens that row's
  menu)" — the right-click now reads `pitch.row(atY:…)` (BrowserRules.swift:226, via
  PanelReorder.swift:190); `rowIndex` has no caller left in `Sources/` (grep), only BrowserRuleTests.
- ScenesTab.swift:40-41 ("its height as drawn is what the list's arithmetic reads") and README.md:89-90
  ("The list's arithmetic reads the rows as drawn, the open one taller"): not the lift's — `RowLift`
  (RowLift.swift:31-36) reads the pitch alone, and with another row's caption open the dragged row is drawn
  up to `extra` off its gap (the closing record's reading 1, ACCEPTED PROVISIONAL by the architect). The
  README, which is the contract and marks other provisional lines PROVISIONAL (README.md:79, :128, :185),
  states neither that exception nor that the three readings are provisional.
- Fix: reword in place — ScenesTab:9 "rows one pitch tall, but an open caption's row (CaptionFold)";
  ThumbnailPlan:36-37 "every folded row is this tall; a lift's arithmetic reads it alone (RowLift)";
  rowIndex's doc names itself the pitch-alone form (see R2-4); README and ScenesTab:41 say which arithmetic
  reads the drawn list (a right-click's row, the menu's place, a moved row's scroll) and that a lift reads
  the pitch, with reading 1 stated and marked PROVISIONAL.

### [MINOR] R2-2 · Sources/Ambient/SceneRow.swift:91 and :103-107 with Sources/Ambient/ScenesTab.swift:43-44 · in the open row the handle's hit area shrinks to the glyph — SPECULATIVE (traced by SwiftUI's layout rules, not seen)

- Mechanism: a folded row gets `.frame(height: rowHeight)` (ScenesTab:43), so SceneRow's
  `.frame(maxHeight: .infinity)` (SceneRow:91) and, through the HStack, the handle's
  `.frame(maxHeight: .infinity)` (SceneRow:106) are proposed the pitch and the handle — and the `RowHandle`
  overlay over it (SceneRow:107) — is the row's full height. The open row gets `frame(height: nil)` +
  `frame(minHeight:)` inside the ScrollView's VStack, whose height proposal is unspecified; a flexible
  frame with only a max passes an unspecified proposal through and takes its child's size, and an HStack
  never re-proposes its stack height to its children, so the handle becomes the ≡ glyph's own ideal height
  (on the order of 12 points) while the row is 69. `RowHandleView` (RowHandle.swift:42-47) then takes
  presses — and draws its open-hand cursor rect — over that glyph only; a press above or below it in the
  handle column falls to the row's tap (select) and nothing lifts. The brief for C2 says "the handle [is]
  unchanged"; the closing record's screen list does not name it.
- Pin: the stills instrument already hosts `PanelView` in an `NSHostingView`; `hitTest` at the handle
  column 20 points above the open row's centre returns a `RowHandleView` on a folded row and not on the
  open row today (red), and does after the fix (green). Or the fourth look: press there and drag.
- Fix: give the handle a floor, `.frame(minHeight: model.rowHeight, maxHeight: .infinity)` (SceneRow:106),
  or propose the open row a concrete height from `captions.extra` once measured.

### [MINOR] R2-3 · Sources/Ambient/CaptionClick.swift:29-41, Sources/Ambient/ScenesTab.swift:69-84 · two screen checks the fourth look's list lacks, and the precedent claimed for the caption's click covers less than it says — SPECULATIVE

- (a) A caption clicked while a row's menu is open. The menu's catcher (ScenesTab:73-75) is SwiftUI content
  over the list; `CaptionClickView` is an AppKit view inside it. If AppKit's hit test reaches the caption
  under the catcher, the click unfolds the caption and the menu stays open (`captionClicked` changes the
  caption alone — pinned so by `CaptionClickTests`), against README.md:116-118 ("a choice, Esc, a click
  elsewhere in the list, scrolling or leaving the tab closes it"). The repo's own hint that SwiftUI's
  hit-testing does not govern a representable's AppKit hit test: `RowHandleView` overrides `hitTest` to
  step aside under a chip (RowHandle.swift:42) on top of SwiftUI's `.allowsHitTesting` (SceneRow.swift:109).
- (b) The closing record says the caption view takes the click before the row's tap because "the handle's
  precedent says it does". The precedent differs in mechanism: `RowHandleView.mouseDown` dequeues the
  whole press itself (`NSApp.nextEvent(… dequeue: true)`, RowHandle.swift:56-57), so the release never
  passes through `NSWindow.sendEvent`; `CaptionClickView` returns from `mouseDown` and lets the mouse-up go
  through `Panel.sendEvent` → `super.sendEvent` (Panel.swift:134-140) like any event, where whatever
  machinery SwiftUI drives its `TapGesture` with on the hosting view sees it. The handle's live result does
  not carry over.
- Pin: the fourth look — (a) open a row's menu, click another row's caption: the menu closes (and the
  caption does not unfold, if the catcher wins); (b) is already listed (no outline after a caption click).
- Fix if (a) or (b) fails: (a) `captionClicked` closes an open menu and does nothing else, as the catcher
  does (and `CaptionClickTests`' "changes the caption alone" check widened to that); (b) the caption takes
  the handle's road — follow the press in `mouseDown` (dequeue the drags and the release) so nothing else
  in the window ever sees it.

### [NIT] R2-4 · Sources/AmbientKit/Host/BrowserRules.swift:184-218 · the `rowHeight:` forms of `scrollToShow`, `rowIndex` and `panelClick` are now test-only

- The app calls only the pitch forms (PanelReorder.swift:174, :190); the old forms remain public, delegate,
  and are reached only from BrowserRuleTests (kept so no existing pin is edited). Two public spellings of
  one rule, one of them with no product caller and a doc naming the product's act (R2-1).
- Fix: say in each old form's doc that it is the pitch-alone form the pins read (or make them `internal`
  — the tests use `@testable import`).

### [NIT] R2-5 · small doc residues of round 1's fixes

- Sources/AmbientKit/Host/FirstOpen.swift:25-26: "or Ambient's own folder (`~/Library/Application
  Support/Ambient`) there at all" — F6 inserted the path but kept "there", the word F6 flagged.
- Sources/AmbientKit/Host/StateFile.swift:9: F7's insertion left one comment line of 168 columns in a block
  wrapped near 110.
- Sources/AmbientKit/Host/RowLift.swift:101-103 (`gestureGone`) and Sources/Ambient/PanelReorder.swift:97-99
  (`handlePressLost`): "the panel closed, or its Scenes tab went" — a third road reaches it, a release whose
  point cannot be placed (RowHandle.swift:75-77).

### [NIT] R2-6 · README.md:644-650 and AGENTS.md:53-56 · VX-531 is still told as pending

- "Traced by reading, not yet reproduced … The record and the live repro's arms" / "It is recorded, not yet
  reproduced": the live repro ran (Unit 0, five arms, none reproduced) and her S2-4 closed VX-531 as not
  reproducing on the present app, the log line kept. (Whole-phase context; not in this round's diff.)
- Fix: one sentence each: run live, five arms, not reproduced on the present app; the host's verdict line
  stays so a recurrence names its reason.

### [NIT] R2-7 · Tests/AmbientKitTests/SeasonRebuildTests.swift:343 · the test target builds with a warning

- `guard let p = plain as? any SeasonalScene else { continue }`: `type` is already `any SeasonalScene.Type`
  (:336), so the cast always succeeds and the compiler says so ("conditional cast from 'any SeasonalScene'
  to 'any SeasonalScene' always succeeds", in this reviewer's `swift test -c release` build); the
  `continue` is dead. Unit A's, not this round's diff; the fix session's "no warning" was `swift build`,
  which does not compile the tests.
- Fix: `let p = plain`.

## Round 1's findings, re-checked (each as disposed)

| # | Disposition | Re-checked |
|---|---|---|
| F1 | `remake` carries `pendingSeek ?? seek?.target` | FIXED. WebShow.swift:159-170 (the read at :166). Equivalent to the old `seeking`/`yearPhase()` read in every state but one: `pendingSeek` sits beside a live `seek` only while it is `.landing` (`go` and `restart` clear both, :238-251; `seekYear` parks only while `isDissolving`, :291-294), and there the newer ask now wins. `yearPhase()` untouched (:278-283). Pin `aRemakeWithASeasonAskedWhileATurnLandsStandsAtTheNewerAsk` (budget 1e9 engine, so each run-on lands in one step) red on old by reading; the engine twin green against the committed module (my run). The d.ts copies identical; `Web/js` and `Web/dist` loaders identical; `ambient.wasm` hashes 94e39a40…, as recorded, and no web-compiled source changed after `04d2332`. The stand-in already reads the last ask (`seekTo ?? year`, standin.ts:278) and the page lights `yearPhase()` (page.ts:246), so nothing on the page contradicts the new contract. |
| F2 | guard narrowed to the `.keyDown` case's body | FIXED. `handsItsKeysOn` (HandleTrackingTests.swift:192-199) is strictly stronger than the old regex (anything it accepts carries a `NSApp.sendEvent(next)` after the loop's read, which the old lazy match accepted); under the reviewer's deletion the case body (RowHandle.swift:86) holds no `sendEvent` → `readers == []`, red. R1's sentence in Unit C's record corrected in place. |
| F3 | the literal dropped, README `Ambient-<version>.dmg` | FIXED. The plist is still checked against `VERSION`; the road validates the format itself (`version_word`, bin/ambient:290-293); no other version literal in `Tests/`. |
| F4 | RowLift docs | FIXED (one residue: R2-5's third road). `panelKey`'s "mid-press" too. |
| F5 | `birdNoise` doc | FIXED. The four call sites (Murmuration.swift:563-564, Flight.swift:187-188) match the doc's slots and seeds. |
| F6 | README and `hasRun` doc | FIXED in README (:323-324, and :481); `hasRun`'s doc names the path, with R2-5's residue. |
| F7 | rail 2 and StateFile qualifier | FIXED (R2-5's line length). |
| F8 | AGENTS.md unknown command | FIXED; matches bin/ambient:945. |
| F9 | the bare remake destroyed | FIXED (engine.test.mjs, `bare` in the destroy loop). |

## Clean bill (checked and solid)

- Scope: nothing under an editor seam, custody/keychain code or Sync; the round's diff is Ambient's panel,
  web glue, tests and docs.
- Tests: `swift test -c release --filter 'CaptionFoldTests|ListPitchTests|CaptionClickTests|WebRemakeTests|
  HandleFollowsItsOwnPressTests|HandleTrackingTests|BrowserRuleTests|PanelHintTests'` →
  "Test run with 51 tests in 10 suites passed after 2.008 seconds" (load ~3–10). `node --test Web/test/`
  32/32; `node --test Web/playground/test/` 85 + 1 skipped (esbuild absent here). 913 `@Test` in the tree,
  the record's count; 904 + 9 new.
- `CaptionFold`: one open at a time; a second click or another caption folds; `extra` reset on every click
  and only the open row's measurement counts; NaN refused; `lifted` folds only its own row.
- `ListPitch`: `top`, `height` and `row(atY:)` traced — a point anywhere on the open row (k·h … k·h+h+extra)
  maps to k, below it shifts back by `extra`, past the last row nil; `extra` clamped finite and ≥ 0.
  With nothing open every old form (`rowIndex`, `scrollToShow`, `panelClick`) reduces to its old arithmetic
  exactly; `BrowserRuleTests.swift` has no diff over the whole phase.
- The measurement loop: `captionMeasured` publishes only on a change; no layout input reads `extra`, so no
  feedback; `onGeometryChange` sits before `.offset`, so a lift's travel never reads as a height; the toggle
  is unanimated, so no intermediate height is measured. `PanelModel` is made per panel open
  (HostPanel.swift:20), so "never saved, lasts as long as the panel" is true.
- `CaptionClickView`: the mouse-up acts only inside its bounds; a press that began elsewhere never sends it
  a mouse-up; the right button never reaches it (`Panel.handled`, Panel.swift:68-77); `CaptionClickTests`
  pins its bodies and `captionClicked`'s.
- The menu's place (`menuTop` with the pitch's top and height), the right-click's row and a moved row's
  scroll all read the same `pitch` (PanelModel.swift:141-143).
- The chip line: no test pinned the old words; face and accessibility hint say the same; README quotes it,
  PROVISIONAL.
- README's R line: true of R and of clips (README.md:159, "a fresh copy of the scene, from a fresh seed");
  no other sentence in README, AGENTS.md, the Web READMEs, `Sources/` or `bin/` says a seasonal scene
  starts at the top of its year.
- The stills folder is ignored (`.gitignore` `notes/*-screens/`).

## ROUND 2 DISPOSITIONS (the orchestrator, 2026-12-04)

No BLOCKER or MAJOR: **the ladder closes with this round.** Its fixes, with the fourth look's L4-1, go to one last fix session; as the final round's fixes they get the orchestrator's line-by-line check against each finding, and the screen items a fifth, short live look.

| # | Severity | Disposition |
|---|---|---|
| L4-1 (the fourth look) + R2-3(b) | MINOR, CONFIRMED on the screen | A click on a caption selects its row. R2-3(b) traced the likeliest road: the caption's mouse-up goes through `Panel.sendEvent` like any event, where the handle takes its whole press itself. Fix: the caption follows its own press in `mouseDown`, as the handle does, so nothing of the row hears it. Pin: the selection after a caption's press, red on old if reachable headless; the fifth look is its proof either way. |
| R2-1 | MINOR | CONFIRMED — the comments and README lines the C2 diff made untrue; reword in place, state reading 1 (a lift reads the pitch alone) and mark the three readings PROVISIONAL as the README marks its other provisional lines. |
| R2-2 | MINOR, SPECULATIVE | Pin FIRST as the confirm (the reviewer's `hitTest` in the handle column of an open row, through the stills instrument's hosting view). Red → the fix (the handle's minimum height = the row's pitch). Green → recorded as hollow, no fix. |
| R2-3(a) | MINOR, SPECULATIVE | Pin first if the hit test can be reached headless; otherwise the fifth look: with a row's menu open, a click on another row's caption must close the menu. If it does not, the fix: `captionClicked` closes an open menu and does nothing else, the source guard widened to allow exactly that. |
| R2-4 | NIT | CONFIRMED — the `rowHeight:` forms become `internal` (the tests use `@testable import`), their docs saying they are the pitch-alone forms the pins read. |
| R2-5 | NIT | CONFIRMED — "there at all"; the 168-column line rewrapped; the third way in named. |
| R2-6 | NIT | CONFIRMED — README and AGENTS.md say what is true of VX-531 now: five arms run at the first live look, none reproduced, closed; the `DECLINE` line kept. |
| R2-7 | NIT | CONFIRMED — the always-succeeding cast becomes `let p = plain`, so the test target builds without the warning. |

## THE LAST FIX SESSION'S BRIEF (round 2's fixes + L4-1, one implementer)

The table above, row by row, in its order. Each bug-class fix with its pin red on old by behavioural revert; each SPECULATIVE row pin-first. No existing assertion weakened. Evidence: `swift test -c release` and, from a clean build, no warning in the test target. Record: a `ROUND 2 FIXES — LIVE STATUS` section and closing record. Then the fifth live look (the orchestrator's): a caption click leaves no outline; with a menu open, a caption click closes it; the handle presses anywhere in an open row's handle column.

## ROUND 2 FIXES — LIVE STATUS (the last fix session's record; kept current in every commit)

**Not done by this session, and not to be:** nothing on the screen — no window shown, no stage claim, no GUI launch, no `bin/ambient on`, `install` or `release`. What only the screen can show is the architect's fifth live look.

| Piece | Status |
|---|---|
| L4-1 + R2-3(b) — a caption's click follows its own press in `mouseDown` (the drags and the release read from the app's own queue, as the handle does), so the release never passes through `Panel.sendEvent`; the pin red on old by behavioural revert (headless if the selection can be reached; else said plainly) | DONE (`9cf94a7`) — green; red on old by R8, and R7 still red on the new view (the results below). The selection itself CANNOT be reached headless: a scratch instrument (the panel's own sources over the built `AmbientKit`, the real `Panel` never ordered on screen) hands a made-up press to the panel's `sendEvent`, and AppKit delivers none of it to the views of a panel that is neither on screen nor key — the control, a click on a row's title (which selects on the screen), selects nothing, and the caption's own release never reaches it either; making the panel key needs the app active, which would take the front from whoever has it. So the committed pin is the source guard, and the fifth look is the proof |
| R2-1 — the comments and README lines C2 made untrue, reworded in place; reading 1 (a lift reads the pitch alone) stated; the three readings marked PROVISIONAL in the README | DONE (`b218e09`) — `ScenesTab.swift`'s header (rows one pitch tall but the open caption's row) and the row's comment (what reads the rows as drawn; a lift reads the pitch, reading 1, PROVISIONAL); `ThumbnailPlan.rowHeight`'s doc (every folded row; a lift reads the pitch alone); README's Scenes paragraph: what reads the drawn list, reading 1 stated, and the three readings — a drag past an open caption, a right-click on a caption, a double-click on one and a caption under a chip — each marked "(PROVISIONAL, hers)" as the README marks its others; "takes the press" now "follows the whole press to its release, as the handle does". `rowIndex`'s doc is R2-4's piece. Docs only |
| R2-2 — SPECULATIVE: the pin FIRST (a hit test in an open row's handle column, through a scratch instrument hosting `PanelView`); red → the handle's floor is the pitch; green → hollow, no fix | DONE — HOLLOW, no fix (the pin green on the tree as it stands, `b218e09`, and on `b687d09` before any of this session's changes). The instrument (scratch, never committed: `Panel`, `PanelModel`, `PanelReorder`, `SceneRow`, `ScenesTab`, `SettingsTab`, `ClipsTab`, `ClipStore`, `Thumbnails`, `Journal`, `ShowWindow`, `RowHandle`, `CaptionClick` compiled by path from the worktree over the release build's `AmbientKit.o`, a stand-in main; a `PanelModel` over the repo's `ambient.json` at the Pro's screen, 1728 × 1117 points at 2×, pitch 59; the real `Panel`, never ordered on screen, laid out; `hitTest` through the panel's frame view, as AppKit's own dispatch asks it). The reviewer's probe, 20 points above the open row's centre in the handle column: `RowHandleView(high-country)` (and `RowHandleView(valley)` on the folded row above) — green. The handle is not the glyph's height: SwiftUI gives it the row's whole content height. Scanned point by point down the column (x 27): a folded row, 59 tall, is the handle from top to foot; an open row — high-country and bonsai (69 tall, `extra` 10), city (82, `extra` 23) — is the handle over its whole content (57 and 70 points: from 6.5 to 62.5 and 6.5 to 75.5 below its top), and the open row's own padding, 6 points above and 6 below (`SceneRow`, `.padding(.vertical, captionOpen ? 6 : 0)`), is the row's (`PlatformGroupContainer`): a press there selects the row and lifts nothing. That residue is not what the finding named, and the disposed fix would not change it (a floor of 59 makes the open row's content 59 and the row 71, the two 6-point bands unchanged): recorded for the architect, not fixed |
| R2-3(a) — SPECULATIVE: with a row's menu open, does a click on another row's caption reach the caption? Pin first if the hit test can be reached headless; red → `captionClicked` closes an open menu and does nothing else; green → hollow | DONE — HOLLOW, no fix (the pin green before and after L4-1's fix: `656966b`'s sources and `4594725`'s). The hit test can be reached headless (the R2-2 instrument; AppKit's dispatch asks the panel's frame view `hitTest` for the view a press goes to). With no menu open, the point 12 points into each of the first six captions answers `CaptionClickView(<that row>)`; with Valley's menu open (`openMenu`, laid out), the same six points — Valley's own caption and the five below it — answer `NSHostingView<PanelView>`: the catcher, SwiftUI content over the list, wins the hit test, so the caption's view never sees the press, and `captionClicked` cannot run while a menu is open. The reviewer's hint — `RowHandleView` overriding `hitTest` beside SwiftUI's `.allowsHitTesting` — is about a modifier on the representable itself; content drawn over a representable, as the catcher is, takes the hit (measured above). What the catcher's tap then does on the screen (close the menu) is the fifth look's |
| R2-4 — the `rowHeight:` forms of `scrollToShow`, `rowIndex` and `panelClick` become `internal`, their docs saying they are the pitch-alone forms the pins read | DONE (`8a97c4e`) — the three `internal`, each doc "in the list read at its pitch alone (no caption open): the form the pins in `BrowserRuleTests` read", and the app's reading named (the pitch forms; a right-click's row through `ListPitch.row`) — R2-1's `rowIndex` line with it; the pitch form of `scrollToShow` now carries the what-for ("a row moved by the menu or the keys stays where she can see it"). No caller outside the tests (grep of `Sources/`); `BrowserRuleTests` unchanged (it imports `@testable`). `swift build -c release` complete, no warning; `swift test -c release --filter 'BrowserRuleTests\|CaptionFoldTests\|ListPitchTests\|CaptionClickTests\|PanelHintTests'`: 39 tests in 7 suites passed (load 1.8) |
| R2-5 — `FirstOpen`'s "there at all"; `StateFile`'s long line rewrapped; the third way into `gestureGone` and `handlePressLost` named | DONE (`61fb868`) — `Disk.hasRun`: "or Ambient's own folder, `~/Library/Application Support/Ambient`, existing at all"; `StateFile.swift`'s header paragraph rewrapped at the block's width, its words unchanged; `HandlePress.gestureGone` and `PanelModel.handlePressLost`: "without a release the handle could place (the panel closed, or its Scenes tab went, under it; or the release came with no point in the panel to read …)" — the third road, `RowHandle.swift`'s `.leftMouseUp` with no `panelPoint`. Comments only |
| R2-6 — README and AGENTS.md say what is true of VX-531 now | DONE (`8cda690`) — README's VX-531 section: the decline as read from the rules, then the first live look (2026-12-03): five arms named, each brought the show up, closed as not reproducing on the present app, the one road not run (a login with no GUI lineage) named, the `DECLINE` line kept so a recurrence names its reason, the two records. AGENTS.md's paragraph the same in brief (its "(exit 1)" kept as it was). Docs only |
| R2-7 — `let p = plain`; a clean build of the test target with no warning | DONE (`5e7dd86`) — `SeasonRebuildTests.swift:343`, `guard let p = plain as? any SeasonalScene else { continue }` → `let p = plain` (the dead `continue` gone; nothing else in the test changed). Before: the incremental `swift test -c release` at 05:24 printed `SeasonRebuildTests.swift:343:41: warning: conditional cast from 'any SeasonalScene' to 'any SeasonalScene' always succeeds`. After, from a clean scratch path (every target and the test target compiled from nothing, testable imports as `swift test` makes them): `swift test -c release --scratch-path <scratch> --list-tests` — `Build complete! (173.98 sec)`, exit 0, no compiler warning in the log (its one `warning:` line is the CLI's own, "'--list-tests' option is deprecated"); 914 tests listed (load 1.8 → 2.8). (`swift build -c release --build-tests` alone cannot compile this test target in release: without testable imports its `@testable import AmbientKit` does not resolve) |
| The whole `swift test -c release`, at the END | DONE — on `5e7dd86`'s tree: `✔ Test run with 914 tests in 92 suites passed after 37.807 seconds.`, 0 failed, no warning in the log (load 2.4 → 3.5); 913 before this session, 1 new (`theCaptionFollowsItsOwnPressToItsRelease`) |
| `Web/dist` | Untouched — no change reached what the module compiles (`git diff --name-only b687d09` names no file under `Web/`; `Web/build.sh` leaves out `Sources/AmbientKit/Host/`, and the app's sources and the tests are not in it), so no rebuild and no node run |

**The reverts, named before they run** (each on a committed tree; the restore is `git checkout -- <the files>`, then `git status --short` and `git diff` empty, then the pin green again; R1–R7 are earlier units', so these continue at R8):
- **R8 — the caption's release left to the window, as before L4-1.** `Sources/Ambient/CaptionClick.swift` as it was at `b687d09` (`git show b687d09:Sources/Ambient/CaptionClick.swift`): an empty `mouseDown`, the click made in `mouseUp`. Expected red: `CaptionClickTests.theCaptionFollowsItsOwnPressToItsRelease` at its `nextEvent`, `dequeue`, release-is-the-click and bounds lines; `theCaptionsClickReachesNothingElse` at its empty-`mouseUp` line. Then R7 again on the new view (`super.mouseDown(with: event)` as the first line of the new `mouseDown`): expected red at the `super.` door line.

**The reverts' results** (`swift test -c release --filter …`, the load as `uptime` gave it):
- **R8** (load 3.2): `✘ Test run with 2 tests in 1 suite failed after 0.001 seconds with 5 issues.` — `theCaptionFollowsItsOwnPressToItsRelease` at `CaptionFoldTests.swift:174` (`down.contains("NSApp.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]")`), `:175` (`dequeue: true`), `:177` (the release is the click), `:179` (only let go over the caption); `theCaptionsClickReachesNothingElse` at `:188` (`up` not empty: the click made in `mouseUp`, the release left to the window). Restored: `git status --short` empty, `git diff` 0 bytes.
- **R7 on the new view** (`super.mouseDown(with: event)` first in the new `mouseDown`): `✘ Test run with 2 tests in 1 suite failed after 0.001 seconds with 1 issue.` — `theCaptionsClickReachesNothingElse` at `:192`, the door check (`super.`). Restored: `git status --short` empty, `git diff` 0 bytes; then `✔ Test run with 9 tests in 3 suites passed after 0.001 seconds.` (`CaptionClickTests`, `CaptionFoldTests`, `ListPitchTests`; load 3.0).

## ROUND 2 FIXES — CLOSING RECORD (2026-12-04)

**Not done by this session, first:** nothing on the screen — no window shown, no stage claim, no GUI launch, no `bin/ambient on`, `install` or `release`. L4-1's selection could not be reached headless, so its proof is the fifth look. R2-2 and R2-3(a) are HOLLOW (their pins green on the old tree) and were not fixed. `Web/dist` is untouched: no change reaches what the module compiles (`git diff --name-only b687d09` names no file under `Web/`, and `Web/build.sh` leaves out `Sources/AmbientKit/Host/`, the app's sources and the tests). Existing tests changed: two — `CaptionClickTests.theCaptionsClickReachesNothingElse` (L4-1, said exactly below) and one line of `SeasonRebuildTests` (R2-7); no assertion weakened.

**Per finding (the fix · its pointer · its pin · red on old):**
- **L4-1 + R2-3(b) — a click on a caption also selected its row (the fourth live look).** The traced road (R2-3(b)): the caption's view returned from its mouse-down and let the release go through `Panel.sendEvent` → `NSWindow.sendEvent`, where the row's own tap can see it; the handle never let its press out. Fix (`9cf94a7`): `CaptionClickView.mouseDown` follows the whole press as the handle does — `NSApp.nextEvent(matching: [.leftMouseDragged, .leftMouseUp], …, inMode: .eventTracking, dequeue: true)` until the release, the click made there only when let go over the caption with the panel still up; a key pressed meanwhile waits in the queue for the release; `mouseDragged` and `mouseUp` stop whatever reaches them. Pin: `CaptionClickTests.theCaptionFollowsItsOwnPressToItsRelease` (new, a guard over the source) and `theCaptionsClickReachesNothingElse` (changed). **What changed in the existing test, and why:** it asserted `mouseDown`'s body empty and the click (`model.captionClicked(name)`) in `mouseUp` — the very shape L4-1 showed leaking; now `mouseUp`'s body must be empty (a release that reaches it stops), and the click and the press's reading are required in `mouseDown` by the new test. The door list (`super.`, `nextResponder`, `select(`, `onPlay`, `toggleMenu`, `openMenu`, `onNext`, `handle`, `press`, `sendEvent`) still runs over all three bodies, the empty-`mouseDragged` check, `captionClicked`'s body (`captions.clicked(name)` alone) and the row's overlay check are unchanged: nothing the old test refused is accepted now. **Red on old — R8** (the view as at `b687d09`): `✘ … 2 tests in 1 suite failed … with 5 issues` at `CaptionFoldTests.swift:174`, `:175`, `:177`, `:179` and `:188`; **R7 on the new view** (`super.mouseDown` first): red at `:192` (the `super.` door). Both restored, `git diff` 0 bytes, green. **The selection itself cannot be reached headless:** a scratch instrument (below) hands a made-up press to the real `Panel`'s `sendEvent`, and AppKit delivers none of it to the views of a panel that is neither on screen nor key — its control, a click on a row's title (which selects on the screen), selects nothing, and on the old tree the caption's own release does not reach it either; making the panel key needs the app active, which takes the front from whoever has it. The fifth look is the proof.
- **R2-1 — comments and README lines C2 made untrue.** `b218e09` (`ScenesTab.swift`'s header and the row's comment; `ThumbnailPlan.rowHeight`'s doc; README's Scenes paragraph: what reads the rows as drawn — a right-click's row, the menu's place, a moved row's scroll — and that a lift reads the pitch alone, reading 1 stated; the three readings — a drag past an open caption, a right-click on a caption, a double-click on one and a caption under a chip — each "(PROVISIONAL, hers)"), with `rowIndex`'s line in `8a97c4e`. Docs only.
- **R2-2 — the handle's hit area in an open row — HOLLOW, no fix.** The pin, the reviewer's own (the instrument, `hitTest` through the panel's frame view 20 points above the open row's centre in the handle column): `RowHandleView(high-country)` on the open row and `RowHandleView(valley)` on the folded row above — green on `b687d09`'s sources and on `b218e09`'s. SwiftUI gives the handle the row's whole content height, not the glyph's: scanned point by point (x 27), a folded row (59) is the handle top to foot; an open row is the handle over its content — high-country and bonsai (69 tall, `extra` 10) from 6.5 to 62.5 points below the row's top, city (82, `extra` 23) from 6.5 to 75.5 — and the open row's own vertical padding (`SceneRow`, 6 points above and 6 below when open) answers the row (`PlatformGroupContainer`). **The residue, for the architect:** a press in those two 6-point bands of an open row's handle column selects the row and lifts nothing. It is not the finding's mechanism, and the disposed fix would not change it (a floor of 59 makes a 57-point content 59 and the row 71; the bands stay).
- **R2-3(a) — a caption clicked while a row's menu is open — HOLLOW, no fix.** The pin (the instrument's `hitTest`): with no menu, the point 12 points into each of the first six captions answers `CaptionClickView(<that row>)`; with Valley's menu open, the same six points answer `NSHostingView<PanelView>` — the catcher, SwiftUI content over the list, takes the hit, so the caption's view never sees the press and `captionClicked` cannot run while a menu is open. Green before and after L4-1's fix. What the catcher's tap then does (close the menu) is the screen's.
- **R2-4** — `8a97c4e`: the `rowHeight:` forms of `scrollToShow`, `rowIndex` and `panelClick` `internal`, each doc "in the list read at its pitch alone (no caption open): the form the pins in `BrowserRuleTests` read", the app's reading named. No caller outside the tests; `BrowserRuleTests` unchanged.
- **R2-5** — `61fb868`: `Disk.hasRun`'s folder said exactly ("existing at all"); `StateFile.swift`'s header rewrapped, its words unchanged; `gestureGone` and `handlePressLost` name the third road (a release with no point in the panel to read). Comments only.
- **R2-6** — `8cda690`: README's VX-531 section and AGENTS.md's paragraph say what is true now — run live at the first live look in five arms (named), not reproduced, closed; the road not run named; the `DECLINE` line kept so a recurrence names its reason.
- **R2-7** — `5e7dd86`: `let p = plain`. Before: `SeasonRebuildTests.swift:343:41: warning: conditional cast from 'any SeasonalScene' to 'any SeasonalScene' always succeeds` (the incremental `swift test -c release`, 05:24). After, from a clean scratch path: `swift test -c release --scratch-path <scratch> --list-tests` → `Build complete! (173.98 sec)`, exit 0, no compiler warning (the log's one `warning:` is the CLI's "'--list-tests' option is deprecated"), 914 tests listed.

**The instrument (scratch, in the session's scratch folder, never committed):** the panel's own sources compiled by path from the worktree — `Panel`, `PanelModel`, `PanelReorder`, `SceneRow`, `ScenesTab`, `SettingsTab`, `ClipsTab`, `ClipStore`, `Thumbnails`, `Journal`, `ShowWindow`, `RowHandle`, `CaptionClick` — over the release build's `AmbientKit.o`, with a stand-in main: the app's activation policy `prohibited`, a `PanelModel` over the repo's `ambient.json` (her own config never read) at the Pro's screen (1728 × 1117 points at 2×; pitch 59, as the stills had it), the real `Panel` built over a borderless stand-in show window, neither ever ordered on screen, both framed far off every display; laid out; `hitTest` asked of the panel's frame view, as AppKit's dispatch asks it; made-up presses handed to `Panel.sendEvent` with the release queued first.

**Evidence:**
- The whole `swift test -c release` at the END, on `5e7dd86`'s tree: `✔ Test run with 914 tests in 92 suites passed after 37.807 seconds.`, 0 failed, no warning (load 2.4 → 3.5); 913 before this session, 1 new.
- The clean compile: above (R2-7).
- `Web/dist`: unchanged (no file under `Web/` in `git diff --name-only b687d09`).

**What only the screen can show (the fifth look, the architect's):**
1. A click on a caption unfolds it and leaves no outline on its row (L4-1); a second click folds it, no outline. Then a click on another row's title outlines that row (nothing of the caption's press left over). A key held while a caption is pressed acts after the release.
2. With a row's menu open, a click on another row's caption closes the menu and does not unfold the caption (R2-3(a), hollow headless).
3. The handle in an open row: a press and drag on the ≡ column lifts the row anywhere over its content — from about 6 points below the open row's top to about 6 points above its foot; a press in the top or bottom 6 points selects the row and lifts nothing (R2-2's residue, not fixed).
4. Unchanged and worth one glance: scrolling with the pointer over a caption; a right-click below an open caption opens that row's menu; a drag past an open caption.

**Flags for the architect:**
1. R2-2's residue (the open row's 6-point padding bands are the row's, not the handle's). If the whole column should be the handle, the roads are (a) leave it — the glyph and the row's whole content are the handle; (b) the handle's hit area as an overlay of the whole row at its leading edge, so it spans the row's drawn height in every state. Not built: the finding as written is hollow and the disposed fix would not reach it.
2. The L4-1 pin is a guard over the source; nothing headless reaches what the window does with a press. The fifth look is the only behavioural proof.
3. `Sources/Ambient/Host.swift`'s VX-531 comment still explains the decline as read from the rules ("from a background shell … it can be declined"); R2-6 named README and AGENTS.md, which now say what the live look found. Left as it is.
4. `swift build -c release --build-tests` cannot compile this test target (its `@testable import AmbientKit` needs testable imports, which `swift test` turns on), hence the `--list-tests` road for the clean compile.

## ROUND 2 FIXES — THE ARCHITECT'S LINE-BY-LINE CHECK (2026-12-04; the final round's fixes, which no later round reads)

Read against each finding, in the diff `b687d09...654f816` (ten files, 89 in and 49 out):

- **L4-1 + R2-3(b)** — `Sources/Ambient/CaptionClick.swift`: `mouseDown` now follows the whole press, reading `.leftMouseDragged` and `.leftMouseUp` from the application's queue in `.eventTracking` and dequeuing them, and makes the click only on a release over the caption with the panel visible; `mouseDragged` and `mouseUp` are empty. That is the handle's shape and it closes the road R2-3(b) traced (the release left to the window). Keys are not taken (`.keyDown` is not in the mask), so a key pressed mid-press waits, as the header says. The changed existing test (`theCaptionsClickReachesNothingElse`) is inverted exactly where the mechanism moved — `mouseUp` must now be empty where `mouseDown` was — and refuses nothing it refused before; the new guard `theCaptionFollowsItsOwnPressToItsRelease` requires the queue read, the dequeue, no key mask and the click inside the bounds check. A source guard only, as the session says: the screen is its proof (the fifth look).
- **R2-1** — the comments in `ScenesTab.swift`, `ThumbnailPlan.swift`, `BrowserRules.swift` and the README's Scenes paragraph now say which reads use the list as drawn and that a lift reads the pitch alone; the three readings are marked "(PROVISIONAL, hers)". Matches the disposition.
- **R2-2 and R2-3(a)** — HOLLOW by their pins, which were green on the old code: the handle spans the open row's content (6.5 to 62.5 points of a 69-point row), and with a menu open the menu's catcher takes the press before any caption. Not fixed, rightly. The leftover the session found — the open row's own 6-point padding at top and bottom selects instead of lifting — is ACCEPTED as is (its option (a)); it is the same behaviour a folded row's padding has never had only because a folded row's handle is framed to the pitch. Listed, not owed.
- **R2-4** — the three `rowHeight:` forms are `internal` with docs naming them the pins' pitch-alone forms; `BrowserRuleTests` (with `@testable import`) unchanged.
- **R2-5, R2-6** — comments and the README/AGENTS.md VX-531 lines read; true. The session's flag 3 (`Host.swift`'s VX-531 comment describes the decline as read from the rules) — ACCEPTED as is: the comment describes the mechanism, which still stands; the ticket's closure is the README's to say.
- **R2-7** — `let p = plain`; the suite now compiles with no warning.

**The architect's own run:** `swift test -c release`: **914 tests in 92 suites passed**, no warning (load 2). `Web/dist` unchanged (`94e39a40…`).

## THE QUIET-MACHINE FIGURE (2026-12-04, load 1.7–3.5 — the one owed since Unit A's W3)

`AMBIENT_REBUILD_BENCH=1 swift test -c release --filter rebuildBench`, the Mac's own rebuild of the valley (a new Director standing at the season plus its first frame), median (max) in ms:

| season | 576 × 373 | 864 × 559 |
|---|---|---|
| spring | 9.8 (10.7) | 20.4 (21.8) |
| summer | 22.0 (22.9) | 27.4 (49.0) |
| autumn | 22.8 (34.7) | 48.4 (74.8) |
| winter | 9.0 (9.5) | 17.8 (18.3) |

Summer and autumn both cost about twice spring and winter; the worst, autumn at 2 points a pixel, stays inside one frame at 12 fps (83 ms). VX-1224 carries it. The module's own quiet figure was not taken (its scratch instrument is not in the repo); the earlier under-load table stands for the web, and VX-1224 is the place for a quiet one.

## THE FIFTH LIVE LOOK (2026-12-04 05:45:29–05:46:16, the Pro, the coordinator's GO, claim `vx-1152`)

The worktree's own bundle (build 1136, ad-hoc, from `654f816`'s sources) opened by the icon door with `--allow-claimant vx-1152` and a scratch `--user-config` (`{}`), the valley, the panel with Tab. Every check the last fix session named:

| Check | What the screen showed |
|---|---|
| A click on a caption unfolds it and leaves NO outline on its row (L4-1) | **FIXED.** Bonsai's caption unfolded to its whole summary; no row was outlined; nothing in the log. |
| A second click folds it, still no outline | **HOLDS.** Folded; no outline. |
| The control: a click on another row's title outlines that row | **HOLDS.** Tea garden outlined. |
| With a row's menu open, a click on another row's caption closes the menu and does not unfold that caption (R2-3(a)) | **HOLDS** (hollow, as its pin said). Wildflowers' "…" opened its menu; a click on City's caption closed the menu; City's caption stayed folded. |
| A press in an open row's handle column lifts it (R2-2) | **HOLDS** (hollow, as its pin said). With Bonsai's caption open, a press near the top of its handle column: `LIFT    bonsai lifted` (the row's own caption folded on the lift, as ruled); a raw Esc with the button down: `LIFT    key 53 down during the press`, `LIFT    bonsai put back (esc)`; the release landed nothing; the scratch config still `{}`. |

**Afterwards:** `bin/ambient off`, the stage released; `ambient status` OFF, no Ambient process, no state file, the terminal in front; her `~/Library/Application Support/Ambient/` unchanged. That closes the screen work of this run.

## THE CLOSEOUT (2026-12-04, morning, before her return)

- The record's status line and FOR A LATER READER section written; the handoff `notes/vx-1152-handoff.md` (her checklist first, the VX-1213 kickoff, the tickets filed).
- The PR into `main` opened as a DRAFT and NOT merged: her words gate it (the handoff's checklist), and the README's download link goes live with it.
- The board: the members and the umbrella moved to In Review (Done rides the merge); VX-531 closed at her word; VX-1213 and VX-1224 filed and triaged; VX-1143 reopened as the Ambient residual umbrella holding VX-1224.
- Not applied here: Variorum's own comment-trimming rule (that repo's CLAUDE.md); this repo keeps its own comment style, and both ladder rounds checked for comments the diff falsified.
- Kept until the merge (her closeout rule deletes run evidence only once the PR has merged): the gitignored stills folders under `notes/`, the session's scratch instruments, this worktree and its branch.

