import Foundation
import Testing
@testable import AmbientKit

// VX-1043: the panel has no hover hints. A system tooltip is drawn beneath the show (the fourth live look
// hovered a control for three seconds and no tooltip window appeared at all), so a hint there is never
// seen. What a hint said that the face did not is on the face; each control's words are its accessibility
// hint, for VoiceOver.

@Suite struct PanelHintTests {
    /// The line under a row's title: the scene's group, then its summary, both the registry's words.
    @Test func aRowsCaptionIsItsGroupAndThenWhatTheSceneIs() {
        #expect(BrowserRules.summary("valley") == Valley.summary)
        #expect(BrowserRules.caption("valley") == "Seasons · " + Valley.summary)
        #expect(BrowserRules.caption("koi") == "Black & white · " + KoiPond.summary)
        for type in SceneRegistry.all {
            #expect(!type.summary.isEmpty, "\(type.name) has no summary")
            #expect(BrowserRules.summary(type.name) == type.summary)
            #expect(BrowserRules.caption(type.name) == "\(type.group.title) · \(type.summary)")
        }
        #expect(BrowserRules.summary("no-such-scene") == "")
        #expect(BrowserRules.caption("no-such-scene") == "")
    }
}

/// A guard over the app's sources: no hover hint is left in the panel, or anywhere in the app — not
/// SwiftUI's `.help`, not AppKit's `toolTip`. RED ON OLD: twenty `.help(` sites.
@Suite struct NoHoverHintsTests {
    static let appSources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Ambient")

    @Test func nothingInTheAppPromisesATooltip() throws {
        let files = try FileManager.default.contentsOfDirectory(at: Self.appSources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        #expect(files.count >= 10, "the app's sources were not found at \(Self.appSources.path)")
        var found: [String] = []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let pattern = try NSRegularExpression(pattern: #"\.help\s*\(|\btoolTip\b|addToolTip"#)
            let hits = pattern.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
            if hits > 0 { found.append("\(file.lastPathComponent): \(hits)") }
        }
        #expect(found.isEmpty, "hover hints, never seen over the show: \(found)")
    }
}
