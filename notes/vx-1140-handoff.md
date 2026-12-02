# VX-1140 — handoff: Ambient is ready for open source; the flip waits for your word

Written 2026-12-02 at the closeout; **amended the same day: THE FLIP RAN at her word — this repo is PUBLIC at github.com/lduarte-io/ambient** (the execution record is the plan file's last section). The record is `notes/vx-1140-plan.md` (its FOR A LATER READER section first); this page is what still needs you.

## Your checklist

- [ ] **Look at the playground page.** From the repo (on `main` once this merges): `python3 -m http.server -d ~/dev/ambient 8000`, then open `http://localhost:8000/Web/playground/`. The title says "ambient" (yours on the site keeps "planet lillian"); every scene is in the strip; the corner links to the repo's address-to-be. `?title=hello` and the season glyphs work as on the site.
- [ ] **Read `AGENTS.md` and the README's "New here?" paragraph** — both are new public copy in your repo's voice; reword anything that doesn't sound like you.
- [ ] **Four privacy calls you already made, standing unless you reverse one:** the Colorado/Rome lines KEPT, the usage-budget lines KEPT, the planets' secret PUBLISHED with its code, the legacy Variorum script DELETED. Plus one optional: `Tests/Fixtures/README.md` now notes the stage fixture is copied from Variorum's AGPL `Tools/stage` (you own both); overrule the wording if you want it said differently.
- [ ] **The riders question (still open):** VX-531 · VX-1042 · VX-1043 · VX-1044 (all Low, app-code fixes) were offered as riders and not seated. They can also seat under the new residual umbrella VX-1143 — your word either way.
- [x] **THE FLIP — ran 2026-12-02 at your word.** The amended checklist is the plan's "The flip" section. In one breath: repoint every existing clone (Pro + Air) at the archive address FIRST; rename the private repo to `ambient-private`; create fresh public `ambient` seeded with one noreply-authored commit of the merged tree; fresh clones thereafter, each with `bin/install-githooks` + the noreply identity; verify (fresh public clone builds, the page serves, gitleaks clean, the guard's simulation re-run in the repointed shape). I run it when you say go; the Air's steps can wait for its next bout.
- [ ] **After the flip, two one-line pointers, each at your word:** the site repo's `scripts/playground-engine.mjs` comment and Variorum's `Tools/ambient` comment may name the public address.

## What shipped (the branch, 40+ commits, two-round ladder clean)

- **`Web/playground/`** — the full playground page, ported from the site nearly byte-close, framework-free, committed built output, engine loaded in place from `Web/dist` (no second module copy). Its README maps the site's paths and every divergence.
- **`AGENTS.md`** — the generalized agent door: the command contract with exit codes, the idle gate, the `HOLD:` claim convention with a minimal `mkdir` claim, why it's agent-safe, the `~/.variorum/` paths and their heritage, and a paste-ready block for anyone's agent.
- **`LICENSE`** (MIT) · the README freshness pass (the five stale "PR #8" passages now in the merged present; the "New here?" paragraph) · the home-path sweep (29 lines in 15 handoffs, now `~`-form).
- **The pre-push guard** (`bin/install-githooks`, `bin/githooks/`): gitleaks + your private-token list + identity checks over exactly what a push would publish, the already-held exclusion taken from the remote's LIVE advertisement (the round-1 BLOCKER: tracking refs would have let an old clone push the whole private history after the flip and say clean — reproduced, fixed, pinned), failing closed, 48 tests. Installed in this clone; the clone now commits under your noreply identity.

## Evidence

Guard 48/48 (and under `GIT_SSH_COMMAND=false`); page tests 82/82; engine 26/26; `swift test -c release` 834 in 77 suites, 0 failed — run both in this worktree and in a stranger-shaped fresh clone (`bin/ambient build` exit 0, codesign verifies); headless-Chrome walk 27/27 rows (every scene, two season turns, `?title=`, a phone viewport, reduced motion, wrong wasm Content-Type); gitleaks clean over full history and tree; home-path grep 0. Your installed Ambient (build 627), the Variorum debug store, the stage and `/Applications` were never touched.

## Tickets filed

- [ ] VX-1143 (Low, Umbrella, Todo): Ambient residuals — the open-source pass's small items.
- [ ] VX-1144 (Low, Improvement, Backlog): the command road's usage errors — clip's missing values, the unknown-argument help dump.
- [ ] VX-1145 (Low, Improvement, Backlog): pass `--stage-dir` through `bin/ambient on`.

Mobile parity: nothing mobile-visible. Variorum canon: untouched (no loaded-canon change, so no canon-size line is owed). The run's cast: Fable orchestrated and adjudicated; four Opus sessions implemented (two units, two fix rounds); two Opus cold-review rounds; subagent spend ≈ 2.0M tokens across the six sessions.
