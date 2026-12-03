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

## The ledger

| # | Item | Status |
|---|---|---|
| 1 | Preflight, the survey, the worktree and branch, this plan | DONE 2026-12-03 |
| 2 | Sitting 1: D1–D4 asked and RULED (all recommended options) | DONE 2026-12-03 |
| 3 | The stage coordinator (dec3) told of the effort and its forecast | DONE 2026-12-03 — acknowledged; both live looks logged as early requests, the post-merge install logged as hers to call. Claims are made with Variorum's `Tools/stage` by its absolute path, only on dec3's GO |
| 4 | Unit 0 — the first live look (VX-531) | NOT STARTED |
| 5 | Unit A — the season survives a rebuild | NOT STARTED — brief owed after sitting 1 |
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
