import Foundation
import Testing
@testable import AmbientKit

// VX-1155: a new pixel size builds the picture afresh (`Director.rebuilt`, the host's `rebuildPicture`), and the
// scene on screen must keep its place in its year. Her words (2026-12-02): "whenever I resize the screen, it
// changes what season i was on." The same act on the web is the page's refit (Web/playground/test/,
// Web/test/).
//
// The oracle reads each scene's year off the scene's own fields, here, never through the code under test.

@Suite(.serialized) struct SeasonRebuildTests {
    /// The scenes that keep a year of their own, the Seasons group.
    static let yearScenes = ["valley", "high-country", "bonsai", "tea-garden", "wildflowers", "city"]

    /// A scene's own year, 0 ..< 1 on its own calendar (the bonsai's 0 is late winter), read off its own fields.
    static func ownYear(_ scene: any AmbientScene) -> Double? {
        switch scene {
        case let t as TeaGarden: t.yearPhase
        case let v as Valley: v.yearPhase
        case let h as HighCountry: h.yearPhase
        case let c as CityScene: c.year.phase
        case let b as Bonsai: b.year
        case let w as Wildflowers: w.year
        default: nil
        }
    }

    /// How far apart two points of a year are, the short way round.
    static func apart(_ a: Double, _ b: Double) -> Double {
        let d = abs(a - b).truncatingRemainder(dividingBy: 1)
        return min(d, 1 - d)
    }

    /// The Pro's picture at 3 points a pixel (the default), at 2 (the finest) and at 6 (the coarsest).
    static let atThree = PixelSize(width: 576, height: 373)
    static let atTwo = PixelSize(width: 864, height: 559)
    static let atSix = PixelSize(width: 288, height: 187)

    /// The tolerance on the carried phase: a placement is exact, so only floating-point rounding may differ.
    /// The new scene's own clock stands at exactly zero once it is built, and the host draws its first frame at
    /// dt 0 (`rebuildPicture` → `renderFrame(dt: 0)`). One frame of a scene's time at 1× (1/12 s) is 7e-5 of a
    /// 1200 s year and 1.4e-4 of the bonsai's 600 s one, so a road that ran the scene on, or stepped it before
    /// its first frame, does not pass; a year from a new seed is anywhere in it.
    static let tolerance = 1e-6

    /// Every scene of the Seasons group keeps a year the oracle can read (so a seasonal scene added later joins
    /// the pins below or fails here).
    @Test func theOracleReadsEverySeasonalScenesYear() {
        let seasonal = SceneRegistry.all.filter { $0.group == .seasons }.map { $0.name }
        #expect(Set(seasonal) == Set(Self.yearScenes))
        for name in Self.yearScenes {
            let d = Director(size: Self.atSix, config: AmbientConfig(), seed: 1, start: name, stay: true)
            #expect(Self.ownYear(d.currentScene) != nil, "\(name)")
        }
    }

    /// Each scene with a year, run on to a point well inside its year away from where it opened (at least 0.3 of
    /// a year on, in the middle half of a quarter), then a new pixel size: the scene on screen is built afresh at
    /// the new size from a new seed (R-997-9, unchanged), and its first frame stands where the old one stood.
    @Test func aNewPixelSizeKeepsTheScenesPlaceInItsYear() {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0
        cfg.speed = 32
        for name in SoakLength.some(Self.yearScenes) {
            for (from, to) in SoakLength.some([(Self.atThree, Self.atTwo), (Self.atThree, Self.atSix)]) {
                for seed: UInt64 in SoakLength.some([1, 2, 3]) {
                    let d = Director(size: from, config: cfg, seed: seed, start: name, stay: true)
                    d.step(dt: 0)
                    guard let opened = Self.ownYear(d.currentScene) else {
                        Issue.record("\(name): no year")
                        continue
                    }
                    // On at 32× (5.3 simulated seconds a step) to a point well inside a season, away from the opening.
                    var steps = 0
                    while steps < 2000 {
                        d.step(dt: 0.5)
                        steps += 1
                        let p = Self.ownYear(d.currentScene) ?? opened
                        let travelled = (p - opened + 1).truncatingRemainder(dividingBy: 1)
                        let inQuarter = p * 4 - (p * 4).rounded(.down)
                        if travelled >= 0.3, inQuarter >= 0.25, inQuarter <= 0.75 { break }
                    }
                    #expect(d.currentName == name && !d.isDissolving)
                    let before = Self.ownYear(d.currentScene)!
                    let fresh = d.rebuilt(size: to, config: cfg, seed: seed &+ 100)
                    fresh.step(dt: 0) // the host's first frame of the new picture
                    #expect(fresh.currentName == name)
                    #expect(fresh.size == to)
                    guard let after = Self.ownYear(fresh.currentScene) else {
                        Issue.record("\(name): the rebuilt scene has no year")
                        continue
                    }
                    #expect(Self.apart(before, after) <= Self.tolerance,
                            "\(name) \(from.width)x\(from.height) → \(to.width)x\(to.height) seed \(seed): stood at \(before), rebuilt at \(after)")
                }
            }
        }
    }
}
