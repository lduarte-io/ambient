import Foundation
import Testing
@testable import AmbientKit

// D4 (notes/vx-1152-plan.md, Unit B): `bin/ambient` and Ambient's home. The road keeps the app's rule
// (`AmbientHome`) in bash — `~/.variorum` where that is a directory, else Ambient's own folder — and,
// since the folder can appear while a show is up, it reads both homes before it concludes none is up,
// writes a request beside the state file of the show it found, and reads the other home's log where its
// own has none (rule 4). It never makes `~/.variorum`. The real `bin/ambient`, under throwaway HOMEs that
// mostly have NO `.variorum` (the existing suites' sandboxes are the ones that have it: they pass
// unmodified, rule 6); the show is a stand-in placed where the app's own rule says the show would write.
// Part of CommandRoadTests (serialized).

extension CommandRoadTests {
    static func variorum(_ box: Sandbox) -> URL { AmbientHome.variorumFolder(home: box.home) }
    static func ownHome(_ box: Sandbox) -> URL { AmbientHome.ownFolder(home: box.home) }

    /// The state file a show writes in `folder` while it is up, naming `pid` (the sandbox's own shape).
    static func writeState(in folder: URL, naming pid: Int32, scene: String = "koi") throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("PID=\(pid)\nSCENE=\(scene)\nSINCE=2026-12-03T14:00:00Z\nWINDOW=42\n".utf8)
            .write(to: folder.appendingPathComponent(AmbientHome.stateName))
    }

    static func writeLog(in folder: URL, _ line: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("\(line)\n".utf8).write(to: folder.appendingPathComponent(AmbientHome.logName))
    }

    static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    /// Rule 3: the road decides the home as the app does, over every shape `.variorum` can take
    /// (`AmbientHomeTests.Shape`). What the road's choice decides on its own is the log it reads first, so
    /// each home that can hold a log holds one naming itself, and `log` must print the one in the folder the
    /// app's rule names. (Where `.variorum` is no directory it holds no log, so there the case pins the
    /// answer, not the road's choice: either choice prints Ambient's own folder's log.) RED ON OLD: with no
    /// `.variorum` the old road read only `~/.variorum/ambient.log` and said "(no ambient log yet)".
    @Test(arguments: AmbientHomeTests.Shape.allCases)
    func theRoadAgreesWithTheAppOnTheHome(_ shape: AmbientHomeTests.Shape) throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try shape.make(under: box.home)
        try Self.writeLog(in: Self.ownHome(box), "the log in Ambient's own folder")
        if shape.givesVariorum { try Self.writeLog(in: Self.variorum(box), "the log in ~/.variorum") }
        let chosen = AmbientHome.folder(home: box.home)
        let expected = chosen.path == Self.variorum(box).path ? "the log in ~/.variorum" : "the log in Ambient's own folder"
        #expect(try Self.road(box, "log") == (expected, 0), "\(shape)")
    }

    /// On a Mac with no `~/.variorum`, the show's state file is in Ambient's own folder, and every verb finds
    /// the show there: `status` reads its scene, `next` signals it, a request lands beside its state file,
    /// `log` reads its log, `off` stops it — and the road never makes `~/.variorum`. RED ON OLD: the old road
    /// looked only in `~/.variorum`, so `status` said OFF.
    @Test func withNoVariorumEveryVerbFindsTheShowInAmbientsOwnFolder() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let home = AmbientHome.folder(home: box.home)
        try #require(home.path == Self.ownHome(box).path) // the app's rule: no .variorum, its own folder
        let show = try box.scriptStandIn("Ambient", traps: "trap '' USR1") // next's signal leaves it standing
        defer { show.stop() }
        try Self.writeState(in: home, naming: show.pid, scene: "valley")
        try Self.writeLog(in: home, "the show's own log line")
        let exe = box.home.appendingPathComponent("stand-ins/bash/Ambient").path
        #expect(try Self.road(box, "status").out == "RUNNING scene=valley pid=\(show.pid) since=2026-12-03T14:00:00Z bundle=\(exe)")
        #expect(try Self.road(box, "next").out == "AMBIENT NEXT — dissolving (pid \(show.pid))")
        #expect(try Self.road(box, "scene", "city").out == "AMBIENT SCENE city — asked (pid \(show.pid))")
        #expect(Self.pendingAskIn(home) == .success(.go("city")))
        #expect(try Self.road(box, "log").out == "the show's own log line")
        #expect(show.isUp)
        let (out, status) = try Self.road(box, "off")
        #expect(status == 0 && out.hasPrefix("AMBIENT OFF (stopped pid \(show.pid) in "), "\(out)")
        #expect(show.wasStopped)
        #expect(!Self.exists(Self.variorum(box)))
    }

    static func pendingAskIn(_ folder: URL) -> Result<Ask, AskFile.Problem>? {
        (try? Data(contentsOf: folder.appendingPathComponent(AskFile.fileName))).map(AskFile.parse)
    }

    /// Rule 4, the flip: a show that decided on Ambient's own folder at launch keeps writing there after
    /// `~/.variorum` appears (someone sets up a claim). The road now chooses `~/.variorum`, finds no state
    /// there, looks in the other home and finds the show: `status`, `next`, `prev`, `scene`, `queue` and
    /// `off` all reach it, every request lands beside ITS state file (never in `~/.variorum`), and `log`
    /// reads `~/.variorum`'s log where there is one, else the show's. RED ON OLD: OFF, and "nothing to ask".
    @Test func afterTheFlipEveryVerbStillFindsTheShowWhereItDecided() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let decided = AmbientHome.folder(home: box.home) // at the show's launch: no .variorum yet
        let show = try box.scriptStandIn("Ambient", traps: "trap '' USR1")
        defer { show.stop() }
        try Self.writeState(in: decided, naming: show.pid, scene: "valley")
        try Self.writeLog(in: decided, "the show's own log line")
        // Someone adopts the claim convention while the show is up: ~/.variorum appears, with a HOLD claim.
        try box.stage("claim", "--who", "coordinator", "--reason", "HOLD: the queue", "--minutes", "10")
        try #require(AmbientHome.folder(home: box.home).path == Self.variorum(box).path)
        let exe = box.home.appendingPathComponent("stand-ins/bash/Ambient").path
        #expect(try Self.road(box, "status").out == "RUNNING scene=valley pid=\(show.pid) since=2026-12-03T14:00:00Z bundle=\(exe)")
        #expect(try Self.road(box, "next").out == "AMBIENT NEXT — dissolving (pid \(show.pid))")
        for (args, ask, word) in [(["prev"], Ask.previous, "PREV"), (["scene", "city"], .go("city"), "SCENE city"),
                                  (["queue", "rain"], .queue("rain"), "QUEUE rain")] {
            try? FileManager.default.removeItem(at: decided.appendingPathComponent(AskFile.fileName))
            let (out, status) = try Self.run(box, args, environment: ["AMBIENT_TEST_BUNDLE": Self.testBundle(box).path])
            #expect(status == 0 && out == "AMBIENT \(word) — asked (pid \(show.pid))", "\(args): \(out)")
            #expect(Self.pendingAskIn(decided) == .success(ask), "\(args)")
            #expect(!Self.exists(Self.variorum(box).appendingPathComponent(AskFile.fileName)), "\(args)")
        }
        #expect(try Self.road(box, "log").out == "the show's own log line") // ~/.variorum has none yet
        try Self.writeLog(in: Self.variorum(box), "a log in ~/.variorum")
        #expect(try Self.road(box, "log").out == "a log in ~/.variorum")
        #expect(show.isUp)
        let (out, status) = try Self.road(box, "off")
        #expect(status == 0 && out.hasPrefix("AMBIENT OFF (stopped pid \(show.pid) in "), "\(out)")
        #expect(show.wasStopped)
        // The road wrote none of Ambient's files into ~/.variorum (the log there is the one this test wrote;
        // the claim's lock and stage.log are the stage tool's).
        for name in [AmbientHome.stateName, AskFile.fileName, RefusalMark.fileName] {
            #expect(!Self.exists(Self.variorum(box).appendingPathComponent(name)), "\(name)")
        }
    }

    /// Rule 4 for a refusal's mark: an Ambient that is refusing to start (the icon door's alert) marked
    /// itself in the home it decided on, before `~/.variorum` appeared. The road, now choosing `~/.variorum`,
    /// still reads the mark in the other home and never takes the alert for the show. RED ON OLD: the old road
    /// read only `~/.variorum`'s mark, took the alert for a show coming up, and `off` sent it TERM.
    @Test func aRefusalMarkInTheOtherHomeStillHidesItsProcess() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let decided = AmbientHome.folder(home: box.home)
        let alert = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { alert.stop() }
        try #require(alert.isUp)
        try FileManager.default.createDirectory(at: decided, withIntermediateDirectories: true)
        try Data(RefusalMark.contents(pid: alert.pid).utf8).write(to: RefusalMark.url(besideState: decided.appendingPathComponent(AmbientHome.stateName)))
        try FileManager.default.createDirectory(at: Self.variorum(box), withIntermediateDirectories: true)
        #expect(try Self.road(box, "status") == ("OFF", 0))
        #expect(try Self.road(box, "off").out == "AMBIENT OFF (wasn't running)")
        #expect(try Self.road(box, "next").out == "AMBIENT OFF — nothing to advance")
        #expect(alert.isUp)
        #expect(Self.exists(decided.appendingPathComponent(RefusalMark.fileName))) // its own mark, while it stands
    }

    /// A stale state file in this run's home hides nothing: the show whose state counts in the other home is
    /// found; and a stale file in either home is as if there were none, and `off` removes it. RED ON OLD: the
    /// old road read only `~/.variorum`, found it stale and said OFF, and never looked at the other home.
    @Test func aStaleStateFileInEitherHomeIsAsIfThereWereNone() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let other = try box.standIn("Bystander") // a pid reused by something that is not the show
        let show = try box.standIn("Ambient")
        defer { other.stop(); show.stop() }
        try #require(other.isUp && show.isUp)
        try Self.writeState(in: Self.ownHome(box), naming: show.pid, scene: "valley") // decided before the flip
        try Self.writeState(in: Self.variorum(box), naming: other.pid)                  // stale, in this run's home
        #expect(try Self.road(box, "status").out.hasPrefix("RUNNING scene=valley pid=\(show.pid) "))
        // The other way about: the show gone, a stale file in Ambient's own folder.
        show.stop()
        try Self.writeState(in: Self.ownHome(box), naming: other.pid)
        #expect(try Self.road(box, "status").out == "OFF")
        #expect(try Self.road(box, "off").out == "AMBIENT OFF (wasn't running)")
        #expect(!Self.exists(Self.ownHome(box).appendingPathComponent(AmbientHome.stateName)))
        #expect(!Self.exists(Self.variorum(box).appendingPathComponent(AmbientHome.stateName)))
        #expect(other.isUp)
    }

    /// A show found by its name alone, still coming up and with no state file yet, is asked in this run's
    /// home — on a Mac without `~/.variorum`, Ambient's own folder — and `~/.variorum` is never made for it.
    /// RED ON OLD: the old road wrote `~/.variorum/ambient.ask`, making the folder.
    @Test func aRequestNeverMakesVariorum() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient", under: Self.bundleFolder)
        defer { show.stop() }
        try #require(show.isUp)
        #expect(try Self.road(box, "scene", "city").out == "AMBIENT SCENE city — asked (pid \(show.pid))")
        #expect(Self.pendingAskIn(Self.ownHome(box)) == .success(.go("city")))
        #expect(!Self.exists(Self.variorum(box)))
    }
}
