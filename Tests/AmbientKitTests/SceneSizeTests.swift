import Foundation
import Testing
@testable import AmbientKit

// The settings pane offers pixel sizes 2 to 6 points (R-997-9), so a scene must build and run at every
// picture size those reach on both Macs' built-in screens, not only at the sizes its own tests chose
// (ladder round 1, F1: the ant farm, since removed, trapped at the Air's 245 × 160). Every registered
// scene, at every such size, with a couple of seeds, stepped as the Director steps it for a short
// simulated while with the scripted pointer roaming, clicking, resting and leaving, and drawn now and
// then. A trap here is the show dying on screen.

@Suite struct SceneSizeTests {
    /// The built-in screens, in points: the Pro's and the Air's.
    static let screens: [(width: Double, height: Double)] = [(1728, 1117), (1470, 956)]

    /// Every picture size the pane can reach on those screens.
    static var paneSizes: [PixelSize] {
        var out: [PixelSize] = []
        for s in screens {
            for scale in stride(from: AmbientConfig.panePixelScales.lowerBound, through: AmbientConfig.panePixelScales.upperBound, by: 1) {
                let size = ShowGeometry.sceneSize(screenWidth: s.width, screenHeight: s.height, pixelScale: scale)
                if !out.contains(size) { out.append(size) }
            }
        }
        return out
    }

    @Test func thePaneReachesTheSizesTheReviewNamed() {
        let sizes = Self.paneSizes
        #expect(sizes.count == 10)
        for (w, h) in [(864, 559), (576, 373), (288, 187), (735, 478), (490, 319), (245, 160)] {
            #expect(sizes.contains(PixelSize(width: w, height: h)), "\(w) × \(h)")
        }
    }

    /// Simulated seconds per run, in frames of a quarter second (each stepped in slices of at most
    /// 1/15 s, the Director's rule), drawn at the first, the middle and the last frame. (Release: every
    /// size, two seeds, 64 frames; a debug run takes `SoakLength`'s share: the first size, one seed.)
    static let frames = SoakLength.count(64, floor: 8)
    static let frameSeconds = 0.25

    @Test(arguments: SceneRegistry.all.map { $0.name })
    func everySceneBuildsAndRunsAtEverySizeThePaneReaches(name: String) throws {
        let type = try #require(SceneRegistry.type(named: name))
        for size in SoakLength.some(Self.paneSizes) {
            let gray = Canvas(size: size)
            let color = ColorCanvas(size: size)
            for seed in SoakLength.some([UInt64(1), 2]) {
                let scene = type.init(size: size, seed: seed)
                var hand = WanderPointer(size: size, seed: seed &+ 40)
                var events: [PointerEvent] = []
                for f in 0..<Self.frames {
                    events.removeAll(keepingCapacity: true)
                    hand.advance(dt: Self.frameSeconds) { events.append($0) }
                    for event in events {
                        switch event {
                        case let .moved(x, y): scene.pointerMoved(x: x, y: y)
                        case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
                        case .left: scene.pointerLeft()
                        }
                    }
                    Director.advance(scene, Self.frameSeconds)
                    guard f == 0 || f == Self.frames / 2 || f == Self.frames - 1 else { continue }
                    if type.isColor {
                        color.clear(.black)
                        scene.draw(into: color)
                    } else {
                        gray.clear()
                        scene.draw(into: gray)
                    }
                }
            }
        }
    }
}
