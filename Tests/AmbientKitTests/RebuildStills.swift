import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import AmbientKit

// VX-1155, the Mac's half seen without a window: each of the six Seasons scenes standing in autumn at 3 points a
// pixel, then a new pixel size (2 points: `Director.rebuilt`, what the host's `rebuildPicture` does), its first frame;
// beside it, what the rebuild gave before VX-1155 (the same seed with nothing carried). Runs only when asked:
//
//   AMBIENT_REBUILD_STILLS=/abs/dir swift test -c release --filter rebuildStills
//
// writes `<scene>-1-before-576x373.png`, `<scene>-2-rebuilt-864x559.png`, `<scene>-3-old-road-864x559.png` and prints
// each one's year and hour (the scene's own fields, SeasonRebuildTests' oracle).

@Suite struct RebuildStills {
    static func write(_ frame: UnsafeMutableBufferPointer<UInt32>, _ size: PixelSize, to url: URL) {
        guard let img = FrameImage.rgb(frame, size: size, scale: 1),
              let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(d, img, nil)
        CGImageDestinationFinalize(d)
    }

    @Test func rebuildStills() throws {
        guard let dir = ProcessInfo.processInfo.environment["AMBIENT_REBUILD_STILLS"] else { return }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let from = PixelSize(width: 576, height: 373), to = PixelSize(width: 864, height: 559)
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0
        cfg.speed = 32
        for name in SeasonRebuildTests.yearScenes {
            let d = Director(size: from, config: cfg, seed: 3, start: name, stay: true)
            d.step(dt: 0)
            // the middle of autumn on its own calendar (the bonsai's autumn is 0.50 ..< 0.82 of its own year)
            let autumn: ClosedRange<Double> = name == "bonsai" ? 0.62...0.70 : 0.58...0.68
            for _ in 0..<4000 where !autumn.contains(SeasonRebuildTests.ownYear(d.currentScene) ?? 0) { d.step(dt: 0.5) }
            let place = { (s: any AmbientScene) in
                "year \(SeasonRebuildTests.ownYear(s).map { String(format: "%.4f", $0) } ?? "-"), hour \(SeasonRebuildTests.ownDay(s).map { String(format: "%.4f", $0) } ?? "-")"
            }
            Self.write(d.frame32, from, to: out.appendingPathComponent("\(name)-1-before-576x373.png"))
            let fresh = d.rebuilt(size: to, config: cfg, seed: 103)
            fresh.step(dt: 0)
            Self.write(fresh.frame32, to, to: out.appendingPathComponent("\(name)-2-rebuilt-864x559.png"))
            let old = Director(size: to, config: cfg, seed: 103, start: name, stay: true)
            old.step(dt: 0)
            Self.write(old.frame32, to, to: out.appendingPathComponent("\(name)-3-old-road-864x559.png"))
            print("STILL \(name): before \(place(d.currentScene)); rebuilt \(place(fresh.currentScene)); the old road \(place(old.currentScene))")
        }
    }
}
