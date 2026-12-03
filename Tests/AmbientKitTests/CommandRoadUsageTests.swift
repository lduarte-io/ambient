import Foundation
import Testing
@testable import AmbientKit

// VX-1144: the command road's usage errors are one line each. `clip`'s options given no value say which
// option and what it needs, through the same `wants` that `on` uses; an argument a verb does not take is
// one line naming the verb and the argument, exit 2. The whole header is printed only when it is asked for
// (`help`, `-h`, `--help`, exit 0) or when the verb itself is unknown. The real `bin/ambient`, under a
// throwaway HOME; `on` runs only FENCED (a lock directory with no claim file in the sandbox, and an idle
// gate no one meets, ahead of the argument under test), and the hooks keep any build or install inside the
// sandbox. Part of CommandRoadTests (serialized).

extension CommandRoadTests {
    /// The hooks that keep `on` and `clip` inside the sandbox: its own bundle for the show-finding fallback,
    /// a build folder holding nothing (so no case can build or launch anything), and its own Applications.
    static func fencedHooks(_ box: Sandbox) -> [String: String] {
        ["AMBIENT_TEST_BUNDLE": testBundle(box).path,
         "AMBIENT_TEST_BIN": box.home.appendingPathComponent("no-build").path,
         "AMBIENT_TEST_APPLICATIONS": applications(box).path]
    }

    static func lines(_ out: String) -> Int { out.split(separator: "\n", omittingEmptySubsequences: false).count }

    /// `clip`'s four options given no value — missing, or empty as an unset variable an agent passes arrives
    /// — are one line on stdout naming the option and what it needs, exit 2, and nothing is written. RED ON
    /// OLD: the old road died in bash's own `${2:?…}`, which says nothing on stdout and exits 1 (macOS's
    /// bash 3.2).
    @Test func anOptionOfClipWithNoValueIsAOneLineUsageError() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let options: [(String, String)] = [("--seconds", "a number"), ("--speed", "a number"),
                                           ("--size", "small, medium, large or 4k"), ("--fps", "30 or 60")]
        for (option, what) in options {
            for args in [["clip", "koi", option], ["clip", "koi", option, ""], ["clip", "koi", "--seconds", "1", option]] {
                let (out, status) = try Self.run(box, args, environment: Self.fencedHooks(box))
                #expect(status == 2, "\(args) exited \(status)")
                #expect(Self.lines(out) == 1, "\(args): \(out)")
                #expect(out == "ambient clip: \(option) needs \(what)", "\(args): \(out)")
            }
        }
        #expect(!FileManager.default.fileExists(atPath: box.home.appendingPathComponent("Movies").path))
    }

    /// An argument a verb does not take is ONE line on stdout naming the verb and the argument, exit 2 —
    /// never the whole header after it. RED ON OLD: the old road printed the line and then the header.
    @Test func anUnknownArgumentIsOneLineNamingTheVerbAndTheArgument() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.lock, withIntermediateDirectories: true) // the fence
        let fence = ["on", "--min-idle", "999999999"]
        let cases: [([String], String)] = [
            (fence + ["--sene", "koi"], "ambient on: unknown argument '--sene' (ambient help lists its options)"),
            (["on", "now"], "ambient on: unknown argument 'now' (ambient help lists its options)"),
            (["clip", "koi", "--loud"], "ambient clip: unknown argument '--loud' (ambient help lists its options)"),
            (["clip", "koi", "--seconds", "1", "--sped", "8"], "ambient clip: unknown argument '--sped' (ambient help lists its options)"),
            (["prev", "now"], "ambient prev: unknown argument 'now' (prev takes none)"),
            (["scene", "city", "rain"], "ambient scene: unknown argument 'rain' (scene takes one scene's name)"),
            (["queue", "city", "rain"], "ambient queue: unknown argument 'rain' (queue takes one scene's name)"),
        ]
        for (args, line) in cases {
            let (out, status) = try Self.run(box, args, environment: Self.fencedHooks(box))
            #expect(status == 2, "\(args) exited \(status)")
            #expect(Self.lines(out) == 1, "\(args): \(out)")
            #expect(out == line, "\(args): \(out)")
        }
        #expect(FileManager.default.fileExists(atPath: box.lock.path)) // the fence stood throughout
        #expect(!FileManager.default.fileExists(atPath: box.stateFile.path))
    }

    /// The header is the answer when it is asked for: `help`, `-h` and `--help` print it whole and exit 0.
    /// RED ON OLD: the old road exited 2, a usage error, for its own help.
    @Test func helpPrintsTheHeaderAndExitsZero() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        for word in ["help", "-h", "--help"] {
            let (out, status) = try Self.run(box, [word], environment: Self.fencedHooks(box))
            #expect(status == 0, "\(word) exited \(status)")
            #expect(out.hasPrefix("ambient — Ambient's command road"), "\(word): \(out.prefix(80))")
            #expect(out.contains("Usage:") && Self.lines(out) > 20, "\(word)")
        }
    }

    /// An unknown VERB still says so and then prints the header, exit 2. A guard of the rule's other side,
    /// green before and after.
    @Test func anUnknownVerbSaysSoThenPrintsTheHeader() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let (out, status) = try Self.run(box, ["frob"], environment: Self.fencedHooks(box))
        #expect(status == 2)
        #expect(out.hasPrefix("ambient: unknown command 'frob'\nambient — Ambient's command road"), "\(out.prefix(120))")
        #expect(out.contains("Usage:"))
    }
}
