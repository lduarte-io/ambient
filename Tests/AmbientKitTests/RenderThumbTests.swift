import Foundation
import Testing
@testable import AmbientKit

// `AmbientRender --thumb` (ladder round 1, n3): the BUILT tool's thumbnail, by default, is the browser's
// own — ThumbnailPlan's size on this screen (the picture the largest pixel size gives), its seed and its
// forty seconds — not the show's size and twenty seconds. Run on the built tool into a temporary folder.

@Suite struct RenderThumbTests {
    /// The `key=value` fields of the tool's one line.
    static func fields(_ line: String) -> [String: String] {
        Dictionary(line.split(separator: " ").compactMap { word -> (String, String)? in
            let parts = word.split(separator: "=", maxSplits: 1)
            return parts.count == 2 ? (String(parts[0]), String(parts[1])) : nil
        }, uniquingKeysWith: { a, _ in a })
    }

    @Test func aThumbnailIsTheBrowsersByDefault() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ambient-thumb-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let png = dir.appendingPathComponent("koi.png")
        let thumb = try BuiltTool.run(["--thumb", "koi", png.path])
        #expect(thumb.status == 0, "\(thumb.standardError)")
        let said = Self.fields(try #require(thumb.lines.last))
        #expect(said["scene"] == "koi")
        #expect(said["seconds"] == String(format: "%g", ThumbnailPlan.seconds))
        #expect(said["seed"] == String(ThumbnailPlan.seed))
        #expect(FileManager.default.fileExists(atPath: png.path))
        // Its size is the show's own picture at the largest pixel size on this same screen, which the
        // tool's bench reports for a config at that pixel size.
        let config = dir.appendingPathComponent("largest.json")
        try Data(#"{ "pixelScale": \#(AmbientConfig.panePixelScales.upperBound) }"#.utf8).write(to: config)
        let bench = try BuiltTool.run(["--bench", "--seconds", "0", "--scene", "koi", "--config", config.path])
        #expect(bench.status == 0, "\(bench.standardError)")
        let benched = Self.fields(try #require(bench.lines.first { $0.contains("ms/frame") }))
        #expect(said["size"] != nil && said["size"] == benched["size"], "thumb \(said["size"] ?? "?"), the largest pixel size's picture \(benched["size"] ?? "?")")
        // Asked otherwise, it does as asked.
        let asked = try BuiltTool.run(["--thumb", "koi", png.path, "--size", "96x62", "--seconds", "7", "--seed", "3"])
        let saidAsked = Self.fields(try #require(asked.lines.last))
        #expect(saidAsked["size"] == "96x62" && saidAsked["seconds"] == "7" && saidAsked["seed"] == "3")
    }
}
