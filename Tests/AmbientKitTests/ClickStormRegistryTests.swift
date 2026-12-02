import Foundation
import Testing
@testable import AmbientKit

// The registry-wide click storm (VX-1035 §5, unit T1; her words: "many of the scenes kind of bug if you
// click too many times … breaking the ice stops doing anything"). Every registered scene, at the Pro's
// size, from one fixed seed, as twins: two scenes built from the same seed and handed exactly the same
// pointer, stepped exactly alike (`Director.advance`, so no step is over 1/15 s), drawn exactly alike.
// They must stay byte-identical frame for frame — that is what makes them twins. Then ONE more click
// goes to twin A alone, and the click answers when A's frames differ from B's at some frame after it.
//
//   1. Before any storm: does the scene take a click at all? A short warm-up, then the click tried at a
//      fixed grid of fifteen points (`candidates`, the first that answers wins). A scene none of them moves
//      "takes no click": only the frozen `koi` may (its `pointerClicked` is the protocol's no-op), and
//      the set is pinned exactly (`takesNoClick`).
//   2. The storm: a warm-up, then 400 clicks at scattered seeded points across 20 simulated seconds with
//      the pointer moving between them, then a settle (the hand goes still and, after the Director's four
//      seconds, leaves). Then the one more click, tried at the same points in the same order (beginning
//      with the one that answered before the storm), each on a fresh pair of twins replayed through the
//      same storm. Some point must answer.
//   3. The storm must neither trap nor flood: the median wall time of a stormed step (the pointer's
//      events and the step) and of a settled one stay within `slowdownBound` of the warm-up's.
//
// The extra click is preceded by a move to its point delivered to BOTH twins, so it is the click, and
// not the pointer's stand-in arriving, that A answers. The four scenes that read the time of day
// (city, reef, shore, koi-color) are built on a clock of their own, pinned, so neither the hour the
// suite runs at nor another test that pins the shared clock can make the twins differ.
//
// A scene that fails here is a FINDING, recorded in `findings` with its seed and what was seen, and its
// case is a known issue until the scene is fixed (no file under Sources/ changes in this batch).
//
// The lengths are `SoakLength`'s (VX-1003): in release (the loop) exactly as written here; in a debug
// run its share of the warm-up, the storm (fewer clicks, as densely), the settle and the answer (at
// least a second), the twins and the set of scenes that take no click still asserted, the answer after
// the storm and the time bound computed and printed but proved only in release.

@Suite struct ClickStormRegistryTests {
    static let size = PixelSize(width: 576, height: 373)
    static let seed: UInt64 = 7
    /// The storm's own dice: the points and the moves between them.
    static let stormSeed: UInt64 = 1035
    /// One frame of the default config's 12 frames a second; `Director.advance` slices it into steps of
    /// at most 1/15 s.
    static let frame = 1.0 / 12
    static let warmUpSeconds = SoakLength.seconds(6)
    static let stormClicks = SoakLength.count(400)
    static let stormSeconds = SoakLength.seconds(20)
    /// Long enough for the Director's rest (four seconds still) to send `pointerLeft`.
    static let settleSeconds = SoakLength.seconds(6)
    /// How long after the extra click a difference may take to show.
    static let answerSeconds = SoakLength.seconds(3, floor: 1)
    /// Twins are drawn and compared every this many frames through the warm-up, storm and settle.
    static let compareEvery = 6

    /// Where the extra click is tried, as fractions of the picture: the middle of each third across
    /// (centre, left, right) at five heights, the middle first, then low, lower, upper and high. A scene
    /// that answers only on one thing (the valley: its pond or its tree) answers at one of them.
    static let columns: [(name: String, f: Double)] = [("centre", 0.5), ("left", 1.0 / 6), ("right", 5.0 / 6)]
    static let rows: [(name: String, f: Double)] = [("middle", 0.5), ("low", 0.7), ("lower", 0.85), ("upper", 0.3), ("high", 0.15)]
    static let candidates: [(name: String, fx: Double, fy: Double)] = rows.flatMap { r in
        columns.map { c in (r.name == "middle" ? c.name : "\(c.name) \(r.name)", c.f, r.f) }
    }

    /// The scenes whose click does nothing at all. Pinned exactly: every other scene must answer.
    static let takesNoClick: Set<String> = ["koi"]

    /// A scene that fails the pin after a storm, by name: the finding, for `withKnownIssue`. Empty: every
    /// scene passed when this pin landed.
    static let findings: [String: String] = [:]

    /// A stormed (or settled) step may take at most this many times the warm-up's median step, plus
    /// `slowdownFloor` seconds (so a scene whose steps cost microseconds is not judged on timer noise).
    /// Generous on purpose: the suite runs in parallel and a timing pin must never flake; what it must
    /// catch is a scene that floods itself with objects, which costs orders of magnitude.
    static let slowdownBound = 25.0
    static let slowdownFloor = 0.001

    // MARK: The twins

    /// The scene, built as the registry builds it — but on a pinned clock of its own for the four that
    /// read the time of day (a summer noon, UTC).
    static func make(_ type: any AmbientScene.Type, clock: AmbientEnvironment) -> any AmbientScene {
        let utc = TimeZone(identifier: "UTC")!
        switch type {
        case is CityScene.Type:
            return CityScene(size: size, seed: seed, environment: clock, timeZone: utc, twelveHour: true)
        case is ReefScene.Type:
            return ReefScene(size: size, seed: seed, environment: clock, timeZone: utc)
        case is ShoreScene.Type:
            return ShoreScene(size: size, seed: seed, environment: clock, timeZone: utc)
        case is KoiColorPond.Type:
            let pond = KoiColorPond(size: size, seed: seed)
            pond.hourOverride = 12
            return pond
        default:
            return type.init(size: size, seed: seed)
        }
    }

    /// What a scene draws, through its own `draw(into:)` for its kind: a colour frame as painted, a 1-bit
    /// frame as the Director dithers it (what is on the screen).
    final class Painter {
        let isColor: Bool
        let color: ColorCanvas
        let gray: Canvas
        let bits: UnsafeMutableBufferPointer<UInt8>

        init(isColor: Bool) {
            self.isColor = isColor
            color = ColorCanvas(size: ClickStormRegistryTests.size)
            gray = Canvas(size: ClickStormRegistryTests.size)
            bits = .allocate(capacity: ClickStormRegistryTests.size.count)
            bits.initialize(repeating: 0)
        }

        deinit { bits.deallocate() }

        func paint(_ scene: any AmbientScene) {
            if isColor {
                color.clear(.black)
                scene.draw(into: color)
            } else {
                gray.clear()
                scene.draw(into: gray)
                gray.dither(into: bits)
            }
        }

        /// Whether this painter's last frame is byte for byte the other's.
        func sameFrame(as other: Painter) -> Bool {
            if isColor {
                return memcmp(color.pixels.baseAddress!, other.color.pixels.baseAddress!, color.pixels.count * 4) == 0
            }
            return memcmp(bits.baseAddress!, other.bits.baseAddress!, bits.count) == 0
        }
    }

    enum Event { case moved(Double, Double), clicked(Double, Double), left }

    static func send(_ event: Event, to scene: any AmbientScene) {
        switch event {
        case let .moved(x, y): scene.pointerMoved(x: x, y: y)
        case let .clicked(x, y): scene.pointerClicked(x: x, y: y)
        case .left: scene.pointerLeft()
        }
    }

    /// The storm, as events with their times from its start: click `i` at the middle of its twentieth of
    /// a second, at a seeded point anywhere in the picture, with the pointer moving there in two steps
    /// from the click before.
    static let storm: [(t: Double, event: Event)] = {
        var rng = SplitMix64(seed: stormSeed)
        let w = Double(size.width), h = Double(size.height)
        var out: [(t: Double, event: Event)] = []
        let gap = stormSeconds / Double(stormClicks)
        var last = Vec2(w / 2, h / 2)
        for i in 0..<stormClicks {
            let p = Vec2(rng.range(1, w - 1), rng.range(1, h - 1))
            let t = (Double(i) + 0.5) * gap
            let a = last + (p - last) * (1.0 / 3), b = last + (p - last) * (2.0 / 3)
            out.append((t - gap * 0.4, .moved(a.x, a.y)))
            out.append((t - gap * 0.2, .moved(b.x, b.y)))
            out.append((t, .moved(p.x, p.y)))
            out.append((t, .clicked(p.x, p.y)))
            last = p
        }
        return out
    }()

    /// One pair of twins taken through the run, and what was seen.
    struct Trial {
        /// The first prefix frame (warm-up, storm, settle) at which the twins differed with nothing told
        /// apart: nil when they stayed twins.
        var diverged: Int?
        /// The frame after the extra click at which A first differed from B: nil when it never did.
        var answeredAt: Int?
        /// Median wall seconds of one frame's events and step, per phase.
        var warmUp = 0.0, storm = 0.0, settle = 0.0
    }

    static func median(_ xs: [Double]) -> Double {
        guard !xs.isEmpty else { return 0 }
        let s = xs.sorted()
        return s[s.count / 2]
    }

    static func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

    /// Build twins, step them through a warm-up (and, with `stormed`, the storm and the settle), then
    /// move both to `point`, click A alone, and step and draw both until A differs or `answerSeconds`.
    static func trial(_ type: any AmbientScene.Type, stormed: Bool, point: Vec2) -> Trial {
        let clock = AmbientEnvironment()
        clock.now = Date(timeIntervalSince1970: 1_782_043_200) // 2026-06-21 12:00 UTC
        let a = make(type, clock: clock), b = make(type, clock: clock)
        let pa = Painter(isColor: type.isColor), pb = Painter(isColor: type.isColor)
        var result = Trial()
        var frameIndex = 0
        var stepTimes: [Double] = []

        // One prefix frame: the events to both, the step to both (A's timed), and now and then a look.
        func prefixFrame(_ events: ArraySlice<(t: Double, event: Event)>) {
            let t0 = now()
            for e in events { send(e.event, to: a) }
            Director.advance(a, frame)
            stepTimes.append(now() - t0)
            for e in events { send(e.event, to: b) }
            Director.advance(b, frame)
            frameIndex += 1
            if result.diverged == nil, frameIndex % compareEvery == 0 {
                pa.paint(a)
                pb.paint(b)
                if !pa.sameFrame(as: pb) { result.diverged = frameIndex }
            }
        }

        let none = ArraySlice<(t: Double, event: Event)>()
        let leave: ArraySlice<(t: Double, event: Event)> = [(t: 0, event: Event.left)][...]
        for _ in 0..<Int((warmUpSeconds / frame).rounded()) { prefixFrame(none) }
        result.warmUp = median(stepTimes)
        if stormed {
            stepTimes.removeAll(keepingCapacity: true)
            var next = 0
            let frames = Int((stormSeconds / frame).rounded())
            for f in 0..<frames {
                let end = f == frames - 1 ? Double.infinity : Double(f + 1) * frame
                var upTo = next
                while upTo < storm.count, storm[upTo].t < end { upTo += 1 }
                prefixFrame(storm[next..<upTo])
                next = upTo
            }
            result.storm = median(stepTimes)
            // The settle: the hand goes still where the storm left it and, after the Director's rest,
            // has left.
            stepTimes.removeAll(keepingCapacity: true)
            let rest = Int((Director.pointerRestSeconds / frame).rounded())
            for f in 0..<Int((settleSeconds / frame).rounded()) {
                prefixFrame(f == rest ? leave : none)
            }
            result.settle = median(stepTimes)
        }
        // The twins, compared once more just before they are told apart.
        pa.paint(a)
        pb.paint(b)
        if result.diverged == nil, !pa.sameFrame(as: pb) { result.diverged = frameIndex }

        // The one more click: the pointer to it for both, the click for A alone.
        a.pointerMoved(x: point.x, y: point.y)
        b.pointerMoved(x: point.x, y: point.y)
        a.pointerClicked(x: point.x, y: point.y)
        for f in 1...Int((answerSeconds / frame).rounded()) {
            Director.advance(a, frame)
            Director.advance(b, frame)
            pa.paint(a)
            pb.paint(b)
            if !pa.sameFrame(as: pb) {
                result.answeredAt = f
                break
            }
        }
        return result
    }

    static func point(_ c: (name: String, fx: Double, fy: Double)) -> Vec2 {
        Vec2((Double(size.width) * c.fx).rounded(.down), (Double(size.height) * c.fy).rounded(.down))
    }

    static func ms(_ s: Double) -> String { String(format: "%.3f ms", s * 1000) }

    // MARK: The pins

    @Test func theSetOfScenesThatTakeNoClickIsExactlyTheFrozenKoi() {
        #expect(Self.takesNoClick == ["koi"])
        for name in Self.takesNoClick { #expect(SceneRegistry.type(named: name) != nil, "\(name) is not registered") }
        for name in Self.findings.keys { #expect(SceneRegistry.type(named: name) != nil, "\(name) is not registered") }
        // The storm is what it says: 400 clicks across 20 seconds, scattered, the pointer moving between.
        let clicks = Self.storm.filter { if case .clicked = $0.event { true } else { false } }
        #expect(clicks.count == Self.stormClicks)
        #expect(Self.storm.map(\.t).max()! < Self.stormSeconds && Self.storm.map(\.t).min()! > 0)
        #expect(Self.storm.count == 4 * Self.stormClicks)
        if SoakLength.provesBars { #expect(Self.stormClicks == 400 && Self.stormSeconds == 20) }
        #expect(Self.candidates.count == 15 && Self.candidates[0].name == "centre")
    }

    @Test(arguments: SceneRegistry.all.map { $0.name })
    func aClickStormLeavesTheSceneAnswering(name: String) throws {
        if let finding = Self.findings[name] {
            withKnownIssue(Comment(rawValue: finding)) { try Self.check(name) }
        } else {
            try Self.check(name)
        }
    }

    static func check(_ name: String) throws {
        let type = try #require(SceneRegistry.type(named: name))
        let started = now()

        // 1. Before any storm: does it take a click at all?
        var before: (name: String, frame: Int, index: Int)?
        for (i, c) in candidates.enumerated() {
            let r = trial(type, stormed: false, point: point(c))
            #expect(r.diverged == nil, "\(name): the twins differed at frame \(r.diverged ?? 0) of the warm-up with nothing to tell them apart (does it read a shared clock or a global?)")
            if let f = r.answeredAt { before = (c.name, f, i); break }
        }
        #expect((before == nil) == takesNoClick.contains(name),
                "\(name): \(before == nil ? "no point's click changed a frame before any storm" : "it answers a click but is listed as taking none")")
        guard let before else {
            print("click storm \(name): takes no click (no point's click changed a frame in \(answerSeconds) s); no storm; \(String(format: "%.2f", now() - started)) s")
            return
        }

        // 2. The storm, then one more click: the same points in the same order, beginning with the one
        // that answered before the storm (the scene's own target, so the replays are few).
        var after: (name: String, frame: Int)?
        var timed: Trial?
        var tried: [String] = []
        for c in candidates[before.index...] + candidates[..<before.index] {
            let r = trial(type, stormed: true, point: point(c))
            #expect(r.diverged == nil, "\(name): the twins differed at frame \(r.diverged ?? 0) of the storm or settle with nothing to tell them apart")
            if timed == nil { timed = r }
            tried.append(c.name)
            if let f = r.answeredAt { after = (c.name, f); break }
        }
        let t = try #require(timed)
        let ratio = t.storm / max(t.warmUp, 1e-9)
        print("click storm \(name): answers before the storm at \(before.name) (frame \(before.frame)), "
              + (after.map { "after it at \($0.name) (frame \($0.frame))" } ?? "NOT after it (tried \(tried.joined(separator: ", ")))")
              + "; step median \(ms(t.warmUp)) warm-up, \(ms(t.storm)) storm (\(String(format: "%.1f", ratio))x), \(ms(t.settle)) settle"
              + "; \(String(format: "%.2f", now() - started)) s")
        guard SoakLength.provesBars else { return }
        #expect(after != nil, "\(name): after \(stormClicks) clicks in \(stormSeconds) s and a settle, no point's click changed a frame within \(answerSeconds) s (tried \(tried.joined(separator: ", ")))")

        // 3. Neither a flood during the storm nor one left behind.
        let bound = slowdownBound * t.warmUp + slowdownFloor
        #expect(t.storm <= bound, "\(name): a stormed step took \(ms(t.storm)) against \(ms(t.warmUp)) warmed up")
        #expect(t.settle <= bound, "\(name): a settled step took \(ms(t.settle)) against \(ms(t.warmUp)) warmed up")
    }
}

// MARK: The method itself

/// A 1-bit scene whose clicks fill a list nothing empties: the first `cap` clicks each draw a spot for a
/// second, and every click after that is dropped — the shape of the valley's old ice (VX-1035 S1). In the
/// test target only, never in the registry.
final class CapFillsScene: AmbientScene {
    static let name = "test-cap-fills"
    static let summary = "Clicks stop answering once a list is full (tests only)"
    /// A quarter of the storm's clicks (100 of 400).
    static let cap = ClickStormRegistryTests.stormClicks / 4
    var spots: [(x: Int, y: Int, age: Double)] = []
    var taken = 0
    init(size: PixelSize, seed: UInt64) {}
    func update(dt: Double) {
        for i in spots.indices { spots[i].age += dt }
    }
    func draw(into canvas: Canvas) {
        for s in spots where s.age < 1 { canvas.fillDisc(center: Vec2(Double(s.x), Double(s.y)), radius: 3, 1) }
    }
    func pointerClicked(x: Double, y: Double) {
        guard taken < Self.cap else { return }
        taken += 1
        spots.append((Int(x), Int(y), 0))
    }
}

@Suite struct ClickStormMethodTests {
    /// The pin is not hollow: a scene whose clicks stop answering once a list fills answers before the
    /// storm and not after it, at every point; and the twins stay twins throughout.
    @Test func aSceneWhoseClicksStopAnsweringIsCaught() {
        let p = ClickStormRegistryTests.point(ClickStormRegistryTests.candidates[0])
        let before = ClickStormRegistryTests.trial(CapFillsScene.self, stormed: false, point: p)
        #expect(before.diverged == nil && before.answeredAt == 1)
        let after = ClickStormRegistryTests.trial(CapFillsScene.self, stormed: true, point: p)
        #expect(after.diverged == nil)
        #expect(after.answeredAt == nil, "a click after the cap filled still changed a frame")
    }
}
