# VX-1140 — ready the repo for open source

**STATUS: CLOSED 2026-12-02 — built, two-round ladder clean, merged to main. The flip (the section "The flip") is HELD for her explicit word; the handoff is `notes/vx-1140-handoff.md`.**

Branch `vx-1140-open-source` · worktree `~/dev/ambient-wt/vx-1140` · PR `VX-1140: …` into this repo's `main`.
Ticket: VX-1140 on the VX board (In Progress). Written as public copy from the first line: this file ships with the repo.

## FOR A LATER READER (written at the 2026-12-02 closeout)

**What this effort was.** Her ask (2026-12-01, verbatim below): one repo she can send people, holding Ambient as it is plus the website portion, with the agent door explained for people who are not her. Everything shipped on this branch; **the repo is NOT yet public — the flip (the section "The flip", as amended by round 1) runs only at her explicit word.**

**What shipped, one pointer each.**
- **The playground page, ported:** `Web/playground/` — the site's page TS carried byte-close (copy commit `305e7f3`, adaptations `79477e2`), a committed plain-HTML page built by `Web/playground/build.sh` (esbuild pinned in `Web/tools/package.json`), the engine loaded in place from `Web/dist`, default title "ambient", the corner linking to the public repo address (her F2/F3 ruling). `Web/playground/README.md` maps the site's paths and the divergences.
- **The public-readiness pass:** the home-path sweep (29 lines, `4ee7cd6`); `LICENSE` (MIT, her D2); `AGENTS.md` (the generalized agent door — the command contract, the claim convention, the safety story, the paste-ready block; her D4: the `~/.variorum/` paths documented, not moved); the README's "New here?" paragraph and the five PR-#8 passages in the merged present (`6e392cf`); the pre-push guard `bin/githooks/` + `bin/install-githooks` (gitleaks + the private list + identity checks over exactly what a push would publish, exclusion by the remote's LIVE advertisement — never tracking refs — failing closed; suite `bin/githooks/test.sh`, 48 cases).
- **Her rulings by id:** D1 fresh public repo · D2 MIT · D3 the page ported in · D4 paths documented — and the sitting's later calls: corner links to the repo, no pill; Google Fonts kept; the Colorado/Rome lines and the usage-budget lines KEPT in the records; the planets' secret PUBLISHED; `legacy/variorum-Tools-ambient.sh` DELETED.
- **The ladder:** round 1 (opus-reviewer) 1 BLOCKER · 2 MINOR · 6 NIT — the BLOCKER was the guard trusting remote-tracking refs, which would have let an old clone push the whole private history at the public repo after the flip and say "clean"; reproduced, fixed by asking the remote itself (`held_commits`, `d537c7b`), and the flip checklist amended (old clones repoint BEFORE the rename; fresh clones after; seed author+committer noreply; the verification re-run in the repointed shape). Round 2 (fresh opus-reviewer): all nine round-1 fixes confirmed FIXED; 1 new MINOR (a clone behind its remote over-refuses — fixed by naming `git fetch` as the remedy, `7fd63a9`) + 4 NIT, all fixed; no round 3 earned. Every bug-class fix carries a revert-verified red pin.
- **Evidence that matters:** guard suite 48/48 (and 48/48 under `GIT_SSH_COMMAND=false`); page tests 82/82; engine 26/26; `swift test -c release` 834/77 at `fdb5fba` (after the last Swift/`bin/ambient` change; round-2 fixes touched only `bin/githooks/` and docs); a stranger's fresh clone built and passed whole; headless-Chrome walk 27/27 rows over every scene, seasons, `?title=`, a phone, reduced motion, wrong wasm Content-Type; gitleaks clean over history and tree; the home-path grep 0.
- **Open items:** THE FLIP (hers — the amended checklist in "The flip"); the riders question (VX-531 · VX-1042 · VX-1043 · VX-1044, offered, unanswered); the two Low tickets born at this closeout (the command road's option ergonomics; `--stage-dir` through `bin/ambient on`); the optional overrule on the `Tests/Fixtures/README.md` provenance note; the one-line public-address pointers in the site repo and Variorum, each at her word, after the flip.

Everything below this section is the effort's working record, verbatim.


## Her ask (2026-12-01, verbatim)

> "I want to talk about what it would take to get Ambient ready for open sourcing / release. I know that there's some changes made to the stargazing.tech version of it, but I basically want to be able to send people a repo with both ambient as it is, and the website portion (not sure if it's different, if it could be copied in, or whatever). maybe some explanations added to ambient for how I have my claude pull it up when I'm working / take it down when I'm not (like stage coordinator), but perhaps generalized for use to other people. what are we looking at to make that useful? you can make a ticket for this, standard /architect-phase discipline. I know the debug store is on something right now for me to look at - I'll resume that work soon and get that finished and released, that will be in a different session). this session is just focused on the Ambient work cleanup."

Session fences from the ask: the Variorum debug store is mid-look for her and is not touched; no stage claim is needed (everything here is headless — repo work, docs, `swift build`, the Web build, headless Chrome for any page check).

## The survey (2026-12-01, orchestrator's own reading — the facts the decisions rest on)

1. **The repo is already its own, and already on GitHub — private.** `lduarte-io/ambient`, 627 commits from a clean seed ("the stage ambient as it stood in Variorum"). The engine for the web ALREADY lives here (`Web/`): the site only copies `Web/dist` (`scripts/playground-engine.mjs` in the site repo). Nothing of Ambient's is forked on the site side.
2. **The playground PAGE lives only in the site repo.** `src/scripts/playground/` (~3,400 lines of plain TypeScript, no framework), three thin Astro wrappers (`playground.astro`, `PlaygroundLayout.astro`, `PlaygroundRow.astro`), `src/data/playground.json` (the title "planet lillian" is config, and the page already takes `?title=`), and its node tests. The TS is portable; the Astro wrappers are small.
3. **The history carries her personal email.** Every ambient commit's author is her personal address, where the public Variorum repo's commits use the GitHub noreply address. Flipping this repo public as-is publishes it 627 times. Rewriting authors changes every SHA — and the notes cite commit SHAs by hand, so a rewrite silently breaks the record's references.
4. **gitleaks is clean over the whole history** (523 commits scanned, no leaks), and her email appears nowhere in file CONTENT. But ~10 notes files carry absolute home-directory paths (`/Users/<her-login>/…`), which the Variorum OSS pass (VX-751/VX-988) scrubbed to `~`-form as a rule. No pre-push guard is installed in this repo's clones (Variorum's `Tools/install-githooks` pattern).
5. **No LICENSE file.** Variorum chose AGPL-3.0; nothing is chosen here.
6. **The README needs a freshness pass**: five passages still say "once Variorum's PR #8 merges" (it merged 2026-11-24); the stranger-shaped install story (clone + `bin/ambient install`) exists and looks right but has never been walked by a stranger; nothing in the repo explains the agent/coordinator pattern to someone who is not her.
7. **The agent door is already general in mechanism, Variorum-named in its paths.** `bin/ambient on` (idle-gated, claim-gated) / `off` / `status` / `next` / `scene` / `queue` is the whole contract an agent needs; `--stage-dir` already points the claim watch anywhere; but the state/log/ask files are hardcoded under `~/.variorum/`, and Variorum's `Tools/stage` hook reads `~/.variorum/ambient.state` — so changing the default path is a cross-repo lockstep, while documenting it costs nothing.
8. **Open Ambient tickets that could ride** (all Low): VX-531 (activation declined from a background shell — open since October, not reproduced), VX-1042 (Esc on a lifted row), VX-1043 (panel tooltips), VX-1044 (heavy scenes at 16×/32×). This effort is docs/packaging; riders are hers to seat.

## Decision points (sitting 1 — her rulings land here verbatim)

- **D1 — the public shape.** (a) Fresh public repo seeded from the current tree, taking the `ambient` name; the private repo renames to an archive and freezes (the Variorum flip precedent: her email stays out of the published history, notes' cited SHAs keep resolving in the archive). (b) Flip the existing repo public as-is (full history, personal email published). (c) Rewrite authors then flip (SHAs change; the notes' cited SHAs break). **RULING (2026-12-01, sitting 1, chosen from the presented options): (a) — fresh public repo.**
- **D2 — the license.** (a) MIT (friendliest for an app people build themselves and a wasm engine people may embed). (b) AGPL-3.0 (matches Variorum). (c) Apache-2.0. **RULING (2026-12-01, sitting 1): (a) — MIT.**
- **D3 — the website portion's home.** (a) Port the playground page into this repo (`Web/` gains the page: the site's playground TS copied in, the three Astro wrappers replaced by a plain HTML/CSS shell, the default title made generic, its node tests carried where they apply; the site keeps its own copy and the two may drift — the page is finished, so drift is slow). (b) A smaller fresh demo page written for the repo (loads `Web/dist`, scene strip, pointer play; less to maintain, less of the real experience). (c) Engine-only: ship the contract (`Web/README.md`) and point at the live playground as the demo. **RULING (2026-12-01, sitting 1): (a) — port the playground page in.**
- **D4 — the `~/.variorum/` paths.** (a) Document-only: the paths stay; the agents doc names them and why (zero risk; her two Macs and the Variorum hook untouched). (b) A configurable home (env var) defaulting to `~/.variorum` unchanged — a follow-up-sized change with tests. (c) Move the default to `~/.ambient` — a Variorum lockstep, not this effort's. **RULING (2026-12-01, sitting 1): (a) — document only.**

All four rulings were taken through the sitting's question dialog, each the recommended option; no free-text notes rode the answers.

Defaults taken unless she says otherwise: the notes stay in the public repo after the sweep (the Variorum precedent — the records are part of what is being shared); the voice of the README stays its own; the flip itself (creating/renaming GitHub repos, the push that publishes) executes only at her explicit word, as Variorum's did.

## Acceptance units (shaped after the rulings; sized per `notes/PhaseSizingGuidance.md`'s spirit)

- **Unit 1 — the public-readiness pass** (one implementer batch). The privacy sweep (home paths to `~`-form; a public-copy read-through of notes/ and README; gitleaks + the private-token list over what would publish; the pre-push guard installed per clone), the README freshness pass (the five stale PR #8 passages; the stranger install story verified by a fresh-clone build in a scratch folder), LICENSE per D2, and the agents doc per D4 — a short standalone page (AGENTS.md or a README section) that explains, for someone who is not her: what the command road is, the idle gate, the claim convention (`HOLD:`, `--stage-dir`), what makes it agent-safe (no event taps, quits when another app takes the keyboard, Esc always ends it), and a paste-ready instruction block for their own agent. Evidence: the fresh-clone build succeeds; the sweep greps come back empty; `swift test -c release` green; the doc read whole at the next sitting.
- **Unit 2 — the web portion per D3** (one implementer batch if (a) or (b)). Evidence: the page served locally runs every scene under headless Chrome plus a by-eye look; its node tests green; `Web/build.sh` untouched or still green.
- **The flip** — held for her word at closeout: create/rename per D1, push, verify the public clone builds, then the one-line pointers (the site repo's copy-in script comment; Variorum's `Tools/ambient` comment) as tiny follow-ups where she wants them.

Cast (CLAUDE.md's standing default, hers to redirect at this sitting): Fable orchestrates and holds the mandate; Opus implements each unit; cold review by `opus-reviewer` (no editor seam, no custody, no `Sync/`); one ladder over the combined diff.

## UNIT A BRIEF — the playground page, ported in (one implementer session; D3a)

**Goal.** This repo gains the full-page playground as its own servable page, so a clone holds the whole experience — the Mac app, the engine, and the page — with no framework and no site.

**Sources (READ-ONLY — the site repo is another project's; nothing there is edited, committed or built by this batch):**
- `~/dev/stargazing.tech/stargazing-tech/src/scripts/playground/*.ts` — the page's behaviour, plain TypeScript (~3,400 lines). `home.ts` is the site HOME page's pond row and is OUT of scope; `config.ts` is shared and comes along.
- `~/dev/stargazing.tech/stargazing-tech/src/pages/playground.astro` + `src/layouts/PlaygroundLayout.astro` — the thin wrappers: the layout is a bare dark HTML shell (fonts, meta, global CSS); the page's frontmatter computes inline data (titles map, mono list, title pixel runs, stills, glyphs) and renders the stage markup. `src/components/PlaygroundRow.astro` is the home row — OUT of scope.
- `~/dev/stargazing.tech/stargazing-tech/src/data/playground.json` — the config (title, start scene, fps, pixel points, scene list and display titles, links).
- `~/dev/stargazing.tech/stargazing-tech/scripts/playground*.test.mjs` — the page's node tests; carry what applies.
- This repo's `Web/dist/` — the engine the page loads (module, loader, `scenes.json`, `thumbs/`). The page must LOAD FROM `Web/dist`, never carry a second copy of the module.

**Target shape (the architect's constraints; the exact layout is the implementer's proposal, returned to the architect BEFORE building if it departs from this):**
- `Web/playground/` — `index.html` (the shell: the layout's meta/CSS/markup, de-Astro'd), the TS sources copied byte-close to the site's (so future site↔repo diffs stay readable; renames and edits only where Astro-isms force it), `playground.json` with **title "ambient"**, empty subtitle, no site links (the links list empty or pointing at the repo — implementer proposes), the same scene list and display titles.
- What the Astro frontmatter computed at build time moves into a client-side bootstrap module or a small committed build step — implementer's choice, with the constraint that **the built page is committed** and a fresh clone serves it with any static file server from the repo root or `Web/` (document the one-liner, e.g. `python3 -m http.server`), the loader's streaming fallback covering a wrong wasm Content-Type.
- If bundling is needed (browsers do not run TS), pin the bundler in `Web/tools/package.json` exactly as binaryen is pinned — a dev-only tool, nothing of it ships with the page — and give the page its own `build.sh` beside it that rebuilds the committed output reproducibly.
- Fonts: the site uses Google-hosted IBM Plex Mono and Instrument Serif. Keep the hosted links with honest fallbacks, or go system-stack — implementer's call, stated in the record; no font FILES are copied into the repo.
- The `?title=` address behaviour, the season glyphs, the keep-clear title box, the stills/thumbs strip, keys and pointer play all come along as they are. Site-only furniture (OG tags naming stargazing.tech, the site description, the favicon, big `-still.png` assets if any exist) is dropped or genericized.

**Evidence (the batch closes on this, not on "it compiles"):** the carried node tests green (`node --test` over the page's tests, adapted paths); the page served locally runs under headless Chrome — every scene entered by its strip, the title drawn, a season glyph turned on a seasonal scene, `?title=hello` honoured — plus stills for the record; `Web/build.sh` untouched (or still green if touched); `swift test -c release` untouched by this batch (no Swift changes expected — if any Swift file changes, STOP and return to the architect). No stage claim, no GUI app launch, no `bin/ambient install`, ever.

**Record:** a dated section appended to this file (what moved, what was adapted and why, the evidence lines, any site↔repo divergence deliberately taken). Commit per piece, push after each (the resiliency protocol binds); commits say `Part of VX-1140`.

## UNIT B BRIEF — the public-readiness pass (one implementer session; runs AFTER Unit A so the sweep covers the ported page)

**Goal.** The tree reads as public copy, a stranger can build it, and the repo carries its license, its agents doc and its guard.

1. **The privacy sweep.** Every absolute home path in the tree (`/Users/<her-login>/…`, in ~10 notes files and anywhere else grep finds) becomes `~`-form. Then a public-copy read-through of `notes/*.md`, `README.md`, `Web/README.md`: the notes are dated RECORDS and stay in voice and substance (the Variorum precedent — records publish); anything that feels beyond a record (an account detail, a machine detail beyond "the Pro"/"the Air", anything she'd call personal) is FLAGGED in the batch record for the architect, never silently cut. gitleaks over the full history and the private-token list (`~/.variorum/private-tokens.txt`) over the TREE must come back clean; record the lines.
2. **README freshness.** The five "once Variorum's PR #8 merges" passages rewrite to the merged present (the hook stops the show; `Tools/ambient` is the thin exec — true since 2026-11-24). The README speaks what is TRUE NOW; the notes keep their dated history untouched. Add near the top: one line on what Ambient is for a stranger, the license line, a pointer to the playground page and to AGENTS.md. The install section gains nothing it doesn't need — it already reads stranger-shaped.
3. **LICENSE.** MIT, `Copyright (c) 2026 Lillian Duarte` (D2).
4. **AGENTS.md** (root; README links to it) — the generalized agent door, written for someone who is not her: what the pattern is (a coding agent working on your Mac raises the show when you step away and the machine idles, lowers it before anything needs the screen); the exact command contract (`bin/ambient on` with the idle gate and `--min-idle`, `off`, `status`, `next` / `scene` / `queue`, exit codes); the claim convention (any claim not starting `HOLD:` ends the show; `--stage-dir` points the watch at your own lock directory; with no claim machinery the stage is simply free); what makes it agent-safe (no event taps, no faked activity, quits the moment another app takes the keyboard, only Esc ends it by hand, notification banners draw beneath and wait); the file paths and their heritage (`~/.variorum/` — D4: documented, not moved); and a short PASTE-READY instruction block for their agent's own config. Tone: the repo's own voice, no Variorum knowledge assumed.
5. **The pre-push guard.** `bin/install-githooks` (or the closest fit to this repo's shape): a pre-push hook running gitleaks over what the push would publish plus the private-token list and author-identity check WHEN the list exists, degrading gracefully (a stranger without the list gets gitleaks alone); installed in this clone; its one-liner added to the README/AGENTS install story. Mirror Variorum's guard semantics, not its code.
6. **The stranger build.** In a scratch folder, `git clone` THIS repo locally, then `bin/ambient build` and `swift test -c release` — both must succeed as a stranger would run them. **Never `bin/ambient install`** (her installed build 627 is not replaced by this effort), never launch the GUI.

**Evidence:** the sweep greps empty; gitleaks + token-list lines recorded; the fresh-clone build and release suite green; LICENSE and AGENTS.md read whole at the next sitting. Record and commit discipline as Unit A's.

## The flip (HELD for her explicit word at closeout — nothing here runs before it)

1. Merge this effort's PR into the private repo's `main`.
2. **(R1 amendment)** BEFORE any rename: every existing clone — the Pro's `~/dev/ambient` (whose worktrees share its config) and the Air's — repoints `origin` at the archive's address-to-be, so no old clone ever pushes at the public name once the rename redirect ends.
3. Rename `lduarte-io/ambient` → `lduarte-io/ambient-private` (frozen archive; never pushed again — the Variorum archive rule).
4. Create fresh PUBLIC `lduarte-io/ambient`; seed it with ONE commit of the merged tree, author AND committer both `Lillian Duarte <168489314+lduarte-io@users.noreply.github.com>`; push. All later work starts from a fresh clone of the public repo, never a branch of an old clone; every clone that will ever push gets `bin/install-githooks` and the noreply identity (the Air's: a line in the handoff).
5. Verify: a fresh clone OF THE PUBLIC REPO builds (`bin/ambient build`), the playground serves, gitleaks + the token list clean on the seed — AND the guard's simulation re-run in the repointed shape (tracking refs present, an old clone pushing a private-history branch at the public repo REFUSED), per round 1's BLOCKER.
6. The one-line pointers, each at her word: the site repo's `scripts/playground-engine.mjs` comment and Variorum's `Tools/ambient` comment may name the public address.

## Cast and environment for this effort

Fable orchestrates (this session) and never implements; `opus-implementer` per unit, fresh per batch; cold review `opus-reviewer` (no editor seam, no custody, no `Sync/`), ONE ladder over the combined diff of both units, `notes/REVIEW_PROMPT.md` (Variorum's, by absolute path `~/dev/variorum/notes/REVIEW_PROMPT.md`) verbatim. Traps: everything headless — no stage claim exists or is needed, the Variorum debug store is mid-look for her and is NOT touched, no GUI launch, no `/Applications` write; the site repo is read-only; `swift test -c release` is the Mac loop (debug takes minutes by design, VX-1003); the Web build needs the swift.org wasm toolchain (`Web/README.md`, "Building") and is only needed if `Web/dist` must be rebuilt — this effort should NOT need to rebuild the module (the page loads the dist that ships; a batch that thinks it must rebuild STOPS and returns to the architect). Push after every commit; never rewrite history.

## The ledger

| # | Item | Status |
|---|---|---|
| 1 | Sitting 1: survey presented, D1–D4 asked and RULED (all recommended options) | DONE 2026-12-01 |
| 2 | Unit A — the playground page ported (brief above) | BUILT 2026-12-01 (`305e7f3` … this record) — the record below; **ORCHESTRATOR-VERIFIED 2026-12-01** (the drills re-run by the architect's own hands: page tests 81 of 81, engine tests 26 of 26, `build.sh --check` from another directory green, the untouched-diff over Sources/Tests/bin/Web-engine paths empty at 0 lines; four stills read by eye — the arrival with "ambient" drawn over the planets, the open strip's fifteen rows, the phone arrival's composition, the tea garden landed in winter with the corner mark up). For the ladder |
| 3 | Unit B — the public-readiness pass (brief above, plus the flag dispositions below) | BUILT 2026-12-01 — ORCHESTRATOR-VERIFIED (the rulings section below); for the ladder |
| 4 | The ladder over the combined diff | ROUND 2 DONE 2026-12-02 — all nine round-1 findings FIXED; round 2 found 1 MINOR + 4 NIT (dispositions below); no new BLOCKER/MAJOR, so the ladder closes with the final fixes + the orchestrator line-by-line check |
| 5 | The flip checklist — HELD for her word | HELD |
| 6 | Riders offered (VX-531 · VX-1042 · VX-1043 · VX-1044, all Low) | OFFERED — hers to seat |

## Unit A's six flags — the architect's dispositions (2026-12-01)

- **F1 (`?title` keeps the title up; the value never becomes the words):** the site's own behaviour, carried faithfully — no new behaviour is invented here. Settled.
- **F2 (the corner mark is not a link) and F3 (the links row is empty):** RULED (2026-12-01, the sitting's dialog): **the corner's "ambient" becomes a quiet link to github.com/lduarte-io/ambient; no pill — the links row stays empty.** Unit B lands it as a small commit of its own (the committed page rebuilt through `build.sh`; the built-page checks keep passing).
- **F4 (eight carried lines name "planet lillian" or stargazing.tech, none rendering):** provenance comments naming the site are legal public copy — keep them byte-close; Unit B's read-through genericizes only a line that would MISLEAD a stranger about this repo's page, and lists any such edit in its record. The guard at `test/playground-built.test.mjs:56` (asserting the page renders none of it) stays as it is.
- **F5 (esbuild, dev-only, fetched from npm on first use):** accepted — the binaryen precedent exactly.
- **F6 (the page asks Google Fonts for its two faces on every load):** RULED (2026-12-01, the sitting's dialog): **keep Google Fonts** — the page keeps the site's exact look, with the fallbacks as they are.

## Unit B's read-through flags — her rulings and the architect's dispositions (2026-12-01, sitting's dialog)

- **Her four calls (each chosen from the presented options):** the two personal details in her quoted words ("i live in colorado", "i studied abroad in rome") are KEPT; the AI-plan usage-limit lines in the records are KEPT; the planets' secret is PUBLISHED as documented ("a secret code for myself" ships with its code and its docs); **`legacy/variorum-Tools-ambient.sh` is DELETED** — Variorum's own public history holds the original. The deletion is the one mechanical act the orchestrator applied itself, fully specified by her ruling (git rm, the empty folder removed); the ladder's reviewer reads it.
- **The architect's calls on the rest:** F-B1 (`--stage-dir` not passed through `bin/ambient on`) — documented honestly per D4; a Low improvement ticket is minted at closeout. F-B2 (the AGENTS.md name doubles as the agents-instruction convention) — kept: the page opens by saying what it is and gives an agent working ON Ambient its three rules, so an agent auto-reading it is correctly instructed. F-B3 (the guard in the shared clone config refuses pushes from worktrees without `bin/githooks` until this branch merges) — accepted as transient; the Air's clone joins the flip checklist. F-B8 (the "Apple M3 Pro" timings line) — kept, a benchmark needs its machine. F-B9 (the eight carried site-naming lines) — per F4, none misleading, none edited. F-B10 (the install section's "only Esc ends the show") — pre-existing, left. F-B11 (the M7/clone-address records) — moot at the flip, left as records. F-B12 (the README's "she") — the voice stays; the New here? paragraph says who she is.
- **Orchestrator verification of Unit B (2026-12-01):** guard tests 36 of 36 re-run; page tests 82 of 82 and engine 26 of 26 re-run; the home-path grep 0 over the tree; `swift test -c release` in this worktree 833 tests in 77 suites, 0 failed; AGENTS.md, LICENSE and the README's New here? paragraph read whole by the architect; the corner link's hover still read by eye; the one remaining `Variorum#8` line checked — a present-tense provenance citation, correct.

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

## UNIT A — LIVE STATUS (the implementer's working record, kept current from the first commit)

**The layout taken** (within the brief's shape; nothing in it departs from the stated constraints):

```
Web/playground/
  index.html        the page — BUILT from src/markup.ts + playground.json + Web/dist/scenes.json, committed
  playground.js     the page's script, one ES module — BUILT by esbuild from src/, committed
  playground.css    the shell's and the page's styles (the two Astro `<style is:global>` blocks, carried as they were)
  playground.json   the one place to change the page: title "ambient", the scenes, their display titles, links []
  src/*.ts          the site's playground TypeScript, carried byte-close (home.ts, the site home's row, is not)
  src/markup.ts     the Astro page's frontmatter and markup as one function (new: it replaces playground.astro)
  src/main.ts       the entry: initPlayground() (the Astro page's <script>)
  build.sh          rebuilds index.html and playground.js reproducibly (esbuild, pinned in Web/tools/package.json)
  test/             the site's node tests that apply, paths adapted; `node --test Web/playground/test/`
```

The engine is loaded in place from `Web/dist` (`../dist/` from the page): the loader by a runtime import, the
module by URL, the stills from `Web/dist/thumbs/`. Nothing of the engine is copied or bundled.

| piece | state |
|---|---|
| A1 the site's TS carried verbatim (a commit of its own, so the adaptations read as one diff) | DONE `305e7f3` |
| A2 the adaptations (engine location, stills, Esc, the corner, the data file) + markup.ts, main.ts, files.ts, playground.css, playground.json, build.mjs/build.sh | DONE `79477e2` |
| A3 esbuild pinned in Web/tools (0.27.7); the built index.html and playground.js committed | DONE `0a22b84` — `build.sh --check` from another directory: both files are what the build writes |
| A4 the node tests carried (verbatim `1db13bc`, then adapted) and green | DONE `78612af` — `node --test Web/playground/test/` 81 of 81 |
| A5 the docs (Web/playground/README.md; Web/README.md's pointers) | DONE `318a7fd` |
| A6 headless Chrome: every scene by its strip, the title, a season glyph, `?title=hello`; stills | DONE — 27 of 27 rows (the closing record) |
| A7 the closing record (dated) | DONE — below |

PENDING claims: none.

## UNIT A — CLOSING RECORD (2026-12-01)

**Not done, or not the brief's shape:** the page was run in headless Chrome only (158, a throwaway profile; no
Safari, no Firefox, no real phone, no visible window); nobody but the implementer has looked at the stills; the
TypeScript is not type-checked (esbuild strips types without checking, as the site's Vite build did; the repo
holds no TypeScript compiler); `swift test -c release` was not run, because no Swift file changed (below); the
comments carried in the site's files still name the site's paths and, in eight lines, its title and address
(flag 4). Everything else in the brief is done.

**What moved.** `Web/playground/` (layout in the live status above). From the site (stargazing-tech at `3e8b1c7`):
seventeen of its eighteen playground TypeScript files (not `home.ts`, the home page's row), its data file and its
four playground test files, each first committed verbatim (`305e7f3`, `1db13bc`) so the adaptations read as one
diff each (`79477e2`, `78612af`). The Astro shell became `src/markup.ts` (the frontmatter and the markup as one
function), `src/main.ts` (the page's script block) and `playground.css` (the layout's and the page's style
blocks, de-indented). Built and committed: `index.html` (9.8 KB) and `playground.js` (41.6 KB, one ES module).

**What was adapted, and why** (each forced by the repo's shape, or site furniture the brief drops):
- The engine is `Web/dist`, loaded in place (`src/files.ts`, `src/engine.ts`): the loader by a run-time
  `import()` of a URL (never bundled), the module by `fetch`, the stills before the show its thumbnails.
  The site's Vite `import.meta.glob`, its copied `vendor/` files and its dev-only `?standin` road are gone; the
  stand-in stays for the tests. `engine-types.ts` types against `Web/dist/ambient-engine.d.ts`.
- `playground.json`: title "ambient", subtitle empty, the same scenes, order and display titles, `links: []`;
  the site home's `homeLine`/`homePond` dropped (optional in `config.ts`'s type, whose header now documents
  the repo's file).
- `page.ts`: the data's import path; the stills through `files.ts`; Esc with nothing open is left to the
  browser (the site went home; this page has none). `keys.ts`: that one comment.
- The head: no site description, link-preview tags, icon (an empty `data:` icon, so nothing 404s) or generator.
  The Google-hosted IBM Plex Mono and Instrument Serif are KEPT (the title's look is the italic serif); the CSS
  and the title's face strings already fall back to the system's monospace and serif, which the README says.
- The corner: on the site the link home (a star, the name beside it once the title had left); here the
  title's name alone, shown once the title has left (`playground.css`, the one CSS change).

**The evidence.**
- `node --test Web/playground/test/`: **81 of 81** (the rules 50 of 50 and the stage 15 of 15 as on the site,
  paths only; the real engine 5 of 5 through `Web/dist`'s own loader and module; the built page 11 — the site's
  /playground checks over the committed files, plus: both built files exactly what the build writes, every file
  the page names present, no copy of the engine beside the page, the links' other answer rendered). The
  staleness checks were seen red (a changed title fails both; a changed `page.ts` fails the script's), then green.
- `node --test Web/test/`: 26 of 26. `git diff 272bd32 -- Sources Tests Package.swift bin Web/dist Web/build.sh
  Web/js Web/Engine Web/Kit Web/Shim Web/test Web/harness`: empty — no Swift file, no engine file, no build
  script changed (so the Mac suite is untouched). The one file outside `Web/playground/` changed besides this
  record and `Web/README.md`'s two passages: `Web/tools/package.json` (+ its lock), esbuild **0.27.7** pinned
  beside binaryen (the version the site's own toolchain carries; dev-only, installed on first use by
  `Web/playground/build.sh`, as binaryen is by `Web/build.sh --opt`).
- `Web/playground/build.sh --check`, run from another directory: both committed files are what it writes.
- **Headless Chrome, 27 of 27 rows** (served by `python3 -m http.server` — the README's one-liner — from the
  repo's root, and from `Web/`; the page logged nothing: no exception, console error or warning, failed or 4xx
  load, and the servers' logs hold no 4xx):
  - arrival at 1440 × 900 @2: live 378 ms after navigation on `#planets`, the title "ambient" drawn (730 × 186
    CSS px, cream), both faces loaded, `ambient.wasm` served `application/wasm` from `Web/dist`;
  - **every scene entered by its strip**, real clicks, each landing with its own name, its canvas labelled, a
    picture of its own (15 distinct sampled pictures of 15); the title leaves at the first move and the corner
    carries "ambient";
  - **a season glyph turned**: the tea garden from summer to winter (seeking at once, landed in 3.2 s reading as
    winter) and the valley from autumn to spring (4.1 s, reading as spring — the blossom, the snow gone);
  - **`?title=hello#koi-color`**: the title up, then Space to the black-and-white pond with the title still up
    and in white; the words stay "ambient" (flag 1);
  - a phone held upright (390 × 844 @3, touch): live with the title, the strip by a tap, the bar 44 px tall,
    the city's season glyphs shown;
  - reduced motion: the still, the title and the play control; play starts the show;
  - served from `Web/` (`/playground/#city`): live in 184 ms;
  - a server sending `ambient.wasm` as `application/octet-stream`: the loader falls back to the bytes, live,
    nothing logged.
  - Opened from disk (`file://`): the module script does not run (no `data-pg-init`), as the README says.
- **Stills** (local, git-excluded): `notes/vx-1140-screens/unit-a/` — 28 PNGs (`01` arrival, `02` the strip,
  `03-scene-01…15` every scene, `04`/`05` the two season turns before and after, `06`/`07` `?title=hello`,
  `08`–`10` the phone, `11` reduced motion, `12` served from `Web/`), `walk-results.json`, and
  `tools/walk.mjs` with its log. The implementer looked at six of them: the planet under the title, the strip,
  the valley's spring, the black-and-white pond with the white title, the phone's strip, the city.
- One instrument finding, not a fault: under reduced motion the stylesheet's own rule gives every property a
  0.01 ms transition, the title's visibility included, so a read in the very frame the title is drawn can see
  it still hidden (2 of 6 runs); it is visible by the next frame (0–53 ms, 8 of 8 runs). Inherited from the
  site; the walk waits for it.

**Deliberate divergences from the site's page** (also in `Web/playground/README.md`): the engine in place; no
site furniture; the corner the name alone; Esc with nothing open the browser's; no `?standin`. `stage.ts`'s
`astro:before-swap` listener is left (nothing here sends it), so the file stays the site's.

**Flags for the architect:**
1. `?title=hello` is honoured as the site honours it: any value keeps the title up; the value is not the
   title's words. If the brief meant the value to set the words, that is new behaviour (hers to rule).
2. The corner is not a link. After the flip it could link to the public repo — a choice for the architect.
3. `links` is empty (a pill on the art pointing at the repo felt like the wrong place for it; the README is).
4. Eight carried lines name the site's title or address (none rendered): `src/title-pixels.ts:12`,
   `src/page.ts:9`, `src/address.ts:22`, `test/playground.test.mjs:384,386` (a fixture), `:771`, `:784`, and the
   built-page test's own guard (`test/playground-built.test.mjs:56`, which asserts the page names none). Left
   byte-close; for Unit B's public-copy read-through.
5. esbuild is a new dev-only tool in `Web/tools` (the brief's own instruction; recorded so the flip's
   stranger build knows `Web/playground/build.sh` fetches it from npm on first use; serving the page needs
   nothing).
6. The page asks Google Fonts for its two faces on every load (a third-party request); a system stack is the
   alternative if the public repo should make none.

## UNIT B — LIVE STATUS (the implementer's working record, kept current from the first commit)

Opened 2026-12-01. The brief: "UNIT B BRIEF — the public-readiness pass" above, with F4's disposition.

| piece | state |
|---|---|
| B1 the home-path sweep (`/Users/<login>/…` → `~/…`; 29 lines, all in `notes/vx-1035/`) | DONE — 29 lines in 15 files, the path's home part only; after it the private list over the tree: 0 matches of 436 files; `git grep /Users/` leaves the test fixture `/Users/her/…` (`ClipChoiceTests`, no real home), one already elided `/Users/…` and this plan's own placeholders |
| B2 LICENSE (MIT, 2026, Lillian Duarte) | DONE — `LICENSE` at the root, the MIT text as the Open Source Initiative publishes it, `Copyright (c) 2026 Lillian Duarte` |
| B3 AGENTS.md (the generalized agent door, with the paste-ready block) | DONE — the pattern, the command road and its exit codes (read off `bin/ambient`), the idle gate, the claim convention with a minimal claim, why it is agent-safe, the files and why `~/.variorum` (D4), the paste-ready block. The minimal claim proved against `on`'s gate under a throwaway HOME (never past the gate; `--min-idle 999999`): a foreign claim refused, a second `mkdir` lost, a `HOLD:` claim passed to the idle gate, a lock without its file refused, no lock passed; `status` OFF, `next`/`scene` with no show exit 0, a bad name exit 2. Flags 1–2 (the closing record) |
| B4 README freshness (the PR #8 passages to the merged present; what Ambient is, the license, the page, AGENTS.md) | DONE — the five passages (the command road's parenthesis, the state file's caveat, reopen's last line, rail 2, rail 7) in the merged present, read against Variorum's `Tools/ambient` and `Tools/stage` as they stand on its main (PR #8 merged 2026-11-24); rail 2 adds that without that tool the poll is all, and points at AGENTS.md's claim convention; a **New here?** paragraph after the opening (what Ambient is, who "she" is, Installing, `Web/playground/`, AGENTS.md, LICENSE); the clone line by https (a stranger may have no GitHub SSH key). The same stale sentence in `bin/ambient`'s header (which `bin/ambient help` prints) in the present. `Web/README.md`: its one bare pointer to the site repo's record now says it is the site repo's; its browser line adds this repo's own page (Unit A) |
| B5 the pre-push guard (`bin/install-githooks`, `bin/githooks/`), its tests, installed in this clone | DONE — built `b952c1d`; `bin/githooks/test.sh` 36 of 36, and four mutations of the guard (no added lines read; a merge read against its first parent only; no identities; no remote-tracking exclusion) each turn their cases red; a whole-history push simulated (640 commits, an unknown remote): refused in 24 s, 3,901 matches, every one an identity; this effort's 18 commits since `main`: 108 matches, every one an identity (the personal address), no content, message or path match; a probe commit under the noreply identity: clean. INSTALLED in this clone (`~/dev/ambient`'s shared config, so every worktree of it): `--check` ON. Flag 3 (the closing record): the identity consequence, PROVISIONAL |
| B6 the public-copy read-through of `notes/*.md`, `README.md`, `Web/README.md` — flags for the architect | DONE — read whole: README.md, Web/README.md, notes/handoff.md, vx-1035-handoff.md, vx-1099-web.md, vx-1100-engine.md, plan.md, vx-1035-plan.md; swept by vocabulary with their her-words passages read: vx-1100.md, vx-531-activation.md and the fifteen files under notes/vx-1035/; nothing cut; twelve flags (the closing record) |
| B6a F2/F3 as ruled (the orchestrator's addendum): the corner's name a quiet link to the repo, no pill | DONE `4abd217` — playground.json's `repo`, the link in markup.ts, the site's hover, the page rebuilt; a built-page test red on the old page; 82 of 82; headless Chrome walked (closing record). F6: nothing to change (Google Fonts stay) |
| B7 the stranger build: a fresh clone in a scratch folder, `bin/ambient build`, `swift test -c release` | DONE at `4abd217` — `bin/ambient build` exit 0 (1 min 31 s, the bundle ad-hoc signed, `codesign --verify --deep --strict` OK); `swift test -c release` 833 tests in 77 suites passed, 0 failed, no warning (3 min 12 s with its build) |
| B8 the closing record (dated) | DONE — below |

Baseline evidence before any change (2026-12-01): `gitleaks git` over the whole history — 535 commits scanned (the
640 reachable less 105 merges, whose combined diffs gitleaks does not read), no leaks; the private token list over
the tracked tree (436 files, every line) — 29 matches, every one of the `home-path` class, the 29 lines B1 sweeps.

PENDING claims: none in this unit; what is not done is the closing record's first paragraph.

## UNIT B — CLOSING RECORD (2026-12-01)

**Not done, or not as the brief put it:** `--stage-dir` is documented as the window app's own test aid, not
as a road for the agent door, because `bin/ambient on` does not pass it through (flag 1; building it is a code
change D4 did not take). `notes/vx-1100.md`, `notes/vx-531-activation.md` and the fifteen files under
`notes/vx-1035/` were swept by vocabulary and their passages in her words read, not read line by line; the
other notes and both READMEs were read whole. gitleaks's own history scan reads the 544 non-merge commits
(a merge's combined diff it does not read); the guard's simulated whole-history push below reads the merges
too. The stranger build ran as her user on this Mac (Xcode present, her HOME), from a fresh clone, never on
a clean machine or account. The corner's link was walked in headless Chrome only (no Safari, no Firefox, no
phone, no visible window). No source file carries a license header (not asked). Everything else in the brief
and the addendum is done.

**What landed** (each pushed; `42fd022` … this record):
- `42fd022` the live status · `4ee7cd6` the home-path sweep (29 lines in 15 handoffs under `notes/vx-1035/`,
  the home part only) · `70d0f5c` `LICENSE` (MIT, 2026, Lillian Duarte) · `d60291c` `AGENTS.md` · `6e392cf` the
  README freshness pass (the five PR #8 passages in the merged present, read against Variorum's `Tools/ambient`
  and `Tools/stage` on its main; a "New here?" paragraph; the clone line by https; `bin/ambient`'s help line;
  `Web/README.md`'s one bare pointer to the site repo's record and its browser line) · `b952c1d` the pre-push
  guard (`bin/install-githooks`; `bin/githooks/`: `pre-push`, `guard.py`, `gitleaks.toml`,
  `private-tokens.example`, `test.sh`) · `8beec9f` the guard installed in this clone and its README line ·
  `4abd217` F2/F3 as ruled, the corner's link · this record.

**The guard's semantics** (Variorum's, its own code): what the push would publish is scanned — the lines the
outgoing commits add (by blob-to-blob diffs, so no attribute hides a text file; a true binary, a NUL in its
first 8000 bytes, is not read), a merge's lines only where new against every parent, commit and annotated-tag
messages, author, committer and tagger identities, added, renamed and copied paths, and ref names; "outgoing"
is `git rev-list <pushed> --not --remotes=<remote> <old shas>`, the remote-tracking refs counting only when the
remote pushes where it fetches. gitleaks (default rules, `--config` always its own, run from an empty private
directory) and, when `~/.variorum/private-tokens.txt` exists, the private list (Variorum's format, identity
class included); without the list gitleaks scans alone and says so on every push. A missing gitleaks, a
malformed list or a failing scanner refuses; values are never printed, matched paths and refs are masked. The
shim (in the clone's git folder) runs the main worktree's `bin/githooks/pre-push`, else the pushed
worktree's, else refuses — so it could be installed here before main carries it.

**The evidence.**
- Sweeps at the end: `git grep` for a home path in login form, for the login and for the dashed form — 0, 0, 0
  (left: the `ClipChoiceTests` fixture `/Users/her/…`, an elided `/Users/…` and this plan's placeholders); the
  private list over the tree (444 files, every line, every content-scope entry) — 0 matches; `gitleaks git` over
  the whole history — 544 commits, no leaks; `gitleaks dir` over the tree as committed (`git archive HEAD`) —
  no leaks.
- The guard: `bin/githooks/test.sh` 36 of 36 (the installer's states, gitleaks alone, a token, literals in an
  added line, a message, an added and a renamed path, a ref name, a regex, the identity class and its
  remade commit, `-diff` and `binary` attributes, a true binary, a merge new against no parent and one with a
  line of its own, a tag, a deletion, a starter list, a malformed list, no gitleaks, no guard checked out);
  four mutations each turn their cases red (no added lines read: 6; a merge read against its first parent: 1;
  no identities: 5; no remote-tracking exclusion: 1). Live in this clone: the first push after installing,
  a commit under the personal address, REFUSED (6 identity matches); remade under the noreply address,
  `pre-push guard: clean — 1 commit … scanned by gitleaks and the private list`; every push since clean. A
  whole-history push simulated (an unknown remote, 640 commits): refused in 24 s, 3,901 matches, every one an
  identity — the flip's hazard (the old clone pushing its history to the public repo) is caught.
  `bin/install-githooks --check`: ON.
- `AGENTS.md`'s minimal claim, under a throwaway HOME, never past `on`'s gate: a foreign claim refused, a
  second `mkdir` lost, a `HOLD:` claim passed to the idle gate, a lock without its file refused, no lock
  passed; `status` OFF, `next` and `scene` with no show exit 0, a bad name exit 2.
- The corner (F2): `node --test Web/playground/test/` 82 of 82 (the new built-page test red on the old page,
  "the data names the repo by an https address"); `build.sh --check` green; `node --test Web/test/` 26 of 26.
  Headless Chrome (1440 × 900 @2, the repo served by `python3 -m http.server`): on arrival the corner is a link
  (`<a href="https://github.com/lduarte-io/ambient" aria-label="the source, on GitHub">`) and not displayed;
  after Space it shows at the top left (16, 14; 69 × 26 CSS px), no underline, the element under the pointer,
  `:hover` matching with the site's dim ground (`rgba(8, 10, 18, 0.45)`); nothing logged. The no-site-strings
  guard (`test/playground-built.test.mjs:56`) is untouched: the address matches none of its words.
- The stranger build (B7 above): fresh clone at `4abd217`, `bin/ambient build` and `swift test -c release`
  green (833 of 833); her `~/.variorum/ambient.log` untouched by it (last written 2026-11-29), no
  `~/Movies/Ambient` made, `bin/ambient status` OFF before and after.
- Capture (local, git-excluded): `notes/vx-1140-screens/unit-b/01-corner-hovered.png` — the corner's "ambient"
  on its dim ground over the colour koi pond, looked at.

**Flags for the architect** (nothing below was cut or changed; each is a choice for the architect or for her):
1. **`--stage-dir` and the agent door.** The brief has `--stage-dir` point the watch at your own lock directory;
   it is the window app's option, and `bin/ambient on` does not pass it (its own gate reads
   `~/.variorum/stage.d` too). AGENTS.md says exactly that. Passing it through is a code change D4 did not take.
2. **The name AGENTS.md** is also the convention coding agents read as instructions to themselves in a repo.
   The page opens by saying it documents a door and is no instruction, and gives an agent working on Ambient
   its three rules (the loop in README, never `install`, never the show unasked). The alternative: the door's
   page under another name, AGENTS.md kept for working on the repo.
3. **The guard installed in `~/dev/ambient` (PROVISIONAL, as the brief asked).** It sits in the clone's shared
   config, so every worktree; with her list's identity class, a commit under her personal address is refused
   at push (seen live, above). The orchestrator has since set the shared config to the noreply identity.
   Until this branch is on main, pushes from worktrees without `bin/githooks` (main itself, the old scene
   worktrees) refuse with "the guard is missing". Off is one line in that clone:
   `git config --local --unset core.hooksPath`. For the flip's checklist: the Air's clone needs
   `bin/install-githooks` and the same identity at its next pull.
4. **The usage limit, in records** (an account-usage detail): `notes/plan.md` R-997-11 ("i ended up using 20% of
   my weekly limit in half an hour"), §5a and §9; `notes/vx-1035-plan.md` R-1035-5 ("my weekly limit runs out in
   1 hour") and R-1035-9; `notes/vx-1035-handoff.md`, "How it ran"; every unit handoff's "THE CLOCK: the
   owner's usage limit …".
5. **Where she lives, and a line of her life, in her words**: `notes/vx-1035-plan.md` §1 ("i live in colorado",
   "i studied abroad in rome"), the brief carried into `notes/vx-1035/high-country-handoff.md`, and "Colorado" in
   `notes/vx-1035-handoff.md`'s scene list. State-level only; hers.
6. **The planets' secret.** Her words: "i want to add a secret code for myself on the planet one" (`notes/vx-1100.md`,
   U1). The source (`Sources/AmbientKit/Scenes/Planets/PlanetsSecret.swift`), `Web/README.md` and the notes say
   how it works, so publishing the repo publishes the secret.
7. **`legacy/variorum-Tools-ambient.sh`**: the seed commit's copy of Variorum's old `Tools/ambient`; nothing
   references it and nothing explains it. Keep, explain in the README, or remove.
8. **A machine detail beyond "the Pro"**: `Web/README.md`'s "Timings (Node 22 on the Pro, Apple M3 Pro)" — a
   benchmark's hardware, kept.
9. **F4's eight carried lines**: none judged misleading — `Web/playground/README.md` maps the site's paths to the
   page's and says the carried comments still name the site — so none was edited; the guard at `:56` stands.
10. **README, the install section**: "On a Mac with no Variorum stage (the Air), the stage is simply free and only
    Esc ends the show" is a little loose (another app taking the keyboard ends it too). Pre-existing, not a PR #8
    passage; left.
11. **Records about keeping this repo's address out of public Variorum** (`notes/handoff.md` M7, `notes/plan.md`
    §11.2, §11.4 M7, its 2026-11-19 line) become moot at the flip; records, left.
12. **The README's "she"**: kept as its voice; the new paragraph says who she is.

## LADDER ROUND 1 (cold review, 2026-12-01)

A fresh `opus-reviewer`, `notes/REVIEW_PROMPT.md` (Variorum's) run verbatim over `git diff origin/main...HEAD` at
`0c4601b`, with no summary of the work given. Read whole: `AGENTS.md`, `LICENSE`, the `README.md` and `Web/README.md`
diffs, `bin/ambient` (the whole command road, against which AGENTS.md was checked), `bin/install-githooks`,
`bin/githooks/*`, `Web/playground/` (`src/markup.ts`, `files.ts`, `engine.ts`, `page.ts`'s changed and key paths,
`build.mjs`, `build.sh`, the README, the tests, and the adaptation commits `79477e2`, `78612af`, `4abd217` as diffs
over the verbatim ones), the home-path sweep's diff, the deletion. Findings severity-ranked; each mechanism traced by
the reviewer; probes ran in a scratch folder and are not committed.

1. **[BLOCKER — blocks the flip, not the merge into the private `main`]** · `bin/githooks/guard.py:245-251`
   (`published_exclusion`) and `:254-272` (`outgoing_commits`), with "The flip" above (steps 2-4) and Unit B's
   record (the B5 row; the evidence's "the flip's hazard (the old clone pushing its history to the public repo) is
   caught") · The guard decides what the remote already holds from the clone's remote-tracking refs
   (`--remotes=<remote>`, whenever the remote's push and fetch URLs agree). After the flip those refs describe the
   PRIVATE repo while `origin` names the PUBLIC one: step 4 repoints `origin` by URL and leaves every
   `refs/remotes/origin/*` (28 in `~/dev/ambient` today) pointing into the private history; and already at step 3,
   creating a new repository at the renamed one's old name ends GitHub's rename redirect, so every existing clone's
   unchanged `git@github.com:lduarte-io/ambient.git` — the Pro's and all its worktrees, the Air's — names the public
   repo from that moment. A push of any branch that descends from the private history (every existing branch with
   its upstream set; any new branch cut from the un-reset local `main`) then has that history excluded by the stale
   refs: the guard scans only the commits past them and says clean, and git sends the whole history, the personal
   identity on every commit — the harm D1 was ruled to prevent. · Evidence: reproduced in a scratch folder with this
   guard installed and the example list's `public-identity` line: three commits under a non-noreply identity pushed
   to a "private" bare remote; a fresh "public" bare remote seeded with one noreply commit. Control — a new branch
   pushed to the public remote by URL (the record's "unknown remote" simulation): REFUSED, 6 identity matches. Then
   `git remote set-url origin <public>` (step 4) and the same push: `pre-push guard: clean — 1 commit …`, and the
   public remote's log for that branch holds all three private-identity commits. The record's simulation used a
   remote with no tracking refs, so it never exercised the flip's shape. · Proposed fix: (a) the guard builds its
   exclusion from what the remote advertises at push time — `git ls-remote` against the hook's URL argument,
   keeping the advertised SHAs that exist locally as commits — instead of remote-tracking refs; a failed
   `ls-remote` refuses (fail closed). Pin, red on old as shown: a `test.sh` case after the existing ones —
   `git init --bare new.git`, `git remote set-url origin new.git`, a new branch over `main` (whose history holds the
   `dev@example.com` "a clean start" commit), push → expect REFUSED `[public-identity]`; today it says clean.
   (b) The flip checklist: before step 3 creates the public repo at the old name, repoint `origin` in every existing
   clone (the Pro's, the Air's) at the archive's name; all later work starts from a FRESH clone of the public repo,
   never from a branch of an old clone; the seed's author AND committer under the noreply address; step 5 adds the
   guard's simulation in the flip's own shape (a repointed remote with stale tracking refs), not only an unknown one.

2. **[MINOR]** · `bin/githooks/guard.py:237-249` (`fetch_urls`, `push_urls`, `published_exclusion`) · `fetch_urls`
   unions the raw `remote.<name>.url` with `git remote get-url` (which applies `url.<base>.insteadOf`), while
   `push_urls` holds only the rewritten push URL. With any `insteadOf` rule that rewrites the remote's URL (a common
   GitHub setup), the two sets never compare equal, the tracking-ref exclusion is dropped, and every push re-scans
   all history reachable from its tips: fail-closed, but a clone whose history holds one listed identity or one
   gitleaks hit then refuses every push for good, and a long history is re-read on each. · Evidence: a scratch clone
   with `url.<dir>/.insteadOf file-alias:` and `origin = file-alias:r.git` — `fetch_urls` = {the alias, the
   rewritten path}, `push_urls` = {the rewritten path}, `published_exclusion` = `[]`. · Proposed fix: finding 1(a)
   removes the comparison; if the tracking-ref road stays, compare the rewritten fetch URLs (`get-url --all`) with
   the rewritten push URLs only. Pin: a `test.sh` case with an `insteadOf`-aliased origin — one clean commit over a
   pushed history that holds a listed identity → expect clean; today REFUSED.

3. **[MINOR]** · `README.md:11-13` ("New here?") · "twenty-five scenes … the same scenes run in a browser in
   `Web/playground/`": the web engine and the page carry fifteen of the twenty-five. A stranger reads that the page
   holds the whole app. · Evidence: `ambient.json`'s order names 25; `Web/dist/scenes.json` 15, `Web/dist/thumbs/`
   15, `playground.json` 15. · Proposed fix: "fifteen of them run in a browser in `Web/playground/`". Wording; no pin.

4. **[NIT]** · `AGENTS.md:27` (`on` exits "0 · 1 refused · 2 usage") against `bin/ambient:359-365` · `on --scene`,
   `--seed`, `--allow-claimant` or `--min-idle` with no value dies in bash's `${2:?…}`: exit 127 and nothing on
   stdout, so the page's contract (one line on stdout; 2 for usage) does not hold there — an agent passing an empty
   variable gets 127. Pre-existing code, new contract text. · Evidence: macOS `/bin/bash` on that expansion exits 127.
   · Proposed fix: the page says so, or the road checks the value and calls `usage` (exit 2), pinned in
   `CommandRoadTests` (`on --scene` exits 2).

5. **[NIT]** · `AGENTS.md:90-96` · "By hand, only Esc ends it" follows a bullet saying another app taking the
   keyboard (⌘Tab, Spotlight) ends it too — both by hand; F-B10's looseness repeated in new copy. · Proposed fix:
   "Of the keys the show answers, only Esc ends it" (the panel's keys may add ⌘, beside Tab, G and S, as
   `bin/ambient`'s header has them).

6. **[NIT]** · `.gitignore` · The `*-screens` folders are kept out only by `~/dev/ambient`'s own `.git/info/exclude`
   (`notes/*-screens/`), which no other clone has — not the Air's, not a fresh clone of the public repo. There a
   `git add -A` stages walk captures, and the guard reads no binary file, so a screenshot would publish unscanned.
   · Proposed fix: `notes/*-screens/` in the tracked `.gitignore`. Configuration; no pin.

7. **[NIT — hers to decide, not a ruling]** · `LICENSE` with `Tests/Fixtures/stage` · The fixture is byte-identical
   to Variorum's `Tools/stage`, whose repo is AGPL-3.0; the new MIT LICENSE now covers it with no word of where it
   came from. Her own file, which she may license twice; a stranger comparing the two repos may not know that.
   · Proposed fix: none required that a reviewer can name; a one-line provenance note in the fixture's header or the
   README is her call.

8. **[NIT]** · `Web/playground/README.md:75-76` · "the page has … no site description", while `src/markup.ts:81`
   writes a `<meta name="description">` (its own, not the site's). · Proposed fix: "no description of the site; its
   own one line".

9. **[NIT]** · `bin/ambient:50` · the edited header line runs to 175 characters where the rest of the header keeps
   to 114, and `bin/ambient help` prints the header as it stands. · Proposed fix: rewrap.

**Clean bill** (checked and found solid):
- Re-run by the reviewer: `node --test Web/playground/test/` 82 of 82; `node --test Web/test/` 26 of 26;
  `Web/playground/build.sh --check` from another directory green; `bin/githooks/test.sh` 36 of 36.
- The tree as committed: the private list (all its entries, content and path scopes) over every tracked text file,
  through the guard's own parser — 0 matches; `gitleaks dir` over `git archive HEAD` — no leaks; `git grep /Users/`
  leaves only the `/Users/her/…` fixture (three letters, under the home-path rule's four), one elided `/Users/…`,
  the two regexes and this file's placeholders.
- No file under `Sources/`, `Tests/`, `Package.swift`, `Web/dist/` or `Web/build.sh` changes; `bin/ambient` changes
  in its header comment only — so the Mac suite is untouched by this diff (not re-run here).
- The engine is loaded in place: `src/engine.ts` imports Web/dist's loader by a run-time URL and fetches the module;
  the built-page tests assert no loader code in `playground.js` and no module beside the page; `../dist/` resolves
  from both documented serving roots (python's server redirects the slashless folder address).
- The adaptations are the ones the record names, each read as a diff over the verbatim commits: the data import,
  the stills, Esc with nothing open left to the browser, Space still left to a focused link (so the corner's new
  `<a>` keeps its keys), the corner a labelled link with the name `aria-hidden`, hidden until the title leaves.
- AGENTS.md against the code: the command table, the idle gate (before the build and again before the launch), the
  claim rules (`HOLD:`; a lock without its file or a file without its fields counted after 0.5 s — `StageWatch`,
  `StageVerdict`), `--stage-dir` not passed by `on`, the files table, the safety list (no event tap, no posted
  event, no power or activity assertion anywhere in `Sources/`; "activation was declined" in `Host.swift`).
- The guard's reading, apart from findings 1-2: blob-to-blob diffs (no attribute applies), a merge judged against
  every parent (`-c` lists only paths changed against all of them; the line sets intersected), a root commit read
  whole (the seed's shape), renames and copies giving their new path, tag chains, the `GIT_CONFIG_PARAMETERS` /
  replace-object / `GITLEAKS_CONFIG` pins, values never printed, paths and refs masked, control bytes escaped, and
  fail-closed on a missing gitleaks, a malformed list or a failing scanner. The installer refuses rather than
  retire existing hooks or an existing `core.hooksPath`; the shim refuses when no guard is checked out.
- `LICENSE` is the MIT text, `Copyright (c) 2026 Lillian Duarte` (D2); the legacy script's deletion leaves no
  reference to it; the README's five PR #8 passages read in the merged present and agree with `bin/ambient`'s header.

Housekeeping: the reviewer's probe import left a `bin/githooks/__pycache__/` in this worktree; it was removed before
this record (the guard itself runs as a script and writes none).

## ROUND 1 DISPOSITIONS (the orchestrator, 2026-12-01 — same-model ladder, no dispute to arbitrate; every finding gets a fix session)

1. **BLOCKER (the guard's exclusion from tracking refs) — CONFIRMED by the reviewer's reproduction; BUILD.** The fix is the reviewer's (a): the exclusion comes from the remote's live advertisement (`git ls-remote` against the hook's URL argument, kept to SHAs that exist locally); a failed `ls-remote` refuses. The new pin exactly as proposed (repointed origin, a branch over a history carrying a listed identity, expect REFUSED — red on the old guard). The flip checklist is amended below in the same turn.
2. **MINOR (`insteadOf` makes the exclusion empty) — CONFIRMED; BUILD.** Falls out of fix 1's road (the fetch/push URL comparison goes); pin: an `insteadOf`-aliased origin pushes clean where today it is refused.
3. **MINOR (README's "twenty-five scenes … the same scenes run in a browser") — CONFIRMED; BUILD** as "fifteen of them run in a browser".
4. **NIT (`on --scene` with no value exits 127, nothing on stdout) — BUILD the code fix:** the road checks the missing value and answers `usage` (one line, exit 2), with the `CommandRoadTests` pin, so AGENTS.md's promise stays true as written.
5. **NIT (AGENTS.md's "By hand, only Esc ends it") — BUILD** the reviewer's wording: "Of the keys the show answers, only Esc ends it."
6. **NIT (`notes/*-screens/` only in this clone's info/exclude) — BUILD:** the line joins the tracked `.gitignore`.
7. **NIT (the vendored `Tests/Fixtures/stage` under the MIT LICENSE) — BUILD a provenance line, not a license change:** a short note beside the fixture saying it is copied by hand from Variorum's `Tools/stage` (AGPL-3.0, the same author, who holds the copyright of both). Named in her closeout bundle for the optional overrule.
8. **NIT (the page README's "no site description") — BUILD** the honest wording: the page writes its own description, not the site's.
9. **NIT (`bin/ambient:50`'s 175-character header line) — BUILD:** wrap it with the header's own measure.

**The flip checklist is AMENDED per finding 1:** (i) BEFORE the rename, every existing clone — the Pro's `~/dev/ambient` and the Air's — repoints `origin` at the archive's address, so no old clone ever pushes at the public name; (ii) all later work starts from a fresh clone of the public repo, never a branch of an old clone; (iii) the seed commit's author AND committer are both the noreply address; (iv) the post-flip verification re-runs the guard's simulation in the repointed shape (tracking refs present), not against a bare unknown remote.

**Round 2 is earned** (a round 1 BLOCKER): a fresh reviewer re-reviews the fixes after the fix session lands them.

## ROUND 1 FIXES — LIVE STATUS (the fix-round implementer's working record, kept current from the first commit)

Opened 2026-12-01 at `7239a01`. The brief: "LADDER ROUND 1" and "ROUND 1 DISPOSITIONS" above (all nine BUILD),
the amended "The flip", and "Cast and environment for this effort". Findings 1, 2 and 4 are bug-class (a pin
red on the pre-fix tree, verified by revert); 3 and 5–9 are wording, docs or configuration (no pin owed).

| finding | state |
|---|---|
| 1 BLOCKER — the guard's exclusion from tracking refs → the remote's live advertisement; a failed ask refuses | DONE `d537c7b` — `held_commits` (`git ls-remote -- <url>`, kept to local commits), rev-list on stdin, a failed ask refuses; three new cases; red on the pre-fix guard (37 of 40: the repointed origin said clean and the new remote got the branch; the unaskable remote said clean), green 40 of 40; three mutations each red; the live push of `d537c7b` itself went through the new ask, clean |
| 2 MINOR — an `insteadOf` alias empties the exclusion (falls out of 1's road; its own pin) | DONE (this commit) — a NEW branch pushed through an alias: red on the pre-fix guard (REFUSED, 3 matches — the whole history judged again), clean on the fix (1 commit); test.sh 41 of 41. The far case now catches up (`git fetch`) before `back`, so a guard that let it through cannot skew the next case |
| 3 MINOR — README "twenty-five … the same scenes run in a browser" → fifteen | DONE (this commit) — "fifteen of the scenes also run in a browser" (the counts: `ambient.json` 25, `Web/dist/scenes.json` 15, `thumbs/` 15, `playground.json` 15); "of the scenes", not "of them", because the sentence before ends on the coding agents, which "them" would name. Wording, no pin |
| 4 NIT — `on --scene` (and its siblings) with no value: one line, exit 2; the `CommandRoadTests` pin | DONE (this commit) — `wants` in `bin/ambient`: `--scene`, `--seed`, `--allow-claimant`, `--min-idle` with no value or an empty one answer `ambient on: <option> needs …` (one line, stdout), exit 2. Pin `anOptionOfOnWithNoValueIsAOneLineUsageError` (eight cases, fenced twice: a lock dir in the sandbox HOME and `--min-idle 999999999` ahead): red on the pre-fix road, every case "exited 1" with nothing on stdout (16 issues; macOS's bash 3.2 gives 1 here, not the review's 127), green on the fix; `CommandRoadTests` 24 of 24 |
| 5 NIT — AGENTS.md "By hand, only Esc ends it" | DONE (this commit) — "Of the keys the show answers, only Esc ends it" (the ruled wording); the bullet's key list now matches README's table (1 beside the arrows, ⌘, beside Tab, G and S), its long line rewrapped. Wording, no pin |
| 6 NIT — `notes/*-screens/` into the tracked `.gitignore` | DONE (this commit) — the line (with why: the guard reads no binary file) in `.gitignore`; `git check-ignore -v --no-index` names `.gitignore:7` for a capture path; nothing under a `*-screens` folder is tracked. Configuration, no pin |
| 7 NIT — a provenance note beside `Tests/Fixtures/stage` | DONE (this commit) — `Tests/Fixtures/README.md`: copied by hand, byte for byte, from Variorum's `Tools/stage`, why `StageClaimTests` runs it, refreshed by hand; Variorum is AGPL-3.0; the same author holds the copyright of both. Beside the fixture, not in it, because the fixture is kept byte-identical to the tool (`cmp` against Variorum's main: identical); the note states provenance only and says nothing of which license covers the copy here — that stays hers (her closeout bundle). Outside every SwiftPM target. Docs, no pin |
| 8 NIT — the page README's "no site description" | DONE (this commit) — "no link-preview tags and no icon; its one-line description is its own (`src/markup.ts`), not the site's" (the page's `<meta name="description">` names Ambient's scenes and WebAssembly, nothing of the site's), the bullet rewrapped. Docs, no pin |
| 9 NIT — `bin/ambient`'s 175-character header line rewrapped | DONE (this commit) — the paragraph's last four lines rewrapped to five, the words unchanged; the header's widest line is now 114, its own measure; `bash -n` clean; `bin/ambient help` prints it so. Wording, no pin |
| the suites at the end (`bin/githooks/test.sh`, both node suites, `swift test -c release`) | DONE at `fdb5fba` — test.sh 41 of 41; `node --test Web/playground/test/` 82 of 82; `node --test Web/test/` 26 of 26; `swift test -c release` 834 tests in 77 suites, 0 failed, no warning |

PENDING claims: none; the closing record is below.

## ROUND 1 FIXES (2026-12-01/02)

**Not done, or not as the dispositions put it:** `bin/ambient clip`'s own options (`--seconds`, `--speed`,
`--size`, `--fps`) still read their value with `${2:?…}` — finding 4's shape, outside finding 4 (AGENTS.md does
not document `clip`), flagged below, not fixed. `on` with an UNKNOWN argument still prints its line and then the
whole usage header (pre-existing, not a finding; flagged). Finding 3 reads "fifteen of the scenes", not "fifteen
of them" (the sentence before ends on the coding agents, which "them" would name). Finding 4's red is exit 1
with nothing on stdout, not the review's 127 (macOS's `/bin/bash` 3.2 gives 1 on this Mac). Finding 2's pin
pushes a NEW branch: on an existing branch the push line's old sha kept the old guard's exclusion working, so the
review's "every push re-scans all history" holds for every push of a new branch. Commit `b13bff3` carried finding
5's record without its edit (the edit had not applied); `ac7bcc4` carries the edit — no history rewritten. No
flip step, stage claim, GUI launch, `bin/ambient install` or `/Applications` write was made; the Variorum tree and
the site repo were not touched.

**Per finding** (each commit pushed; every push since `d537c7b` went through the NEW guard, since the main
worktree has no `bin/githooks` and the shim ran this worktree's — the live ask against GitHub, clean each time):

1. **BLOCKER — `d537c7b`.** Mechanism of the fix: `guard.py`'s `held_commits(url)` asks the push target itself —
   `git ls-remote -- <the URL the hook receives>`, every advertised sha kept that `cat-file --batch-check` says
   is a commit this clone has, plus the push lines' old shas — and `rev-list --stdin` reads the tips and the
   `^`exclusions (no command-line limit for a remote with thousands of refs). Remote-tracking refs are never
   read (`fetch_urls`, `push_urls`, `published_exclusion` are gone). A failed ask REFUSES: "the guard could not
   ask the remote what it already holds (git ls-remote: fatal: …), so it cannot tell what this push would
   publish …", git's last `fatal:` line shown with any credential in a URL masked. The docstring and README say
   it: a second connection after git's own; with no network every push across it refuses (a push to a folder on
   this Mac needs none); a connection setting given only as `git -c … push` does not reach the ask. Verified:
   git hands the hook the rewritten push URL, and runs it once per push URL (two `pushurl`s, two asks). Pins
   (`bin/githooks/test.sh`): (a) origin repointed at a new empty bare remote, a branch over the history that holds
   the `dev@example.com` commit — REFUSED `[public-identity]` (and `old.txt`'s literal), and the new remote holds
   no such branch; RED on the pre-fix guard: `FAIL  a repointed origin: its stale tracking refs excuse nothing` /
   `pre-push guard: clean — 1 commit …` / `* [new branch] fresh -> fresh`, and `FAIL  the new remote received
   nothing` listing all ten commits, `dev@example.com a clean start` among them. (b) A remote that cannot be asked
   (a stand-in ssh that lets git's receive-pack in and answers no upload-pack) — REFUSED "could not ask the remote
   what it already holds"; RED on the pre-fix guard: `FAIL  a remote that cannot be asked refuses the push` /
   `pre-push guard: clean — 1 commit …` / `44401fe..b37ac9a  main -> main`. (c) A commit the remote holds and the
   clone lacks is left out — clean, 1 commit (green on both; it guards the local-commit filter). The pre-fix
   guard: 37 of 40; the fix: 40 of 40. Mutations of the new road, each red: the ask's answer ignored (2 cases),
   a failed ask passed as nothing held (1), no filter to local commits (1).
2. **MINOR — `de0e046`.** The fix is finding 1's (no URL comparison is left to miss an alias). Pin: `url.<tmp>/
   .insteadOf alias:`, `origin = alias:remote.git`, a NEW branch over main pushed — clean, "1 commit". RED on the
   pre-fix guard: `FAIL  an insteadOf alias: history the remote holds is not judged again` / `pre-push guard:
   REFUSED — this push would publish 3 matches` (`old.txt:1 [secret-word]`, the `dev@example.com` author and
   committer `[public-identity]`). The case before it now fetches before resetting, so a guard that let the
   unaskable push through cannot make this one non-fast-forward (seen on the first old-guard run, then fixed).
   test.sh 41 of 41.
3. **MINOR — `98de8a1`.** README's New here?: "fifteen of the scenes also run in a browser" (`ambient.json`
   orders 25; `Web/dist/scenes.json`, its 15 thumbs and `playground.json` carry 15). Wording, no pin.
4. **NIT — `2576bf9`.** `bin/ambient`'s `wants`: `on --scene`, `--seed`, `--allow-claimant`, `--min-idle` with
   no value or an empty one print `ambient on: <option> needs <a name|a number|seconds>` (one line, stdout) and
   exit 2. Pin `CommandRoadTests.anOptionOfOnWithNoValueIsAOneLineUsageError`: eight cases (each option missing
   and empty), `on` fenced twice (a lock directory with no claim file in the sandbox HOME, `--min-idle 999999999`
   ahead, `AMBIENT_TEST_APPLICATIONS` in the sandbox), so no case can reach a build or a launch even if the road
   regressed. RED on the pre-fix road: `↳ ["on", "--min-idle", "999999999", "--scene"] exited 1` (and so for all
   eight), `out.hasPrefix("ambient on: \(option) needs ") → false`, 16 issues. Green: `CommandRoadTests` 24 of 24.
   The suite's header now says `on` runs only fenced.
5. **NIT — `b13bff3` (the record) + `ac7bcc4` (the edit).** AGENTS.md: "Of the keys the show answers, only Esc
   ends it"; the bullet's keys as README's table has them (1 beside the arrows; ⌘, beside Tab, G and S); its long
   line rewrapped. Wording, no pin.
6. **NIT — `b6fb06b`.** `notes/*-screens/` in the tracked `.gitignore`, with why (the guard reads no binary
   file); `git check-ignore -v --no-index` names `.gitignore:7` for a capture path. Configuration, no pin.
7. **NIT — `415bb30`.** `Tests/Fixtures/README.md`: `stage` is copied by hand, byte for byte, from Variorum's
   `Tools/stage` (AGPL-3.0); the same author holds the copyright of both. Beside the fixture, not in it (the
   fixture stays byte-identical: `cmp` against Variorum's main, identical); provenance only — which license
   covers the copy here is not said (hers, her closeout bundle). Outside every SwiftPM target. Docs, no pin.
8. **NIT — `88b61e4`.** `Web/playground/README.md`: "no link-preview tags and no icon; its one-line description
   is its own (`src/markup.ts`), not the site's"; the bullet rewrapped. Docs, no pin.
9. **NIT — `fdb5fba`.** `bin/ambient`'s header paragraph rewrapped (the 175-character line gone; the widest
   header line 114, its measure; the words unchanged; `bash -n` clean; `bin/ambient help` prints it so).
   Wording, no pin.

**The suites at the end (at `fdb5fba`):** `bin/githooks/test.sh` 41 passed, 0 failed · `node --test
Web/playground/test/` 82 of 82 · `node --test Web/test/` 26 of 26 · `swift test -c release` 834 tests in 77
suites passed, 0 failed, no warning (833 + the new pin).

**Flags for the orchestrator** (nothing below was changed):
1. `bin/ambient clip`'s four options keep `${2:?…}` (finding 4's shape; `clip` is not in AGENTS.md's table, so
   no promise is broken today). Same `wants` call would close it.
2. `on`/`clip` with an unknown argument print one line and then the whole usage header (exit 2): AGENTS.md's
   "each command … prints one line on stdout" is not literally true there. Pre-existing.
3. The ask's honest costs: a second connection per push URL (an ssh key with a passphrase and no agent is
   asked twice); with no network or a login that does not answer, the push refuses; a `git -c` connection
   setting does not reach the ask (the guard drops `GIT_CONFIG_PARAMETERS` for all its git, as before). One edge
   not handled: `git ls-remote` applies `url.*.insteadOf` again to the URL git already rewrote, so a rule whose
   prefix matches an already-rewritten URL would chain — git itself rewrites once; no such setup is known here.
4. The flip's step 5 simulation (the repointed shape) is the shape of test (a) above, in miniature; the
   checklist itself was not touched by this session.

## ROUND 1 FIX FLAGS — the orchestrator's dispositions (2026-12-02)

The implementer's four flags: (1) `bin/ambient clip`'s options share finding 4's missing-value shape — PRE-EXISTING, outside this round's findings and AGENTS.md's promises; a Low ticket is minted at closeout alongside F-B1's. (2) An unknown argument prints one line and then the help header — pre-existing; folded into the same ticket. (3) The new check's costs (a second connection per push URL; no network means refuse; `git -c` settings not reaching it; the theoretical `insteadOf` re-application chain) — ACCEPTED and documented; the chain edge is RECORD-ONLY, no known setup reaches it. (4) The checklist's step-5 simulation matching the first new test case — noted, the checklist stands. The brief deviations (the "fifteen of the scenes" wording; finding 4's red being exit 1 on this bash, not 127; finding 2's pin scoped to a new branch, which is the real reach of the reviewer's "every push") are all ACCEPTED as the honest shapes. Orchestrator spot-check after pull: guard 41 of 41, page 82 of 82, engine 26 of 26 re-run green.

**Round 2 spawns now:** a fresh reviewer re-reviews the fixes (the run-phase rule; the round 1 BLOCKER earned it).

## LADDER ROUND 2 (cold review, 2026-12-02)

A fresh `opus-reviewer`, `notes/REVIEW_PROMPT.md` (Variorum's) run verbatim over round 1's fixes (`d537c7b` …
`372d1c8`, and `3d54da1`), the wider `origin/main...HEAD` as context, with no summary of the work given. Read
whole: `bin/githooks/guard.py`, `bin/githooks/test.sh`, the fix commits' diffs (`README.md`, `AGENTS.md`,
`bin/ambient`, `CommandRoadTests.swift`, `Tests/Fixtures/README.md`, `Web/playground/README.md`, `.gitignore`),
"The flip" as amended, and this file's round 1 sections. Every probe ran in a scratch folder outside the repo;
nothing of it is committed.

**Verdicts on round 1's findings**

1. **BLOCKER (the exclusion from tracking refs) — FIXED.** Re-derived: HEAD's `test.sh` run against the pre-fix
   `guard.py` (`ae1a257`) from a scratch copy of `bin/`: 37 passed, 4 failed — the repointed origin
   `clean — 1 commit` with `fresh` landing on the new remote, all ten commits there, `dev@example.com a clean
   start` among them; the unaskable remote clean, `main -> main` moved; the alias REFUSED, 3 matches. At HEAD
   41 of 41. The record's three mutations re-made by hand, each red as claimed (the ask's answer ignored: the
   merge case and the alias case; no local-commit filter: the commit-the-clone-lacks case; a failed ask taken as
   nothing held: the unaskable case). "The flip" carries the amendment (steps 2, 4, 5) as dispositioned. The fix
   carries new finding 1 below (its exclusion is narrower than the old one when a clone is behind its remote);
   that does not reopen the flip's hazard.
2. **MINOR (`insteadOf` empties the exclusion) — FIXED.** No URL comparison is left; the alias case red on the
   pre-fix guard (REFUSED, 3 matches), clean "1 commit" at HEAD. Its reach as the record states it (a new
   branch) is right.
3. **MINOR (README's scene count) — FIXED.** `ambient.json`'s order 25; `Web/dist/scenes.json`, its thumbs and
   `playground.json` 15 each; the sentence reads "fifteen of the scenes also run in a browser".
4. **NIT (`on`'s options with no value) — FIXED.** Re-derived at the shell, the pre-fix and the current
   `bin/ambient` under a throwaway HOME with a lock directory and `--min-idle 999999999` ahead: every missing or
   empty value exits 1 with nothing on stdout on the old road (bash 3.2, as the record says, not 127), and
   exits 2 with the one line `ambient on: <option> needs …` now. `swift test -c release --filter
   CommandRoadTests` at HEAD: 24 of 24. The pin's fences stand in the order `on` reads (the usage check first,
   the claim gate before any build). `clip`'s options and the unknown-argument help stay with the closeout
   ticket, as dispositioned.
5. **NIT (AGENTS.md's "only Esc") — FIXED** in `ac7bcc4` (`b13bff3` carried the record alone, as the record
   says); the keys named are README's table's (1 beside the arrows; ⌘, beside Tab, G and S).
6. **NIT (`*-screens`) — FIXED.** `git check-ignore -v --no-index` names `.gitignore:7` for a capture path;
   `git ls-files -i -c --exclude-standard` is empty (nothing tracked is newly ignored).
7. **NIT (the fixture under MIT) — FIXED as dispositioned.** `Tests/Fixtures/README.md` states provenance only;
   `cmp` against Variorum's main `Tools/stage`: identical; nothing enumerates `Tests/Fixtures`
   (`StageClaimTests` names `Fixtures/stage`), so the new file changes no test.
8. **NIT (the page README's "no site description") — FIXED.** `src/markup.ts:81` writes the page's own one-line
   description; the README now says so.
9. **NIT (`bin/ambient`'s long header line) — FIXED.** The header's widest line is 114 (line 17), the words
   unchanged, `bash -n` clean, the usage text printed from it whole.

**New findings**

1. **[MINOR]** · `bin/githooks/guard.py:251-272` (`held_commits`) with `:20-22`, `:601-602` and
   `README.md:318-320` · A clone that is BEHIND its remote now has history the remote already holds judged again
   when it pushes a new branch (or a new tag), and is refused, with advice that names the wrong remedy. The
   exclusion keeps only the advertised commits this clone has. When the remote's refs have moved past what the
   clone last fetched (the other Mac pushed; a PR merged on GitHub, whose merge commit no clone holds until it
   fetches), the advertised tips are unknown here and dropped, the shared history is reachable from nothing
   excluded, and it counts as outgoing; the pre-fix guard excluded it through the stale but still-held tracking
   refs. So "history the remote already holds is never judged again" (the docstring; README's new sentence; the
   refusal's own last line, "history the remote already holds never is") is false in a routine two-clone
   state, and an identity refusal there tells the reader to remake commits that are already published, where
   `git fetch` is the remedy. Fail-closed (nothing publishes); the cost is a false refusal and a misleading
   remedy. Likely met first right after this PR merges and before the flip: the private history carries the
   personal address on most commits, so the first new-branch push from a clone that has not fetched GitHub's
   merge commit refuses with identity matches on commits the remote already holds. · Evidence: reproduced in a
   scratch folder with the example list's identity class: a remote whose main holds one `dev@example.com`
   commit; a second clone pushes one commit onto main; the first clone, not fetched, pushes a new branch with
   one noreply commit — HEAD's guard: `REFUSED — this push would publish 2 matches` (the author and committer of
   the commit the remote already holds), with the remake advice; after `git fetch origin`, the same push:
   `clean — 1 commit`. The pre-fix guard, without a fetch: `clean — 1 commit`. · Proposed fix (the
   orchestrator's choice): (a) the honest minimum — `held_commits` also reports how many advertised commits this
   clone lacks; when that is non-zero and the push is refused, the refusal first says the remote holds commits
   this clone has not fetched and, if the clone is behind, `git fetch <remote>` and push again is the remedy
   (history the remote holds is then known and not judged), the remake advice qualified to match; the
   docstring, README:318 and the refusal's last line say "once this clone has fetched it". Or (b) the exact
   road — fetch the advertised commits this clone lacks, objects only, no ref written
   (`git fetch --no-tags --no-write-fetch-head -- <url> <sha>…`, perhaps kept to `refs/heads/*` and
   `refs/tags/*` so a host's pull refs are not pulled down), before the exclusion is computed; the flip's hazard
   stays caught (the public seed's history is unrelated to the private one). Pin, red at HEAD either way: a
   `test.sh` case after the alias case — a second clone pushes a commit onto main; this clone, not fetched,
   pushes a NEW branch over main (whose history holds `dev@example.com a clean start`); for (a) expect REFUSED
   with text naming `git fetch`, then after `git fetch origin` the same push clean "1 commit"; for (b) expect
   clean "1 commit" with no fetch.
2. **[NIT]** · `bin/githooks/test.sh:15`, with the new case at `:212-232` · The unaskable-remote case drives git
   through `core.sshCommand`, which an exported `GIT_SSH_COMMAND` overrides (git's own precedence); a developer
   whose shell sets it (a common way to pick a key) gets a false red: git's own push never connects, the hook
   never runs, the case fails. An exported `GIT_SSH_VARIANT` likewise overrides `ssh.variant simple` and changes
   the arguments the stand-in shifts. · Evidence: the suite at HEAD run with `GIT_SSH_COMMAND=false` exported:
   40 passed, 1 failed — "a remote that cannot be asked refuses the push", git's own `fatal: Could not read from
   remote repository.` · Proposed fix: `GIT_SSH_COMMAND GIT_SSH GIT_SSH_VARIANT` join line 15's `unset`. Pin:
   the suite under `GIT_SSH_COMMAND=false`: 40 of 41 today, 41 of 41 after.
3. **[NIT]** · `bin/githooks/guard.py:270` · In a partial clone (`--filter=blob:none`), `git cat-file
   --batch-check` lazily fetches every advertised commit the clone lacks from the promisor remote, one fetch per
   object, inside the pre-push hook. Correctness holds (a fetched commit is then rightly held), but each unknown
   advertised ref (a host's pull refs, another clone's branches) costs a round trip on every push and writes
   objects into the clone. · Evidence: a scratch partial clone of a `file://` remote with
   `uploadpack.allowFilter`; the remote gains three refs the clone lacks; `GIT_TRACE=1` over the same
   `cat-file --batch-check` shows three separate `git … fetch origin … --stdin` runs; with `GIT_NO_LAZY_FETCH=1`
   the call answers `missing` and fetches nothing. · Proposed fix: `GIT_NO_LAZY_FETCH=1` for that one call only
   (git 2.44 and later honour it; this Mac's Apple git is 2.54; an older git ignores it, keeping today's
   behaviour) — never in `ENV` as a whole, since the blob diffs need a partial clone's missing parent blobs. Pin:
   a `test.sh` case making such a partial clone, the remote gaining a ref it lacks, a push: clean, and
   `GIT_NO_LAZY_FETCH=1 git cat-file -e <that sha>` still fails afterwards; red today. (If finding 1 takes road
   (b), this folds into it.)
4. **[NIT]** · `bin/githooks/guard.py:17-18` · "That is the same advertisement git's own push computes what to
   send from." It is not: `ls-remote` reads the fetch side's advertisement and the push reads the receive
   side's, and the two differ wherever a host hides refs on one side (`receive.hideRefs`, `uploadpack.hideRefs`;
   GitHub's pull refs can be fetched and not pushed). Both directions are safe — refs hidden from fetchers are
   scanned again; refs shown only to fetchers are readable at the remote already — so this is wording. ·
   Evidence: a scratch bare remote with `receive.hideRefs refs/pull`: `ls-remote` lists `refs/heads/main` and
   `refs/pull/1/head`; the push's own advertisement (`GIT_TRACE_PACKET`) lists `refs/heads/main` alone. ·
   Proposed fix: "That is what anyone who can read the remote can already fetch from it, so nothing in it is
   published by this push." Docs, no pin.
5. **[NIT]** · `notes/vx-1140-plan.md`, the ledger's row 4 · It still reads "ROUND 1 SPAWNED 2026-12-01" after
   round 1's record, dispositions and fixes and this round. · Proposed fix: the row at the orchestrator's next
   record.

**Clean bill** (checked and found solid):
- Suites re-run: `bin/githooks/test.sh` 41 of 41 at HEAD (from a scratch copy of `bin/`); `node --test
  Web/playground/test/` 82 of 82; `node --test Web/test/` 26 of 26; `swift test -c release --filter
  CommandRoadTests` 24 of 24. The worktree was left clean.
- The new ask fails closed on every road read: a failing `ls-remote` refuses; an empty advertisement excludes
  nothing; an advertised blob, tree or tag object is dropped by type before `rev-list` (no `^<non-commit>`
  reaches it); the old shas still come from git's own push lines; `rev-list --stdin` takes any number of
  exclusions; `--` keeps a URL from reading as an option; the ask's stdin is closed.
- The URL asked is the one git pushes to: git hands the hook the URL already rewritten (probed: a `-c` insteadOf
  rule, a `pushInsteadOf` rule, a named remote under a `-c` rule — each handed the rewritten path), so dropping
  the push's `-c` settings cannot point the ask elsewhere; a relative remote path pushed from a subfolder
  resolves the same for git and for the ask (both run at the worktree's top; probed).
- The flip's hazard in its own shape stays caught whatever an old clone has fetched: an old clone that fetched
  the public seed holds an unrelated commit, which excludes none of the private history.
- `git_fatal` keeps one line and masks a URL's userinfo; the refusal passes through `printable`.
- `wants` in `bin/ambient`: defined before the `case`, reached by all four options, `${4:-}` safe under `set -u`;
  `--min-idle`'s whole-seconds check still follows it.
- The docs fixes read against the code: AGENTS.md's keys against README's table and `bin/ambient`'s header; the
  page README against `markup.ts`; the fixture note against README's rail 2 ("refreshed by hand").

## ROUND 2 DISPOSITIONS (the orchestrator, 2026-12-02)

**The severity arbitration on new finding 1 (a clone behind its remote is refused):** it stays **MINOR**. The harm class is round 1 finding 2's exactly — a fail-closed over-refusal, nothing publishes — and rating by harm kept round 1's own finding MINOR; frequency alone does not promote it. No new BLOCKER or MAJOR, so no round 3 (the run-phase rule); the final fixes below get the orchestrator's line-by-line check against each finding, since no later round reads them.

1. **MINOR (behind-remote refusal) — BUILD fix (a):** when the clone lacks advertised commits, the refusal NAMES `git fetch <remote>` as the remedy (in place of the remake-the-commits advice, which is wrong there), and the three never-happens claims (the docstring, the refusal's last line, README) are qualified honestly. Fix (b) — fetching inside a push hook — is declined: a guard should not mutate the clone's object store as a side effect. The reviewer's pin as named (red at HEAD).
2. **NIT (GIT_SSH_COMMAND breaks the fake-ssh case) — BUILD:** the env vars join the unset line; pin = the suite green under `GIT_SSH_COMMAND=false`.
3. **NIT (lazy fetches in a partial clone) — BUILD:** `GIT_NO_LAZY_FETCH=1` on that one call; the reviewer's named pin.
4. **NIT (the docstring's advertisement claim) — BUILD** the honest wording (fetch-side list, both directions safe).
5. **NIT (the ledger row) — FIXED by the orchestrator in this commit.**

## ROUND 2 FIXES (2026-12-02)

The fix-round implementer's record, kept current from the first commit. Opened at `2dcb58c`. The brief: "LADDER
ROUND 2" and "ROUND 2 DISPOSITIONS" above (finding 1 fix (a) only; NITs 2–4 BUILD; NIT 5 the orchestrator's,
already done), and "Cast and environment for this effort". Every pin is red on the tree before its fix, verified
by running the suite with the fix absent.

| finding | state |
|---|---|
| 2 NIT — `GIT_SSH_COMMAND`, `GIT_SSH`, `GIT_SSH_VARIANT` join `test.sh`'s unset line | DONE `695a1ee` — red at `2dcb58c` under `GIT_SSH_COMMAND=false`: 40 passed, 1 failed (`FAIL  a remote that cannot be asked refuses the push` / `fatal: Could not read from remote repository.`); green 41 of 41, and 41 of 41 with all three exported (`GIT_SSH=false`, `GIT_SSH_VARIANT=putty`) |
| 1 MINOR — a clone behind its remote: the refusal names `git fetch <remote>`; the three claims qualified | DONE `7fd63a9` (its row landed in the next commit: this file's edit had not applied when `7fd63a9` was made) — `held_commits` also counts the commits the remote's branches and tags name that this clone lacks (a tag by the commit it peels to; a host's pull refs never count, since a fetch never brings them); with that count non-zero a refusal names `git fetch <remote>` first and gives the change-the-commits advice only "if the push still refuses once this clone has fetched"; the docstring, the identity paragraph's last line and README say "once this clone has fetched it" and name the behind case. Pin (the reviewer's case, after the alias case): red on the pre-fix guard, 43 passed, 2 failed (`FAIL  a clone behind its remote: the refusal names the fetch`: REFUSED, 3 matches, the remake advice and "history the remote already holds never is"); green 45 of 45. A guard for the scoping (a host's pull ref the clone lacks; an up-to-date clone's refusal names no fetch): green on both sides, red under the mutation "every ref counts" (44 of 45). Mutation "the count always 0": the pin red again (43 of 45) |
| 3 NIT — `GIT_NO_LAZY_FETCH=1` on the one `cat-file --batch-check` | DONE `63cc163` — `git()` takes an `env`, and `held_commits`'s one `cat-file --batch-check` runs with `GIT_NO_LAZY_FETCH=1` (never `ENV` as a whole: the blob diffs need a partial clone's missing parent blobs); a commit the partial clone lacks now answers "missing" and counts as not fetched. Pin (the reviewer's case, last in `test.sh`): a `--filter=blob:none` clone of the remote over `file://` (`uploadpack.allowFilter`), checked to be a promisor clone that lacks the commit; the remote gains `unseen`; the partial clone pushes main — clean, 1 commit — and `GIT_NO_LAZY_FETCH=1 git cat-file -e <unseen>` still fails. Red on the guard at `253baf1`: 47 passed, 1 failed (`FAIL  a partial clone: asking what the remote holds fetches nothing` / `61313b22cb… was fetched into the clone`); green 48 of 48 |
| 4 NIT — the docstring's "same advertisement" sentence | DONE `6daa5de` — "That is the same advertisement git's own push computes what to send from" is gone; the docstring now says `ls-remote` reads the list the remote shows to fetchers, which can differ from the push's where a host hides refs on one side (GitHub's pull refs), and why either difference is safe (a ref hidden from fetchers: its history judged again; one shown only to fetchers: already fetchable, so nothing under it is published by this push). The same commit refines finding 1's "the guard itself never fetches" to name what makes it true since finding 3 (lazy fetching off for the one look), and rewraps the paragraph to its measure. Docs, no pin |
| the suite at the end (`bin/githooks/test.sh`) | DONE at `6daa5de` — 48 passed, 0 failed; under `GIT_SSH_COMMAND=false` 48 passed, 0 failed |

**Not done, or not as the dispositions put it:** finding 1's remake advice is CONDITIONED, not removed: with the
count non-zero the refusal names `git fetch <remote>` first and then gives the change-the-commits advice only "if
the push still refuses once this clone has fetched" (the reviewer's (a), "the remake advice qualified to match").
Dropping it outright would leave a clone a fetch does not fully catch up — a single-branch clone, a push by URL
(`git fetch <url>` brings only the remote's HEAD) — told to fetch on every push with no road forward. The count
is SCOPED to the remote's branches and tags (an annotated tag counted by its peeled commit): a host's own refs,
GitHub's pull refs among them, name commits no fetch brings, and counting them would name a fetch on every
refusal in a repo with pull requests; a guard case pins the scope. Fix (b) was not built (declined): the guard
fetches nothing. No other suite ran: only `bin/githooks/` and `README.md` (prose no suite reads) changed outside
this file. No flip step, stage claim, GUI launch, `bin/ambient install` or `/Applications` write was made; the
Variorum tree and the site repo were not touched; no history was rewritten; no push used `--no-verify` (the
suite's two pre-existing fixture pushes inside its own temporary folder aside). Every commit is under the noreply
identity, and every push went through the guard, clean.

**Per finding:**

1. **MINOR — `7fd63a9` (+ its record row in `253baf1`).** Mechanism, as the reviewer traced it: `held_commits`
   keeps only advertised commits this clone has, so when the remote's refs have moved past the clone's last fetch
   the advertised tips are dropped and the shared history is left out by nothing; a new branch then has history
   the remote holds judged again, and the old refusal told the reader to remake published commits. The fix
   counts what the clone lacks and makes the refusal say so, with the fetch as the remedy; the three claims say
   "once this clone has fetched it". Pin: the reviewer's case — red on the pre-fix guard, `43 passed, 2 failed`,
   `FAIL  a clone behind its remote: the refusal names the fetch` (REFUSED, 3 matches: `old.txt:1 [secret-word]`
   and the `dev@example.com` author and committer, with the remake advice and "history the remote already holds
   never is"); green 45 of 45; after `git fetch origin` the same push is clean, 1 commit.
2. **NIT — `695a1ee`.** Mechanism: an exported `GIT_SSH_COMMAND` (or `GIT_SSH`, `GIT_SSH_VARIANT`) beats the
   unaskable case's `core.sshCommand` / `ssh.variant`, so git's own push never reached the stand-in. Pin: the suite
   under `GIT_SSH_COMMAND=false` — red at `2dcb58c`, `40 passed, 1 failed`, `FAIL  a remote that cannot be asked
   refuses the push` (`fatal: Could not read from remote repository.`); green after.
3. **NIT — `63cc163`.** Mechanism: in a partial clone, `cat-file --batch-check` lazily fetches every advertised
   commit the clone lacks from the promisor remote. Pin: the reviewer's case — red at `253baf1`, `47 passed, 1
   failed`, `FAIL  a partial clone: asking what the remote holds fetches nothing` (`61313b22cb… was fetched into
   the clone`); green 48 of 48.
4. **NIT — `6daa5de`.** The docstring's advertisement sentence corrected (fetch-side list; both directions
   safe). Docs, no pin.

**Flags for the orchestrator** (nothing below was changed):
1. The two choices above (the conditioned remake advice; the heads-and-tags scope), each the honest shape as
   this session read it — for the line-by-line check.
2. For a push by URL, the remedy names that URL (`git fetch <url>`, the default branch's history only), and a URL
   carrying a password or token is masked in the line, so it is not paste-ready there.
3. The count says "commit" for every missing object a branch or tag names; a lightweight tag naming a blob or
   tree the clone lacks would be counted as one. Wording only.
4. `GIT_NO_LAZY_FETCH` needs git 2.44 or later (this Mac: Homebrew's 2.53 on the PATH, Apple's 2.54); an older git
   ignores it — the old behaviour — and the suite's partial-clone case would then fail at its first check, which
   is the honest answer there.


## LADDER CLOSED — the orchestrator's line-by-line check of round 2's fixes (2026-12-02)

No round 3 was earned (round 2 found no BLOCKER or MAJOR), so the final fixes got the architect's own line-by-line read against each finding, per the run-phase rule:

1. **MINOR (behind-remote) — VERIFIED.** The diff read whole: `held_commits` returns (held, unfetched); the peeled `^{}` line stands an annotated tag on its commit; the count keeps `refs/heads/` and `refs/tags/` only, so a host's pull refs never put the fetch advice on a refusal; the refusal names `git fetch <remote>` (credentials masked) FIRST and keeps the remake advice behind "if the push still refuses once this clone has fetched"; the no-findings path is untouched, so a clean push stays clean. **The implementer's two deviations are ACCEPTED:** the conditional remake advice is the reviewer's own "qualified to match" and dropping it outright would strand a single-branch clone or a push by URL; the branches-and-tags scope is what a fetch actually brings, pinned by its own case.
2. **NIT (ssh env) — VERIFIED:** the three variables joined the unset line with the why; the suite green under `GIT_SSH_COMMAND=false` re-run by the architect.
3. **NIT (lazy fetch) — VERIFIED:** `GIT_NO_LAZY_FETCH=1` rides exactly the one `cat-file --batch-check` call through `git()`'s new optional env; the blob diffs keep lazy fetching, as the comment says.
4. **NIT (the docstring's advertisement claim) — VERIFIED:** the fetch-side/push-side difference stated with why both directions are safe.

**The implementer's four flags, dispositioned:** the push-by-URL remedy line not being paste-ready (masked credentials, default-branch-only fetch) — RECORD-ONLY, honest as written; a lightweight tag on a blob or tree miscounted in the fetch COUNT — wording-only, RECORD-ONLY; `GIT_NO_LAZY_FETCH` needing git 2.44+ (an older git ignores it; only the test's first check would notice) — RECORD-ONLY; the two deviations — accepted above.

**The ladder's totals:** two rounds (cap five). Round 1: 1 BLOCKER · 2 MINOR · 6 NIT, all fixed with revert-verified pins where bug-class. Round 2: all nine verdicts FIXED; 1 MINOR · 4 NIT new, all fixed and architect-verified. **Closing suites, re-run by the architect at the branch head:** guard 48/48 (plain AND under `GIT_SSH_COMMAND=false`), page 82/82, engine 26/26. `swift test -c release` 834 tests in 77 suites at `fdb5fba` covers every changed Swift and `bin/ambient` line (nothing Swift changed after it; round 2's fixes live in `bin/githooks/` and docs, covered by the guard suite).

## THE FLIP — EXECUTED 2026-12-02, at her word

Her word came 2026-12-02 ("ok nice. i'm ready to flip it"), with her welcome note for the README's top (committed first, typos straightened, her words kept). The amended checklist ran in order:

1. The welcome-note commit was the last commit into the private repo's main.
2. BOTH existing clones repointed at the archive address BEFORE the rename — the Pro's (now `~/dev/ambient-private-archive`; hooks path made relative, the `ants` worktree link repaired) and the Air's, over ssh.
3. `lduarte-io/ambient` renamed to `lduarte-io/ambient-private` (frozen; never pushed again).
4. Fresh PUBLIC `lduarte-io/ambient` created and seeded with ONE commit of the merged tree (`bbff068`), author and committer both the noreply address.
5. `~/dev/ambient` is now a fresh clone of the public repo, with `bin/install-githooks` run and the noreply identity set. The Air's fresh clone waits for its next bout (its old clone is safely repointed at the archive meanwhile).
6. Verification, all on the fresh public clone: `bin/ambient build` exit 0 and `codesign --verify --deep --strict` passes; page tests 0 failures (the 82 TAP test names byte-identical to the reviewed tree's — the summary's 81-vs-82 is the reporter's leaf arithmetic, identical on both sides of the flip); engine tests 26 of 26; gitleaks clean over the seed's history and the tree; the private list through the guard's own parser, scopes and keeps: 0 unkept matches; the playground serves (index 200, the module 200 `application/wasm`). **The round-1 BLOCKER's simulation in the real repointed shape:** the archive clone pushed a private-history branch at a local bare stand-in holding only the public seed — REFUSED on identities, the stand-in received nothing.

Still hers: the two one-line public-address pointers (the site repo's copy-in script comment, Variorum's `Tools/ambient` comment), each at her word.
