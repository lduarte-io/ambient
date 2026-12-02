import Foundation

// SCENE — a firefly meadow at deep dusk, in colour pixel art (plan §6 row 11).
//
// A meadow running back to a treeline under an indigo sky, side-on: tall grass that bends as gusts cross
// it in visible waves, and fireflies in warm yellow-green whose blinking slowly falls into step across the
// field and then drifts apart again (MeadowSwarm.swift); each glow lights the grass tips near it. Slow
// cycles keep it alive for hours: the dusk deepens to full night and comes back (a change of palette —
// the stars come out, the afterglow goes), mist pools in the low ground and lifts, the moon crosses and
// changes phase, the wind has calm spells and breezy ones, some fireflies rest as the night deepens, a
// deer or a fox crosses at the treeline, a shooting star.
//
// The hand: the pointer is a small warm wisp of light. Left still, the fireflies gather to it, curious,
// circling and flashing in step around it; moved fast, it scatters the ones it passes, dark. A click is a
// clap: every firefly goes dark for a beat, then they flash together, from the clap outward — and the
// grass ripples out from it, a ring of bent blades spreading over the ground (MeadowGrass.swift).
//
// Painting is indexed (MeadowInk.swift): the sky (MeadowBackdrop.swift), the carpet and blades
// (MeadowGrass.swift), the visitors (MeadowVisitors.swift), the mist (MeadowMist.swift) and the light
// all paint inks and depth bytes into one frame, turned into colours by the hour's palette at the end.

public final class FireflyMeadow: AmbientScene {
    public static let name = "fireflies"
    public static let summary = "A meadow at dusk: grass in gusts, fireflies falling into step; rest the pointer, clap"
    public static let isColor = true

    let size: PixelSize
    let geo: MeadowGeometry
    var rng: SplitMix64
    var time = 0.0
    let sky: MeadowSky
    let wind: MeadowWind
    let grass: MeadowGrass
    let mist: MeadowMist
    let swarm: MeadowSwarm
    let visitors: MeadowVisitors
    let frame: MeadowFrame
    let cycleSeed: UInt64

    /// A test may hold the mist at one level.
    var forcedMist: Double?
    /// How far round the dusk-to-night-and-back cycle, in cycles.
    var nightPhase: Double

    // The hand.
    var hand: Vec2?
    var handSpeed = 0.0
    var movedSinceStep = 0.0
    var sinceMove = 1e6
    /// Seconds the gathering lasts after the pointer has gone still for good (or left).
    var linger = 0.0
    var handLeft = true
    var trail: [Vec2] = []
    var trailClock = 0.0
    var wispFade = 0.0

    // The palette as it stands.
    let lut: UnsafeMutablePointer<UInt32>
    var lutKey = -1
    private(set) var palette: [RGB] = []

    static let nightCycle = 21.0 * 60

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        geo = MeadowGeometry(size: size)
        rng = SplitMix64(seed: seed)
        sky = MeadowSky(geo: geo, seed: rng.next())
        wind = MeadowWind(geo: geo, seed: rng.next())
        grass = MeadowGrass(geo: geo, seed: rng.next())
        mist = MeadowMist(geo: geo, seed: rng.next())
        swarm = MeadowSwarm(geo: geo, seed: rng.next())
        visitors = MeadowVisitors(geo: geo, seed: rng.next())
        cycleSeed = rng.next()
        frame = MeadowFrame(width: geo.width, height: geo.height)
        // It opens at deep dusk, the afterglow still in the west.
        nightPhase = rng.range(0.02, 0.12)
        lut = .allocate(capacity: 256)
        lut.initialize(repeating: 0xFF00_0000, count: 256)
        trail.reserveCapacity(5)
    }

    deinit { lut.deallocate() }

    // MARK: Cycles

    /// 0 deep dusk … 1 full night; it lingers at both ends.
    var night: Double { smoothstep(0.08, 0.92, 0.5 - 0.5 * cos(2 * .pi * nightPhase)) }

    /// How much mist lies in the low ground, 0…1: it comes and goes, thicker deep in the night.
    var mistLevel: Double {
        if let forcedMist { return forcedMist }
        let n = Noise.smooth(time / 230 + 5, seed: cycleSeed) * 0.75 + Noise.smooth(time / 61, seed: cycleSeed &+ 1) * 0.25
        return clamp(smoothstep(0.32, 0.72, n) * (0.5 + 0.6 * night), 0, 1)
    }

    /// The share of fireflies out flying (the rest rest in the grass as the night deepens).
    var awakeFraction: Double { 0.62 + 0.38 * (1 - night) }

    var flutter: Double { 0.035 + 0.07 * wind.windiness(time) }

    // MARK: The hand

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        if let h = hand, !handLeft { movedSinceStep += h.distance(to: p) }
        if hand == nil || handLeft { trail.removeAll(keepingCapacity: true) }
        hand = p
        handLeft = false
        sinceMove = 0
        linger = 0
    }

    public func pointerLeft() {
        guard hand != nil, !handLeft else { return }
        handLeft = true
        // A light left still: they stay round it a while yet, then lose interest.
        linger = 28
    }

    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(clamp(x, 0, Double(size.width - 1)), clamp(y, 0, Double(size.height - 1)))
        swarm.clap(at: p)
        visitors.startle()
        wind.startRipple(atX: p.x, depth: depth(under: p), time: time)
    }

    /// The depth of meadow a point on screen reads as: over the grass, the ground below it; up in the
    /// sky, the middle distance.
    func depth(under p: Vec2) -> Double {
        let mid = 0.5
        if p.y < geo.groundY(mid) - 10 * geo.unit { return mid }
        return clamp(geo.depth(atY: p.y + 10 * geo.unit), 0.06, 0.94)
    }

    var handState: MeadowHand? {
        guard let p = hand else { return nil }
        let still = !handLeft ? (sinceMove > 0.6 || handSpeed < 18 * geo.unit) : true
        let pull = handLeft ? min(1, linger / 8) : (still ? 1 : 0)
        guard !handLeft || linger > 0 else { return nil }
        return MeadowHand(position: p, depth: depth(under: p), speed: handLeft ? 0 : handSpeed, still: still, pull: pull)
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        nightPhase += dt / Self.nightCycle * (0.8 + 0.4 * Noise.smooth(time / 300, seed: cycleSeed &+ 2))
        let n = night
        wind.update(t: time, dt: dt)
        sky.update(dt: dt, night: n)

        if dt > 0 {
            let inst = movedSinceStep / dt
            handSpeed += (inst - handSpeed) * approach(dt, 0.12)
        }
        movedSinceStep = 0
        sinceMove += dt
        if handLeft {
            linger = max(0, linger - dt)
            wispFade = max(0, wispFade - dt / 1.5)
        } else if hand != nil {
            wispFade = min(1, wispFade + dt / 0.25)
        }
        if let p = hand, !handLeft {
            trailClock += dt
            if trailClock >= 0.05 {
                trailClock = 0
                if trail.count >= 4 { trail.removeFirst() }
                trail.append(p)
            }
        }
        swarm.update(dt: dt, time: time, grass: grass, wind: wind, flutter: flutter, hand: handState,
                     awake: awakeFraction)
        visitors.update(dt: dt, night: n)
    }

    // MARK: Draw

    public func draw(into canvas: ColorCanvas) {
        let n = night
        sky.draw(into: frame, time: time, night: n)
        grass.sampleWind(wind, time: time)
        grass.drawCarpet(into: frame)
        grass.drawBlades(into: frame, time: time, flutter: Float(flutter))
        visitors.draw(into: frame, time: time, night: n)
        mist.draw(into: frame, level: mistLevel, time: time)
        swarm.drawLight(into: frame)
        swarm.drawFlies(into: frame)
        drawWisp()

        refreshPalette(night: n, moon: sky.moonLight)
        let src = frame.ink, dst = canvas.pixels
        for i in 0..<min(frame.count, size.count) { dst[i] = lut[Int(src[i])] }
    }

    func drawWisp() {
        guard let p = hand, wispFade > 0 else { return }
        // Always in front: it is the hand's light, nearer than anything in the meadow.
        let z: UInt8 = 255
        let moving = !handLeft && sinceMove < 0.6
        let flicker = Noise.smooth(time * 7, seed: cycleSeed &+ 3)
        let bob = moving ? 0 : Int((sin(time * 1.9) * 1.2).rounded())
        let x = Int(p.x.rounded(.down)), y = Int(p.y.rounded(.down)) + bob
        if moving {
            // A warm spark with a soft halo and a short tail.
            for (k, q) in trail.dropLast().reversed().enumerated() where k < 2 {
                frame.plot(Int(q.x), Int(q.y), MeadowInk.wisp, z: z)
            }
            for (dx, dy) in [(-1, -1), (1, -1), (-1, 1), (1, 1), (-2, 0), (2, 0), (0, -2), (0, 2)]
            where ((x + dx + y + dy + Int(time * 12)) & 1) == 0 {
                frame.plot(x + dx, y + dy, MeadowInk.lit, z: z)
            }
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] { frame.plot(x + dx, y + dy, MeadowInk.wisp, z: z) }
            frame.plot(x, y, flicker > 0.25 ? MeadowInk.wispCore : MeadowInk.wisp, z: z)
        } else if wispFade > 0.5 || (wispFade > 0 && (Int(time * 12) & 1) == 0) {
            // At rest it settles to a low glow, bobbing, and fades once the pointer has gone.
            frame.plot(x, y, MeadowInk.wisp, z: z)
            if wispFade > 0.7 {
                frame.plot(x, y - 1, flicker > 0.55 ? MeadowInk.wisp : MeadowInk.lit, z: z)
                frame.plot(x - 1, y, MeadowInk.lit, z: z)
                frame.plot(x + 1, y, MeadowInk.lit, z: z)
            }
        }
    }

    func refreshPalette(night: Double, moon: Double) {
        let key = Int(night * 48) * 32 + Int(moon * 24)
        guard key != lutKey else { return }
        lutKey = key
        palette = MeadowPalette.colors(night: Float(Int(night * 48)) / 48, moon: Float(Int(moon * 24)) / 24)
        for i in 0..<MeadowInk.count { lut[i] = palette[i].packed }
    }
}
