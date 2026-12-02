# VX-531 — "activation was declined" from a background shell

## FOR A LATER READER

**Status: traced by reading, not reproduced. No fix claimed.** The live repro below needs the stage.

**The mechanism, as far as reading goes.** The show may only count as up once it is the active app,
because only the active app can hide the cursor (rail 7) and hear Esc and Space. The path:

1. `bin/ambient on` runs `open Ambient.app --args --command …` — a LaunchServices launch that asks for
   activation (the default; `open -g` would not).
2. The host (`Sources/Ambient/Host.swift`, `applicationDidFinishLaunching`) orders its window front and
   calls `NSApp.activate(ignoringOtherApps: true)` once, then waits 2 s for
   `applicationDidBecomeActive`; without it, it refuses with exit 9, "activation was declined".
3. Since macOS 14 activation is cooperative. The SDK says so in its own words: `NSApplication.activate()`
   "does not guarantee that the app will be activated at all … the other application should call
   `-yieldActivationToApplication:` … prior to the target application invoking `-activate`", and
   `NSApplicationActivateIgnoringOtherApps` "is deprecated in macOS 14 and will have no effect"
   (`AppKit.framework/Headers/NSApplication.h`, `NSRunningApplication.h`, MacOSX27.0 SDK).
4. Nothing on the command road ever yields: the app in front is whatever she or the coordinator last
   used, and a shell cannot make it call `yieldActivation`. When the terminal running `bin/ambient` IS
   the app in front, `open` is attributed to it and the launch's activation is honoured (the measured
   coordinator case in the README). From a background shell — ssh, a detached tmux session, a job with
   no GUI app behind it — nothing active stands behind the request, so the system may decline it, and
   the host refuses. The icon door is unaffected: a Finder or Dock launch is the user's own.

**What changed (instrumentation, not a fix).** At the 2 s mark the host now logs, in its `DECLINE` line,
the app in front, the door, the activation policy, key-window, `--return-pid`, and `retry-allowed=` —
the BOOL the system returns for one more request made the cooperative way
(`NSRunningApplication.current.activate(from: <front app>, options: [])`). It refuses 1 s later if that
did not bring it up. The deprecated `activate(ignoringOtherApps: true)` stays the first request: it is
the form measured to work on the coordinator's road; `NSApp.activate()` alone was measured not to.

**What a live repro needs** (the Pro, a stage window held for it; the show takes the screen):
- Control: the terminal in front, `bin/ambient on --min-idle 0` from it — expect `AMBIENT ON`.
- The case: another app in front (Finder, say), the same command from a background shell —
  `ssh localhost 'cd ~/dev/ambient && bin/ambient on --min-idle 0'`, or a detached
  `tmux new -d '…; read'` — expect exit 1 and a `DECLINE … retry-allowed=…` line in `bin/ambient log`.
- The same with `--regular` (Dock icon, regular policy), to see whether policy matters.
- The same while `log stream --level debug --predicate 'process == "WindowServer" OR process == "Ambient" OR subsystem == "com.apple.launchservices"'`
  runs, filtered for "activat", for the system's own reason.
- The same, then `osascript -e 'tell application id "io.lduarte.Ambient" to activate'` within 2 s, to
  see whether an Apple Event activation is honoured where the app's own request is not.
- The icon door, for completeness: expected to come up.

**Open (hers):** if no arm brings the show up from a background shell, the choices are product calls —
keep refusing (rail 7 as written), or let the command road come up unfocused with the cursor showing.
