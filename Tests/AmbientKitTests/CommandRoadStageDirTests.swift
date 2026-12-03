import Foundation
import Testing
@testable import AmbientKit

// VX-1145: `bin/ambient on --stage-dir DIR` makes the road's own claim gate read DIR in place of the default
// lock, and passes DIR to the show it starts, which watches it (rail 2). The real `bin/ambient`, under a
// throwaway HOME whose default lock is free. Every `on` here but one is FENCED: an idle gate no one meets
// (`--min-idle 999999999`) stands after the claim's check, and the hooks leave nothing to build and nothing
// installed, so no case can reach a launch even if the road regressed. The one that must reach the launch
// line, to see what the show is handed, runs `open` as a stub first on PATH that writes down its arguments
// and starts nothing. Part of CommandRoadTests (serialized).

extension CommandRoadTests {
    /// A claim file in `lock`, as `Tools/stage` writes one (bash `printf %q`).
    static func writeClaim(in lock: URL, who: String, reason: String) throws {
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = ["-c", "printf 'WHO=%q\\nREASON=%q\\n' \"$1\" \"$2\" > \"$3\"", "claim", who, reason,
                       lock.appendingPathComponent("claim").path]
        try p.run()
        p.waitUntilExit()
        try #require(p.terminationStatus == 0)
    }

    /// `bin/ambient ARGS` under the sandbox from the folder `cwd`, with `environment` over the base one.
    static func run(_ box: Sandbox, _ args: [String], in cwd: URL, environment: [String: String]) throws -> (out: String, status: Int32) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [command.path] + args
        p.environment = ["HOME": box.home.path, "PATH": "/usr/bin:/bin:/usr/sbin",
                         "LANG": "en_US.UTF-8", "LC_ALL": "en_US.UTF-8"].merging(environment) { _, new in new }
        p.currentDirectoryURL = cwd
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines), p.terminationStatus)
    }

    /// A lock directory of the sandbox's own, away from the default `~/.variorum/stage.d`.
    static func ownLock(_ box: Sandbox) -> URL { box.home.appendingPathComponent("locks/stage.d", isDirectory: true) }

    static let fence = ["on", "--min-idle", "999999999"]

    /// A claim that is not `HOLD:` in DIR, the default lock free: `on --stage-dir DIR` refuses and names the
    /// holder — given DIR as written or relative to where the road is run. RED ON OLD: the old road knew no
    /// `--stage-dir` (a usage error, exit 2).
    @Test func onWithAStageDirRefusesForAClaimThereAndNamesTheHolder() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try Self.writeClaim(in: Self.ownLock(box), who: "walker", reason: "ui tests — the panel")
        #expect(!FileManager.default.fileExists(atPath: box.lock.path)) // the default lock is free
        for (dir, cwd) in [(Self.ownLock(box).path, box.home), ("locks/stage.d", box.home), ("stage.d", box.home.appendingPathComponent("locks"))] {
            let (out, status) = try Self.run(box, Self.fence + ["--stage-dir", dir], in: cwd, environment: Self.fencedHooks(box))
            #expect(status == 1, "\(dir): \(out)")
            #expect(out == "AMBIENT REFUSED — stage held by 'walker': ui tests — the panel", "\(dir): \(out)")
        }
        #expect(!FileManager.default.fileExists(atPath: box.stateFile.path))
    }

    /// A `HOLD:` claim in DIR is the idle hold of whoever runs the show: `on --stage-dir DIR` does not refuse
    /// for it (here it refuses for the fence's idle gate instead, and never for the stage). RED ON OLD: the
    /// old road knew no `--stage-dir` (exit 2).
    @Test func onWithAStageDirIsNotRefusedForAHoldThere() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try Self.writeClaim(in: Self.ownLock(box), who: "coordinator", reason: "HOLD: the queue")
        let (out, status) = try Self.run(box, Self.fence + ["--stage-dir", Self.ownLock(box).path], in: box.home,
                                         environment: Self.fencedHooks(box))
        #expect(status == 1, "\(out)")
        #expect(out.hasPrefix("AMBIENT REFUSED — ") && !out.contains("stage"), "\(out)")
    }

    /// Without the option, a claim in some other directory is nothing to `on`: it refuses for the fence's idle
    /// gate, never for that claim. A GUARD, green before and after (the old road read only the default lock).
    @Test func onWithoutAStageDirIsUnchangedByAClaimElsewhere() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try Self.writeClaim(in: Self.ownLock(box), who: "walker", reason: "ui tests")
        let (out, status) = try Self.run(box, Self.fence, in: box.home, environment: Self.fencedHooks(box))
        #expect(status == 1, "\(out)")
        #expect(out.hasPrefix("AMBIENT REFUSED — ") && !out.contains("stage"), "\(out)")
    }

    /// `--stage-dir` with no value is a usage error like `on`'s other options: one line, exit 2. RED ON OLD:
    /// an unknown argument, and the header after it.
    @Test func aStageDirWithNoValueIsAOneLineUsageError() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        for args in [Self.fence + ["--stage-dir"], Self.fence + ["--stage-dir", ""]] {
            let (out, status) = try Self.run(box, args, in: box.home, environment: Self.fencedHooks(box))
            #expect(status == 2, "\(args)")
            #expect(out == "ambient on: --stage-dir needs a directory", "\(args): \(out)")
        }
    }

    /// The show is handed the same lock the road read, absolute (the show does not start in the road's
    /// folder). The launch line is reached with `open` a stub first on PATH that writes down its arguments
    /// and starts nothing; the sandbox's Applications holds a stand-in of the installed app, so nothing is
    /// built; no show comes up, so `on` ends "it did not stay up" (exit 1) about two seconds later. RED ON
    /// OLD: the old road refused `--stage-dir` before any launch (exit 2), so the stub never ran.
    @Test func onHandsTheShowTheStageDirItRead() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        _ = try fakeApp(in: box, bundleID: "io.lduarte.Ambient") // at the sandbox's Applications/Ambient.app
        let stubs = box.home.appendingPathComponent("stub-bin", isDirectory: true)
        try FileManager.default.createDirectory(at: stubs, withIntermediateDirectories: true)
        let heard = box.home.appendingPathComponent("open-arguments")
        let stub = stubs.appendingPathComponent("open")
        try Data("#!/bin/sh\nprintf '%s\\n' \"$@\" > '\(heard.path)'\nexit 0\n".utf8).write(to: stub)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stub.path)
        try FileManager.default.createDirectory(at: box.home.appendingPathComponent("locks"), withIntermediateDirectories: true)
        var hooks = Self.fencedHooks(box)
        hooks["PATH"] = stubs.path + ":/usr/bin:/bin:/usr/sbin"
        let (out, status) = try Self.run(box, ["on", "--min-idle", "0", "--stage-dir", "locks/stage.d"], in: box.home,
                                         environment: hooks)
        #expect(status == 1, "\(out)")
        let args = try #require(try? String(contentsOf: heard, encoding: .utf8), "open was never run: \(out)")
            .split(separator: "\n").map(String.init)
        let app = Self.applications(box).appendingPathComponent("Ambient.app").path
        #expect(args.first == app, "\(args)")
        #expect(args.contains("--command"), "\(args)")
        let at = try #require(args.firstIndex(of: "--stage-dir"), "\(args)")
        try #require(at + 1 < args.count)
        let handed = args[at + 1]
        #expect(handed.hasPrefix("/"), "\(handed)")
        #expect(Self.physical(handed) == Self.physical(Self.ownLock(box).path), "\(handed)")
    }

    /// A path with its existing folder resolved by `realpath` (the temporary folder is `/var/…` to the test
    /// and `/private/var/…` to a shell started in it), the last component kept as written.
    static func physical(_ path: String) -> String {
        let url = URL(fileURLWithPath: path)
        let folder = url.deletingLastPathComponent().path
        guard let resolved = realpath(folder, nil) else { return path }
        defer { free(resolved) }
        return String(cString: resolved) + "/" + url.lastPathComponent
    }
}
