import Foundation
import Testing
@testable import AmbientKit

// VX-1155 on the web: a page that rebuilds its picture at a new size asks the live show to `remake` itself
// (`WebShow.remake`, the module's `show.remake`), and the new show is built by the Director's own rebuild, so it
// carries what a rebuild carries (notes/vx-1152-plan.md, R-A2 … R-A6). These read the glue natively, where the
// scenes' own fields can be read; Web/test/engine.test.mjs holds the module to the same contract through the
// loader. The oracle is SeasonRebuildTests' (each scene's own fields), never the protocol under test.

@Suite(.serialized, .sharedEnvironment) struct WebRemakeTests {
    static let yearScenes = ["tea-garden", "bonsai", "valley", "high-country", "city"]
    static let wide = PixelSize(width: 576, height: 373)
    static let tall = PixelSize(width: 293, height: 633)
    static let fine = PixelSize(width: 864, height: 559)
    /// Exact: a remade show is built standing at the carried point and has not been stepped.
    static let tolerance = 1e-9

    static func place(_ s: WebShow) -> (year: Double?, day: Double?) {
        let scene = s.director.incomingScene ?? s.director.currentScene
        return (SeasonRebuildTests.ownYear(scene), SeasonRebuildTests.ownDay(scene))
    }

    static func expectStands(_ r: WebShow, at was: (year: Double?, day: Double?), _ what: String) {
        let now = place(r)
        guard let y0 = was.year, let y1 = now.year else {
            Issue.record("\(what): no year to compare")
            return
        }
        #expect(SeasonRebuildTests.apart(y0, y1) <= tolerance, "\(what): the year stood at \(y0), remade at \(y1)")
        #expect((was.day == nil) == (now.day == nil), "\(what): a day on one side only")
        if let d0 = was.day, let d1 = now.day {
            #expect(SeasonRebuildTests.apart(d0, d1) <= tolerance, "\(what): the hour stood at \(d0), remade at \(d1)")
        }
        #expect(!r.seeking && !r.dissolving, "\(what): standing, nothing turning, nothing dissolving")
    }

    /// At rest: the remade show stands where the old one stood — its year, and its hour where it keeps a day
    /// (R-A3) — at every size, and the page's phase reads the same.
    @Test func aRemadeShowStandsWhereTheOldOneStood() {
        for name in SoakLength.some(Self.yearScenes) {
            for seed: UInt64 in SoakLength.some([1, 2]) {
                let s = WebGlueTests.show(name, seed: seed, size: Self.wide)
                s.speed = 32
                for _ in 0..<SoakLength.count(40) { s.step(dt: 0.5) } // away from where it opened
                let was = Self.place(s)
                for size in SoakLength.some([Self.tall, Self.fine]) {
                    guard let r = s.remake(size: size, seed: seed &+ 90, keepClear: nil) else {
                        Issue.record("\(name): no remake at \(size.width)x\(size.height)")
                        continue
                    }
                    #expect(r.sceneName == name && r.size == size)
                    Self.expectStands(r, at: was, "\(name) seed \(seed) → \(size.width)x\(size.height)")
                    if let a = s.yearPhase(), let b = r.yearPhase() {
                        #expect(SeasonRebuildTests.apart(a, b) <= 1e-9, "\(name): the page's phase \(a) → \(b)")
                    }
                }
            }
        }
    }

    /// The show's own speed, frame rate and dissolve, and its scenes' clock — run ahead at 8× — survive a remake
    /// (R-A2, R-A6): the new show's clock reads what the old one's read. The box is the one the remake is given.
    @Test func aRemadeShowKeepsTheSpeedTheFrameRateTheDissolveAndTheScenesClock() {
        let s = WebGlueTests.show("city", seed: 3, size: Self.wide, dissolve: 1.5)
        let fps = WebShow(scene: "city", size: Self.wide, seed: 3, dissolveSeconds: 1.5, fps: 30,
                          engine: WebGlueTests.engine())!
        for show in [s, fps] {
            show.speed = 8
            for _ in 0..<300 { show.step(dt: 1.0 / 30) }
            #expect(show.showClock.offset > 60, "the scenes' clock ran ahead (\(show.showClock.offset) s)")
            let box = SceneBox(x: 10, y: 12, width: 100, height: 30)
            guard let r = show.remake(size: Self.tall, seed: 77, keepClear: box) else {
                Issue.record("no remake")
                continue
            }
            #expect(r.speed == 8)
            #expect(r.director.config.fps == show.director.config.fps)
            #expect(r.director.config.dissolveSeconds == 1.5)
            #expect(r.showClock == show.showClock, "the scenes' clock: \(r.showClock.offset) against \(show.showClock.offset)")
            #expect(r.keepClear == box)
            #expect(r.director.stay)
        }
    }

    /// The show a remake is asked of is untouched: it steps on exactly as its twin left alone.
    @Test func theShowARemakeIsAskedOfIsUntouched() {
        for name in ["valley", "city", "koi-color"] {
            let a = WebGlueTests.show(name, seed: 5), b = WebGlueTests.show(name, seed: 5)
            a.step(dt: 1.0 / 12); b.step(dt: 1.0 / 12)
            _ = a.remake(size: Self.tall, seed: 9, keepClear: nil)
            for k in 0..<24 {
                a.step(dt: 1.0 / 12); b.step(dt: 1.0 / 12)
                #expect(WebGlueTests.frame(a) == WebGlueTests.frame(b), "\(name), step \(k)")
            }
            #expect(a.yearPhase() == b.yearPhase())
        }
    }

    /// A turn of the year under way is finished by the remake (rule 1): the new show stands at the phase being
    /// turned to, at the middle of a day where it keeps one, with nothing left turning — whether the turn was
    /// asked and not yet begun, running on unseen, or dissolving in.
    @Test func aRemakeMidTurnStandsWhereTheTurnWasGoing() {
        for name in Self.yearScenes {
            for moment in ["asked", "running", "landing"] {
                let e = WebGlueTests.engine()
                let s = WebGlueTests.show(name, seed: 2, engine: e)
                s.step(dt: 1.0 / 12)
                guard let now = s.yearPhase() else { Issue.record("\(name): no year"); continue }
                // the middle of the season after next: most of a run-on's way, and never where it stands
                let target = ((Double(Int(now * 4)) + 2.5) / 4).truncatingRemainder(dividingBy: 1)
                switch moment {
                case "running":
                    e.seekBudgetMilliseconds = 0 // one slice a step
                    s.seekYear(target)
                    for _ in 0..<3 { s.step(dt: 1.0 / 12) }
                case "landing":
                    s.seekYear(target)
                    s.step(dt: 1.0 / 12) // built or run on at once; dissolving in
                    #expect(s.dissolving, "\(name): the turned year dissolving in")
                default:
                    s.seekYear(target)
                }
                #expect(s.seeking && s.yearPhase() == target, "\(name), \(moment): turning to \(target)")
                guard let r = s.remake(size: Self.tall, seed: 41, keepClear: nil) else { continue }
                #expect(!r.seeking && !r.dissolving, "\(name), \(moment): nothing left turning")
                if let p = r.yearPhase() {
                    #expect(SeasonRebuildTests.apart(p, target) <= 1e-9, "\(name), \(moment): remade at \(p), turning to \(target)")
                } else {
                    Issue.record("\(name): the remade show has no year")
                }
                let day = Self.place(r).day
                #expect(day == nil || day == 0.5, "\(name), \(moment): at the middle of a day (\(String(describing: day)))")
                #expect((day != nil) == ["tea-garden", "valley", "high-country"].contains(name))
            }
        }
    }

    /// A season asked while the last turn still dissolves in waits for that landing; a remake in that window
    /// stands at the newer ask, which the old show would have gone on to (round 1's F1). RED ON OLD: the remake
    /// read `yearPhase()`, which answers the landing turn's phase first, so the newer ask was dropped and the
    /// remade show stood at the turn that was landing.
    @Test func aRemakeWithASeasonAskedWhileATurnLandsStandsAtTheNewerAsk() {
        for name in Self.yearScenes {
            let s = WebGlueTests.show(name, seed: 7)
            s.step(dt: 1.0 / 12)
            guard let now = s.yearPhase() else { Issue.record("\(name): no year"); continue }
            // the middle of the season after next, then the middle of the one after that
            let first = ((Double(Int(now * 4)) + 2.5) / 4).truncatingRemainder(dividingBy: 1)
            let newer = (first + 0.25).truncatingRemainder(dividingBy: 1)
            s.seekYear(first)
            s.step(dt: 1.0 / 12) // built or run on at once; dissolving in
            #expect(s.dissolving, "\(name): the turned year dissolving in")
            s.seekYear(newer)
            #expect(s.seeking && s.dissolving, "\(name): the newer ask waits behind the landing")
            guard let r = s.remake(size: Self.tall, seed: 15, keepClear: nil) else {
                Issue.record("\(name): no remake")
                continue
            }
            #expect(!r.seeking && !r.dissolving, "\(name): nothing left turning")
            if let p = r.yearPhase() {
                #expect(SeasonRebuildTests.apart(p, newer) <= 1e-9,
                        "\(name): remade at \(p); the newer ask \(newer), the landing turn \(first)")
            } else {
                Issue.record("\(name): the remade show has no year")
            }
        }
    }

    /// A turn asked while a `go` dissolves in waits for it to land; a remake before then stands on the scene
    /// dissolving in, at the phase it will turn to.
    @Test func aRemakeWithATurnWaitingOnADissolveStandsWhereTheTurnWillGo() {
        let s = WebGlueTests.show("koi-color", seed: 3)
        s.step(dt: 1.0 / 12)
        s.go("tea-garden")
        s.step(dt: 1.0 / 12)
        s.seekYear(0.6)
        #expect(s.seeking && s.dissolving)
        guard let r = s.remake(size: Self.tall, seed: 12, keepClear: nil) else { Issue.record("no remake"); return }
        #expect(r.sceneName == "tea-garden" && !r.seeking && !r.dissolving)
        if let p = r.yearPhase() { #expect(abs(p - 0.6) <= 1e-9, "remade at \(p)") }
        #expect(Self.place(r).day == 0.5)
    }

    /// Mid-dissolve by `go` (the page's next, previous and strip): the remake lands on the scene dissolving in,
    /// where it stood. Mid-R: the fresh copy's new point is kept, not undone (R-A4).
    @Test func aRemakeMidDissolveLandsOnTheSceneDissolvingIn() {
        for (from, to) in [("valley", "tea-garden"), ("koi-color", "high-country"), ("city", "bonsai")] {
            let s = WebGlueTests.show(from, seed: 4, dissolve: 3)
            s.step(dt: 1.0 / 12)
            s.go(to)
            for _ in 0..<6 { s.step(dt: 1.0 / 12) }
            #expect(s.dissolving && s.sceneName == to)
            let was = Self.place(s)
            guard let r = s.remake(size: Self.fine, seed: 13, keepClear: nil) else { continue }
            #expect(r.sceneName == to)
            Self.expectStands(r, at: was, "\(from) → \(to) by go")
        }
        for name in Self.yearScenes {
            let s = WebGlueTests.show(name, seed: 6, dissolve: 3)
            s.step(dt: 1.0 / 12)
            let old = Self.place(s)
            s.restart()
            for _ in 0..<6 { s.step(dt: 1.0 / 12) }
            let copy = Self.place(s)
            #expect(s.dissolving && copy.year != old.year, "\(name): a fresh copy dissolving in, elsewhere in its year")
            guard let r = s.remake(size: Self.fine, seed: 14, keepClear: nil) else { continue }
            Self.expectStands(r, at: copy, "\(name) mid-R")
        }
    }

    /// A size the glue refuses makes no show, and the show asked is untouched; the same seed, size, box and place
    /// make the same show.
    @Test func aRefusedSizeMakesNoShowAndTheSameAskMakesTheSameShow() {
        let s = WebGlueTests.show("valley", seed: 8)
        s.step(dt: 1.0 / 12)
        #expect(s.remake(size: PixelSize(width: 63, height: 200), seed: 1, keepClear: nil) == nil)
        #expect(s.remake(size: PixelSize(width: 200, height: 4097), seed: 1, keepClear: nil) == nil)
        s.step(dt: 1.0 / 12)
        #expect(s.sceneName == "valley")
        guard let a = s.remake(size: Self.tall, seed: 21, keepClear: nil),
              let b = s.remake(size: Self.tall, seed: 21, keepClear: nil) else { Issue.record("no remake"); return }
        for k in 0..<12 {
            a.step(dt: 1.0 / 12); b.step(dt: 1.0 / 12)
            #expect(WebGlueTests.frame(a) == WebGlueTests.frame(b), "step \(k)")
        }
    }
}
