# VX-1152 — Ambient for everyone

**STATUS: OPEN — BUILDING since 2026-12-03. Sitting 1 ruled D1–D4 (below); the units run one at a time in the ledger's order.**

Branch `vx-1152-ambient-for-everyone` · worktree `~/dev/ambient-wt/vx-1152` · PR `VX-1152: …` into this repo's `main`. The site page (VX-1154) and the site's half of VX-1155 land in the site repo on a branch and PR of their own. Ticket: VX-1152 on the VX board, an umbrella; its members are its sub-issues. Written as public copy from the first line: this file ships with the repo.

## FOR A LATER READER

Written at the closeout. Until then, read this file whole.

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
2. **The same class on the Mac, found by reading — she has not reported it there.** "Here" in her report was most likely this repo's `Web/playground/` page, which she was looking at that day. The Mac app has one act that rebuilds the picture: a new pixel size in Settings ▸ Picture (`Host.rebuildPicture` → `Director.rebuilt(size:config:seed:)`), which by design starts the scene on screen afresh from a new seed (R-997-9) — and so from the start of its year. The architect's reading: it is the same bug, and it is fixed the same way. A pixel-size change keeps the season; the fresh seed otherwise stands; **R** ("the scene afresh … a seasonal scene from the start of its year") is unchanged, because R is the act that asks for a new beginning.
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
- The Mac: `Host.rebuildPicture` → `Director.rebuilt(size:config:seed:)` → the scene on screen built afresh from a new seed, and so from the start of its year. She has not reported the Mac; it is the same class and is fixed here by the architect's ruling.
- Six scenes keep a year on the Mac (valley, high-country, bonsai, tea-garden, wildflowers, city); five of them are on the web. What knows how to read and place each one's year today lives web-side, in `WebYear`.

**The rules the fix must meet (the architect's; these are not the implementer's to trade away):**
1. **The year's phase is the contract.** After a rebuild the scene stands at the phase it stood at before, for every scene that keeps a year, at every size the scene supports. While a turn of the year is under way (`seekYear`), the phase carried is the one being turned to.
2. **No picture of another season is ever shown.** Building the new show at the start of its year and then turning it to the phase in sight is still the bug, smaller. The new picture first appears at the carried phase; until it can, the old picture stays (the page already stretches the old picture to cover the box; the Mac swaps in one transaction).
3. **Everything else about a rebuild stays as it is.** The Mac still builds from a fresh seed and still carries the cursor, the queue and the history; a scene she has just turned off is still not brought back. **R** still begins the scene afresh from the start of its year: R asks for a new beginning, a new size does not. `go`, `next`, `prev`, a dissolve between scenes: unchanged.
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

## The ledger

| # | Item | Status |
|---|---|---|
| 1 | Preflight, the survey, the worktree and branch, this plan | DONE 2026-12-03 |
| 2 | Sitting 1: D1–D4 asked and RULED (all recommended options) | DONE 2026-12-03 |
| 3 | The stage coordinator (dec3) told of the effort and its forecast | DONE 2026-12-03 — acknowledged; both live looks logged as early requests, the post-merge install logged as hers to call. Claims are made with Variorum's `Tools/stage` by its absolute path, only on dec3's GO |
| 4 | Unit 0 — the first live look (VX-531) | NOT STARTED |
| 5 | Unit A — the season survives a rebuild | BRIEFED 2026-12-03 — the implementer's first session runs steps 1 and 2 and returns with its proposal |
| 6 | Unit B — the command road | NOT STARTED |
| 7 | Unit C — the panel | NOT STARTED |
| 8 | Unit D — the heavy scenes | NOT STARTED |
| 9 | Unit E — the download | NOT STARTED |
| 10 | Unit F — the site | NOT STARTED |
| 11 | The second live look (the season at a new pixel size, VX-1042's walk, the panel's visible text, the first open, the image's window) | NOT STARTED |
| 12 | The ladder | NOT STARTED |
| 13 | The attended tail: the release run, the upload, the installs, the site deploy | HELD for her word |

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
| Step 3 (the fix) | NOT-STARTED — waits for the architect's ruling, to land in this file |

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

