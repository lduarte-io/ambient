# Ambient and your coding agent

This page is for people who run a coding agent on their Mac and would like it to put Ambient on the screen
while they are away, and take it down before anything needs the screen. It documents a door; it is not an
instruction to an agent working on this repository. (An agent working on Ambient itself: the build and the
test loop are in README.md, "Dev aids"; never run `bin/ambient install`, which replaces the installed app,
and never put the show up unless your person asks for it.)

## The pattern

Ambient is a full-screen show of living pixel scenes. It was made for one setup: an agent working through
the night on a Mac nobody is sitting at, raising the show once the machine has been idle a while and
lowering it the moment any work needs the screen (a UI test, a screenshot, an app that must come to the
front). The agent drives it through one script, `bin/ambient`, and Ambient keeps the rules that make that
safe on its own side: it will not come up while someone is using the Mac, it leaves the moment the screen is
claimed or another app takes the keyboard, and nothing it does pretends to be you.

You need nothing else: no daemon, no settings, no claim machinery. Clone the repo (README.md, "Installing"),
point your agent at `bin/ambient`, and give it the block at the end of this page.

## The command road

Each command but `list` and `log` prints one line on stdout that says what happened; so does a usage
error (exit 2), which names the command and what was wrong — but an unknown command, which prints its one
line and then the whole usage (exit 2). `bin/ambient help` prints the whole usage (exit 0).

| command | what it does | exit |
|---|---|---|
| `bin/ambient on` | starts the show and returns once its window is verified up (visible, in front, the cursor hidden); idempotent | 0 up, or already on · 1 refused · 2 usage |
| `bin/ambient off` | stops it, synchronously | 0 gone, or it was not running · 1 it could not be stopped |
| `bin/ambient status` | `RUNNING scene=… pid=… since=… bundle=…` or `OFF` | always 0 |
| `bin/ambient next` | dissolves to the next scene | 0 |
| `bin/ambient prev` | dissolves to the scene before | 0 · 1 the request could not be written · 2 usage |
| `bin/ambient scene NAME` | dissolves to that scene now | 0 · 1 the request could not be written · 2 usage |
| `bin/ambient queue NAME` | plays that scene after the one on screen | 0 · 1 the request could not be written · 2 usage |
| `bin/ambient list` | the scenes, in the order they play | 0 · 1 the build failed |
| `bin/ambient log` | the last lines of the show's log: why it came and why it went | 0 |

`next`, `prev`, `scene` and `queue` with no show up change nothing and say so (`AMBIENT OFF — …`), exit 0.

`on` takes `--scene NAME` (open on that scene), `--stay` (keep every scene until asked to move on),
`--stage-dir DIR` (a lock of your own, under "Claims" below) and `--min-idle S`, the idle gate: `on` refuses while the Mac's input has been idle for less than `S` seconds
(default 120), checked before the launch and again just before it. The idle time is the system's own
count of seconds since the last keystroke, click or pointer move, read and nothing more. A refusal is one
line naming why (`AMBIENT REFUSED — someone is using the Mac (HID idle 31 s < 120 s)`); it is the normal
answer when someone is there, not an error to retry in a loop.

Which app `on` runs: `/Applications/Ambient.app` when one is there (the download, or `bin/ambient install`), else the repo's
own build, `.build/Ambient.app`, built first. The first `on` in a fresh clone therefore builds the
package, which takes a few minutes; `bin/ambient build` does that ahead of time. The show is launched
through LaunchServices, so it outlives the shell that started it.

macOS decides whether an app may come to the front. Should the system decline, `on` refuses with
`activation was declined` (exit 1), and the show's log has a `DECLINE` line with the system's own verdict.
It was feared from a background shell (ssh, a detached tmux session); run live five ways, a new detached
tmux session among them, it did not happen on the present app, and VX-531 is closed as not reproducing
(`notes/vx-531-activation.md`; the first live look in `notes/vx-1152-plan.md`).

## Claims: sharing the screen

If more than one agent, or a test runner, works on the Mac, the screen needs an owner. Ambient reads one
convention for that, the stage claim:

- The lock is the directory `~/.variorum/stage.d` (or the one `on --stage-dir DIR` names, below); a claim is
  the file `claim` inside it, with a line `WHO=…` and a line `REASON=…`.
- **Any claim whose reason does not start with exactly `HOLD:` ends the show** within about 0.3 seconds (the
  show reads the lock four times a second) and makes `on` refuse. A claim that starts with `HOLD:` is the
  idle hold of whoever runs the show: the show may play under it.
- A lock directory without its claim file, or a claim file without both lines, counts as a claim (the
  show gives it half a second's grace first, so a claim being written does not end it for nothing).
- No directory, no claim: the stage is simply free, and only the idle gate and the keyboard decide.

A minimal claim, for a setup with no claim machinery of its own (`mkdir` is the atomic step, so two
claimants cannot both win; the file is read as shell, so write the values with `printf %q`):

```sh
mkdir -p ~/.variorum && mkdir ~/.variorum/stage.d || { echo "the screen is someone else's"; exit 1; }
printf 'WHO=%q\nREASON=%q\n' my-agent "ui tests" > ~/.variorum/stage.d/claim
# … the work that needs the screen …
rm -rf ~/.variorum/stage.d
```

The show quits on its own within the second; run `bin/ambient off` right after claiming if the work must
not start until the screen is clear.

A lock that lives elsewhere: `bin/ambient on --stage-dir DIR` reads the claim in `DIR` (the lock directory
itself, the one that holds `claim`) in place of `~/.variorum/stage.d`, and the show it starts watches the
same `DIR`. Nothing else takes it: `off`, `status` and the rest find the show by its state file, wherever
its lock is.

## Why it is safe to hand to an agent

- **It never fakes activity.** It posts no events, installs no event tap and takes no power or
  user-activity assertion; the only thing it reads about input is the idle time, and only `on` reads it.
  Your Mac's own sleep and lock settings stay in charge (the show pauses while the display sleeps).
- **It gets out of the way.** A claim ends it. So does another app really taking the keyboard: ⌘Tab,
  Spotlight, an app that brings itself to the front. The show covers the screen, so staying up would hide
  whatever you are now typing into.
- **Of the keys the show answers, only Esc ends it.** Space, the arrows and 1 change the scene or its
  speed, Tab, G, S and ⌘, open its panel, R starts the scene afresh, and every other key is swallowed
  silently, so nothing typed at a covered screen lands in an app behind it. The mouse plays with the scene
  and never ends the show. Brightness, volume and media keys keep working.
- **Notifications wait.** Banners and alerts are drawn beneath the show and wait in Notification Center.
- **It is exactly one process.** `on` says ON only once the window is up, and a show that never gets there
  is taken down, so exit 1 always means not up. `off` stops the one process the state file names, never
  every process called `Ambient`.
- **It cleans up.** Every exit it controls shows the cursor again; if it is killed outright, the window
  server does. When you end it, focus goes back to the app that was in front; when a claim or another app
  ends it, focus stays where it went.

## The files

| path | what |
|---|---|
| `~/.variorum/stage.d/claim` | the stage claim (above); Ambient only reads it |
| `ambient.state` in Ambient's home | the running show: its pid, scene, start and window; removed when it exits |
| `ambient.log` in Ambient's home | one line per start, scene change and exit, with the reason (`bin/ambient log` shows the last lines) |
| `ambient.ask` in Ambient's home | one request from `prev`, `scene` or `queue`, taken and removed by the show |
| `ambient.refusing` in Ambient's home | the pid of an Ambient that is refusing to start, while it does |
| `~/Library/Application Support/Ambient/` | your own settings (`config.json`, only what differs from the defaults), the weather choices, the last scene; on a Mac that had never run Ambient, the `first-open` mark until the app's one first-open line has been shown (README, rail 5) |
| `~/Movies/Ambient/` | clips, when you save one |

**Ambient's home** is the folder of its own four files. On a Mac that has `~/.variorum` it is `~/.variorum`;
on a Mac without it, it is `~/Library/Application Support/Ambient/`, beside your settings. The show decides
when it starts, and `bin/ambient` by the same rule each time it runs. Setting up a claim (above) makes
`~/.variorum`, and from the show's next start its four files join the lock there; until then `bin/ambient`
finds a show that is already up in either folder. The lock itself never moves: it is `~/.variorum/stage.d`
(or your `--stage-dir`) whether or not the folder exists.

Why `~/.variorum`: the name is Variorum's because the show began there, as the screen show of another
project, Variorum, whose stage tool keeps its lock in that folder and stops the show when a claim is made.
Ambient keeps its files beside that lock only where the folder already is, so that tool can find the
show; a Mac that never had the folder never gets it from Ambient. Nothing in it belongs to Variorum, and you
need nothing of Variorum's.

## Paste this into your agent's instructions

Adjust the path to where you cloned the repo.

```markdown
## The screen show (Ambient)

Ambient is a full-screen pixel show I like on the Mac while I am away. Its command is
`~/dev/ambient/bin/ambient` (each command prints one line).

- When you begin a stretch of work that needs no screen and I have stepped away, run
  `~/dev/ambient/bin/ambient on`. It refuses by itself (exit 1, one line) while I have used the Mac
  within the last two minutes or the screen is claimed. A refusal is normal: carry on with the work, and
  try again later rather than in a loop.
- Before anything that needs the screen (launching or driving an app, UI tests, screenshots, anything
  that takes focus), run `~/dev/ambient/bin/ambient off`. It returns once the show is gone (exit 0, also
  when it was not running). Put the show back up afterwards only if I am still away.
- `~/dev/ambient/bin/ambient status` says `RUNNING …` or `OFF`.
- Never end the show any other way: no killing processes by name, no keystrokes or clicks sent to it.
- Never run `bin/ambient install`; installing the app is mine to do.
```

If several agents share the Mac, add the claim (above) to the steps that need the screen: claim first, do
the work, remove the claim.
