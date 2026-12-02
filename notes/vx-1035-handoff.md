# Ambient, the second effort — your handoff (VX-1035)

Written 2026-11-23, at the close. The full record is `notes/vx-1035-plan.md` (its first section, FOR A LATER READER, is the summary); this page is what needs you.

## Your checklist

- [ ] **Watch it.** Double-click **Ambient** on the Desktop. It is build 525. Esc ends it; Tab (or G) opens the panel.
- [ ] **Try the things you asked for** (below, "What to try").
- [ ] **Tell me your taste calls** (below, "For your eye"). None blocks anything.
- [ ] **Name the version.** The app still calls itself 1.0. The old one is tagged `v1.0`; say what this one is.
- [ ] **Variorum's PR #8** (the coordinator's side, VX-997) is still held at your word. It now also carries the skill's updated lines about Ambient.
- [ ] **The Air.** `git pull && bin/ambient install` there when you want it.

To go back to the app as it was before this effort: `cd ~/dev/ambient && git checkout v1.0 && bin/ambient install` (and `git checkout main` afterwards).

## What to try

- **The order.** Space or → goes to the next scene in order; ← goes back. The default order is grouped: Seasons, Water, Places, Black & white.
- **The panel** (Tab or G): every scene with a small picture and its group. **Play** shows one now. **Next** queues it: it plays after the scene on screen, and the order then carries on from where it was. Drag the ≡ handle to re-order; the "…" on a row (or a right-click) has Move to top, up, down and to bottom; ⌥↑ and ⌥↓ move the selected row. **Reset order** brings the grouped order back. The chips filter by group.
- **Whether it moves on.** At the bottom of the Scenes tab: "go to the next" or "stay until Space", and "in this order" or "shuffled".
- **Speed.** ↑ and ↓ step through ½×, 1×, 2×, 4×, 8×, 16×, 32×; `1` is back to normal. It speeds the scenes' own time (a year in the seasons scenes, a day in the others); minutes on screen stay real minutes. The same row is in Settings.
- **R** starts the scene on screen afresh (a seasonal scene from the top of its year).
- **Clips** (the third tab): pick a scene, a length, a speed and a size, then Save clip. It writes a movie to `~/Movies/Ambient` while the show keeps running. A two-minute clip of the valley at 16× took nine seconds. "Reveal in Finder (ends the show)" does what it says. From the command line: `bin/ambient clip valley --seconds 60 --speed 16`.
- **It reopens where you left it.**
- **Click as much as you like.** The valley's ice now cracks at every click all winter; the sand garden and the koi ripples keep up.

## The scenes

- **New (eight):** Seasons in the high country (Colorado: peaks, aspens, a cottonwood, a creek, elk, thunderstorms, a fox in winter) · Tea garden (a Japanese garden through the year) · Wildflowers (the ASCII one, a sibling of the bonsai) · Reef · Big Sur · Starlings at dusk (the murmuration in colour over a wetland, a whole day and night) · Life, plainly (the clearer Game of Life) · Rome.
- **Reworked:** lighthouse · shore · jellyfish (jellyfish only, about forty-five of them) · city (all four seasons) · colour koi (a bank, a maple, lotus, baby koi, a frog, a turtle, ducklings) · rain · the Life garden · the murmuration's sky (the lines are gone).
- **As they were:** the valley (only its ice changed), the bonsai, snow on pines, fireflies, the night sky, the original koi.
- **Gone:** the ants.

## For your eye (taste calls, none urgent)

- **Wildflowers:** half of its day is night, and the night frames are very dim. One number shortens the nights.
- **Jellyfish:** the agent added a faint sand floor with one or two upside-down jellies. At a glance they read as pink anemones. Keep, or jellyfish in open water only?
- **Sand garden:** when you set down many pebbles, ring sets linger round the places pebbles were lifted from until the rake's next pass. The leaf is bigger and greyer so it reads.
- **Rain:** calmer in the middle of the pane; the top is still fairly stippled.
- **Clip defaults:** 15 seconds (30 may suit social media better), Large (2304 × 1492 on the Pro), the scene always starting afresh, and the choices not remembered between launches.
- **Burn-in:** four new scenes sit close to the limit (high country, Big Sur and Rome at 57 of 60; the tea garden at 56). They pass; if a bright patch ever seems to sit still on the panel, tell me which scene.
- **Life:** while you keep clicking faster than about every six seconds, the garden's season does not turn.
- **The debug test run** is down from 28 minutes to under 6 and is green again, but not the 2 minutes I aimed for. The one lever left is building the scenes optimised in debug builds (faster tests, harder to step through in a debugger). Yours to choose; release tests take half a minute either way.

## What did not work

- **Esc while a row is lifted** does not put the row back (VX-1042). The key is not delivered while the mouse button is held. Reset order, the row's menu and ⌥↑/⌥↓ all get you back.
- **Tooltips never appear in the panel** (VX-1043). The one that mattered is written on its button.
- **At 16× and 32×, live,** the two starling scenes and the sand garden cost several times more per frame (VX-1044). The show keeps up at 16× on the Pro. A saved clip is not affected: it is rendered offline.
- **VX-531** (the show refusing to come up from a background shell) was not reproduced: it came up all twelve times, and its original condition, the Debug Variorum app in front, was never recreated.

## What is true now

- **Installed:** `/Applications/Ambient.app` build 525, signed with your Developer ID, the clip helper signed inside it. Five installs happened during the run (372, 476, 485, 493, 525), each after a check.
- **Seen on the Pro's screen** in four short stage windows from nov22 (16:37, 18:29, 19:19, 21:24): the keys, the panel's three tabs, queue and play, the handle drag and the row menu, the stay choice, speed, reopening, the command line's verbs, saving and cancelling a clip, the refusal alert taking Return and leaving by itself, the city's billboard keeping true time at 8×.
- **Reviewed:** two cold-review rounds over the engine and app code. Round 1 found one major problem (the city's billboard ran on the sped-up clock), fixed and seen; round 2 found nothing major.
- **Soaked:** every scene for two simulated hours at both Macs' sizes, at 16× and 32×, and at every picture size the pane can reach: 722 runs, no crash, no leak.
- **Tests:** 738, green in release.
- **Not seen by anyone yet:** a drag upward, the list scrolling while a row is held near its edge, Reveal, the clip tab's scene buttons beyond the first, and every scene on the real panel for more than a minute. Yours by use.
- **Nothing mobile-visible.** No Variorum canon changed; Variorum's master plan carried one in-flight row for this run, now retired.

## How it ran (for the record)

- All of it at once for the last hour of the weekly limit, at your word; then your word to hand the twelve Fable agents' work to Opus successors, which finished every branch. From there Opus only, two at a time.
- Five times nov22 asked me to pause for another session's timing runs; each pause held.
- Two slips of mine, both in stage windows, both costing only minutes and reaching nothing on the screen: a shell glob broke my first launch line at the first look, and a safety check refused a command that bundled a scratch-folder removal at the last.

## Tickets filed

- [ ] VX-1042 (Low, Bug, Backlog): Esc while a scene row is lifted does not put it back.
- [ ] VX-1043 (Low, Improvement, Backlog): tooltips never appear in the panel.
- [ ] VX-1044 (Low, Improvement, Backlog): the starlings' flock, the sand garden and the shore are heavy at 16× and 32×.
- [x] VX-1035 (Medium, Umbrella, Done): this run.

Closed by this run: VX-1008 (see every scene and pick one; choose whether the show moves on), VX-1001 (the status bug), VX-1002 (the performance pass), VX-1003 (the slow debug tests); VX-1004 cancelled with the ants. Still open under VX-997 as before: VX-531, VX-460.

## Where things are

- This repo: `~/dev/ambient`, main at the closing commit. Every unit's branch is merged and deleted (their commits are reachable through the merges); the `~/dev/ambient-wt/v2` worktrees are gone. The first effort's old worktrees under `~/dev/ambient-wt/` are still there and can go when VX-997 closes.
- Each unit's own record: `notes/vx-1035/` (the handoffs, `soak.md`).
- The captures from the four looks were in the session's scratch folder and go with the session.
