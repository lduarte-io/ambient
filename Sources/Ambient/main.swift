import AmbientKit
import AppKit
import QuartzCore

// Ambient — the window app. It puts one borderless black window over the built-in display at
// screen-saver level and shows the Director's frames, scaled up nearest-neighbour, at the configured
// frame cap. Window mode only: the offscreen aids are AmbientRender. The show is the pid its state file
// names, in Ambient's home (AmbientHome) — not every process called "Ambient", since this package's own
// tests run stand-ins of that name for a few seconds (README, rail 1).
//
// The rails (README.md), each held here; the decisions themselves are AmbientKit's pure rules:
//  1. The process is "Ambient" — never "Variorum".
//  2. A stage claim whose reason doesn't start with "HOLD:" ends it within ~0.3 s (polled 4×/s).
//  3. No screensaver machinery: an ordinary app window.
//  4. Nothing is posted and no power or user-activity assertion is taken.
//  5. Only Esc ends it; Space dissolves to the next scene; every other key is swallowed (KeyRule).
//  6. One small layer update per frame at ~12 fps; the scene is a few hundred pixels across.
//  7. The cursor hides while up and is shown again on every exit path we control; the window server
//     restores it if the process dies outright. Activation goes back to the app that was frontmost.
//  8. Everything in the scene moves, and the whole picture orbits by up to 2.5 points.

struct Options {
    /// Which door this launch came through: the icon (no arguments) or `bin/ambient on` (`--command`).
    var door = Door.icon
    /// The default config layer: the repo's `ambient.json` from the command, else the copy in the bundle.
    var config: URL?
    /// Her own config, which the settings pane writes; her weather choices sit beside it.
    var userConfig = AmbientConfig.userConfigURL
    var scene: String?
    var stay = false
    var seed: UInt64?
    var allowClaimant: String?
    var stageDir = StageClaim.defaultLockDirectory
    var returnPID: pid_t?
    /// Hiding the cursor and hearing Esc both need the app active, so the show takes activation while
    /// up and hands it back on every exit. --no-activate opts out (a dev aid: no keys, cursor visible).
    var activate = true
    /// VX-531's probe: come up as a regular app (Dock icon) instead of an agent, to see whether the
    /// system then grants activation to a launch from a background shell.
    var regular = false
    /// A self-test aid (`--first-open-line`, never passed by the command road): show the first-open line at
    /// this launch whatever the disk says, reading and writing no mark (FirstOpen).
    var firstOpenLine = false
    /// Ambient's home, decided once, at launch (AmbientHome): `~/.variorum` where that is a directory, else
    /// `~/Library/Application Support/Ambient`. The log and the state file live there, the command road's
    /// requests and a refusal's mark beside the state file; the show writes nowhere else for them, even if
    /// the folder appears while it is up.
    static let home = AmbientHome.folder()
    var log = Options.home.appendingPathComponent(AmbientHome.logName)
    var state = Options.home.appendingPathComponent(AmbientHome.stateName)

    /// Her weather choices and the fetcher's memory, beside her config.
    var weatherFile: URL { userConfig.deletingLastPathComponent().appendingPathComponent("weather.json") }
    var weatherMemoryFile: URL { userConfig.deletingLastPathComponent().appendingPathComponent("weather-reading.json") }
    /// The scene the show was on when it last ended cleanly (R-1035-6), beside her config.
    var lastSceneFile: URL { LastScene.url(besideUserConfig: userConfig) }
    /// The command road's requests (`bin/ambient prev|scene|queue`), beside the state file.
    var askFile: URL { AskFile.url(besideState: state) }

    static func parse(_ args: [String]) -> Options {
        var o = Options()
        o.door = Door.from(arguments: args)
        var i = 1
        func value() -> String? {
            i += 1
            return i < args.count ? args[i] : nil
        }
        while i < args.count {
            switch args[i] {
            case "--command": break
            case "--config": o.config = value().map { URL(fileURLWithPath: $0) }
            case "--user-config": if let v = value() { o.userConfig = URL(fileURLWithPath: v) }
            case "--scene": o.scene = value()
            case "--stay": o.stay = true
            case "--seed": o.seed = value().flatMap { UInt64($0) }
            case "--allow-claimant": o.allowClaimant = value()
            case "--stage-dir": if let v = value() { o.stageDir = URL(fileURLWithPath: v, isDirectory: true) }
            case "--return-pid": o.returnPID = value().flatMap { pid_t($0) }
            case "--input-since": _ = value() // an older wrapper's idle gate: input no longer ends the show
            case "--no-activate": o.activate = false
            case "--regular": o.regular = true
            case "--first-open-line": o.firstOpenLine = true
            case "--log": if let v = value() { o.log = URL(fileURLWithPath: v) }
            case "--state": if let v = value() { o.state = URL(fileURLWithPath: v) }
            default: break // LaunchServices may add arguments of its own; ignore anything unknown.
            }
            i += 1
        }
        return o
    }
}

// MARK: main

let options = Options.parse(CommandLine.arguments)
// The first-open line (FirstOpen): decided before anything is written, so the owed mark is the first file a
// launch on a Mac Ambient has never run on writes — the journal below makes the log's folder.
let showsFirstOpenLine = options.firstOpenLine
    || FirstOpen.atLaunch(door: options.door, home: FileManager.default.homeDirectoryForCurrentUser)
let journal = Journal(log: options.log, state: options.state)
let defaultConfig = options.config ?? Bundle.main.url(forResource: "ambient", withExtension: "json")
let (config, configProblems) = AmbientConfig.load(default: defaultConfig, user: options.userConfig)
for problem in configProblems { journal.line("CONFIG  \(problem)") }

let app = NSApplication.shared
app.setActivationPolicy(options.regular ? .regular : .accessory)
let host = Host(options: options, config: config, defaults: AmbientConfig.load(default: defaultConfig, user: nil).config,
                journal: journal, firstOpenLine: showsFirstOpenLine)
app.delegate = host
installEditMenu()
app.run()
