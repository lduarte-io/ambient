# VX-1035 — fix-1, the ladder's round-1 fixes: the unit's record

Branch `vx-1035/fix-1`, worktree `~/dev/ambient-wt/v2/fix-1`, cut from main `dfa2804` (main's `f095ef2`, n8 confirmed, merged in). One Opus implementer, headless throughout: the window app was never launched. Work order: `notes/vx-1035-plan.md` §14.1, every disposition built as written; n8 joined the batch at the orchestrator's word (via `nov22`) once confirmed.

**State at the tip:** `swift build -c release` from a cleared release folder, no warnings; `swift test -c release` green, 735 tests in 69 suites (723 on main before this batch; twelve new pins). Nothing launched, nothing installed; the frozen scenes, the rails, `FocusRule`, the sparse save and `KoiUnchangedTests` untouched (the city changed only in its billboard's clock and its header).

**How red on old was run.** One experiment build, after every fix was committed: each rule's body put back as the old code had it — for a rule that is new here (`panelClick`, `InstanceRule`, `HandlePress`, the tool's thumbnail defaults) the old code's own logic placed in the new rule's body — with the tests untouched; every pin below run against it (`.build/fix-1/redonold.log`), then the sources restored with `git checkout -- Sources/`.

## One line per finding

| Finding | Commit | Pin | Red on old | For the next live look |
|---|---|---|---|---|
| M1 | `3877460` | `CityTests.theBillboardSaysTheTrueTimeWhileTheSkyFollowsTheScenesClock` (two cases: 22:30 rolling to Monday 1:30; 3 pm to 6 pm) | YES — on the old rule both cases read the scenes' clock: "1:30" AM on MON NOV 16, and "6:00" PM; the frame read the same | At 8×, the city's billboard shows the true time and date while the sky races (and back at 1× nothing on the board jumps). |
| m1 | `3e50203` | `DirectorOrderTests.goToMidDissolveNeverQueuesASceneTwice` (the reviewer's sequence on the letters) | YES — the queue held c twice and c played twice | Queue rain, Space, Next on rain, Play another mid-dissolve: the footer shows rain once. |
| m2 | `182d047`, README `1be219c` | `BrowserRuleTests.aRightClickOpensARowsMenuOnlyOnARowAndIsSwallowedEverywhereElse` (the rule, `BrowserRules.panelClick`) and the guard `NoSystemWindowsOverTheShowTests.thePanelsFieldEditorOpensNoMenuAndDragsNothing` | YES — the old routing (open where the old code did, else hand it to AppKit) failed 8 expectations: off a row, under a chip, on another tab with the old frame, with no frame; the guard failed on the two missing menu overrides | A right-click in a Settings field (and the Clips seconds field) opens nothing and no window appears at layer 101; a right-click on a row still opens the in-panel card; open a row's card, ⌘, to Settings, then Esc closes the PANEL; back on Scenes a right-click on a row and a handle drag both still work (the list's frame is measured afresh — this relies on `onGeometryChange` calling its action when the tab's list appears again; if a drag after a round trip through Settings puts the row back instead of landing it, that is why). |
| m3 | `9d7fada` | — (README; checked against `AmbientRender --order`) | n/a | — |
| m4 | `746060c` | `NoSystemWindowsOverTheShowTests.revealSaysOnItsFaceThatItEndsTheShow` (a source guard) | YES — the old label "Reveal" | The saved line reads "Reveal in Finder (ends the show)" and fits the row; hover it with the window list up to read the tooltip's level (the guard changes only if tooltips are seen to hide). |
| m5 | `4458db9` | — (`ClipPlan.simulatedSteps` and its four test lines removed; a grep found no caller outside the tests) | n/a | — |
| n1 | `0edd501` | `ShowClockTests.onASlowFrameTheScenesClockMovesAsFarAsTheScenes`; `nonsenseIsNothing` updated to the capped rule | YES — on the old (uncapped) rule the clock ran ahead of the scenes on every slow frame, in all five speed/rate pairs, and the day-long frame | — (a slow frame is not something a look can make on purpose). |
| n2 | `b5adf55` | — (a log word in the app target, no headless road) | n/a | Start a clip, Esc, Esc: the log says `CLIP    asked to stop (the show ended)`. |
| n3 | `8945c4b` | `RenderThumbTests.aThumbnailIsTheBrowsersByDefault` (the built tool: its line says 40 s and seed 1, and its size is the bench's picture at pixel size 6) | YES — the old tool said seconds=20 and the show's size | — |
| n4 | `2482670` | — (comments) | n/a | — |
| n5 | `195d788` | — (README) | n/a | The banner check is still owed: post one with the show up, find it in Notification Center after Esc, no `lost focus` line. |
| n6 | `093e4a0` | — (a header) | n/a | — |
| n7 | `88fb429`, README `2d83ba0` | `AskFileTests.aMoveTheShowIgnoresIsLoggedAsIgnored` (the words, `AskFile.ignoredLine`, and that the Director does ignore both cases) | not possible: a new rule; the line is written by the host, which no headless test runs | `bin/ambient next` then at once `bin/ambient prev`: `PREV    ask: ignored, a dissolve to X was under way`. A `next` sent mid-dissolve logs `NEXT    signal: ignored, …` too (PROVISIONAL: the signal door is the command road's `next`, so it is treated as an ask; keys log nothing new). |
| n8 | `98322eb` | `InstanceRuleTests` (three: the helper alone is no show; another `Ambient` is; this process alone is not) | YES — on the old check (any other pid) the helper alone counted; `anotherAmbientIsAShow` and `thisProcessAloneIsNoOtherShow` are green on old by design (what must not change) | With `bin/ambient clip` writing from the installed bundle, a click on the icon starts the show. |
| VX-1042 | `98010d8` (its message begins "VX-1042:" rather than "VX-1035: VX-1042 —"; pushed, so left) | `BrowserRuleTests.escapeDuringALiftPutsItBackAndHoldsTheRestOfThatPress` (the rule, `HandlePress`) | YES — with the old hold (let go at the gesture's end and at the release) the press re-lifted after Esc, the release landed (an ORDER), and a stray move lifted | The walk below. |

## VX-1042 — Esc during a lift (traced, fixed, the proof owed on the screen)

**What the second look saw (§12, D):** handle held, row lifted, a raw Esc (53) posted with the button still down: the panel stayed open (right), and the release still dropped the row and saved the order.

**The trace, from the code.** Every key-down reaches `Panel.handled` before anything in the panel (both `performKeyEquivalent` and `sendEvent` go through it), and with a row lifted `BrowserRules.panelKey` says `.cancelLift`: `putBack` set `liftHeldBack` and cleared the lift. On the old code, the release could drop the row only if the lift was made again after that Esc, and the one thing that let the hold go mid-press was the gesture's own end: `handleGestureGone` (fired when the handle's `@GestureState` resets) cleared `liftHeldBack` — as did the release itself. So the old hold belonged to the GESTURE, not to the PRESS: if SwiftUI ends its DragGesture at the Esc (its key-up reaches the hosting view, since the panel swallows only the key-down) and recognizes it again from the still-held button with the press's original start, the next drag event lifts the row afresh with the full travel, and the release lands it — exactly what D shows. That SwiftUI does so is inferred, not observed: it is the one road through this code to what was seen.

**The fix.** The press's whole state is one pure value, `HandlePress` (`Sources/AmbientKit/Host/RowLift.swift`): the lift, and a hold that Esc sets and ONLY a new press lets go — `Panel.sendEvent` calls `pressBegan()` on every left mouse-down, before anything in the panel hears it. Neither the gesture's end nor the release lets the hold go; while it stands nothing lifts and nothing lands. A gesture the system cancels with no Esc still puts the row back and holds nothing (as before). The put-back is logged: `LIFT    NAME put back (esc)`, so the look can tell where an Esc went.

**What the orchestrator must do on the real screen to prove it** (repo bundle, scratch config `{}`, under a claim, tail `~/.variorum/ambient.log` and the config):
1. Tab to the Scenes tab under All. `cliclick dd:<row 2's handle>`, then `dm` down 60 pt in 10 pt steps (`w:40`); capture — the row lifted.
2. Post a raw Esc (key code 53) with the button still down; capture — the row back in its place, the panel open.
3. With the button still down, `dm` a further 30 pt down (the moves after the Esc are the case the old code failed on), then `du`.
4. Expect: one `LIFT    <name> put back (esc)` line; NO `ORDER` line after it; the config still `{}`; the panel open; the row where it started.
5. Then a fresh `dd` on the same handle, `dm` 60 pt, `du`: it lifts and lands (`ORDER   hers (panel)`) — the hold ended with the new press. Reset order afterwards.
6. If it fails: no `LIFT` line at step 4 means the Esc never reached the panel while the button was held (consumed inside the gesture) — the next road is an AppKit handle (`mouseDown/Dragged/Up` on an `NSView` feeding the same `HandlePress`, as the X2a record named); a `LIFT` line followed by `ORDER` means something outside `HandlePress` lifted the row again — send the log lines back.

## PROVISIONAL, doubted, or for her

- **n7, the signal door (PROVISIONAL):** a `bin/ambient next` (SIGUSR1) that lands mid-dissolve is logged as ignored too, since the command road printed "dissolving"; a key's ignored press logs nothing, as before. Ask: keep the signal's line?
- **m2, control-click (left as it was):** the rule routes the right button only, as the disposition says; a control-click is not treated as a right-click. The one system menu it could open, a text field's, is gone with the field editor's no-menu answer. Ask: should a control-click on a row open its card too?
- **m2, the frame after a round trip:** leaving the Scenes tab clears the list's frame; it comes back when the tab's list is measured again, which rests on `onGeometryChange` calling its action when the list appears (believed, not seen). The look's m2 line checks it.
- **M1, the greeting:** the board's whole text follows the true time — its time, its date, and the "GOOD EVENING" greeting above the date — since the greeting belongs to the board's words, not the sky.
- **n1, at 1× and after a long gap:** at 1× the scenes' clock stays the true time however long a frame took (the plan's rule), so only a speed other than 1× is capped. At a speed, a frame that took far longer than a step (a hang) leaves the scenes' clock behind the true time by what the simulation did not run; back at 1× the ease takes it home the short way.
- **n8, an unreadable executable:** a process listed under the app's id whose executable cannot be read still counts as another show (as every listed process did): two shows on one state file would be worse than a silent refusal.
- **VX-1042, the mechanism:** inferred from the code (above), not observed; the walk's step 6 says how to tell the other road.
- **m3:** the README paragraph names the scenes by config name in the play order; their titles are `AmbientRender --order`'s.

