import Foundation

// STATUS (VX-1035 S3, branch vx-1035/rain — the refine of the rain scene; a fresh agent adopting this
// branch reads this first):
//   DONE  1. The mist calmer: the night's share of the fog cut (0.55 → 0.24 of the blurred night), the
//            lamp's wide halo narrower, the crowns blurred less; a glass-space `frost` field makes the mist
//            thicker toward the frame and along the bottom (RainWindow.init) and the thin patches stay
//            in the middle only.
//   DONE  2. The beads as water (RainDraw.paintLens): crisp rim, dark belly, a bright crescent below, a
//            highlight toward the lamp a pixel in from the rim, a tiny upside-down glint of the lamp on
//            the far side of each large bead (pinned: aLargeBeadReadsAsWater); a 3-wide bead is a glint
//            cupped below, closed over only in light (less grain); the strike sizes lean larger.
//   DONE  3. Weather (updateWeather): a burst comes in on a gust (gustKick, fading) fast and eases off
//            slowly; long quiet spells (quietLeft) when the beads slowly swell (`beading`); a rare lone
//            far flash besides the heavy bursts' lightning. Two runs that meet surge on (RainRunner.surge).
//         4. The tap (pointerClicked): the NEAREST beads (up to tapLoosens) shaken loose in order, the
//            rest close by shiver; a loose bead never waits for a runner's room (settleSmallestRunner);
//            the oldest tap ring makes way for a new one.
//   DONE  5. The click-storm pin (aClickStormLeavesTheGlassAnswering); RainTests green; bench 0.87 ms a
//            frame with the pointer (the old 1.5 on the same loaded machine); burn-in worst pixel 40%.
//   DONE  6. `swift build -c release` without a warning; `swift test -c release` green (387 tests); burn-in
//            41% in the full run. Open doubt: the treeline reads well in some frames, faintly in others
//            (it rides the sky's cloud noise). The storm pin is red on the old code by reading only (the
//            old tap loosened only beads of r ≥ 2.2 and a loose bead waited for ever on full runners).

// SCENE — rain on a window at night. The pane is misted over: dark glass, a sparse grain, and behind it a
// streetlamp's glow and the town's light lying low over a blurred treeline. Rain beads on the glass,
// the beads swell and merge, and the heavy ones let go and run, in fits and starts, eating the beads in
// their way; each leaves a clear trail with a bright wet line down it that breaks into beads as it
// dries, and the trail mists over again. Showers build and pass: in a downpour the lamp's glow swells
// and the rain shows falling through it, and in the heaviest, far-off sheet lightning lights the sky.
// A car goes by now and then and the drops catch its lights; a gust shakes a heavy drop loose. The
// pointer is a fingertip: it wipes a clear trail through the mist (the night sharp through it, fine
// droplets along its edges, the water it gathers dripping from its lower edge) that slowly mists over
// again, and a click is a tap on the glass that shakes the beads around it loose. Nothing loops: weather
// is noise, drops are a small simulation.

/// A drop sitting still on the glass.
struct RainBead {
    var x: Float, y: Float
    var r: Float
    /// The radius at which it lets go and runs.
    var crit: Float
    /// Seconds since rain last struck it (a fresh strike shows as a tiny splash).
    var age: Float
    /// Seconds until it starts to run; infinite while it rests.
    var wake: Float
    /// 0…1, fixed at birth: how readily it catches the light.
    var shine: Float
    /// Shaken loose by a tap: it runs further than its size would carry it.
    var loose: Bool
}

/// A drop on the move.
struct RainRunner {
    var x: Double, y: Double
    var r: Double
    var vx = 0.0, vy = 0.0
    var seed: UInt64
    var noiseT: Double
    /// Below this radius it has spent itself, and stops as a bead.
    var stopR: Double
    /// Pixels to go before it leaves the next small bead behind.
    var nextBead: Double
    /// The drawn tail's length, eased.
    var tail = 0.0
    var loose: Bool
    /// Seconds left of a surge (two runs just met): it runs without stopping.
    var surge = 0.0
}

struct RainCar {
    /// 0…1 across its pass.
    var progress: Double
    var duration: Double
    var direction: Double
}

struct RainTap {
    var center: Vec2
    var age: Double
}

public final class RainWindow: AmbientScene {
    public static let name = "rain"
    public static let summary = "Rain on a misted window at night: beads, running drops, a streetlamp; a fingertip wipes the glass"

    static let beadCap = 1500
    static let runnerCap = 120
    static let tapCap = 8
    /// How many of the nearest beads a tap on the glass shakes loose, at most.
    static let tapLoosens = 7
    /// Seconds for a clear patch to mist over completely.
    static let refogSeconds = 38.0
    /// Seconds for the mist's grain to turn over once (every lit grain moves on; nothing burns in).
    static let grainSeconds = 73.0
    /// Seconds for a running drop's wet line to break into beads and dry away.
    static let filmSeconds = 13.0

    let size: PixelSize
    let W: Int, H: Int
    /// Scene pixels per design pixel (designed at 373 rows).
    let unit: Double
    /// This canvas's area over the design's, so rain falls as thickly at any size.
    let areaScale: Double
    var rng: SplitMix64
    let weatherSeed: UInt64
    var time = 0.0

    let outside: RainOutside
    /// How clear the glass is at each pixel: 0 misted, 1 clear, above 1 = clear for a while yet.
    let clarity: UnsafeMutableBufferPointer<Float>
    /// The mist's resting state: mostly 0, thin in patches.
    let rest: UnsafeMutableBufferPointer<Float>
    /// The mist's own faint light, on the glass (it does not drift with the night): next to nothing in the
    /// middle of the pane, thicker toward the frame and thickest along the bottom, where condensation
    /// gathers.
    let frost: UnsafeMutableBufferPointer<Float>
    let thresholds: UnsafeMutableBufferPointer<Float>
    let glareX: UnsafeMutableBufferPointer<Float>
    let glareY: UnsafeMutableBufferPointer<Float>
    /// The wet line a running drop leaves down the middle of its trail: 1 fresh, falling to 0 as it dries.
    let film: UnsafeMutableBufferPointer<Float>

    var beads: [RainBead] = []
    var runners: [RainRunner] = []

    // Weather
    var intensity = 0.3
    var gust = 0.0
    var burstLeft = 0.0, burstTotal = 1.0, burstLevel = 0.0
    var nextBurst: Double
    var impactDebt = 0.0
    /// A burst arrives on a gust: its push (fading), and which way it blows.
    var gustKick = 0.0, gustSide = 1.0
    /// A long quiet spell: hardly any rain, the beads on the glass slowly swelling.
    var quietLeft = 0.0, quietTotal = 1.0
    var nextQuiet: Double
    /// 0…1: how deep in a quiet spell the glass is this instant.
    var beading = 0.0
    /// Now and then, far off, a lone flash with no downpour under it.
    var nextLoneFlash: Double

    // The view's slow drift behind the glass, in painted-night pixels.
    var panIX = 0, panIY = 0
    let panPhase: Double

    // Passing things
    var car: RainCar?
    var nextCar: Double
    var flickerLeft = 0.0
    var nextFlicker: Double
    /// Sheet lightning, far off, in the heaviest showers: seconds until the next flash, how many more this
    /// shower, and the time since the last one began.
    var nextFlash = Double.infinity
    var flashesLeft = 0
    var sinceFlash = 99.0
    /// The lamp's brightness this instant (1 but for a flicker).
    var gain = 1.0

    // The fingertip
    var finger: Vec2?
    var sinceMove = 99.0
    var strokeToDrip: Double
    var taps: [RainTap] = []
    /// The tap's working list (the nearest beads to it), kept so a tap allocates nothing.
    var nearest: [(index: Int, d: Double)] = []

    var mistBand = 0
    var mistDebt = [0.0, 0.0, 0.0, 0.0]

    public init(size: PixelSize, seed: UInt64) {
        self.size = size
        W = size.width
        H = size.height
        unit = Double(size.height) / 373
        areaScale = Double(size.count) / (576 * 373)
        rng = SplitMix64(seed: seed)
        weatherSeed = rng.next()
        outside = RainOutside(size: size, unit: unit, seed: rng.next())
        clarity = .allocate(capacity: size.count)
        clarity.initialize(repeating: 0)
        rest = .allocate(capacity: size.count)
        rest.initialize(repeating: 0)
        frost = .allocate(capacity: size.count)
        frost.initialize(repeating: 0)
        thresholds = .allocate(capacity: RainGrain.side * RainGrain.side)
        thresholds.initialize(repeating: 0.5)
        glareX = .allocate(capacity: size.width)
        glareX.initialize(repeating: 0)
        glareY = .allocate(capacity: size.height)
        glareY.initialize(repeating: 0)
        film = .allocate(capacity: size.count)
        film.initialize(repeating: 0)
        nextBurst = rng.range(25, 80)
        nextQuiet = rng.range(260, 560)
        nextLoneFlash = rng.range(500, 1400)
        nextCar = rng.range(40, 120)
        nextFlicker = rng.range(150, 420)
        panPhase = rng.range(0, 2 * .pi)
        strokeToDrip = rng.range(14, 30)
        beads.reserveCapacity(RainWindow.beadCap)
        runners.reserveCapacity(RainWindow.runnerCap)
        taps.reserveCapacity(RainWindow.tapCap)
        nearest.reserveCapacity(RainWindow.tapLoosens + 1)

        // The mist lies unevenly: thin in a few broad patches, thick toward the frame and along the bottom.
        let patch = TileNoise(size: 64, period: 4, seed: rng.next())
        let curl = TileNoise(size: 64, period: 8, seed: rng.next())
        let s = 16 / (120 * unit)
        for y in 0..<H {
            let fy = (Double(y) + 0.5) / Double(H)
            for x in 0..<W {
                let fx = (Double(x) + 0.5) / Double(W)
                let n = Double(patch.sample(Double(x) * s, Double(y) * s))
                let c = Double(curl.sample(Double(x) * s * 2.5, Double(y) * s * 2.5))
                // How near the frame: the bottom most of all, the sides next, the top least; the edge of
                // the thick mist is ragged, as condensation is.
                let bottom = smoothstep(0.58, 1.02, fy + 0.07 * (c - 0.5))
                let sides = smoothstep(0.80, 1.0, abs(2 * fx - 1) + 0.06 * (c - 0.5))
                let top = smoothstep(0.88, 1.0, 1 - fy)
                let edge = max(bottom * bottom, 0.75 * sides * sides, 0.3 * top)
                let i = y * W + x
                frost[i] = Float(0.002 + edge * (0.08 + 0.10 * c))
                rest[i] = Float(clamp((n - 0.60) * 1.5, 0, 0.28) * (1 - edge))
                clarity[i] = rest[i]
            }
        }

        // It has been raining a while: open on a wet pane, not a dry one.
        for _ in 0..<(45 * 8) { update(dt: 1.0 / 8) }
    }

    deinit {
        clarity.deallocate()
        rest.deallocate()
        frost.deallocate()
        thresholds.deallocate()
        glareX.deallocate()
        glareY.deallocate()
        film.deallocate()
    }

    // MARK: Update

    public func update(dt: Double) {
        time += dt
        updateWeather(dt)
        updatePan()
        rainFalls(dt)
        updateBeads(dt)
        updateRunners(dt)
        mistOver(dt)
        updatePassing(dt)
        sinceMove += dt
        for i in taps.indices { taps[i].age += dt }
        taps.removeAll { $0.age > 0.45 }
    }

    func updateWeather(_ dt: Double) {
        let slow = Noise.smooth(time / 47, seed: weatherSeed)
        let lull = Noise.smooth(time / 173 + 9, seed: weatherSeed &+ 3)
        var level = 0.12 + 0.36 * slow * (0.3 + 0.7 * lull)

        // A long quiet spell now and then: the rain all but stops for minutes and the glass slowly beads.
        nextQuiet -= dt
        if nextQuiet <= 0, burstLeft <= 0, quietLeft <= 0 {
            quietTotal = rng.range(110, 300)
            quietLeft = quietTotal
            nextQuiet = quietTotal + rng.range(320, 760)
        }
        var q = 0.0
        if quietLeft > 0 {
            quietLeft -= dt
            q = smoothstep(0, 20, quietTotal - quietLeft) * smoothstep(0, 25, quietLeft)
            level = level * (1 - q) + 0.03 * q
            // No downpour breaks into a quiet spell.
            nextBurst = max(nextBurst, quietLeft + 15)
        }
        beading = q

        // A burst: it comes in on a gust, fast, and eases off slowly.
        nextBurst -= dt
        if nextBurst <= 0, burstLeft <= 0 {
            burstTotal = rng.range(16, 42)
            burstLeft = burstTotal
            burstLevel = rng.range(0.65, 1.0)
            nextBurst = burstTotal + rng.range(50, 190)
            gustKick = rng.range(0.7, 1.15) * (0.6 + 0.4 * burstLevel)
            gustSide = rng.chance(0.5) ? 1 : -1
            if burstLevel > 0.8, rng.chance(0.5) {
                flashesLeft = rng.int(1, 3)
                nextFlash = rng.range(4, 0.7 * burstTotal)
            }
        }
        if burstLeft > 0 {
            burstLeft -= dt
            let env = smoothstep(0, 2.5, burstTotal - burstLeft) * smoothstep(0, 0.45 * burstTotal, burstLeft)
            level = max(level, burstLevel * env)
        }
        intensity = level
        gustKick *= 1 - approach(dt, 6)
        gust = clamp(Noise.wander(time / 13, seed: weatherSeed &+ 5) * (0.75 - 0.5 * q) + gustSide * gustKick, -1.4, 1.4)

        // Lightning: a few flashes in the heaviest bursts, and very rarely one alone, far off.
        nextLoneFlash -= dt
        if nextLoneFlash <= 0 {
            nextLoneFlash = rng.range(700, 1800)
            if q < 0.2, flashesLeft == 0 {
                flashesLeft = 1
                nextFlash = 0
            }
        }
        sinceFlash += dt
        nextFlash -= dt
        if nextFlash <= 0, flashesLeft > 0 {
            flashesLeft -= 1
            sinceFlash = 0
            nextFlash = flashesLeft > 0 ? rng.range(2.5, 9) : .infinity
        }
    }

    func updatePan() {
        let px = Double(outside.panX), py = Double(outside.panY)
        // A slow sweep to and fro across the whole margin, at an even pace (a swing would linger at its
        // ends), so the lamp's bright core never rests on one spot for long; noise roughens it so it
        // never retraces itself exactly.
        func sweep(_ t: Double) -> Double {
            let f = t - t.rounded(.down)
            return 2 * abs(2 * f - 1) - 1
        }
        let fx = 0.8 * sweep(time / 300 + panPhase) + 0.2 * Noise.wander(time * 0.006, seed: weatherSeed &+ 11)
        let fy = 0.8 * sweep(time / 170 + 0.37 * panPhase) + 0.2 * Noise.wander(time * 0.008 + 40, seed: weatherSeed &+ 12)
        panIX = clamp(Int((px * (1 + fx)).rounded()), 0, 2 * outside.panX)
        panIY = clamp(Int((py * (1 + fy)).rounded()), 0, 2 * outside.panY)
    }

    /// How far the lamp's glow spreads in the mist this instant: wide and bright in a downpour, small in
    /// a lull.
    var swell: Double { 0.35 + 0.9 * intensity }

    /// How bright the sheet lightning is this instant: a flash, a falter, a second flash, a fade.
    var flash: Double {
        let t = sinceFlash
        if t < 0.09 { return 1 }
        if t < 0.17 { return 0.25 }
        if t < 0.3 { return 0.8 }
        return t < 1.5 ? 0.8 * exp(-(t - 0.3) / 0.22) : 0
    }

    /// The lamp's bulb in scene pixels, wherever the view has drifted to.
    var lampInScene: Vec2 { Vec2(outside.lamp.x - Double(panIX), outside.lamp.y - Double(panIY)) }

    func rainFalls(_ dt: Double) {
        impactDebt += (2.5 + 110 * intensity * intensity) * areaScale * dt
        while impactDebt >= 1 {
            impactDebt -= 1
            strike()
        }
    }

    /// One raindrop hits the glass: it joins the drop it lands on, or beads where it fell.
    func strike() {
        let x = rng.range(0, Double(W)), y = rng.range(-2, Double(H))
        let big = rng.chance(0.03)
        let u = rng.unit()
        let r = big ? rng.range(3.0, 4.6) : 0.9 + (2.0 + 0.4 * intensity) * pow(u, 2.0)
        for i in runners.indices {
            let dx = runners[i].x - x, dy = runners[i].y - y
            let reach = runners[i].r + r
            if dx * dx + dy * dy < reach * reach {
                runners[i].r = RainWindow.joined(runners[i].r, r)
                return
            }
        }
        let fx = Float(x), fy = Float(y), fr = Float(r)
        for i in beads.indices {
            let dx = beads[i].x - fx
            let reach = beads[i].r + fr
            if abs(dx) < reach {
                let dy = beads[i].y - fy
                if dx * dx + dy * dy < reach * reach {
                    let grown = Float(RainWindow.joined(Double(beads[i].r), r))
                    let w = fr * fr / (fr * fr + beads[i].r * beads[i].r)
                    beads[i].x += (fx - beads[i].x) * w
                    beads[i].y += (fy - beads[i].y) * w
                    beads[i].r = grown
                    beads[i].age = 0
                    gatherNeighbours(of: i)
                    return
                }
            }
        }
        guard beads.count < RainWindow.beadCap else { return }
        beads.append(RainBead(x: fx, y: fy, r: fr, crit: Float(rng.range(3.2, 4.4)), age: 0, wake: .infinity,
                              shine: Float(rng.unit()), loose: false))
    }

    /// Two drops' water in one drop.
    static func joined(_ a: Double, _ b: Double) -> Double { pow(pow(a, 2.6) + pow(b, 2.6), 1 / 2.6) }

    /// A bead that has grown takes in any neighbour it now touches.
    func gatherNeighbours(of index: Int) {
        var i = index
        var j = beads.count - 1
        while j >= 0 {
            if j != i {
                let dx = beads[j].x - beads[i].x
                let reach = (beads[j].r + beads[i].r) * 0.85
                if abs(dx) < reach {
                    let dy = beads[j].y - beads[i].y
                    if dx * dx + dy * dy < reach * reach {
                        beads[i].r = Float(RainWindow.joined(Double(beads[i].r), Double(beads[j].r)))
                        beads[i].crit = min(beads[i].crit, beads[j].crit)
                        let last = beads.count - 1
                        beads.swapAt(j, last)
                        beads.removeLast()
                        if i == last { i = j }
                    }
                }
            }
            j -= 1
        }
    }

    func updateBeads(_ dt: Double) {
        let fdt = Float(dt)
        // A strong gust shakes the glass: now and then a heavy bead lets go and runs a little way.
        let shake = max(0, abs(gust) - 0.45) * 0.25 * dt
        var i = beads.count - 1
        while i >= 0 {
            var b = beads[i]
            b.age += fdt
            // The small ones are slowly taken back into the mist; nothing sits for ever. But in a quiet
            // spell the damp air beads on the glass, and the beads slowly swell instead.
            let dry = fdt * (b.r < 1.8 ? 0.014 : 0.009)
            b.r += Float(beading) * fdt * (b.r > 1.1 && b.r < b.crit - 0.3 ? 0.007 : 0) - dry * Float(1 - beading)
            // A heavy bead creeps down under its own weight, too slowly to see.
            if b.r > 2.2 { b.y += fdt * (b.r - 2.2) * 0.06 }
            var gone = b.r < 0.7 || b.y > Float(H) + 6
            if !gone, shake > 0, b.r >= 2.3, !b.wake.isFinite, rng.chance(shake) {
                b.loose = true
                b.wake = Float(rng.range(0.05, 0.5))
            }
            if !gone {
                if b.wake.isFinite {
                    b.wake -= fdt
                    if b.wake <= 0 {
                        // A bead shaken loose never waits for room: the smallest runner, all but spent,
                        // stops where it is to make way.
                        if b.loose, runners.count >= RainWindow.runnerCap { settleSmallestRunner() }
                        if runners.count < RainWindow.runnerCap {
                            runners.append(RainRunner(x: Double(b.x), y: Double(b.y), r: Double(b.r), seed: rng.next(),
                                                      noiseT: rng.range(0, 100), stopR: b.loose ? 1.8 : rng.range(2.6, 3.2),
                                                      nextBead: rng.range(5, 14), loose: b.loose))
                            gone = true
                        } else {
                            b.wake = 0.4
                        }
                    }
                } else if b.r >= b.crit {
                    b.wake = Float(rng.range(0.05, 0.7))
                }
            }
            if gone {
                beads.swapAt(i, beads.count - 1)
                beads.removeLast()
            } else {
                beads[i] = b
            }
            i -= 1
        }
    }

    /// The smallest running drop stops and sits as a bead (it was nearly spent).
    func settleSmallestRunner() {
        guard !runners.isEmpty else { return }
        var k = 0
        for i in runners.indices where runners[i].r < runners[k].r { k = i }
        let r = runners[k]
        if beads.count < RainWindow.beadCap, r.y >= 0, r.y < Double(H) {
            beads.append(RainBead(x: Float(r.x), y: Float(r.y), r: Float(max(0.5, min(r.r, 3))), crit: Float(r.r + 1),
                                  age: 1, wake: .infinity, shine: Float(rng.unit()), loose: false))
        }
        runners.swapAt(k, runners.count - 1)
        runners.removeLast()
    }

    func updateRunners(_ dt: Double) {
        var i = runners.count - 1
        while i >= 0 {
            var r = runners[i]
            // Stick and slip: a drop runs, hesitates, runs.
            r.noiseT += dt * 0.9
            var slip = smoothstep(0.28, 0.5, Noise.smooth(r.noiseT, seed: r.seed))
            if r.surge > 0 {
                r.surge -= dt
                slip = max(slip, min(1, r.surge))
            }
            let pull = max(0, r.r - r.stopR * 0.75)
            let target = 30 * pow(pull, 1.2) * (0.1 + 0.9 * slip) * unit
            r.vy += (target - r.vy) * approach(dt, target > r.vy ? 0.3 : 0.14)
            let lean = Noise.wander(r.y * 0.03 / unit + r.noiseT * 0.2, seed: r.seed &+ 1) * 0.2 + gust * 0.08
            r.vx += (r.vy * lean - r.vx) * approach(dt, 0.25)
            var nx = r.x + r.vx * dt
            let ny = r.y + r.vy * dt
            let moved = ((nx - r.x) * (nx - r.x) + (ny - r.y) * (ny - r.y)).squareRoot()
            clearTrail(x0: r.x, y0: r.y, x1: nx, y1: ny, radius: r.r)

            // It spends itself on the glass as it goes, and leaves small beads in its wake.
            r.r -= moved * 0.0075
            r.nextBead -= moved
            if r.nextBead <= 0 {
                r.nextBead = rng.range(8, 20)
                if beads.count < RainWindow.beadCap - 100, r.r > 2.2 {
                    let br = rng.range(0.8, 1.6)
                    beads.append(RainBead(x: Float(r.x + rng.range(-0.5, 0.5) * r.r), y: Float(r.y - r.r - 1.6),
                                          r: Float(br), crit: Float(rng.range(3.2, 4.4)), age: 1, wake: .infinity,
                                          shine: Float(rng.unit()), loose: false))
                }
            }

            // And takes in whatever it runs over, swerving a little toward each.
            var j = beads.count - 1
            while j >= 0 {
                let b = beads[j]
                let dx = Double(b.x) - nx
                let reach = r.r + Double(b.r)
                if abs(dx) < reach {
                    let by = Double(b.y)
                    if by > r.y - 0.3 * r.r, by < ny + reach {
                        let dy = by - clamp(by, r.y, ny)
                        if dx * dx + dy * dy < reach * reach {
                            let br = Double(b.r)
                            let w = br * br * br / (br * br * br + r.r * r.r * r.r)
                            nx += dx * w
                            r.r = RainWindow.joined(r.r, br)
                            beads.swapAt(j, beads.count - 1)
                            beads.removeLast()
                        }
                    }
                }
                j -= 1
            }
            r.r = min(r.r, 7.5)
            r.x = nx
            r.y = ny
            let speed = (r.vx * r.vx + r.vy * r.vy).squareRoot()
            r.tail += (r.r * (0.7 + min(3.2, speed / (26 * unit))) - r.tail) * approach(dt, 0.15)

            if r.y - r.tail - r.r > Double(H) + 2 || r.x < -8 || r.x > Double(W) + 8 {
                runners.swapAt(i, runners.count - 1)
                runners.removeLast()
            } else if r.r < r.stopR {
                if beads.count < RainWindow.beadCap {
                    beads.append(RainBead(x: Float(r.x), y: Float(r.y), r: Float(max(0.5, r.r)),
                                          crit: Float(r.r + rng.range(0.5, 1.1)), age: 1, wake: .infinity,
                                          shine: Float(rng.unit()), loose: false))
                }
                runners.swapAt(i, runners.count - 1)
                runners.removeLast()
            } else {
                runners[i] = r
            }
            i -= 1
        }

        // Two runners that meet go on as one.
        var a = runners.count - 1
        while a > 0 {
            var b = a - 1
            while b >= 0 {
                let dx = runners[a].x - runners[b].x, dy = runners[a].y - runners[b].y
                let reach = (runners[a].r + runners[b].r) * 0.8
                if dx * dx + dy * dy < reach * reach {
                    let keep = runners[a].y > runners[b].y ? a : b, lose = keep == a ? b : a
                    runners[keep].r = min(7.5, RainWindow.joined(runners[keep].r, runners[lose].r))
                    // Two runs that meet go on as one, heavier and quicker: no hesitation for a while.
                    runners[keep].vy = max(runners[keep].vy, runners[lose].vy) * 1.3 + 8 * unit
                    runners[keep].surge = 2.5
                    runners.swapAt(lose, runners.count - 1)
                    runners.removeLast()
                    break
                }
                b -= 1
            }
            a = min(a - 1, runners.count - 1)
        }
    }

    /// A running drop wipes the mist from its path.
    func clearTrail(x0: Double, y0: Double, x1: Double, y1: Double, radius: Double) {
        let half = max(0.55, 0.5 * radius)
        let peak = Float(1.0 + 0.06 * radius)
        // A thin runner leaves a thin, broken line; a heavy one a clean thread.
        let wet = Float(clamp(0.3 + 0.35 * (radius - 1.5), 0.3, 1))
        let ya = ifloor(min(y0, y1)), yb = ifloor(max(y0, y1))
        guard yb >= 0, ya < H else { return }
        for y in max(0, ya)...min(H - 1, yb) {
            let t = y1 - y0 > 1e-6 ? clamp((Double(y) + 0.5 - y0) / (y1 - y0), 0, 1) : 1
            let cx = x0 + (x1 - x0) * t
            let xa = max(0, ifloor(cx - half - 1)), xb = min(W - 1, ifloor(cx + half + 1))
            guard xa <= xb else { continue }
            for x in xa...xb {
                let v = peak * Float(clamp(half + 0.5 - abs(Double(x) + 0.5 - cx), 0, 1))
                if v > clarity[y * W + x] { clarity[y * W + x] = v }
            }
            let fx = ifloor(cx)
            if fx >= 0, fx < W { film[y * W + fx] = max(film[y * W + fx], wet) }
        }
    }

    /// The mist creeps back: a quarter of the rows each step, each catching up on what it is owed.
    func mistOver(_ dt: Double) {
        for k in 0..<4 { mistDebt[k] += dt }
        let band = mistBand
        mistBand = (mistBand + 1) & 3
        let step = Float(mistDebt[band] / RainWindow.refogSeconds)
        let dry = Float(mistDebt[band] / RainWindow.filmSeconds)
        mistDebt[band] = 0
        var y = band
        while y < H {
            let c = clarity.baseAddress! + y * W, f = rest.baseAddress! + y * W
            for x in 0..<W { c[x] = max(f[x], c[x] - step) }
            let m = film.baseAddress! + y * W
            for x in 0..<W where m[x] > 0 { m[x] = max(0, m[x] - dry) }
            y += 4
        }
    }

    func updatePassing(_ dt: Double) {
        nextCar -= dt
        if nextCar <= 0, car == nil {
            car = RainCar(progress: 0, duration: rng.range(3.4, 5.2), direction: rng.chance(0.5) ? 1 : -1)
            nextCar = rng.range(70, 230)
        }
        if var c = car {
            c.progress += dt / c.duration
            car = c.progress >= 1 ? nil : c
        }
        nextFlicker -= dt
        if nextFlicker <= 0 {
            nextFlicker = rng.range(200, 520)
            flickerLeft = rng.range(0.7, 1.8)
        }
        if flickerLeft > 0 {
            flickerLeft -= dt
            gain = rng.chance(0.45) ? rng.range(0.15, 0.5) : 1
        } else {
            gain = 1
        }
    }

    /// Where the passing car's lights are (scene pixels) and how strongly they fall on the pane.
    var carLight: (center: Vec2, strength: Double)? {
        guard let c = car else { return nil }
        let p = c.direction > 0 ? c.progress : 1 - c.progress
        let x = (-0.4 + 1.8 * p) * Double(W) - Double(panIX - outside.panX)
        let y = outside.groundY - 13 * unit - Double(panIY)
        return (Vec2(x, y), sin(.pi * c.progress))
    }

    // MARK: The fingertip

    var fingerRadius: Double { 7.5 * unit }

    public func pointerMoved(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(x, y)
        if let last = finger, sinceMove < 1.0, last.distance(to: p) < 0.4 * Double(W) {
            let d = last.distance(to: p)
            guard d > 0.01 else { return }
            wipe(from: last, to: p)
            // The water a wipe gathers hangs at its lower edge, and then runs.
            strokeToDrip -= d
            if strokeToDrip <= 0 {
                strokeToDrip = rng.range(13, 30)
                if beads.count < RainWindow.beadCap {
                    let r = rng.range(2.6, 3.6)
                    beads.append(RainBead(x: Float(x + rng.range(-0.6, 0.6) * fingerRadius),
                                          y: Float(y + fingerRadius * rng.range(1.0, 1.25)),
                                          r: Float(r), crit: Float(r), age: 1, wake: Float(rng.range(0.5, 3.2)),
                                          shine: Float(rng.unit()), loose: rng.chance(0.4)))
                }
            }
        } else {
            wipe(from: p, to: p)
        }
        finger = p
        sinceMove = 0
    }

    public func pointerLeft() {
        finger = nil
    }

    /// A tap on the glass: a fingertip's print, the glass shivers, and the beads nearest it are shaken
    /// loose and run. However fast the taps come, each one answers: the oldest ring makes way for the new
    /// one, and a bead shaken loose finds a runner's room (the smallest runner settles to make it).
    public func pointerClicked(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let p = Vec2(x, y)
        if taps.count >= RainWindow.tapCap { taps.removeFirst() }
        taps.append(RainTap(center: p, age: 0))
        wipe(from: p, to: p)
        let reach = 85 * unit
        // The nearest beads of any weight, nearest first.
        nearest.removeAll(keepingCapacity: true)
        for i in beads.indices where beads[i].r >= 1.4 {
            let dx = Double(beads[i].x) - x, dy = Double(beads[i].y) - y
            guard abs(dx) < reach, abs(dy) < reach else { continue }
            let d = (dx * dx + dy * dy).squareRoot()
            guard d < reach, d > fingerRadius else { continue }
            if nearest.count == RainWindow.tapLoosens, d >= nearest[nearest.count - 1].d { continue }
            var k = nearest.count
            while k > 0, nearest[k - 1].d > d { k -= 1 }
            nearest.insert((i, d), at: k)
            if nearest.count > RainWindow.tapLoosens { nearest.removeLast() }
        }
        for (i, d) in nearest {
            beads[i].loose = true
            // They go in the order the shiver reaches them; a small one is given the weight to run.
            beads[i].wake = Float(d / (260 * unit) + rng.range(0, 0.2))
            beads[i].r = max(beads[i].r, 2.3)
        }
        // The rest close by only shiver: a pixel's start, this way or that.
        let shiver = 30 * unit
        for i in beads.indices where !beads[i].loose {
            let dx = Double(beads[i].x) - x, dy = Double(beads[i].y) - y
            guard abs(dx) < shiver, abs(dy) < shiver else { continue }
            beads[i].x += Float(rng.range(-0.7, 0.7))
            beads[i].y += Float(rng.range(-0.2, 0.9))
        }
    }

    /// Clears the mist along a stroke the width of a fingertip, taking the beads under it. A finger does
    /// not wipe clean: it leaves fine lanes that mist over at different times.
    func wipe(from a: Vec2, to b: Vec2) {
        let R = fingerRadius
        let ab = b - a
        let l2 = ab.dot(ab)
        let along = l2 > 1e-9 ? ab * (1 / l2.squareRoot()) : Vec2(1, 0)
        let x0 = max(0, ifloor(min(a.x, b.x) - R - 2)), x1 = min(W - 1, ifloor(max(a.x, b.x) + R + 2))
        let y0 = max(0, ifloor(min(a.y, b.y) - R - 2)), y1 = min(H - 1, ifloor(max(a.y, b.y) + R + 2))
        guard x0 <= x1, y0 <= y1 else { return }
        let laneSeed = UInt64(bitPattern: Int64(ifloor(a.x * 7 + a.y * 13)))
        for y in y0...y1 {
            for x in x0...x1 {
                let p = Vec2(Double(x) + 0.5, Double(y) + 0.5)
                let t = l2 > 1e-9 ? clamp((p - a).dot(ab) / l2, 0, 1) : 0
                let d = p.distance(to: a + ab * t)
                let edge = R - 1.4 * Noise.hash(x, y, 0x51DE)
                guard d < edge + 1 else { continue }
                let across = (p - a).dot(along.perpendicular)
                let lane = l2 > 1e-9 ? Noise.hash(ifloor(across), 0, laneSeed) : 0.7
                let v = Float((1.15 + 0.75 * lane) * clamp(edge + 1 - d, 0, 1))
                if v > clarity[y * W + x] { clarity[y * W + x] = v }
                if d < edge { film[y * W + x] = 0 }
            }
        }
        var i = beads.count - 1
        while i >= 0 {
            let p = Vec2(Double(beads[i].x), Double(beads[i].y))
            let t = l2 > 1e-9 ? clamp((p - a).dot(ab) / l2, 0, 1) : 0
            if p.distance(to: a + ab * t) < R - 0.5 {
                beads.swapAt(i, beads.count - 1)
                beads.removeLast()
            }
            i -= 1
        }
        // The mist it pushes aside gathers in fine droplets along both edges of the stroke.
        let length = l2.squareRoot()
        guard length > 0.5 else { return }
        let side = along.perpendicular
        var s = rng.range(0, 2.5)
        while s < length, beads.count < RainWindow.beadCap {
            for k in [-1.0, 1.0] where rng.chance(0.6) {
                let q = a + along * s + side * (k * (R + rng.range(0.2, 1.4)))
                guard q.x >= 0, q.y >= 0, q.x < Double(W), q.y < Double(H) else { continue }
                beads.append(RainBead(x: Float(q.x), y: Float(q.y), r: Float(rng.range(1.15, 1.7)),
                                      crit: Float(rng.range(3.2, 4.4)), age: 1, wake: .infinity,
                                      shine: Float(rng.unit()), loose: false))
            }
            s += rng.range(2.5, 4.5)
        }
    }
}
