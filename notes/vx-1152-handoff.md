# VX-1152 — handoff: Ambient for everyone

Written 2026-12-04 at the closeout of an overnight run (her word: "continue provisionally overnight and I will address all handoffs and issues in the morning"). The record is `notes/vx-1152-plan.md` (its FOR A LATER READER section first). This page is what still needs you.

## Your checklist

- [ ] **Approve or rewrite the words that are still mine** (each is built and marked PROVISIONAL; change any in plain words and a session lands it before the merge):
  - the panel's row caption, "‹Group› · ‹the scene's own summary›", cut at two lines, **a click unfolds it** (your ask, built and seen on the screen);
  - the chip line under a group chip, **"To change the order, go back to All."** (my overnight pick from the three I offered);
  - the panel's footer, **"Double-click a picture to play its scene and close this panel."** (you did not mention it);
  - the first-open line, **"Esc ends the show · Tab for scenes"** — you said "that's fine i think"; listed only so nothing is forgotten.
- [ ] **Look at the stills** if you want: the panel `~/dev/ambient-wt/vx-1152/notes/vx-1152-unit-c2-screens/after-open-valley.png` and `after-chip.png`; the first-open line `~/dev/ambient-wt/vx-1152/notes/vx-1152-unit-e-screens/built-valley.png`.
- [ ] **Merge the Ambient PR** (`VX-1152: …`, opened as a draft — PENDING its number, below) once the words above are settled — a merge commit. The README's "download" link points at `stargazing.tech/ambient`, which goes live with the site's page, so the merge, the release, the upload and the page are best one sitting (VX-1213).
- [ ] **VX-1213 — put it on the website** (a ticket of its own; the kickoff below starts it in a new session): your description for the page; the Cloudflare rule; the notarized release; the upload; the page; the installs.

## Kickoff for VX-1213 (paste into a new session)

> /architect-phase VX-1213
>
> Ambient 1.0 goes on my website. Read first: `~/dev/ambient-wt/vx-1152/notes/vx-1152-handoff.md` (or, once merged, `~/dev/ambient/notes/vx-1152-handoff.md`) and the site's `notes/handoffs/vx-1154-handoff.md` in `~/dev/stargazing.tech/wt-vx-1154` (or on the site's master once merged), then the site's `CLAUDE.md`. The order, each step at my word: (1) land my wording changes on the Ambient branch, then merge the Ambient PR; (2) the release on merged main — `AMBIENT_NOTARY_PROFILE=<my profile's name> bin/ambient release` in `~/dev/ambient`, attended (I may run it myself; it may ask once for the signing key, then waits twice on Apple); (3) I widen the Cloudflare rate-limit rule "dl downloads" to also match `/ambient/Ambient-`; (4) the upload, by the site's `notes/ambient-releases.md`; (5) my description replaces the draft on `/ambient`, I pass the door's words and the phone line, then the site PR merges; (6) `git pull` on both Macs, then `npm run deploy` at my word; (7) the new Ambient on both Macs. Stage acts go through the stage coordinator.

## What shipped (the branch, 136 commits; a two-round ladder, closed; five live looks on the Pro)

- **The season survives a rebuild** (VX-1155): a resize on the web and a new pixel size on the Mac keep the scene's season and its hour — one rule for both (`SeasonalScene`; the web's `show.remake`); seen on the Mac's real screen and in a 36-row browser walk.
- **The command road** (VX-1144, VX-1145): one-line usage errors; `--stage-dir` end to end, seen live.
- **Ambient's own home** (your D4): a Mac without `~/.variorum` keeps Ambient's files in `~/Library/Application Support/Ambient`; yours are unchanged.
- **The panel** (VX-1042, VX-1043): Esc puts a lifted row back (seen live); no hover hints left; the captions, now unfolding on a click.
- **The heavy scenes** (VX-1044): the shore and the sand garden about 40–45% faster at 32×, the flock about a fifth — every frame byte-identical, re-proved independently.
- **The download** (VX-1153): version 1.0 in one file; build numbers above your 627; `bin/ambient release` (test, build, sign with a secure timestamp, notarize, staple, the image, Gatekeeper's verdicts) — proven only as a dry run; the one-time first-open line, seen live.
- **VX-531:** closed at your word (did not reproduce).

## Evidence

`swift test -c release`: 914 tests in 92 suites, 0 failed, no warning (the orchestrator's own run on the final tree, quiet machine); `node --test Web/test/` 32/32 and `Web/playground/test/` 86/86; the scenes touched for speed byte-identical frame for frame, re-proved independently; the release's dry run end to end; five live looks on the Pro's screen, all green (the season at a new pixel size, Esc on a lifted row, `--stage-dir`, the first-open line, the image's window, the caption's click); the ladder: round 1 0 BLOCKER · 0 MAJOR · 4 MINOR · 5 NIT, round 2 0 · 0 · 3 MINOR · 4 NIT, all fixed (two of round 2's were hollow by their pins and the screen); the valley's rebuild timed on a quiet machine (VX-1224).

## Not done, and why

- Nothing has been sent to Apple: the secure timestamp, notarization, stapling and Gatekeeper's verdicts first run in your attended release.
- A quiet-machine timing for the valley's autumn build (the Pro was loaded all night) — VX-1224 carries the finding.
- The Mac app writing into its own folder on a Mac with no `~/.variorum` has not been seen live (both your Macs have the folder); a spare macOS account would show it — optional.

## Tickets filed

- [ ] VX-1213 (High, Task, Todo): Ambient 1.0 on the website — your description, the download rule, the notarized release, the upload, the page live, the installs.
- [ ] VX-1224 (Low, Improvement, Backlog): the valley's picture costs about twice as much to build in summer and autumn as in spring and winter (seated under the reopened residual umbrella VX-1143).

Also touched on the board: VX-531 closed at your word; VX-1127 (the site's own ticket for the resize) closes when the site PR merges.
