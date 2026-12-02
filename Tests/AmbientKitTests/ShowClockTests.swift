import Foundation
import Testing
@testable import AmbientKit

// VX-1035 (notes/vx-1035-plan.md §3, "The scenes' clock"): the scenes' wall clock at the show's speed,
// and the one place a thumbnail is made.

@Suite struct ShowClockTests {
    static let frame = 1.0 / 12
    static let real = Date(timeIntervalSince1970: 1_781_546_400) // 2026-06-15, noon in Denver

    /// Runs the clock `seconds` of real time at `speed`, a frame at a time.
    static func run(_ clock: inout ShowClock, seconds: Double, speed: Double) {
        for _ in 0..<Int((seconds / frame).rounded()) { clock.advance(realSeconds: frame, speed: speed, fps: 1 / frame) }
    }

    @Test func atOneTheScenesSeeTheTrueTime() {
        var c = ShowClock()
        Self.run(&c, seconds: 600, speed: 1)
        #expect(c.offset == 0 && c.ease == nil)
        #expect(c.now(real: Self.real) == Self.real)
    }

    @Test func atEightTheScenesClockRunsEightTimesAsFast() {
        var c = ShowClock()
        Self.run(&c, seconds: 10, speed: 8)
        #expect(abs(c.offset - 70) < 1e-9) // (8 − 1) × 10 s
        #expect(abs(c.now(real: Self.real).timeIntervalSince(Self.real) - 70) < 1e-9)
        // Over the next real minute the scenes' clock moves eight minutes.
        let before = c.now(real: Self.real)
        Self.run(&c, seconds: 60, speed: 8)
        #expect(abs(c.now(real: Self.real + 60).timeIntervalSince(before) - 480) < 1e-6)
        // Slower than real time too.
        var slow = ShowClock()
        Self.run(&slow, seconds: 10, speed: 0.5)
        #expect(abs(slow.offset + 5) < 1e-9)
    }

    /// Back at 1× the offset eases to zero over ten seconds: a smoothstep, half way at five, exactly zero
    /// at ten and after.
    @Test func backAtOneItEasesToTheTrueTimeOverTenSeconds() throws {
        var c = ShowClock()
        Self.run(&c, seconds: 10, speed: 8)
        Self.run(&c, seconds: 5, speed: 1)
        let ease = try #require(c.ease)
        #expect(abs(ease.from - 70) < 1e-9 && abs(ease.elapsed - 5) < 1e-9)
        #expect(abs(c.offset - 35) < 1e-6)
        var last = c.offset
        for _ in 0..<12 * 4 {
            c.advance(realSeconds: Self.frame, speed: 1, fps: 12)
            #expect(c.offset <= last) // only ever towards the true time
            last = c.offset
        }
        Self.run(&c, seconds: 1.1, speed: 1)
        #expect(c.offset == 0 && c.ease == nil)
        #expect(c.now(real: Self.real) == Self.real)
        // The ease's first frame barely moves the clock (no jolt as it starts): a smoothstep a twelfth of
        // a second in has gone about 0.02% of the way.
        var d = ShowClock()
        Self.run(&d, seconds: 10, speed: 8)
        let before = d.offset
        d.advance(realSeconds: Self.frame, speed: 1, fps: 12)
        #expect(abs(d.offset - before) < abs(before) * 0.001)
    }

    /// The short way round the day: whole days are dropped first, so the ease never winds back more
    /// than twelve hours, and the time of day does not jump as it begins.
    @Test func theEaseTakesTheShortWayRoundTheDay() throws {
        #expect(ShowClock.shortWay(20 * 3600) == -4 * 3600)
        #expect(ShowClock.shortWay(30 * 3600) == 6 * 3600)
        #expect(ShowClock.shortWay(-30 * 3600) == -6 * 3600)
        #expect(ShowClock.shortWay(3 * 86_400) == 0)
        var c = ShowClock()
        Self.run(&c, seconds: 20 * 3600 / 31, speed: 32) // twenty hours ahead at 32×
        #expect(abs(c.offset - 20 * 3600) < 1)
        let timeOfDay = { (o: Double) in (o.truncatingRemainder(dividingBy: 86_400) + 86_400).truncatingRemainder(dividingBy: 86_400) }
        let before = timeOfDay(c.offset)
        c.advance(realSeconds: Self.frame, speed: 1, fps: 12)
        let ease = try #require(c.ease)
        #expect(abs(ease.from + 4 * 3600) < 1, "eases from four hours behind, not twenty ahead")
        #expect(abs(timeOfDay(c.offset) - before) < 4 * 3600 * 0.001, "the time of day did not jump")
        Self.run(&c, seconds: 10, speed: 1)
        #expect(c.offset == 0)
    }

    @Test func aNewSpeedMidEaseGrowsFromWhereItIs() {
        var c = ShowClock()
        Self.run(&c, seconds: 10, speed: 8)
        Self.run(&c, seconds: 5, speed: 1)
        let mid = c.offset
        Self.run(&c, seconds: 2, speed: 4)
        #expect(c.ease == nil && abs(c.offset - (mid + 6)) < 1e-6)
    }

    @Test func nonsenseIsNothing() {
        var c = ShowClock()
        for dt in [Double.nan, -5, .infinity, -.infinity] { c.advance(realSeconds: dt, speed: 8, fps: 12) }
        #expect(c.offset == 0)
        c.advance(realSeconds: 1, speed: .nan, fps: 12) // a speed that is no number is 1
        #expect(c.offset == 0)
        c.advance(realSeconds: 1 / 12, speed: 500, fps: 12) // clamped to 32
        #expect(abs(c.offset - 31.0 / 12) < 1e-12)
        // A frame rate that is no number counts as 12, as the Director's does.
        var d = ShowClock()
        d.advance(realSeconds: 1 / 12, speed: 8, fps: .nan)
        #expect(abs(d.offset - 7.0 / 12) < 1e-12)
        // A frame that took longer than anything (at most a day counts): the true time moves on by it,
        // the scenes' clock only as far as the scenes do (the slow frame's cap, 2 × 2 / 12 s at 2×).
        var e = ShowClock()
        e.advance(realSeconds: 1e300, speed: 2, fps: 12)
        #expect(abs(e.offset - (4.0 / 12 - 86_400)) < 1e-6)
    }

    /// On a slow frame the scenes' clock moves on exactly as far as the scenes do (ladder round 1, n1):
    /// the Director caps a frame's simulated advance at speed × 2 / fps, and the clock follows the same
    /// rule (`Director.simulatedSeconds`). It used to run on by the whole `speed × dt` while the
    /// simulation stopped at the cap, so the time of day and the scene's own life drifted apart. At 1× the
    /// scenes' clock is the true time, whatever a frame took.
    @Test func onASlowFrameTheScenesClockMovesAsFarAsTheScenes() throws {
        for (speed, fps) in [(8.0, 12.0), (32, 30), (0.5, 12), (2, 8), (16, 12)] {
            var cfg = AmbientConfig()
            cfg.speed = speed
            cfg.fps = fps
            let d = Director(size: small, config: cfg, seed: 1, start: "rec", stay: true,
                             catalog: SceneCatalog(types: [RecordingScene.self]))
            let scene = try #require(d.currentScene as? RecordingScene)
            var clock = ShowClock()
            var real = 0.0
            for dt in [1 / fps, 0.4, 1 / fps, 0.25, 2.0, 1 / fps, 0.13] {
                let before = real + clock.offset
                clock.advance(realSeconds: dt, speed: d.speed, fps: d.config.fps)
                scene.updates.removeAll()
                d.step(dt: dt)
                real += dt
                let moved = real + clock.offset - before
                #expect(abs(moved - scene.updates.reduce(0, +)) < 1e-9,
                        "\(speed)x at \(fps) fps, a \(dt) s frame: the clock moved \(moved) s, the scenes \(scene.updates.reduce(0, +)) s")
            }
        }
        var one = ShowClock()
        one.advance(realSeconds: 0.4, speed: 1, fps: 12)
        #expect(one.offset == 0 && one.now(real: Self.real) == Self.real)
    }

    /// The environment: `now` is the true time plus the offset the host feeds; `realNow` is always the
    /// true time; pinning `now` alone pins both.
    @Test func theEnvironmentsTwoClocks() {
        let env = AmbientEnvironment()
        #expect(abs(env.now.timeIntervalSince(env.realNow)) < 1)
        env.realNow = Self.real
        #expect(env.now == Self.real && env.realNow == Self.real)
        for _ in 0..<120 { env.advanceShowClock(realSeconds: Self.frame, speed: 8, fps: 12) } // ten real seconds
        #expect(abs(env.now.timeIntervalSince(Self.real) - 70) < 1e-6)
        #expect(env.realNow == Self.real)
        #expect(abs(env.showClock.offset - 70) < 1e-9)
        for _ in 0..<(12 * 11) { env.advanceShowClock(realSeconds: Self.frame, speed: 1, fps: 12) }
        #expect(env.now == Self.real)
        // Pinning `now` alone (a test or render saying what time it is) pins both.
        let other = AmbientEnvironment()
        other.now = Self.real
        #expect(other.realNow == Self.real)
        other.followWallClock()
        #expect(abs(other.realNow.timeIntervalSinceNow) < 5 && abs(other.now.timeIntervalSinceNow) < 5)
    }
}

@Suite struct ThumbnailTests {
    let size = PixelSize(width: 96, height: 62)

    @Test func aThumbnailIsTheSameForTheSameSeed() {
        let a = Thumbnail.render(type: KoiPond.self, size: size, seed: 5, seconds: 12)
        let b = Thumbnail.render(type: KoiPond.self, size: size, seed: 5, seconds: 12)
        let c = Thumbnail.render(type: KoiPond.self, size: size, seed: 6, seconds: 12)
        #expect(a.count == size.count)
        #expect(a == b)
        #expect(a != c)
    }

    /// A 1-bit scene comes out as the Director shows it: the scene stepped by the Director's rule and
    /// dithered, bit for bit.
    @Test func aOneBitThumbnailIsTheScenesDitheredFrame() {
        let t = Thumbnail.render(type: KoiPond.self, size: size, seed: 9, seconds: 7.3)
        let pond = KoiPond(size: size, seed: 9)
        Director.advance(pond, 7.3)
        let canvas = Canvas(size: size)
        pond.draw(into: canvas)
        var want = [UInt32](repeating: 0, count: size.count)
        want.withUnsafeMutableBufferPointer { canvas.dither(into32: $0) }
        #expect(t == want)
        #expect(t.allSatisfy { $0 == 0xFF00_0000 || $0 == 0xFFFF_FFFF } && t.contains(0xFFFF_FFFF))
    }

    @Test func aColourThumbnailIsAsPainted() {
        let t = Thumbnail.render(type: TestColorScene.self, size: size, seed: 1, seconds: 3)
        for x in 0..<size.width {
            #expect(t[x] == TestColorScene.band(x: x, time: 3, width: size.width).packed)
        }
        #expect(Thumbnail.render(type: TestColorScene.self, size: size, seed: 1, seconds: .nan)
            == Thumbnail.render(type: TestColorScene.self, size: size, seed: 1, seconds: -4))
    }
}
