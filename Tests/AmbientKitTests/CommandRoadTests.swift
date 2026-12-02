import Foundation
import Testing
@testable import AmbientKit

/// M1 (plan §11.4): `bin/ambient` finds the show by the pid this home's state file names, never by the
/// name alone while the file speaks, and with no state file only an `Ambient` running from one of the two
/// bundles the road launches itself (L2-3) — so no stand-in these suites start is ever taken for the show.
/// The real `bin/ambient`, run under a throwaway HOME. `on` runs only fenced, for its usage errors (a lock
/// directory and an idle gate no one meets stand before any build or launch); `install` never. Every run
/// but the `status`-only `defaultRoadStatus` sets `AMBIENT_TEST_BUNDLE` to this sandbox's own bundle folder,
/// which the no-state fallback then accepts in place of the installed app and the repo's bundle, so nothing
/// here can reach a real show. Serialized: one test's bundle-shaped stand-in must not be another test's
/// "show".
@Suite(.serialized) struct CommandRoadTests {
    typealias Sandbox = StageClaimTests.Sandbox

    static let command = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("bin/ambient")

    /// The sandbox's own app-bundle folder (`AMBIENT_TEST_BUNDLE`), and where a bundle-shaped stand-in runs.
    static func testBundle(_ box: Sandbox) -> URL { box.home.appendingPathComponent("stand-ins/Ambient.app") }
    static let bundleFolder = "stand-ins/Ambient.app/Contents/MacOS"

    /// `bin/ambient ARGS` under the sandbox's HOME, its fallback held to the sandbox's own bundle: its
    /// output (trimmed) and exit status.
    static func road(_ box: Sandbox, _ args: String...) throws -> (out: String, status: Int32) {
        try run(box, args, environment: ["AMBIENT_TEST_BUNDLE": testBundle(box).path])
    }

    /// `bin/ambient status` with the road's own fallback — the installed app's and the repo's bundles, as
    /// the coordinator runs it. Only `status`, which reads and signals nothing, is ever run this way.
    static func defaultRoadStatus(_ box: Sandbox) throws -> (out: String, status: Int32) {
        try run(box, ["status"], environment: [:])
    }

    static func run(_ box: Sandbox, _ args: [String], environment: [String: String]) throws -> (out: String, status: Int32) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [command.path] + args
        p.environment = ["HOME": box.home.path, "PATH": "/usr/bin:/bin:/usr/sbin",
                         "LANG": "en_US.UTF-8", "LC_ALL": "en_US.UTF-8"].merging(environment) { _, new in new }
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines), p.terminationStatus)
    }

    @Test func theCommandIsWhereTheTestLooks() {
        #expect(FileManager.default.isExecutableFile(atPath: Self.command.path))
    }

    /// The by-name road's old mistake: with no show and no state file, a stand-in named `Ambient` read as
    /// RUNNING (and `on` said ALREADY ON). Red on the old `pid_of` (`pgrep -x Ambient | head -1`).
    @Test func withNoStateFileABareStandInIsNotTheShow() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let standIn = try box.standIn("Ambient")
        defer { standIn.stop() }
        try #require(standIn.isUp)
        let (out, status) = try Self.road(box, "status")
        #expect(status == 0)
        #expect(out == "OFF")
        #expect(standIn.isUp)
    }

    /// With no state file, an `Ambient` running from a bundle the road launches IS taken for the show (a
    /// show still coming up, or one whose file is gone) — here the sandbox's own, through the harness's
    /// `AMBIENT_TEST_BUNDLE`. A guard of the rule's other side, not a red-on-old pin (the old road took any
    /// `Ambient`).
    @Test func withNoStateFileABundledAmbientIsTheShow() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { show.stop() }
        try #require(show.isUp)
        let (out, status) = try Self.road(box, "status")
        #expect(status == 0)
        #expect(out.hasPrefix("RUNNING ") && out.contains("pid=\(show.pid) "))
    }

    /// L2-3: with no state file, the road's OWN fallback (no test override) takes no stand-in these suites
    /// start for the show — not a bare one, not a script, not one in the sandbox's app-bundle folder: only
    /// the installed app and the repo's bundle count. Red on old, whose fallback took any
    /// `…/Ambient.app/Contents/MacOS/Ambient` — the sandbox's bundle-shaped stand-in included. (A real show
    /// up on this Mac may be named; a stand-in never.)
    @Test func theRoadsOwnFallbackTakesNoStandInForTheShow() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let bare = try box.standIn("Ambient")
        let script = try box.scriptStandIn("Ambient", traps: StageClaimTests.StandIn.ignoresTerm)
        let bundled = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { bare.stop(); script.stop(); bundled.stop() }
        try #require(bare.isUp && script.isUp && bundled.isUp)
        let (out, status) = try Self.defaultRoadStatus(box)
        #expect(status == 0)
        for standIn in [bare, script, bundled] { #expect(!out.contains("pid=\(standIn.pid) ")) }
    }

    /// The state file is the truth: of two processes named `Ambient`, `status` names the file's, and `off`
    /// stops that one and only that one. Red on old: `off` stopped the first by name, then killed every
    /// `Ambient` with `pkill -KILL -x`.
    @Test func theStateFilesPidIsTheShowAndOffStopsOnlyIt() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let bystander = try box.standIn("Ambient")       // started first: the lower pid, first by name
        let show = try box.standIn("Ambient")
        defer { show.stop(); bystander.stop() }
        try #require(show.isUp && bystander.isUp)
        try box.writeState(naming: show.pid)
        // A bare stand-in runs from neither the installed app nor the repo's bundle: its path is named.
        let exe = box.home.appendingPathComponent("stand-ins/sleep/Ambient").path
        #expect(try Self.road(box, "status").out == "RUNNING scene=koi pid=\(show.pid) since=2026-11-16T22:00:00Z bundle=\(exe)")
        let (out, status) = try Self.road(box, "off")
        #expect(status == 0)
        #expect(out.hasPrefix("AMBIENT OFF (stopped pid \(show.pid) in "))
        #expect(show.wasStopped)
        #expect(bystander.isUp)
    }

    /// TERM, then KILL — of the one pid. Red on old: its `pkill -KILL -x Ambient` took the bystander too.
    @Test func offKillsOnlyItsShowWhenTheShowIgnoresTerm() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let bystander = try box.standIn("Ambient")
        let show = try box.scriptStandIn("Ambient", traps: StageClaimTests.StandIn.ignoresTerm)
        defer { show.stop(); bystander.stop() }
        try #require(show.isUp && bystander.isUp)
        try box.writeState(naming: show.pid)
        let (out, status) = try Self.road(box, "off")
        #expect(status == 0)
        #expect(out.hasPrefix("AMBIENT OFF (stopped pid \(show.pid) in ") && out.hasSuffix(", needed SIGKILL)"))
        #expect(show.wasStopped)
        #expect(bystander.isUp)
    }

    /// `next` signals the state file's pid (a stand-in `sleep` dies of the SIGUSR1; the bystander is untouched).
    @Test func nextSignalsTheStateFilesPid() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let bystander = try box.standIn("Ambient")
        let show = try box.standIn("Ambient")
        defer { show.stop(); bystander.stop() }
        try box.writeState(naming: show.pid)
        #expect(try Self.road(box, "next").out == "AMBIENT NEXT — dissolving (pid \(show.pid))")
        #expect(bystander.isUp)
    }

    /// L2-4: a state file counts only while its pid is a live `Ambient` (or the old `StageAmbient`). One
    /// naming another program — a pid reused after a crash, the hook's KILL or a reboot — is stale: `status`
    /// is OFF, and `off` signals nothing and removes the file. Red on old, which kept any file whose pid was
    /// alive, so it was trusted until that pid died.
    @Test func aStateFileNamingAnotherProgramIsStaleAndOffRemovesIt() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let other = try box.standIn("Bystander")
        defer { other.stop() }
        try #require(other.isUp)
        try box.writeState(naming: other.pid)
        #expect(try Self.road(box, "status").out == "OFF")
        #expect(try Self.road(box, "off").out == "AMBIENT OFF (wasn't running)")
        #expect(!FileManager.default.fileExists(atPath: box.stateFile.path))
        #expect(other.isUp)
    }

    /// L2-4: a stale state file is as if there were none, so the no-state fallback still finds a show that
    /// is up without one (`on` had said "it did not stay up" of a show still coming up while such a file lay
    /// there) — and `status` reads no scene from the stale file. Red on old: OFF.
    @Test func aStaleStateFileLeavesTheFallbackOn() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let other = try box.standIn("Bystander")
        let show = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { other.stop(); show.stop() }
        try #require(other.isUp && show.isUp)
        try box.writeState(naming: other.pid)
        let exe = Self.testBundle(box).appendingPathComponent("Contents/MacOS/Ambient").path
        #expect(try Self.road(box, "status").out == "RUNNING scene=? pid=\(show.pid) since=? bundle=\(exe)")
        #expect(other.isUp)
    }

    // MARK: VX-1001 — a process refusing to start (the icon door's alert) is not the show

    static func refusalMark(_ box: Sandbox) -> URL { box.home.appendingPathComponent(".variorum/\(RefusalMark.fileName)") }

    static func markRefusing(_ box: Sandbox, pid: Int32) throws {
        let mark = refusalMark(box)
        try FileManager.default.createDirectory(at: mark.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(RefusalMark.contents(pid: pid).utf8).write(to: mark)
    }

    /// While the icon door's "The stage is in use" alert is up, its process is an `Ambient` running from
    /// the installed bundle with no state file — what the name fallback takes for a show still coming up.
    /// It marks itself (`RefusalMark`), and the road skips the pid the mark names: `status` is OFF, `off`
    /// signals nothing, the alert stays for her OK. Here the sandbox's bundle stands for the installed one.
    /// RED ON OLD: the old road said `RUNNING scene=? pid=…` and `off` sent the alert TERM.
    @Test func aProcessRefusingToStartIsNotTheShow() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let alert = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { alert.stop() }
        try #require(alert.isUp)
        try Self.markRefusing(box, pid: alert.pid)
        #expect(try Self.road(box, "status") == ("OFF", 0))
        #expect(try Self.road(box, "off").out == "AMBIENT OFF (wasn't running)")
        #expect(try Self.road(box, "next").out == "AMBIENT OFF — nothing to advance")
        #expect(alert.isUp)
        // Its own mark, while it stands: the road leaves it be.
        #expect(FileManager.default.fileExists(atPath: Self.refusalMark(box).path))
    }

    /// A mark whose pid is no live Ambient (a refusal that died before tidying, a pid since reused) hides
    /// nothing: a show coming up without its state file is still found, and the stale mark is removed
    /// as a stale state file is.
    @Test func aStaleRefusalMarkHidesNothingAndIsRemoved() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let other = try box.standIn("Bystander")
        let show = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { other.stop(); show.stop() }
        try #require(other.isUp && show.isUp)
        try Self.markRefusing(box, pid: other.pid)
        #expect(try Self.road(box, "status").out.hasPrefix("RUNNING scene=? pid=\(show.pid) "))
        #expect(try Self.road(box, "off").out.hasPrefix("AMBIENT OFF (stopped pid \(show.pid) in "))
        #expect(!FileManager.default.fileExists(atPath: Self.refusalMark(box).path))
        #expect(other.isUp)
    }

    // MARK: VX-1035 — prev, scene NAME, queue NAME (one line in ~/.variorum/ambient.ask) and the speed

    static func askFile(_ box: Sandbox) -> URL { box.home.appendingPathComponent(".variorum/\(AskFile.fileName)") }

    /// The request the script left for the show, as the show will read it.
    static func pendingAsk(_ box: Sandbox) -> Result<Ask, AskFile.Problem>? {
        (try? Data(contentsOf: askFile(box))).map(AskFile.parse)
    }

    /// Each verb writes its one line beside the state file of the sandbox's HOME — exactly what the show's
    /// own rule reads — and says so; nothing else is sent (the show's stand-in is untouched).
    @Test func prevSceneAndQueueLeaveOneLineForTheShow() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try #require(show.isUp)
        try box.writeState(naming: show.pid)
        for (args, ask, word) in [(["prev"], Ask.previous, "PREV"), (["scene", "city"], .go("city"), "SCENE city"),
                                  (["queue", "koi-ripple"], .queue("koi-ripple"), "QUEUE koi-ripple")] {
            try? FileManager.default.removeItem(at: Self.askFile(box))
            let (out, status) = try Self.run(box, args, environment: ["AMBIENT_TEST_BUNDLE": Self.testBundle(box).path])
            #expect(status == 0)
            #expect(out == "AMBIENT \(word) — asked (pid \(show.pid))")
            #expect(Self.pendingAsk(box) == .success(ask))
            #expect(try String(contentsOf: Self.askFile(box), encoding: .utf8) == AskFile.line(ask))
        }
        #expect(show.isUp)
        // Written whole: no temporary file is left beside it.
        let left = try FileManager.default.contentsOfDirectory(atPath: Self.askFile(box).deletingLastPathComponent().path)
        #expect(left.sorted() == [AskFile.fileName, "ambient.state"])
    }

    /// With no show up, nothing is written: a request lying there would be no one's.
    @Test func withNoShowNothingIsAsked() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        for args in [["prev"], ["scene", "city"], ["queue", "rain"]] {
            let (out, status) = try Self.run(box, args, environment: ["AMBIENT_TEST_BUNDLE": Self.testBundle(box).path])
            #expect(status == 0)
            #expect(out == "AMBIENT OFF — nothing to ask")
        }
        #expect(!FileManager.default.fileExists(atPath: Self.askFile(box).path))
    }

    /// A name that is no one word, or none at all, is a usage error and nothing is written.
    @Test func aBadNameIsAUsageErrorAndNothingIsWritten() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try box.writeState(naming: show.pid)
        for args in [["scene"], ["queue", ""], ["scene", "snow pines"], ["queue", "a\nprev"], ["scene", "a", "b"], ["prev", "now"]] {
            let (_, status) = try Self.run(box, args, environment: ["AMBIENT_TEST_BUNDLE": Self.testBundle(box).path])
            #expect(status == 2, "\(args)")
        }
        #expect(!FileManager.default.fileExists(atPath: Self.askFile(box).path))
    }

    /// `on`'s options that take a value, given none — missing, or empty as an unset variable an agent passes
    /// arrives — are a usage error like any other: one line on stdout naming the option, exit 2 (AGENTS.md's
    /// contract). Red on the old road, which died in bash's own `${2:?…}`: nothing on stdout, exit 1 (macOS's
    /// bash 3.2). `on` runs here only FENCED, twice over, so no case can reach a build or a launch even if
    /// the road regressed: a lock directory with no claim file in the sandbox HOME (the gate refuses it as a
    /// claim being written) and `--min-idle` beyond any idle time, ahead of the option under test.
    @Test func anOptionOfOnWithNoValueIsAOneLineUsageError() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.lock, withIntermediateDirectories: true)
        let fence = ["on", "--min-idle", "999999999"]
        let cases: [([String], String)] = [
            (fence + ["--scene"], "--scene"), (fence + ["--scene", ""], "--scene"),
            (fence + ["--seed"], "--seed"), (fence + ["--seed", ""], "--seed"),
            (fence + ["--allow-claimant"], "--allow-claimant"), (fence + ["--allow-claimant", ""], "--allow-claimant"),
            (["on", "--min-idle"], "--min-idle"), (["on", "--min-idle", ""], "--min-idle"),
        ]
        for (args, option) in cases {
            let (out, status) = try Self.run(box, args, environment: [
                "AMBIENT_TEST_BUNDLE": Self.testBundle(box).path,
                "AMBIENT_TEST_APPLICATIONS": box.home.appendingPathComponent("Applications").path,
            ])
            #expect(status == 2, "\(args) exited \(status)")
            #expect(out.split(separator: "\n", omittingEmptySubsequences: false).count == 1, "\(args): \(out)")
            #expect(out.hasPrefix("ambient on: \(option) needs "), "\(args): \(out)")
        }
        #expect(FileManager.default.fileExists(atPath: box.lock.path)) // the fence stood throughout
        #expect(!FileManager.default.fileExists(atPath: box.stateFile.path))
    }

    /// Two asks in a row both land: a request the show has not taken yet is given its moment first (here
    /// no show takes it, so after that moment the newer replaces it — never half of either).
    @Test func aRequestNotYetTakenIsGivenItsMomentThenReplacedWhole() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try box.writeState(naming: show.pid)
        _ = try Self.road(box, "queue", "rain")
        let t0 = Date()
        _ = try Self.road(box, "queue", "city")
        #expect(Date().timeIntervalSince(t0) >= 1.4)
        #expect(Self.pendingAsk(box) == .success(.queue("city")))
    }

    /// `status` says the speed only when the scenes run at another speed than 1x (the state file's SPEED
    /// line); at 1x the line is exactly what it always was.
    @Test func statusSaysTheSpeedOnlyAwayFromOne() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try #require(show.isUp)
        try box.writeState(naming: show.pid) // the folder
        let exe = box.home.appendingPathComponent("stand-ins/sleep/Ambient").path
        let since = Date(timeIntervalSince1970: 1_800_000_000)
        for (speed, tail) in [(8.0, " speed=8x"), (0.5, " speed=0.5x"), (1.0, "")] {
            let text = StateFile.contents(pid: show.pid, scene: "valley", since: since, window: 42, speed: speed)
            try Data(text.utf8).write(to: box.stateFile)
            let out = try Self.road(box, "status").out
            #expect(out.hasPrefix("RUNNING scene=valley pid=\(show.pid) since="))
            #expect(out.hasSuffix("bundle=\(exe)\(tail)"), "\(out)")
        }
    }

    // MARK: P-997-4 — which bundle `on` runs (`bin/ambient which APP`, the dry form of `on`'s own choice)

    /// A stand-in app folder under the sandbox: an Info.plist with `bundleID` (nil = none) and, when
    /// `executable`, a `Contents/MacOS/Ambient`.
    func fakeApp(in box: Sandbox, bundleID: String?, executable: Bool = true) throws -> URL {
        let app = box.home.appendingPathComponent("Applications/Ambient.app", isDirectory: true)
        let macOS = app.appendingPathComponent("Contents/MacOS", isDirectory: true)
        try FileManager.default.createDirectory(at: macOS, withIntermediateDirectories: true)
        if let bundleID {
            let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0"><dict><key>CFBundleIdentifier</key><string>\(bundleID)</string></dict></plist>
            """
            try Data(plist.utf8).write(to: app.appendingPathComponent("Contents/Info.plist"))
        }
        if executable {
            let exe = macOS.appendingPathComponent("Ambient")
            try Data("#!/bin/sh\n".utf8).write(to: exe)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
        }
        return app
    }

    var repoBundle: String {
        Self.command.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/Ambient.app").path
    }

    @Test func anInstalledAmbientIsWhatOnRuns() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let app = try fakeApp(in: box, bundleID: "io.lduarte.Ambient")
        #expect(try Self.road(box, "which", app.path) == ("installed \(app.path)", 0))
    }

    @Test func withNothingInstalledOnRunsTheRepoBundle() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let missing = box.home.appendingPathComponent("Applications/Ambient.app").path
        #expect(try Self.road(box, "which", missing) == ("repo \(repoBundle)", 0))
    }

    @Test func anotherAppOfThatNameIsNeverRun() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let theirs = try fakeApp(in: box, bundleID: "com.example.Ambient")
        #expect(try Self.road(box, "which", theirs.path).out == "repo \(repoBundle)")
    }

    @Test func anInstalledBundleWithoutItsExecutableOrItsIDIsNotRun() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let noExecutable = try fakeApp(in: box, bundleID: "io.lduarte.Ambient", executable: false)
        #expect(try Self.road(box, "which", noExecutable.path).out == "repo \(repoBundle)")
        let other = try Sandbox()
        defer { other.cleanup() }
        let noPlist = try fakeApp(in: other, bundleID: nil)
        #expect(try Self.road(other, "which", noPlist.path).out == "repo \(repoBundle)")
    }
}
