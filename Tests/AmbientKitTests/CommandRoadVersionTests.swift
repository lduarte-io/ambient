import Foundation
import Testing
@testable import AmbientKit

// VX-1153, D2: the version word lives in one place, the repo's `VERSION` file, which the Info.plist reads;
// the build number never goes backwards — a fixed base above every build the private history made (the
// last installed from it was 627), plus the public repo's commit count. The real `bin/ambient install`,
// into the sandbox's own Applications with the test hooks (ad-hoc signed, never registered). Part of
// CommandRoadTests (serialized).

extension CommandRoadTests {
    static let repo = command.deletingLastPathComponent().deletingLastPathComponent()
    static let buildBase = 1000

    /// The version word as the `VERSION` file holds it.
    static func versionWord() throws -> String {
        try String(contentsOf: repo.appendingPathComponent("VERSION"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// `git rev-list --count HEAD` in this repo: the public commit count.
    static func commitCount() throws -> Int {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        p.arguments = ["-C", repo.path, "rev-list", "--count", "HEAD"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return try #require(Int(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    static func infoPlist(_ app: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    /// The bundle `install` makes carries the `VERSION` file's word, whatever it says, and the build number
    /// 1000 + the commit count, and says that build in its line. The word is never typed here: `VERSION` is
    /// its one home, so a version bump needs no edit to a test (round 1's F3). RED ON OLD: the old road wrote
    /// the commit count alone (2 on the public `main` the repo began as) — below the 627 her Macs already
    /// run — and the repo had no `VERSION` file.
    @Test func theBundleCarriesTheVersionWordAndABuildNumberThatNeverGoesBackwards() throws {
        let word = try Self.versionWord()
        let box = try Sandbox()
        defer { box.cleanup() }
        try FileManager.default.createDirectory(at: box.home.appendingPathComponent("Desktop"), withIntermediateDirectories: true)
        let r = try Self.hooked(box, ["install"])
        try #require(r.status == 0, "\(r.out) \(r.err)")
        let build = try Self.buildBase + Self.commitCount()
        let plist = try Self.infoPlist(Self.applications(box).appendingPathComponent("Ambient.app"))
        #expect(plist["CFBundleShortVersionString"] as? String == word)
        #expect(plist["CFBundleVersion"] as? String == String(build))
        #expect(r.out.contains(", build \(build), "), "\(r.out)")
        #expect(build > 627)
    }

    /// One place: the road types no version word of its own into the Info.plist. RED ON OLD: `info_plist`
    /// carried `<string>1.0</string>` typed in.
    @Test func theRoadTypesNoVersionWordOfItsOwn() throws {
        let road = try String(contentsOf: Self.command, encoding: .utf8)
        #expect(road.range(of: #"CFBundleShortVersionString</key><string>[0-9]"#, options: .regularExpression) == nil)
        #expect(road.contains(#"CFBundleShortVersionString</key><string>$version</string>"#))
    }
}
