import Foundation
import Testing
@testable import AmbientKit

// VX-1153: `bin/ambient release`, her attended road from merged main to the disk image. Its preflight
// refuses in one line with exit 3, check by check; its own options are its only ones; a dry run says what a
// real run would refuse and goes on, asking nothing of Apple. The real `bin/ambient`, under a throwaway HOME
// and TMPDIR, with stand-ins first on PATH for every tool that would reach the repo's remote, the keychain or
// Apple, or would build: `git` and `security` answer as each case sets them, `xcrun` answers only
// `notarytool history`, and `swift`, `codesign`, `hdiutil`, `ditto` and `spctl` only write down that they
// were reached and fail — so no case can build, sign, notarize or mount anything even if the road
// regressed. Part of CommandRoadTests (serialized).

extension CommandRoadTests {
    static let standInTools: [String: String] = [
        "git": #"""
            #!/bin/bash
            # The repo as each case sets it: STANDIN_BRANCH (empty: detached), STANDIN_DIRTY, STANDIN_HEAD,
            # STANDIN_REMOTE (empty: the remote does not answer); 80 commits.
            echo "git $*" >> "$STANDIN_TRACE"
            case " $* " in
              *" symbolic-ref "*) [ -n "${STANDIN_BRANCH-main}" ] || exit 1; echo "${STANDIN_BRANCH-main}" ;;
              *" rev-parse HEAD "*) echo "${STANDIN_HEAD:-1111111111111111111111111111111111111111}" ;;
              *" status --porcelain "*) printf '%b' "${STANDIN_DIRTY:-}" ;;
              *" ls-remote "*) r="${STANDIN_REMOTE-1111111111111111111111111111111111111111}"
                               [ -n "$r" ] || exit 128; printf '%s\trefs/heads/main\n' "$r" ;;
              *" rev-list --count "*) echo 80 ;;
              *) exit 97 ;;
            esac
            """#,
        "security": #"""
            #!/bin/bash
            echo "security $*" >> "$STANDIN_TRACE"
            if [ "${STANDIN_IDENTITY:-1}" = 1 ]; then
              echo '  1) 0000000000000000000000000000000000000000 "Developer ID Application: Stand In (STANDIN00)"'
              echo '     1 valid identities found'
            else
              echo '     0 valid identities found'
            fi
            """#,
        "xcrun": #"""
            #!/bin/bash
            echo "xcrun $*" >> "$STANDIN_TRACE"
            [ "$1 $2" = "notarytool history" ] && exit "${STANDIN_NOTARY:-0}"
            exit 97
            """#,
    ]
    static let unreachableTools = ["swift", "codesign", "hdiutil", "ditto", "spctl"]

    struct ReleaseRun {
        var out: String
        var err: String
        var status: Int32
        var trace: [String]
    }

    /// The stand-ins' folder in the sandbox, made once per sandbox.
    static func makeStandInTools(_ box: Sandbox) throws -> URL {
        let tools = box.home.appendingPathComponent("stand-in-tools", isDirectory: true)
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        var scripts = standInTools
        for tool in unreachableTools {
            scripts[tool] = "#!/bin/bash\necho \"\(tool) $*\" >> \"$STANDIN_TRACE\"\nexit 97\n"
        }
        // `swift test` passes when a case says so (STANDIN_SWIFT_TEST=pass); any other `swift` fails.
        scripts["swift"] = #"""
            #!/bin/bash
            echo "swift $*" >> "$STANDIN_TRACE"
            if [ "$1" = test ] && [ "${STANDIN_SWIFT_TEST:-}" = pass ]; then
              echo "✔ Test run with 1 test in 1 suite passed after 0.001 seconds."; exit 0
            fi
            exit 97
            """#
        for (name, script) in scripts {
            let file = tools.appendingPathComponent(name)
            try Data(script.utf8).write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        try FileManager.default.createDirectory(at: box.home.appendingPathComponent("tmp"), withIntermediateDirectories: true)
        return tools
    }

    /// `bin/ambient release ARGS` with the stand-ins first on PATH and `environment` over the base: stdout
    /// (trimmed), stderr, the status, and every stand-in call, in order.
    static func release(_ box: Sandbox, _ args: [String] = [], environment: [String: String] = [:]) throws -> ReleaseRun {
        let tools = try makeStandInTools(box)
        let trace = box.home.appendingPathComponent("trace-\(UUID().uuidString)")
        try Data().write(to: trace)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [command.path, "release"] + args
        p.environment = ["HOME": box.home.path, "TMPDIR": box.home.appendingPathComponent("tmp").path,
                         "PATH": tools.path + ":/usr/bin:/bin:/usr/sbin", "STANDIN_TRACE": trace.path,
                         "LANG": "en_US.UTF-8", "LC_ALL": "en_US.UTF-8"].merging(environment) { _, new in new }
        let out = Pipe(), err = Pipe()
        p.standardOutput = out
        p.standardError = err
        try p.run()
        let errors = Data.collect(err.fileHandleForReading)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let calls = (try? String(contentsOf: trace, encoding: .utf8)) ?? ""
        return ReleaseRun(out: String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines),
                          err: String(decoding: errors.wait(), as: UTF8.self), status: p.terminationStatus,
                          trace: calls.split(separator: "\n").map(String.init))
    }

    static func releases(_ box: Sandbox) -> URL {
        box.home.appendingPathComponent("Library/Developer/Ambient/Releases", isDirectory: true)
    }

    /// Nothing past the preflight was reached: no build, no signing, no image, no Gatekeeper, and of Apple's
    /// tools only the notary credential's own question.
    static func onlyThePreflightWasAsked(_ trace: [String]) -> Bool {
        trace.allSatisfy { call in
            unreachableTools.allSatisfy { !call.hasPrefix($0 + " ") } && (!call.hasPrefix("xcrun ") || call.hasPrefix("xcrun notarytool history "))
        }
    }

    /// A real run's preflight refuses at each check in one line on stdout, exit 3, before anything is
    /// built, signed or sent — and makes no output folder. In order: on main, the tree clean, HEAD equal to
    /// origin's main as the remote answers, a Developer ID Application identity, the notary profile named
    /// and answering, no image of this version already made. RED ON OLD: the old road knew no `release`
    /// (an unknown command: the header, exit 2).
    @Test func aReleaseRefusesInOneLineAtEachPreflightCheck() throws {
        let profile = ["AMBIENT_NOTARY_PROFILE": "stand-in-profile"]
        let cases: [([String: String], String)] = [
            (["STANDIN_BRANCH": "vx-1"], "not on main (HEAD is vx-1): a release is cut from merged main"),
            (["STANDIN_BRANCH": ""], "not on main (HEAD is detached): a release is cut from merged main"),
            (["STANDIN_DIRTY": "?? notes.txt\\n M bin/ambient\\n"], "the tree has 2 uncommitted change(s): a release is one commit's build"),
            (["STANDIN_REMOTE": ""], "origin's main could not be asked (git ls-remote origin refs/heads/main)"),
            (["STANDIN_REMOTE": String(repeating: "2", count: 40)], "HEAD 1111111 is not origin's main 2222222, as the remote answers: push or pull first"),
            (["STANDIN_IDENTITY": "0"], #"no "Developer ID Application" identity in the keychain (security find-identity -v -p codesigning)"#),
            (["AMBIENT_NOTARY_PROFILE": ""], "AMBIENT_NOTARY_PROFILE is not set: set it to the name of your notarytool keychain profile (xcrun notarytool store-credentials makes one)"),
            (["STANDIN_NOTARY": "1"], #"the notary credential did not answer (xcrun notarytool history --keychain-profile "$AMBIENT_NOTARY_PROFILE")"#),
        ]
        for (environment, why) in cases {
            let box = try Sandbox()
            defer { box.cleanup() }
            let r = try Self.release(box, environment: profile.merging(environment) { _, new in new })
            #expect(r.status == 3, "\(environment): \(r.out)")
            #expect(Self.lines(r.out) == 1, "\(environment): \(r.out)")
            #expect(r.out == "AMBIENT RELEASE REFUSED — \(why)", "\(environment): \(r.out)")
            #expect(Self.onlyThePreflightWasAsked(r.trace), "\(environment): \(r.trace)")
            #expect(!FileManager.default.fileExists(atPath: Self.releases(box).path), "\(environment)")
        }
        // The profile's own question is asked only once everything before it stands, and asks no more.
        let box = try Sandbox()
        defer { box.cleanup() }
        let r = try Self.release(box, environment: profile.merging(["STANDIN_NOTARY": "1"]) { _, new in new })
        #expect(r.trace.filter { $0.hasPrefix("xcrun ") } == ["xcrun notarytool history --keychain-profile stand-in-profile"])
    }

    /// A published name is never rebuilt over: with this version's image already in the output folder, the
    /// last preflight check refuses and the image is left as it was.
    @Test func aReleaseNeverRebuildsOverAnImageOfItsVersion() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let word = try Self.versionWord()
        let image = Self.releases(box).appendingPathComponent("\(word)/Ambient-\(word).dmg")
        try FileManager.default.createDirectory(at: image.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("published".utf8).write(to: image)
        let r = try Self.release(box, environment: ["AMBIENT_NOTARY_PROFILE": "stand-in-profile"])
        #expect(r.status == 3, "\(r.out)")
        #expect(r.out == "AMBIENT RELEASE REFUSED — \(image.path) already exists: a published name is never rebuilt over")
        #expect(Self.onlyThePreflightWasAsked(r.trace), "\(r.trace)")
        #expect(try Data(contentsOf: image) == Data("published".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: image.deletingLastPathComponent().path) == ["Ambient-\(word).dmg"])
    }

    /// A dry run asks nothing of Apple — not even the notary credential — and says, on stderr, each check a
    /// real run would refuse, then goes on: here to the build, where the stand-in `swift` stops it (exit 4,
    /// one line). It reads the same version word and build number (1000 + the stand-in's 80 commits), writes
    /// into a scratch folder under TMPDIR, never the output folder, and leaves no image and no work folder.
    @Test func aDryRunAsksNothingOfAppleAndSaysWhatARealRunWouldRefuse() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let word = try Self.versionWord()
        let r = try Self.release(box, ["--dry-run", "--skip-tests"], environment: [
            "STANDIN_BRANCH": "vx-1", "STANDIN_DIRTY": "?? notes.txt\\n", "STANDIN_REMOTE": String(repeating: "2", count: 40)])
        #expect(r.status == 4, "\(r.out)\n\(r.err)")
        #expect(Self.lines(r.out) == 1, "\(r.out)")
        #expect(r.out.hasPrefix("AMBIENT RELEASE REFUSED — the release build failed ("), "\(r.out)")
        let would = r.err.split(separator: "\n").filter { $0.hasPrefix("release: DRY RUN — a real run would refuse here: ") }
        #expect(would.count == 4, "\(r.err)")
        for part in ["not on main (HEAD is vx-1)", "the tree has 1 uncommitted change(s)", "is not origin's main 2222222",
                     "AMBIENT_NOTARY_PROFILE is not set"] {
            #expect(would.contains { $0.contains(part) }, "\(part): \(r.err)")
        }
        #expect(r.err.contains("release: Ambient \(word) (build \(Self.buildBase + 80)), commit 111111111111;"), "\(r.err)")
        #expect(!r.trace.contains { $0.hasPrefix("xcrun ") }, "\(r.trace)")
        #expect(r.trace.contains { $0.hasPrefix("swift build -c release ") }, "\(r.trace)")
        #expect(!FileManager.default.fileExists(atPath: Self.releases(box).path))
        let scratch = try FileManager.default.contentsOfDirectory(atPath: box.home.appendingPathComponent("tmp").path)
        try #require(scratch.count == 1, "\(scratch)")
        #expect(scratch[0].hasPrefix("ambient-release-dry-run."), "\(scratch)")
        let run = box.home.appendingPathComponent("tmp/\(scratch[0])")
        let left = try FileManager.default.subpathsOfDirectory(atPath: run.path)
        #expect(!left.contains { $0.hasSuffix(".dmg") || $0.hasSuffix("/work") || $0 == "work" }, "\(left)")
    }

    /// The release is cut from a green tree AND from the release build: the tests run first, then the build,
    /// whose products are assembled — `swift test -c release` rebuilds the same products with testing enabled
    /// (measured: the app's executable 13.5 MB and some 57,000 exported symbols, against the release build's
    /// 8.3 MB and 26,000), so a build before the tests would ship the test build. Here `swift test` passes and
    /// `swift build` stops the run, so the trace shows the order. RED ON OLD (`3bc73f2`'s step 2, the build
    /// first): the build was the first `swift` called, and the tests never ran.
    @Test func aReleaseBuildsAfterItTestsSoTheTestBuildIsNeverShipped() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let r = try Self.release(box, ["--dry-run"], environment: ["STANDIN_SWIFT_TEST": "pass"])
        #expect(r.status == 4, "\(r.out)")
        #expect(r.out.hasPrefix("AMBIENT RELEASE REFUSED — the release build failed ("), "\(r.out)")
        let swift = r.trace.filter { $0.hasPrefix("swift ") }
        #expect(swift.count == 2 && swift[0].hasPrefix("swift test -c release ") && swift[1].hasPrefix("swift build -c release "), "\(swift)")
        #expect(r.err.contains("release: the tests: ✔ Test run with 1 test in 1 suite passed"), "\(r.err)")
    }

    /// Even a dry run signs, so it refuses without the signing identity, as a real run does.
    @Test func aDryRunWithoutTheSigningIdentityRefuses() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        let r = try Self.release(box, ["--dry-run"], environment: ["STANDIN_IDENTITY": "0"])
        #expect(r.status == 3)
        #expect(r.out == #"AMBIENT RELEASE REFUSED — no "Developer ID Application" identity in the keychain (security find-identity -v -p codesigning)"#)
        #expect(Self.onlyThePreflightWasAsked(r.trace) && !r.trace.contains { $0.hasPrefix("xcrun ") }, "\(r.trace)")
    }

    /// `release` takes `--dry-run` and `--skip-tests` and nothing else: anything else is one line naming it,
    /// exit 2, and nothing is asked of anyone.
    @Test func aReleaseTakesOnlyItsOwnOptions() throws {
        let box = try Sandbox()
        defer { box.cleanup() }
        for (args, word) in [(["--dry"], "--dry"), (["now"], "now"), (["--dry-run", "--skip-test"], "--skip-test"),
                             (["--skip-tests", "--version", "1.1"], "--version")] {
            let r = try Self.release(box, args)
            #expect(r.status == 2, "\(args): \(r.out)")
            #expect(r.out == "ambient release: unknown argument '\(word)' (ambient help lists its options)", "\(args): \(r.out)")
            #expect(r.trace.isEmpty, "\(args): \(r.trace)")
        }
    }
}
