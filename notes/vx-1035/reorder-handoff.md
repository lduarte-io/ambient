# VX-1035 — X2a, the panel's fixes from the live look: the unit's record

Branch `vx-1035/reorder`, worktree `~/dev/ambient-wt/v2/reorder`, cut from main `24da77f`. One Opus implementer, headless throughout: the window app was never launched. The acceptance unit: "she can re-order the scenes in the panel on the real screen, and the panel's two other faults from the look are gone." Its proof is the live look below (§6), which is the orchestrator's.

**State at the tip:** `swift build -c release` is clean from scratch with no warnings, and `swift test -c release` is green: 696 tests in 64 suites (676 before this batch). The STATUS block at the top of `Sources/Ambient/Host.swift` says the same in a few lines.

## 1. V1-1 — re-ordering that works (BUILT)

**The mechanism, as the live look found it.** SwiftUI's `List` with `.onMove` starts a system drag (`NSDraggingSession`). The window server draws its image in a window at layer 500, beneath the show (1000) and the panel (1001). So nothing was seen moving, the list opened no gap, and the drop changed nothing.

**As built: no system drag, and no system menu, anywhere in the app.**
- **The list** is a `ScrollView` of rows exactly one pitch tall (`ThumbnailPlan.rowHeight`: 59 pt on the Pro, 52 on the Air, 75 on a 1× screen). It is no longer a `List`, and nothing in it calls `.onMove` (`ScenesTab.swift`).
- **The handle (≡)** carries a plain `DragGesture(minimumDistance: 3, coordinateSpace: .global)`: a press and moves, with nothing that needs force, hover or a long press (`SceneRow.swift`).
  - The first move lifts the row. It follows the pointer vertically, drawn above its neighbours (z-order, a solid background, a soft shadow, a 1.2% scale), and the other rows slide aside to open the gap.
  - A release inside the list drops it there. Esc, or a release outside the list, puts it back.
  - Held within 36 pt of the list's top or bottom edge, the list scrolls under it, up to 14 pt a tick at 60 ticks a second.
  - The state is one value, `RowLift` (`Sources/AmbientKit/Host/RowLift.swift`): the start row, the pointer's travel, and the scrolling since the press. The view only feeds it. `BrowserRules.landingIndex` says where it lands (half a row's travel moves it one place, clamped), `gapShift` how the others stand aside, `autoScroll` and `clampedScroll` the edge scrolling. The drop goes through `BrowserRules.moveRow(from:to:)`, which is the old drop rule (`move(fromOffsets:toOffset:)`) reused. So `order` is written to her config sparse exactly as before, the host logs `ORDER   hers (panel)`, and the footer's Up next follows.
- **The row's menu**: a "…" button at the row's end, and the same four items on a right-click on the row. The items are Move to top, Move up, Move down and Move to bottom, each greyed where `BrowserRules.target` says it cannot apply.
  - It is **drawn inside the panel** (`RowMenu`, an overlay on the list), not as an `NSMenu`. The lookup reports, consistently across sources, that a system menu's window opens at `NSPopUpMenuWindowLevel` (101), beneath a level-1000 window, and that no public API raises it. That is the same failure as the drag.
  - It opens below its row, or above it near the list's end (`menuTop`). A choice, Esc, a click elsewhere in the list, scrolling, or a chip closes it.
  - The panel itself catches the right-click (`Panel.sendEvent`) and maps the point to a row with `BrowserRules.rowIndex`.
- **The keys**: a click on a row selects it (outlined), and so does a lift or a menu move. **⌥↑ and ⌥↓** then move it, repeating when held, and the moved row is scrolled into view (`scrollToShow`). They are not taken while a field is being typed in.
  - The routing is `BrowserRules.panelKey`, run before `KeyRule.pane`. During a lift, Esc puts the row back and every other key waits, so ⌘W cannot close the panel mid-gesture. With a menu open, Esc closes the menu, not the panel.
- **Only under All**, as before: under a group chip there is no handle, no "…", and no right-click menu or keys.
- The rows' own controls (minutes, switch, Play, Next, the thumbnail's double-click) are unchanged.
- **The fields' editor never drags its text**: the panel supplies a field editor (`FieldEditorWithoutDrag`) whose `dragSelection` refuses. A selection dragged out of a minutes field would otherwise be the one system drag left in the panel.

**Pins** (`Tests/AmbientKitTests/BrowserRuleTests.swift`; all are new rules, so there is nothing on the old code to be red, except the guard):
- `whereALiftedRowLands`
- `theOtherRowsOpenTheGap`
- `aRowDroppedWhereItLandsIsHerOrder` (equal to the old onMove drop, sparse, and a row put back writes nothing)
- `aLiftFollowsThePointerAndTheScrolling` (the whole gesture: press, travel, scroll, offsets, drop inside and outside)
- `theRowMenusFourMoves`
- `thePanelsKeysAroundALiftAMenuAndTheSelectedRow`
- `theListScrollsUnderALiftedRowNearItsEdges`
- `theRowUnderAPoint`
- `theMenuOpensBelowItsRowOrAbove`
- `everyRowIsOnePitch`
- **`NoSystemWindowsOverTheShowTests.nothingInTheAppStartsASystemDragOrOpensASystemMenu`**: a guard over `Sources/Ambient/*.swift`. It forbids `.onMove(`, drag sources, drop targets, `.contextMenu`, `Menu {…}`/`Menu(…)` and menu-style pickers, `NSPopUpButton`, and popovers. **RED ON OLD**: run against an extract of `24da77f`, it failed on exactly `ScenesTab.swift has a List's drag to re-order: .onMove(`.

## 2. V1-2 — "OFF lost focus to Ghostty" during a scripted title drag (TRACED)

**From the code.**
- The show ends that way only through `Host.applicationDidResignActive`. That path waits `FocusRule.settleSeconds` (0.3 s) and ends the show only if Ambient is still not active and another process is frontmost (`FocusRule.lostFocusEndsShow`).
- Nothing in Ambient activates another app before an exit. The only hand-back is `restoreScreen` inside an exit, and that would have been logged as that exit's cause.
- The panel cannot cause it either: it is `hidesOnDeactivate = false`, `becomesKeyOnlyIfNeeded = false`, level 1001, one of the app's own windows, and moving between it and the show never resigns the app (the live look clicked Play, Next and the switches many times without a `FOCUS` line).
- So the resignation came from outside the app, and Ghostty was activated, during the system drag.

**From the documentation (one Sonnet lookup).** Apple documents no road by which a drag session itself makes its source app resign active. The roads that do exist all run through another app:
- spring-loading over a window or a Dock icon activates the target (NSDragging.h, `NSSpringLoadingOptions`);
- a destination app may activate itself on a drop (terminals accept text drops);
- a synthetic mouse event that lands in another app's window is an ordinary click there.

How the window server chooses a drag's destination is not documented. A drag whose image was being drawn at layer 500, beneath every window of Ambient's, was being tracked where the show does not own the screen, and Ghostty's window lay right beneath the show.

**My reading.** I cannot name the exact road from the code and the docs; the most likely one is the drag's drop or hover reaching Ghostty. **I believe the trigger is gone**:
- nothing in the app can start a system drag any more (the guard pin, and the field editor);
- a lift is ordinary mouse-down, dragged and up events delivered to the panel's own window, the same events as clicking its buttons;
- a drag from a row's title now does nothing at all but select the row.

No pure rule changed, so there is no new `FocusRule` pin; `FocusRule` is untouched. The guard pin is this finding's pin too. The walk (§6, F) tries to reproduce it.

## 3. A1-1 — "stay until Space" holds every scene (BUILT)

**The mechanism.** The panel's choice wrote `rotateMinutes = 0`, and a scene with its own `minutes` still rotated (`Director.step` read `config.minutes(for:)`).

**As built.**
- A config key **`advance`** (Bool, default true) in `Sources/AmbientKit/Config.swift`: in `CodingKeys`, `Layer`, `apply` and `layer(over:)`, so it is layered and saved sparse exactly as `shuffle` is. `ambient.json` is unchanged; the default lives in code.
- `Director.step` rotates only when `config.advance` is true (`Sources/AmbientKit/Scene.swift`, one condition). Space, the queue, Play, `go(to:)` and the command road still move the show.
- The panel's choice (`BrowserRules.setMovesOn`) writes `advance` and touches no minutes, so "go to the next" brings every scene's minutes back exactly as they were.
- What the choice shows (`BrowserRules.movesOn`) is what is true now: `advance` is on, and some scene she plays has minutes above 0, its own or the usual ones.
  - Her file `{ "fps": 30, "rotateMinutes": 0 }` therefore still never rotates and reads "stay until Space".
  - Choosing "go to the next" from it brings back her last usual minutes, else the default file's (10, so nothing new is written), else ten. This is the one case where minutes change, because otherwise the choice could not take.
- The host logs `ROTATE  stays until Space (panel)` and `ROTATE  goes to the next (panel)`.

**Pins** (`Tests/AmbientKitTests/DirectorOrderTests.swift`, `StayUntilSpaceTests`):
- **`stayingHoldsASceneWithItsOwnMinutes`: RED ON OLD.** On `24da77f` the scene with its own 0.6 s moved on.
- **`goingOnAgainBringsEveryScenesMinutesBackAsTheyWere`: RED ON OLD.** The old rule lost the minutes when it had no memory of them.
- `theDirectorMovesNothingOnWhileAdvanceIsOff` (exact state; a queued scene waits for Space too)
- `advanceIsLayeredAndSavedSparse`
- `herFileFromBeforeAdvanceSaysStayAndEachChoiceWritesOnlyItself` (her real file through stay, go and stay, checked on disk: `["fps"]`, then `["fps","advance"]`, then `["fps"]`)
- Changed, with reasons:
  - `BrowserRuleTests.whenAScenesMinutesAreUp` is rewritten for the ruling (it pinned the old `rotateMinutes = 0`).
  - `SparseConfigTests.aWholeFileFromTheLastBuildLoadsAsItDidAndStopsPinningAtTheNextSave` adds `advance` to the keys the first build did not know (a fixture, not a behaviour).

## 4. V1-3 — the refusal alert (BUILT)

**The mechanism.** `NSAlert.runModal()` after `NSApp.activate(ignoringOtherApps: true)`. When the system declines the activation (an `open` from a terminal, VX-531), the alert is neither in front nor key: Ghostty kept the keyboard and the alert waited for a click.

**As built** (`Sources/Ambient/RefusalPanel.swift`, `Sources/AmbientKit/Host/RefusalAlert.swift`):
- The alert is a **non-activating panel** at the modal-panel level. It still asks for activation exactly as before, then is **ordered front regardless** and **made key**, which the lookup reports lets it take the keyboard while the app is not active.
- **Return, Enter or Esc** dismiss it (`RefusalAlert.dismisses`; also an OK default button).
- It **goes by itself after 20 s** (`RefusalAlert.isDue`, checked twice a second) and its text says so: "This closes by itself in a moment."
- The log says how it went: `ALERT   dismissed` or `ALERT   closed by itself`.
- Unchanged:
  - `ambient.refusing` is written before the alert and removed after it, by the same `leave(code)` beat as before;
  - the exit code is the same;
  - "already running" (code 5) still shows nothing;
  - the command road never shows it (`RefusalAlert.shows(door:code:)`), so no focus is taken there (rail 7).
- Rail 4 holds: nothing is posted, no tap, no assertion.

**Pins** (`Tests/AmbientKitTests/PaneRuleTests.swift`, `RefusalAlertTests`; new rules, so nothing to be red on old):
- `onlyTheIconDoorShowsItAndNeverForAlreadyRunning`
- `itSaysWhyAndThatItWillGoByItself`
- `returnEnterOrEscDismissesIt`
- `itGoesByItselfAfterAboutTwentySeconds`
- VX-1001's `aProcessRefusingToStartIsNotTheShow` stays green.

## 5. PROVISIONAL, doubted, or for her

1. **The row menu is drawn by the panel, not a native menu.** A native menu would open at layer 101, beneath the show (reported, not measured here). It looks and behaves like a menu (hover highlight, greyed items), but it is ours. To ask her: is it fine as it is?
2. **What "stay until Space" shows** is "does anything move on by itself" (`advance` on and some playable scene with minutes above 0). The other reading would be `advance` alone, which would show "go to the next" for her `{ rotateMinutes: 0 }` file although nothing moves on.
3. **Choosing "go to the next" while a scene has already been on screen longer than its minutes moves it on at once.** This is the standing rule: minutes count from when the scene arrived, as with any change of minutes. The other reading would start its minutes afresh at the choice. It is for the live look to judge.
4. **The right-click's row** is found by mapping the event into the hosting view's top-left coordinates, which SwiftUI's `.global` is believed to match. It is unproven until the walk (§6, H).
5. **The alert's keyboard** rests on a reported AppKit behaviour (a non-activating panel made key while its app is inactive), not one verified here. If Return does not reach it on the walk, the next roads are the cooperative `activate(from:)` retry, or accepting "front and gone by itself" without the keys.
6. **DragGesture under synthetic `cliclick` drags** is believed fine: it reads the same left-mouse-down, dragged and up events a hand makes. If the lift does not follow on the walk, the fallback is AppKit `mouseDown/Dragged/Up` on the handle, feeding the same `RowLift`.
7. **The custom field editor** should change nothing about typing. The walk (§6, L, M) checks it.
8. The handle's 36 pt edge zone and 14 pt a tick are first guesses; they are for the live look to tune.

## 6. THE WALK SCRIPT for the next live look (the orchestrator's; under a held stage claim)

**Setup.**
- Build the repo bundle from this branch (or main after the merge) with `bin/ambient build`.
- Raise it as at V1: `--command --allow-claimant <claim> --user-config <scratch>/config.json`, with a scratch config of `{}`. Keys go as raw key events (V1's instrument; cliclick's `kp:esc` is not seen as Esc). ⌥↓ is key code 125 with the option flag.
- Open the panel with Tab (48).
- Take one window capture first, and read the row and handle positions from it. A starting guess on the Pro (1728×1117 pt, panel 700×680 centred): the panel's left edge is near x 514 and its top near y 218; the list's first row starts about 112 pt below the panel's top; each row is 59 pt; the handle is about 27 pt in from the panel's left edge. So row *i*'s handle is near (541, 330 + 59·*i* + 30).
- Tail `~/.variorum/ambient.log` and the scratch config throughout.

**The re-ordering.**
- **A. The handle, down.**
  1. `cliclick dd:<handle of row 2>`, then `dm` in steps of 10 pt (with `w:40` between them) down 90 pt, and capture with the mouse still held.
  2. Expect row 2 drawn above the others with a shadow, under the pointer, and rows 3–4 slid up to open a gap.
  3. `du`. Expect row 2 to land two places down (`landingIndex`: 90 pt is 1.5 rows, which moves two places), a log line `ORDER   hers (panel)`, the config's `order` naming that order, and the footer's Up next following.
- **B. The handle, up.** The same from row 6, moving up 140 pt. It lands two places up.
- **C. Scrolling under a lift.**
  1. `dd` on a visible row's handle, then `dm` to about 10 pt above the list's bottom edge, and hold with `w:1500`. Expect the list to scroll and the lifted row to stay under the pointer.
  2. `du`. It lands further down than any visible row was; `ORDER`.
  3. Do the same at the top edge.
- **D. Esc puts it back.** `dd` on a handle, `dm` 60 pt, then raw Esc (53) with the mouse still down, then `du`. Expect the row to slide home, no `ORDER` line, the config unchanged, and the panel still open (that Esc did not close it).
- **E. Release outside.** `dd` on a handle, `dm` 300 pt to the left of the panel, `du`. Expect it put back and no `ORDER`.
- **F. V1-2's trigger.** Run the scripted drag from a row's **title** (not its handle) three times. Expect nothing to lift or move, only that row's selection outline. Expect no Ambient window at layer 500 in `CGWindowListCopyWindowInfo` during the drag, the show still up, and no `FOCUS` or `OFF` lines.

**The row's menu.**
- **G. The "…" button.**
  1. Click "…" on row 3. A card with four items appears beside the row, inside the panel (capture it).
  2. Click Move to top. Row 3 is now first, logged `ORDER`, and the card is gone.
  3. Open "…" on the first row: Move to top and Move up are greyed.
  4. Open it on the last row: the card opens above the row, and Move down and Move to bottom are greyed.
- **H. Right-click** (`cliclick rc:<row 5 title>`).
  1. Expect the same card for **row 5** (this proves the point mapping, §5 item 4).
  2. Raw Esc closes the card but not the panel. A second Esc closes the panel; reopen it with Tab.

**The keys and the rows' own controls.**
- **I. ⌥↑ and ⌥↓.**
  1. Click row 4's title (it gains an outline), then raw ⌥↓ three times. It moves down three places, staying in view, with `ORDER` each time.
  2. ⌥↑ once moves it back up one.
  3. Click into a minutes field and press ⌥↑. The caret moves in the field and the row does not.
- **J. Under a chip.** Click Seasons. Expect no handles, no "…", a right-click that does nothing, and ⌥↑ doing nothing. Click All again.
- **K. Reset order.** The config's `order` goes, and the log says `ORDER   the default (panel)`.
- **L. The rows' controls still work.** Type 3 and Return in a minutes field, then clear it. Flip a switch off and on. Press Play and Next (Next shows "Queued 1"), then use the footer's ✕. Double-click a thumbnail: it plays and closes the panel.
- **M. Field text is not draggable.** Type 12 in a minutes field, double-click to select it, and drag the selection out of the field. Expect nothing to move, no layer-500 window, and the field still editing normally afterwards.

**The "stay until Space" choice.**
- **N. Stay, then go.**
  1. Give a scene its own minutes of 0.1 (six seconds) and Play it.
  2. Choose "stay until Space". The config gains `"advance": false`, the log says `ROTATE  stays until Space (panel)`, and its minutes field still says 0.1. Wait 20 s: it is still on screen.
  3. Press Space (with the picture holding the keyboard): it moves on.
  4. Choose "go to the next". `advance` leaves the config and the minutes are unchanged. Play that scene again: it moves on after about six seconds.
  5. Then write the scratch config as `{ "fps": 30, "rotateMinutes": 0 }`, relaunch, and open the panel. "stay until Space" is selected.

**The refusal alert.**
- **O. Under the session's own claim.**
  1. Open the repo bundle by the **icon door** (`open <repo>/.build/Ambient.app`, with no `--command` and no `--allow-claimant`).
  2. Expect "The stage is in use", ending "This closes by itself in a moment.", in front of Ghostty. `CGWindowList` should show its window above Ghostty's, and Ambient's panel key or Ambient frontmost.
  3. While it is up, `bin/ambient status` says OFF and `~/.variorum/ambient.refusing` names its pid.
  4. Press raw Return (36). It goes, the log says `ALERT   dismissed`, and `ambient.refusing` is gone.
  5. Again with Esc (53): the same.
  6. Again, touching nothing for 25 s: it goes by itself, the log says `ALERT   closed by itself`, and `ambient.refusing` is gone.
- **P. The command road under the same claim.** `bin/ambient on` without `--allow-claimant` refuses in one line: no alert, and Ghostty stays frontmost.

## 7. Files this batch touched

- `Sources/AmbientKit/Host/`: `BrowserRules.swift`, new `RowLift.swift`, new `ThumbnailPlan.swift` (moved out of `BrowserRules.swift`, plus the row pitch), new `RefusalAlert.swift`.
- `Sources/AmbientKit/`: `Config.swift` (`advance`), `Scene.swift` (one condition in `Director.step`).
- `Sources/Ambient/`: `ScenesTab.swift`, new `SceneRow.swift`, new `PanelReorder.swift`, `PanelModel.swift`, `Panel.swift`, `HostPanel.swift`, `Host.swift`, new `RefusalPanel.swift`.
- `Tests/AmbientKitTests/`: `BrowserRuleTests.swift`, `DirectorOrderTests.swift`, `PaneRuleTests.swift`, `SceneTests.swift` (the one fixture).
- `README.md`, and this file.

Nothing under `Sources/AmbientKit/Scenes/` or `Sources/AmbientKit/Clip/` changed, nor `FocusRule`, `KeyRule`, `KoiUnchangedTests` or the rails.
