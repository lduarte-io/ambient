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

    // MARK: The hour (R-A3)

    /// A scene's own day, 0 ..< 1 (0.5 noon), read off its own fields; nil where it keeps none (the city's sky is
    /// the scenes' clock, which a rebuild does not touch; the bonsai has no day).
    static func ownDay(_ scene: any AmbientScene) -> Double? {
        switch scene {
        case let t as TeaGarden: t.dayPhase
        case let v as Valley: v.dayPhase
        case let h as HighCountry: h.dayPhase
        case let w as Wildflowers: w.day
        default: nil
        }
    }

    /// A Director at 32× run on until the scene on screen stands well inside a season, away from where it opened
    /// (the same road as the year's pin above).
    static func runOn(_ d: Director) {
        guard let opened = ownYear(d.currentScene) else { return }
        for _ in 0..<2000 {
            d.step(dt: 0.5)
            let p = ownYear(d.currentScene) ?? opened
            let travelled = (p - opened + 1).truncatingRemainder(dividingBy: 1)
            let inQuarter = p * 4 - (p * 4).rounded(.down)
            if travelled >= 0.3, inQuarter >= 0.25, inQuarter <= 0.75 { return }
        }
    }

    /// The hour rides along with the season (R-A3, PROVISIONAL for her): a new pixel size builds a scene that keeps
    /// a day of its own — the tea garden, the high country, the valley, the wildflowers — at the hour it stood at.
    /// A fresh seed opens each of them by day (or anywhere in its day, the wildflowers), so a rebuild at night
    /// brought the morning. The city and the bonsai keep no day: nil before and after.
    @Test func aNewPixelSizeKeepsTheScenesHour() {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0
        cfg.speed = 32
        for name in SoakLength.some(Self.yearScenes) {
            for (from, to) in SoakLength.some([(Self.atThree, Self.atTwo), (Self.atThree, Self.atSix)]) {
                for seed: UInt64 in SoakLength.some([1, 2, 3]) {
                    let d = Director(size: from, config: cfg, seed: seed, start: name, stay: true)
                    d.step(dt: 0)
                    Self.runOn(d)
                    let before = Self.ownDay(d.currentScene)
                    let fresh = d.rebuilt(size: to, config: cfg, seed: seed &+ 100)
                    fresh.step(dt: 0)
                    let after = Self.ownDay(fresh.currentScene)
                    guard let before, let after else {
                        #expect(before == nil && after == nil, "\(name): a day on one side only (\(String(describing: before)), \(String(describing: after)))")
                        continue
                    }
                    #expect(Self.apart(before, after) <= Self.tolerance,
                            "\(name) \(from.width)x\(from.height) → \(to.width)x\(to.height) seed \(seed): the hour stood at \(before), rebuilt at \(after)")
                }
            }
        }
    }

    // MARK: A rebuild mid-dissolve (R-A4: the proposal's P4 table, the Mac's column, row by row)
    //
    // The rule: a rebuild carries the year and the hour of the scene it lands on — the scene dissolving in when
    // it lands on that one by name, else the scene on screen. Which scene it lands on is unchanged (R2-1's rules,
    // pinned in SceneTests and DirectorOrderTests). A scene that arrives because the old one went is a new scene.

    /// Where a scene stands: its year and its hour, off its own fields.
    static func place(_ s: any AmbientScene) -> (year: Double?, day: Double?) { (ownYear(s), ownDay(s)) }

    /// The rebuilt scene stands where `was` stood: its year, and its hour where it keeps one.
    static func expectStands(_ fresh: Director, at was: (year: Double?, day: Double?), _ what: String) {
        let now = place(fresh.currentScene)
        guard let y0 = was.year, let y1 = now.year else {
            Issue.record("\(what): no year to compare (\(String(describing: was.year)), \(String(describing: now.year)))")
            return
        }
        #expect(apart(y0, y1) <= tolerance, "\(what): the year stood at \(y0), rebuilt at \(y1)")
        #expect((was.day == nil) == (now.day == nil), "\(what): a day on one side only")
        if let d0 = was.day, let d1 = now.day {
            #expect(apart(d0, d1) <= tolerance, "\(what): the hour stood at \(d0), rebuilt at \(d1)")
        }
    }

    /// Only the six Seasons scenes on, so what the order brings next keeps a year too.
    static var seasonsOnly: AmbientConfig {
        var cfg = AmbientConfig()
        cfg.rotateMinutes = 0
        cfg.dissolveSeconds = 3
        for type in SceneRegistry.all where type.group != .seasons { cfg.set(SceneWeight(name: type.name, weight: 0)) }
        return cfg
    }

    /// Dissolving to another scene by the order (Space, →, a rotation, the queue): the rebuild lands on the scene
    /// on screen (the dissolve is dropped, as ever) and keeps ITS place.
    @Test func aRebuildMidDissolveByTheOrderKeepsThePlaceOfTheSceneOnScreen() {
        let cfg = Self.seasonsOnly
        for name in Self.yearScenes {
            for seed: UInt64 in SoakLength.some([1, 2]) {
                let d = Director(size: Self.atThree, config: cfg, seed: seed, start: name, stay: true)
                d.step(dt: 0.1)
                d.next()
                for _ in 0..<5 { d.step(dt: 0.1) }
                #expect(d.isDissolving && d.incomingName != name, "\(name): dissolving to another scene by the order")
                let was = Self.place(d.currentScene)
                let fresh = d.rebuilt(size: Self.atTwo, config: cfg, seed: seed &+ 50)
                fresh.step(dt: 0)
                #expect(fresh.currentName == name && !fresh.isDissolving, "\(name): lands on the scene on screen")
                Self.expectStands(fresh, at: was, "\(name) → \(d.incomingName ?? "?") by the order, seed \(seed)")
            }
        }
    }

    /// Dissolving by `go` (Play, `scene NAME`): the rebuild lands on the scene dissolving in, at the point of its
    /// year (and its hour) it was dissolving in at.
    @Test func aRebuildMidGoLandsOnTheIncomingSceneWhereItStood() {
        let cfg = Self.seasonsOnly
        let pairs = [("tea-garden", "valley"), ("valley", "wildflowers"), ("high-country", "city"),
                     ("bonsai", "tea-garden"), ("wildflowers", "high-country"), ("city", "bonsai")]
        for (from, to) in pairs {
            for seed: UInt64 in SoakLength.some([1, 2]) {
                let d = Director(size: Self.atThree, config: cfg, seed: seed, start: from, stay: true)
                d.step(dt: 0.1)
                d.go(to: to)
                for _ in 0..<5 { d.step(dt: 0.1) }
                guard let incoming = d.incomingScene, d.incomingName == to else {
                    Issue.record("\(from) → \(to): not dissolving in")
                    continue
                }
                let was = Self.place(incoming)
                let fresh = d.rebuilt(size: Self.atTwo, config: cfg, seed: seed &+ 50)
                fresh.step(dt: 0)
                #expect(fresh.currentName == to && !fresh.isDissolving, "\(from) → \(to): lands on the scene she asked for")
                Self.expectStands(fresh, at: was, "\(from) → \(to) by go, seed \(seed)")
            }
        }
    }

    /// Dissolving into a fresh copy of the same scene (R): the rebuild keeps the copy's new point, so R's new
    /// beginning is kept, not undone.
    @Test func aRebuildMidRestartKeepsTheFreshCopysNewPoint() {
        let cfg = Self.seasonsOnly
        for name in Self.yearScenes {
            for seed: UInt64 in SoakLength.some([1, 2]) {
                let d = Director(size: Self.atThree, config: cfg, seed: seed, start: name, stay: true)
                d.step(dt: 0.1)
                d.restart()
                for _ in 0..<5 { d.step(dt: 0.1) }
                guard let copy = d.incomingScene, d.incomingName == name,
                      let old = Self.ownYear(d.currentScene), let new = Self.ownYear(copy) else {
                    Issue.record("\(name): no fresh copy dissolving in")
                    continue
                }
                #expect(Self.apart(old, new) > 1e-3, "\(name) seed \(seed): the copy stands elsewhere in its year, so the pin can tell")
                let fresh = d.rebuilt(size: Self.atTwo, config: cfg, seed: seed &+ 50)
                fresh.step(dt: 0)
                #expect(fresh.currentName == name && !fresh.isDissolving)
                Self.expectStands(fresh, at: Self.place(copy), "\(name) mid-R, seed \(seed)")
            }
        }
    }

    /// A copy of the scene on screen that was QUEUED goes back to the head of the queue at a rebuild (R2-1), so
    /// the rebuild lands on the scene on screen and keeps its place.
    @Test func aRebuildMidQueuedCopyOfTheSceneOnScreenKeepsTheSceneOnScreensPlace() {
        let cfg = Self.seasonsOnly
        for name in Self.yearScenes {
            let d = Director(size: Self.atThree, config: cfg, seed: 4, start: name, stay: true)
            d.step(dt: 0.1)
            d.enqueue(name)
            d.next()
            for _ in 0..<5 { d.step(dt: 0.1) }
            #expect(d.isDissolving && d.incomingName == name, "\(name): its queued copy dissolving in")
            let was = Self.place(d.currentScene)
            let fresh = d.rebuilt(size: Self.atTwo, config: cfg, seed: 54)
            fresh.step(dt: 0)
            #expect(fresh.currentName == name && fresh.queue.first == name, "\(name): on screen, its copy queued again")
            Self.expectStands(fresh, at: was, "\(name) mid-queued-copy")
        }
    }

    /// The scene on screen just turned off while another dissolves in: the rebuild lands on the one dissolving in
    /// (R2-1) and keeps its place.
    @Test func aRebuildWithTheSceneOnScreenJustTurnedOffKeepsTheIncomingScenesPlace() {
        let cfg = Self.seasonsOnly
        for name in Self.yearScenes {
            let d = Director(size: Self.atThree, config: cfg, seed: 5, start: name, stay: true)
            d.step(dt: 0.1)
            d.next()
            for _ in 0..<5 { d.step(dt: 0.1) }
            guard let incoming = d.incomingScene, let to = d.incomingName, to != name else {
                Issue.record("\(name): nothing else dissolving in")
                continue
            }
            var off = cfg
            off.set(SceneWeight(name: name, weight: 0))
            let was = Self.place(incoming)
            let fresh = d.rebuilt(size: Self.atTwo, config: off, seed: 55)
            fresh.step(dt: 0)
            #expect(fresh.currentName == to, "\(name) turned off: lands on \(to)")
            Self.expectStands(fresh, at: was, "\(name) turned off mid-dissolve to \(to)")
        }
    }

    /// Guard (green before and after): the scene on screen just turned off with nothing dissolving in — the next
    /// scene arrives because the old one went, a new scene that carries nothing of the old: it stands where its
    /// own seed puts it.
    @Test func aSceneThatArrivesBecauseTheOldOneWentCarriesNothing() {
        let cfg = Self.seasonsOnly
        for name in Self.yearScenes {
            let d = Director(size: Self.atThree, config: cfg, seed: 6, start: name, stay: true)
            d.step(dt: 0.1)
            for _ in 0..<20 { d.step(dt: 0.5) }
            var off = cfg
            off.set(SceneWeight(name: name, weight: 0))
            let fresh = d.rebuilt(size: Self.atTwo, config: off, seed: 56)
            fresh.step(dt: 0)
            #expect(fresh.currentName != name, "\(name) turned off: another scene")
            guard let type = SceneRegistry.type(named: fresh.currentName) else { continue }
            let own = type.init(size: Self.atTwo, seed: fresh.currentSeed)
            #expect(Self.ownYear(fresh.currentScene) == Self.ownYear(own), "\(name) → \(fresh.currentName): its seed's own year")
            #expect(Self.ownDay(fresh.currentScene) == Self.ownDay(own), "\(name) → \(fresh.currentName): its seed's own hour")
        }
    }

    // MARK: The one home (R-A1) — guards of the road, green since the protocol landed

    /// Every scene of the Seasons group keeps its year in the one home, and no other scene does: a seasonal scene
    /// added later conforms, or the rebuild would forget its year.
    @Test func everySeasonalSceneKeepsItsYearInTheOneHome() {
        for type in SceneRegistry.all {
            #expect((type is any SeasonalScene.Type) == (type.group == .seasons), "\(type.name)")
        }
    }

    /// R-A1(a): the plain initialiser and the placing one are one road. Placed at the point its seed opens at, each
    /// of the six builds the very scene its plain initialiser builds — the same picture, and the same picture a
    /// minute on — so neither can draw differently from the other.
    @Test(.sharedEnvironment) func thePlacingInitialiserAtTheSeedsOwnPointBuildsThePlainScene() {
        for name in Self.yearScenes {
            guard let type = SceneRegistry.type(named: name) as? any SeasonalScene.Type else {
                Issue.record("\(name) does not keep its year in the one home")
                continue
            }
            for size in SoakLength.some([PixelSize(width: 160, height: 104), Self.atThree]) {
                for seed: UInt64 in SoakLength.some([1, 2, 3]) {
                    let plain = type.init(size: size, seed: seed)
                    guard let p = plain as? any SeasonalScene else { continue }
                    let placed = type.init(size: size, seed: seed, year: p.sceneYear, day: p.sceneDay)
                    let a = ColorCanvas(size: size), b = ColorCanvas(size: size)
                    for t in 0..<3 {
                        if t > 0 { Director.advance(plain, 30); Director.advance(placed, 30) }
                        a.clear(.black); b.clear(.black)
                        plain.draw(into: a); placed.draw(into: b)
                        #expect(Array(a.pixels.prefix(size.count)) == Array(b.pixels.prefix(size.count)),
                                "\(name) \(size.width)x\(size.height) seed \(seed), \(t * 30) s in")
                    }
                }
            }
        }
    }
}
