# Ambient — handoff for your morning (VX-997)

Written 2026-11-16, at the end of the overnight run. The full record is `notes/plan.md` in this repo; this page is what needs you.

## Your checklist

- [ ] **Watch it.** Double-click **Ambient** on the Desktop. Esc closes it, Space is the next scene, `⌘,` or `S` opens settings. Seventeen scenes, ten minutes each by default.
- [ ] **Merge the Variorum side, or tell me to.** Draft PR lduarte-io/Variorum#8. The coordinator (nov12) ran its trial from the branch, all four steps clean, and read the rewritten skill lines. It is unmerged because you said the coordinator tries it first and you say when.
- [ ] **One history call on that PR (M7).** An early commit on the branch printed this app repo's clone address into Variorum, which is public. The address is gone from the branch's tip but stays in seven of its commits, and a merge commit keeps them. It names your public handle and this repo's name, nothing else. Accept it, or have the branch rewritten before the merge (a force-push, so yours to say).
- [ ] **Three provisional choices, yours to overrule:** the billboard's temperature comes from Open-Meteo and is off until you turn it on and type your own place (the pane shows a placeholder, 40.7, −74.0, sent nowhere); the coordinator's command runs the installed app rather than building from the repo; which scenes are colour (bonsai, valley, lighthouse, fireflies, jellyfish, ants, shore, city, colour koi) and which black and white.
- [ ] **The Air.** Clone this repo there and run `bin/ambient install`. Not done; it needs the Air.
- [ ] **The memory note `coordinator-ambient-scenes`** still describes the old StageAmbient. I rewrite it when PR #8 merges, not before.

## What to judge when you watch

- **Snow on pines** was the weakest scene; a polish pass merged overnight (see "Snow on pines" below). Judge whether its sky is now too busy under cloud.
- **The valley** is the brightest scene (a snow field, a day sky). Its burn-in number is 52% against a 60% limit, the closest of any.
- **The bonsai's bird.** The agent added a small bird made of characters, `(o>`, that perches on the crown. Nobody asked for it. Keep or cut.
- **The shore's foam.** Every still I looked at fell between waves, so I have not seen the run-up, which is the scene's centre.
- **Murmuration** sometimes winds the flock into a dense ball rather than a ribbon.
- **Rain's** mist grain is fairly dense across the whole frame.
- **The sand garden's** fading stage looks busier than its combed stage when several pebble rings overlap, and its leaf only reads up close.
- **Brightness keys.** Press them with the show up. My walk could only send synthetic ones.
- **A notification.** If one ever draws over the show, tell me. In my test no window sat above it, but I could not establish that the banner was drawn at all.
- **The "stage is in use" alert** (the icon while a walk holds the stage): see whether Return dismisses it. My Return did not reach it; my click did.

## What is true now

- **The app:** `/Applications/Ambient.app`, signed with your Developer ID, a shortcut on the Desktop. Only Esc ends it; brightness, volume, every other key and the mouse leave it up; a walk claiming the stage still takes it down. Settings: each scene on or off and its minutes, default minutes, dissolve, frame rate, pixel size, weather. A save writes only what you changed.
- **Seventeen scenes.** Black and white: koi (the original, byte-identical), the koi pond you can touch, rain, night sky, murmuration, sand garden, Life garden, snow on pines. Colour: koi, city, bonsai, valley, lighthouse, fireflies, jellyfish, ant colony, shore. Every one answers the pointer.
- **Tests:** 385, green in release, no compiler warning. Every scene is built and stepped at every picture size the pane can reach on both Macs.
- **Reviewed:** two cold-review rounds on the app's own code and two on the coordinator's side, all findings fixed or recorded, no blocker or major finding left open. The scenes themselves were soaked rather than read line by line: two simulated hours each, no crash, no memory growth.
- **Seen on the Pro's screen (05:40–05:50, a stage window from nov12, nobody at the Mac):** the show up in half a second from a background shell; keys, Space, the pane, live pixel size 3 → 4 → 3, Esc for the pane then the show, cursor and focus restored; the pointer's click drawing its ripple where it landed; the icon's refusal alert under a claim. Nothing of yours was left changed.
- **CPU on screen, share of one core:** koi 4.2% · city 5.5% · fireflies 7.0% · colour koi 8.7% · lighthouse 9.9%. Measured on a loaded machine, so they read high.
- **Since only Esc ends it** (nov12's point for you): a coordinator can no longer tell you touched the Mac from the show being gone. The command still refuses to raise it while you are at the keyboard.

## Snow on pines

The polish pass MERGED. I looked at its before-and-after sheet and it is plainly better under cloud: the pines now stand as dark tiered silhouettes with snow on every tier against a pale glow at the horizon, where before they were scattered diagonal strokes. In the moonlit lull it is a little better. What changed: a faint glow in the overcast behind the stand, fuller rounded snow on fewer, flatter tiers, the far ridge fading to grey in heavy snow. Its burn-in number moved from 28–35% to 31–35% (limit 50%), its speed did not change. Two things to judge live: under cloud about 7% of the pixels are lit now, up from about 2.5%, so the sky is busier and the smallest flakes blend into the glow in stills — motion should separate them, and nobody has seen that yet; and each seed lays out a different stand than before.

## Tickets filed

- [ ] VX-1001 (Low, Bug, Backlog): `status` says RUNNING while only the "stage is in use" alert is up.
- [ ] VX-1002 (Low, Improvement, Backlog): a performance pass on the colour koi pond and the lighthouse, after a re-measure on a quiet machine.
- [ ] VX-1003 (Low, Debt, Backlog): the full debug test run takes 8 to 16 minutes; release takes 17 seconds.
- [ ] VX-1004 (Low, Improvement, Backlog): the ant colony's birds and butterfly, written but never tested or merged.

Open under the umbrella as before: VX-460 (the scene set — the ten are built, plus three of your four extras; the branching manuscript page was left out at your word), VX-531 (activation declined from a background shell — not reproduced in eight launches, its original condition not recreated, so it stays open).

## Where things are

- This repo: `~/dev/ambient`, private at `lduarte-io/ambient`. Finished scene and fix branches are merged; their worktrees under `~/dev/ambient-wt/` are still on disk and can go at closeout (`ants` holds the unmerged birds and butterfly, VX-1004).
- Variorum: branch `vx-997-ambient-app`, worktree `~/dev/variorum-vx-997`, its in-flight row on main, draft PR #8. At the merge: pull main, then remove the old `Tools/StageAmbient/.build` folder on the Pro (111 MB of old build products).
- The live look's captures and CPU table are in the session's scratch folder, outside every repo, and go with the session.
