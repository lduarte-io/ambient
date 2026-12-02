import Foundation
import Testing
@testable import AmbientKit

/// Rail 2. The claims here are written by the REAL `Tools/stage` (into a throwaway HOME), so the
/// parser is checked against the tool's exact `printf %q` spelling — including the em dash the
/// coordinator's own hold reason carries, which bash writes as raw and octal-escaped bytes.
@Suite struct StageClaimTests {
    /// Variorum's `Tools/stage`, vendored from Variorum's branch `vx-997-ambient-app` at 96a2f2741 (first
    /// vendored at 5dde1bcf9, when this package left that repo; refreshed at 17f23dd2f for the hook that
    /// stops `Ambient`, and at 96a2f2741 for its wall-clock waits and comments): the claim file's format
    /// and the hook are that tool's contract, so the probes run the real script. Refreshed by hand, byte
    /// for byte, whenever that file changes (plan §11.2).
    static let stageTool = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Fixtures/stage")

    struct Sandbox {
        let home: URL
        var lock: URL { home.appendingPathComponent(".variorum/stage.d", isDirectory: true) }

        init() throws {
            home = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-stage-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        }

        /// The locale the real tool runs under: bash's `printf %q` writes non-ASCII differently under each
        /// (all-octal `$'…\342\200\224…'` under C; under UTF-8, bash 3.2 writes the lead byte RAW and the
        /// rest octal, which is not valid UTF-8 — the coordinator's own sessions run UTF-8).
        var locale = "en_US.UTF-8"

        @discardableResult
        func stage(_ args: String...) throws -> Int32 {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/bash")
            p.arguments = [StageClaimTests.stageTool.path] + args
            p.environment = ["HOME": home.path, "PATH": "/usr/bin:/bin", "LANG": locale, "LC_ALL": locale]
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus
        }

        func cleanup() { try? FileManager.default.removeItem(at: home) }

        var stateFile: URL { home.appendingPathComponent(".variorum/ambient.state") }

        /// The state file the show writes while it is up (`Journal.swift`'s shape), naming `pid`.
        func writeState(naming pid: Int32) throws {
            try FileManager.default.createDirectory(at: stateFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("PID=\(pid)\nSCENE=koi\nSINCE=2026-11-16T22:00:00Z\nWINDOW=42\n".utf8).write(to: stateFile)
        }

        /// Starts a stand-in for the show: a copy of `/bin/sleep` under this sandbox, named `name` so that
        /// `pgrep -x name` sees it. Returns once `pgrep` sees it. It ends on its own clock
        /// (`StandIn.lifetime`), so none outlives a test process that died before its `stop()` (M1).
        func standIn(_ name: String, under folder: String? = nil) throws -> StandIn {
            let s = try launch(name, tool: "/bin/sleep", arguments: [String(StandIn.lifetime)], under: folder)
            let deadline = Date().addingTimeInterval(3)
            while !s.isUp, Date() < deadline { usleep(20_000) }
            return s
        }

        /// Starts a SCRIPT stand-in: a copy of `/bin/bash` named `name` that sets `traps`, then runs `body`
        /// (by default, it waits out `StandIn.lifetime`), with `arguments` as its `$1`, `$2`, … (L2-1). A
        /// script is not ready when `pgrep` first sees its name: bash has still to set its traps, and a TERM
        /// that lands before them kills it by its default action — a hook test would then pass or fail for
        /// the wrong reason. So the script writes a marker the moment its traps are set, and this returns
        /// only once that marker is there; one that never appears throws.
        func scriptStandIn(_ name: String, traps: String, then body: String = StandIn.waitsOutItsLifetime,
                           arguments: [String] = []) throws -> StandIn {
            let ready = home.appendingPathComponent("ready-\(UUID().uuidString)")
            let script = "\(traps); : > \"$STAND_IN_READY\"; \(body)"
            let s = try launch(name, tool: "/bin/bash", arguments: ["-c", script, name] + arguments,
                               environment: ["STAND_IN_READY": ready.path])
            let deadline = Date().addingTimeInterval(10)
            while !(s.isUp && FileManager.default.fileExists(atPath: ready.path)), Date() < deadline { usleep(20_000) }
            guard s.isUp, FileManager.default.fileExists(atPath: ready.path) else {
                s.stop()
                throw StandIn.Failure.notReady(name)
            }
            return s
        }

        /// A copy of `tool` under this sandbox, named `name`, re-signed ad hoc (a copied system binary is
        /// killed at exec otherwise), started with `arguments` and the test's environment plus `environment`.
        private func launch(_ name: String, tool: String, arguments: [String], environment: [String: String] = [:],
                            under folder: String? = nil) throws -> StandIn {
            let dir = home.appendingPathComponent(folder ?? "stand-ins/\(URL(fileURLWithPath: tool).lastPathComponent)",
                                                  isDirectory: true)
            let exe = dir.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: exe.path) {
                // Signed in a plain folder, then moved into place: codesign may refuse a path inside a
                // bundle-shaped folder, and the ad-hoc signature travels with the binary.
                let plain = home.appendingPathComponent("stand-ins/.signing/\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(at: plain, withIntermediateDirectories: true)
                let unsigned = plain.appendingPathComponent(name)
                try FileManager.default.copyItem(at: URL(fileURLWithPath: tool), to: unsigned)
                let sign = Process()
                sign.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
                sign.arguments = ["--force", "--sign", "-", unsigned.path]
                sign.standardOutput = FileHandle.nullDevice
                sign.standardError = FileHandle.nullDevice
                try sign.run()
                sign.waitUntilExit()
                guard sign.terminationStatus == 0 else { throw StandIn.Failure.unsigned(unsigned.path) }
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: unsigned, to: exe)
            }
            let p = Process()
            p.executableURL = exe
            p.arguments = arguments
            if !environment.isEmpty {
                p.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in new }
            }
            p.standardInput = FileHandle.nullDevice
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            try p.run()
            return StandIn(process: p, name: name)
        }
    }

    /// A stand-in process (`Sandbox.standIn`, `Sandbox.scriptStandIn`).
    struct StandIn {
        enum Failure: Error { case unsigned(String), notReady(String) }
        /// Seconds a stand-in lives at most: well past any one test, short enough that a stand-in named
        /// `Ambient` left by a crashed test run is gone before anyone acts on it.
        static let lifetime = 30
        /// A script stand-in's default body: it ends on its own clock.
        static let waitsOutItsLifetime = "end=$((SECONDS + \(lifetime))); while [ $SECONDS -lt $end ]; do sleep 0.2; done"
        /// The TERM-deaf stand-in's trap (`Sandbox.scriptStandIn`): it ignores TERM.
        static let ignoresTerm = "trap '' TERM"
        let process: Process
        let name: String
        var pid: Int32 { process.processIdentifier }
        /// Live under its name in `pgrep -x`'s sense (a zombie is not) — the sense the hook and the
        /// coordinator's pre-GO check use.
        var isUp: Bool { StageClaimTests.pgrep(name).contains(pid) }
        /// Gone, and gone by a signal — not by its own clock running out, so a check that it was stopped can
        /// never pass merely because it ended by itself.
        var wasStopped: Bool {
            guard !isUp else { return false }
            process.waitUntilExit()
            return process.terminationReason == .uncaughtSignal
        }
        /// The signal that ended it, once it is gone by one (nil while up, or when it ended by itself).
        var stopSignal: Int32? {
            guard wasStopped else { return nil }
            return process.terminationStatus
        }
        /// Only while Foundation has not reaped it, so a reused pid is never signalled.
        func stop() { if process.isRunning { kill(pid, SIGKILL) } }
    }

    static func pgrep(_ name: String) -> [Int32] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-x", name]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return [] }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).compactMap { Int32($0) }
    }

    @Test func stageToolIsWhereTheTestLooks() {
        #expect(FileManager.default.isExecutableFile(atPath: Self.stageTool.path))
    }

    @Test func noLockIsFree() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        #expect(StageClaim.read(lockDirectory: box.lock) == .free)
    }

    @Test(arguments: ["en_US.UTF-8", "C"])
    func theCoordinatorsHoldPermitsTheAmbient(locale: String) throws {
        var box = try Sandbox()
        box.locale = locale
        defer { box.cleanup() }
        try box.stage("claim", "--who", "1018coordinator", "--reason", "HOLD: coordinator queue — ask 1018coordinator", "--minutes", "180")
        let v = StageClaim.read(lockDirectory: box.lock)
        #expect(v == .hold(who: "1018coordinator"))
        #expect(v.permitsAmbient)
    }

    @Test(arguments: ["en_US.UTF-8", "C"])
    func aGoPendingBridgeEndsIt(locale: String) throws {
        var box = try Sandbox()
        box.locale = locale
        defer { box.cleanup() }
        try box.stage("claim", "--who", "coord-for-vx309", "--reason", "GO pending: vx-309 — U2 batch", "--minutes", "15")
        let v = StageClaim.read(lockDirectory: box.lock)
        #expect(v == .foreign(who: "coord-for-vx309", reason: "GO pending: vx-309 — U2 batch"))
        #expect(!v.permitsAmbient)
    }

    /// The exact bytes 1018coordinator's hold left on 2026-10-20 (bash 3.2, UTF-8 locale): a raw 0xE2
    /// followed by the escapes `\200\224`. Not valid UTF-8 as a file — read as text it vanished, and the
    /// ambient refused the coordinator's own hold as "lock without a claim file".
    static let coordinatorHoldBytes: [UInt8] = Array("WHO=1018coordinator\nREASON=$'HOLD: coordinator queue ".utf8)
        + [0xE2] + Array("\\200\\224 ask 1018coordinator'\nCLAIMED=2026-10-19\\ 22:41:07\nEXPIRES_EPOCH=1792482067\n".utf8)

    @Test func theCoordinatorsRealHoldBytesReadAsAHold() throws {
        #expect(String(data: Data(Self.coordinatorHoldBytes), encoding: .utf8) == nil) // the trap, as found
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.lock, withIntermediateDirectories: true)
        try Data(Self.coordinatorHoldBytes).write(to: box.lock.appendingPathComponent("claim"))
        #expect(StageClaim.read(lockDirectory: box.lock) == .hold(who: "1018coordinator"))
        #expect(StageClaim.parse(Self.coordinatorHoldBytes)["REASON"] == "HOLD: coordinator queue — ask 1018coordinator")
    }

    @Test func aClaimFileWithoutItsFieldsIsUnreadableNotMissing() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.lock, withIntermediateDirectories: true)
        try Data("garbage\n".utf8).write(to: box.lock.appendingPathComponent("claim"))
        let v = StageClaim.read(lockDirectory: box.lock)
        #expect(v == .unreadable)
        #expect(!v.permitsAmbient)
    }

    @Test func holdForAWalkIsNotTheHoldPrefix() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try box.stage("claim", "--who", "1018coordinator", "--reason", "HOLD FOR vx-308-walk (expired mid-row)", "--minutes", "60")
        #expect(!StageClaim.read(lockDirectory: box.lock).permitsAmbient)
    }

    @Test func anOrdinaryClaimEndsIt() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try box.stage("claim", "--who", "vx-458-probe", "--reason", "VX-458 quit probe", "--minutes", "10")
        #expect(StageClaim.read(lockDirectory: box.lock) == .foreign(who: "vx-458-probe", reason: "VX-458 quit probe"))
    }

    @Test func theAllowedClaimantIsPermittedAndNobodyElse() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try box.stage("claim", "--who", "vx-458-ambient", "--reason", "VX-458 evidence window", "--minutes", "10")
        #expect(StageClaim.read(lockDirectory: box.lock, allowedClaimant: "vx-458-ambient") == .allowed(who: "vx-458-ambient"))
        #expect(!StageClaim.read(lockDirectory: box.lock, allowedClaimant: "someone-else").permitsAmbient)
        #expect(!StageClaim.read(lockDirectory: box.lock).permitsAmbient)
    }

    @Test func releasingFreesIt() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try box.stage("claim", "--who", "x", "--reason", "walk", "--minutes", "10")
        try box.stage("release", "--who", "x")
        #expect(StageClaim.read(lockDirectory: box.lock) == .free)
    }

    @Test func aLockWithoutItsClaimFileIsPending() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.lock, withIntermediateDirectories: true)
        #expect(StageClaim.read(lockDirectory: box.lock) == .pending)
        #expect(!StageVerdict.pending.permitsAmbient)
    }

    @Test(arguments: [
        ("HOLD:\\ coordinator\\ queue", "HOLD: coordinator queue"),
        ("$'HOLD: a \\342\\200\\224 b'", "HOLD: a — b"),
        ("$'it\\'s'", "it's"),
        ("''", ""),
        ("plain", "plain"),
        ("$'tab\\there'", "tab\there"),
    ])
    func unquoteReversesPrintfQ(_ quoted: String, _ plain: String) {
        #expect(StageClaim.unquote(quoted) == plain)
    }

    // MARK: The hook (F2, notes/plan.md §10.1; L7): `stage claim` stops the show before it returns
    //
    // The hook stops only the process its own HOME's `ambient.state` names, and only while that process is
    // named `Ambient` (or `StageAmbient`, the old name). So these probes — a throwaway HOME and a stand-in
    // named `Ambient` — never reach a real show, and run in parallel without reaching each other's. Red on
    // the fixture as it stood at 5dde1bcf9, whose hook looked for `StageAmbient` alone.

    @Test(arguments: ["en_US.UTF-8", "C"])
    func aClaimThatIsNotHoldStopsTheShowBeforeItReturns(locale: String) throws {
        var box = try Sandbox()
        box.locale = locale
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try #require(show.isUp)
        try box.writeState(naming: show.pid)
        #expect(try box.stage("claim", "--who", "vx-997-walk", "--reason", "VX-997 walk — the hook probe", "--minutes", "10") == 0)
        #expect(show.wasStopped)
    }

    @Test(arguments: ["en_US.UTF-8", "C"])
    func theCoordinatorsHoldLeavesTheShowUpAndAReclaimToAnotherReasonStopsIt(locale: String) throws {
        var box = try Sandbox()
        box.locale = locale
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try #require(show.isUp)
        try box.writeState(naming: show.pid)
        #expect(try box.stage("claim", "--who", "1116coordinator", "--reason", "HOLD: coordinator queue — ask 1116coordinator", "--minutes", "180") == 0)
        #expect(show.isUp)
        // The holder's re-claim renews, and a renew can change the reason: `HOLD FOR` is not the hold.
        #expect(try box.stage("claim", "--who", "1116coordinator", "--reason", "HOLD FOR vx-1-walk (expired mid-row)", "--minutes", "60") == 0)
        #expect(show.wasStopped)
    }

    @Test func theHookStopsOnlyTheShowItsOwnHomeNames() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let mine = try box.standIn("Ambient")
        let elsewhere = try box.standIn("Ambient") // another HOME's show, or the real one
        defer { mine.stop(); elsewhere.stop() }
        try #require(mine.isUp && elsewhere.isUp)
        try box.writeState(naming: mine.pid)
        #expect(try box.stage("claim", "--who", "vx-997-walk", "--reason", "walk", "--minutes", "10") == 0)
        #expect(mine.wasStopped)
        #expect(elsewhere.isUp)
    }

    @Test func aStateFileNamingAnotherProgramLeavesItAlone() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let other = try box.standIn("Bystander") // a pid reused by something that is not the show
        defer { other.stop() }
        try #require(other.isUp)
        try box.writeState(naming: other.pid)
        #expect(try box.stage("claim", "--who", "vx-997-walk", "--reason", "walk", "--minutes", "10") == 0)
        #expect(other.isUp)
    }

    @Test func withNoStateFileTheHookDoesNothing() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.standIn("Ambient")
        defer { show.stop() }
        try #require(show.isUp)
        #expect(try box.stage("claim", "--who", "vx-997-walk", "--reason", "walk", "--minutes", "10") == 0)
        #expect(show.isUp)
    }

    @Test func aLingeringStageAmbientIsStoppedToo() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let old = try box.standIn("StageAmbient")
        defer { old.stop() }
        try #require(old.isUp)
        try box.writeState(naming: old.pid)
        #expect(try box.stage("claim", "--who", "coord-for-vx-1", "--reason", "GO pending: vx-1 — U2 batch", "--minutes", "15") == 0)
        #expect(old.wasStopped)
    }

    /// M5 (plan §11.4) — a REGRESSION GUARD, green today, not a red-on-old pin: the hook sends TERM only
    /// after the claim is on disk. Ambient depends on that order (F2b): the show reads the stage as it leaves,
    /// and a claim standing at its exit keeps it from pulling focus back from the walk's app. The stand-in
    /// copies the claim file at the moment TERM reaches it; the copy must be the claim, fields and all.
    @Test(arguments: ["en_US.UTF-8", "C"])
    func theClaimIsOnDiskWhenTermArrives(locale: String) throws {
        var box = try Sandbox()
        box.locale = locale
        defer { box.cleanup() }
        let seen = box.home.appendingPathComponent("claim-at-term")
        let show = try box.scriptStandIn("Ambient", traps: "trap 'cp \"$1/claim\" \"$2\" 2>/dev/null || : > \"$2\"; exit 0' TERM",
                                         arguments: [box.lock.path, seen.path])
        defer { show.stop() }
        try #require(show.isUp)
        try box.writeState(naming: show.pid)
        #expect(try box.stage("claim", "--who", "vx-997-walk", "--reason", "VX-997 walk — M5's guard", "--minutes", "10") == 0)
        #expect(!show.isUp)
        let copy = try #require(FileManager.default.contents(atPath: seen.path), "TERM never reached the stand-in")
        let fields = StageClaim.parse(Array(copy))
        #expect(fields["WHO"] == "vx-997-walk")
        #expect(fields["REASON"] == "VX-997 walk — M5's guard")
    }

    /// TERM, up to 3 s, then KILL: a show that ignores TERM is still gone before the claim returns — by
    /// the KILL, so a stand-in that died of the TERM before its trap was set cannot pass this — and the
    /// claim still succeeds (the hook never fails a claim; `Tools/stage` runs under `set -e`).
    @Test func aShowThatIgnoresTermIsKilledAndTheClaimStillSucceeds() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let show = try box.scriptStandIn("Ambient", traps: StandIn.ignoresTerm)
        defer { show.stop() }
        try #require(show.isUp)
        try box.writeState(naming: show.pid)
        #expect(try box.stage("claim", "--who", "vx-997-walk", "--reason", "walk", "--minutes", "10") == 0)
        #expect(show.stopSignal == SIGKILL)
    }
}

@Suite struct StageWatchTests {
    func go(_ w: inout StageWatch, _ v: StageVerdict, _ t: Double) -> Bool { w.mustGo(after: v, at: t) }

    /// `Tools/stage` truncates and rewrites the claim file on every claim and renew — the coordinator's
    /// own HOLD renewals too — so a poll can land on an empty file. That must not end the ambient.
    @Test func theCoordinatorsRenewMidWriteDoesNotEndIt() {
        var w = StageWatch()
        #expect(!go(&w, .hold(who: "c"), 0))
        #expect(!go(&w, .unreadable, 0.25))
        #expect(!go(&w, .hold(who: "c"), 0.5))
        #expect(!go(&w, .unreadable, 0.75)) // a fresh grace after the hold came back
    }

    @Test func aLockThatStaysUnsettledEndsItAfterTheGrace() {
        var w = StageWatch()
        #expect(!go(&w, .pending, 10))
        #expect(!go(&w, .pending, 10.25))
        #expect(go(&w, .pending, 10.5))
        var u = StageWatch()
        #expect(!go(&u, .unreadable, 0))
        #expect(go(&u, .unreadable, 0.5))
    }

    @Test func aForeignClaimEndsItAtOnce() {
        var w = StageWatch()
        #expect(go(&w, .foreign(who: "coord-for-x", reason: "GO pending: x"), 0))
        var v = StageWatch()
        #expect(!go(&v, .pending, 0))
        #expect(go(&v, .foreign(who: "x", reason: "walk"), 0.1))
    }

    @Test func freeHoldAndTheAllowedClaimantKeepItUp() {
        var w = StageWatch()
        for (i, v) in [StageVerdict.free, .hold(who: "c"), .allowed(who: "me"), .free].enumerated() {
            #expect(!go(&w, v, Double(i)))
        }
    }
}

@Suite struct LaunchRuleTests {
    @Test func itComesUpOnlyWhenTheStageIsItsTheScreenIsUnlockedAndTheDisplayIsAwake() {
        #expect(LaunchRule.refusal(stage: .hold(who: "c"), screenLocked: false, displayAsleep: false) == nil)
        #expect(LaunchRule.refusal(stage: .free, screenLocked: false, displayAsleep: false) == nil)
        #expect(LaunchRule.refusal(stage: .foreign(who: "x", reason: "walk"), screenLocked: false, displayAsleep: false)?.exitCode == 3)
        #expect(LaunchRule.refusal(stage: .unreadable, screenLocked: false, displayAsleep: false)?.reason == "stage claim file unreadable")
        #expect(LaunchRule.refusal(stage: .hold(who: "c"), screenLocked: true, displayAsleep: false)?.exitCode == 4)
    }

    /// The overnight road: the display slept long before the coordinator's after-RELEASE `on`. Drawing to
    /// a dark display helps nobody, and waking it takes input, which ends the ambient anyway.
    @Test func anAsleepDisplayRefuses() {
        let r = LaunchRule.refusal(stage: .hold(who: "c"), screenLocked: false, displayAsleep: true)
        #expect(r == LaunchRule.Refusal(reason: "display asleep", exitCode: 7))
    }
}
