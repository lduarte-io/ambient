import Foundation

/* STATUS (VX-1035 S8, branch vx-1035/murmuration) — keep current in every commit.
   DONE: the flock-and-hawk hash pin (MurmurationTests.theFlockAndTheHawkAreUnchangedByTheRedraw,
         0x257d0b5da90ae178, taken on the v1.0 code) — still green on the new sky.
         The banded glow is gone: a blue-noise stipple (Stipple.swift) that thins upward from the
         skyline, its tile copies staggered (no dotted rows), drifting a pixel at a time (burn-in:
         worst pixel 43%); early stars that twinkle and drift; a thin crescent moon that sets and comes
         round again; the skyline (Horizon.swift): church and spire, barn and silo, telegraph poles in
         perspective, on bare ground at the two ends (the middle's land is the flock's roost, unchanged).
         Click-storm pin: MurmurationTests.aClickStormLeavesItAnswering. All 10 murmuration tests green.
         Full `swift test -c release` green (387 tests); release build clean of warnings; bench
         0.62-0.66 ms/frame under a machine load of ~130 (v1.0 measured 0.48 at the start of the run).
   NEXT (if anyone picks it up): the spire's tip and the far poles' wires are lost in the 40% stipple
         at 1x; the sky loop could be trimmed (~0.15 ms over v1.0); water glints at the hills' foot
         were offered and not built.
   RULE: the sim reads sky.landTop (roost copse), wires.top and wires.y() — keep their VALUES identical.
*/

// The dusk behind the flock. Overhead the sky is nearly black, with a few early stars and a thin moon
// going down after the sun; low down it glows where the sun has set, the light strongest just above the
// skyline under the sun and thinning upward — a stipple of lit pixels that simply grows sparser, with no
// rows in it (Stipple.swift says why the old ordered dither read as ruled bands). Its contours waver
// slowly and the whole glow breathes. The land (rolling hills, hedges and the copse the flock roosts in)
// is black, and on its skyline stand a church, a barn and a line of telegraph poles (Horizon.swift).
// Everything drawn over it — the wires, the birds, the hawk — is drawn in solid light.
//
// Burn-in: the glow's thresholds turn, so every pixel is lit for the share of time its light is above
// them — under a half everywhere; the stars and the moon drift across the sky.

final class DuskSky {
    let width: Int, height: Int
    /// The first canvas row the glow can reach.
    let bandTop: Int
    /// Per column: the first row that is land.
    let landTop: [Int]
    let landMin: Int
    let landMax: Int

    let unit: Double
    /// The row the glow is measured up from (about the skyline).
    private let horizon: Double
    /// The falloff with height, indexed by `row + pad` (rows are shifted per column by the waver).
    private let fall: [Float]
    private let pad: Int
    private let waverDepth: Double
    /// Per column, this frame: the light at the skyline, and how far the falloff is shifted (rows).
    private var gain: [Float]
    private var shift: [Int32]
    /// This frame's thresholds: the stipple's tile slid along by `tileOffset`.
    private var turned = Stipple.ranks
    private var tileOffset = 0
    private let towardSunset: Double
    private let sunX0: Double
    private(set) var sunX: Double
    private let seedWaver: UInt64, seedBreath: UInt64, seedSun: UInt64
    private let horizonCut: Horizon

    /// The brightest the light gets (just above the skyline, under the sun, the glow at full breath).
    static let peak = 0.4
    /// Seconds per pixel of the stipple's drift.
    static let stepSeconds = 0.85
    /// How far down the tile each next copy across the picture starts (rows; coprime with 64).
    static let copyStagger = 37

    struct Star {
        var x: Double, y: Double
        var bright: Double
        var rate: Double, offset: Double
    }
    private var stars: [Star] = []
    private var evening: Star
    private let starSeed: UInt64
    private var time = 0.0
    /// The sky's turn: how far the stars have drifted toward the sunset.
    private var drift = Vec2.zero
    private let driftVelocity: Vec2

    // The moon: a crescent going down along a slant toward the sunset, then round again after a while.
    private let moonStart: Vec2, moonDir: Vec2
    private let moonPath: Double, moonCycle: Double, moonOffset: Double
    private let moonRadius: Double
    private var moonAt = Vec2.zero
    private var moonShown = 0.0

    init(size: PixelSize, unit: Double, seed: UInt64) {
        var rng = SplitMix64(seed: seed)
        width = size.width
        height = size.height
        self.unit = unit
        let w = Double(width), h = Double(height)

        // The land: rolling ground, with hedges and copses where a second noise runs high. Across the
        // middle of the view it is exactly as it always was — the flock roosts in the tallest of those
        // trees, so that stretch is the flock's, not the picture's (Murmuration.init picks the copse
        // between 0.18 and 0.82 of the width; the roost spreads about 19 design pixels either side).
        // Out at the two ends the ground is bare but for a low hedge, so what stands there reads.
        let hillSeed = rng.next(), treeSeed = rng.next(), leafSeed = rng.next()
        let shift0 = rng.range(0, 1000)
        let keepLo = Int(0.18 * w) - Int((19 * unit).rounded(.up)) - 4
        let keepHi = max(keepLo, Int(0.82 * w)) + Int((19 * unit).rounded(.up)) + 4
        var top: [Int] = []
        var bare: [Double] = []
        top.reserveCapacity(width)
        for x in 0..<width {
            let fx = Double(x) / unit + shift0
            let hill = h * 0.925 - h * 0.03 * Noise.wander(fx / 150, seed: hillSeed)
            let n = Noise.smooth(fx / 26, seed: treeSeed)
            let canopy = pow(max(0, n - 0.5) / 0.5, 0.7) * 17 * unit
                * (0.65 + 0.35 * Noise.smooth(fx / 4.5, seed: leafSeed))
            let hedge = 1.6 * unit * Noise.smooth(fx / 2.2, seed: leafSeed &+ 3)
            let old = min(height, max(0, Int(hill - canopy - hedge)))
            // How far out into an end this column is: 0 inside the flock's stretch, 1 well clear of it.
            let out = max(0, max(keepLo - x, x - keepHi))
            let clear = smoothstep(0, 8 * unit, Double(out))
            if clear > 0 {
                let low = hill - 0.9 * unit - 1.2 * unit * Noise.smooth(fx / 3.1, seed: leafSeed &+ 5)
                let kept = Double(old) + (low - Double(old)) * clear
                top.append(min(height, max(0, Int(kept))))
            } else {
                top.append(old)
            }
            bare.append(hill)
        }
        landTop = top
        landMin = top.min() ?? height
        landMax = top.max() ?? height

        // The glow.
        horizon = h * 0.915
        // Most of the light hugs the skyline (dense enough there for what stands on it to read); a long,
        // faint tail climbs behind the wires and dies out halfway up the sky.
        let near = 0.075 * h, tail = 0.2 * h
        let reach = 0.42 * h
        bandTop = max(0, Int(horizon - reach))
        waverDepth = 0.035 * h
        let padRows = Int((0.035 * h).rounded(.up)) + 2
        pad = padRows
        func profile(_ up: Double) -> Double { 0.84 * exp(-up / near) + 0.16 * exp(-up / tail) }
        let floorLight = profile(reach)
        let horizonRow = h * 0.915
        fall = (0..<(size.height + 2 * padRows)).map { i in
            let y = Double(i - padRows) + 0.5
            let up = max(0, horizonRow - y)
            return Float(max(0, (profile(up) - floorLight) / (1 - floorLight)))
        }
        gain = [Float](repeating: 0, count: width)
        shift = [Int32](repeating: 0, count: width)
        seedWaver = rng.next()
        seedBreath = rng.next()
        seedSun = rng.next()
        sunX0 = w * rng.range(0.3, 0.7)
        sunX = sunX0

        // The stars: a few, high up, faint; and the evening star a little brighter, low over the sunset.
        starSeed = rng.next()
        let towardSun: Double = sunX0 < w / 2 ? -1 : 1
        towardSunset = towardSun
        driftVelocity = Vec2(towardSun * 0.05 * unit, 0.014 * unit)
        let count = max(6, Int(w * h / 7500))
        var list: [Star] = []
        for _ in 0..<count {
            list.append(Star(x: rng.range(0, w), y: rng.range(0, 0.5 * h), bright: rng.range(0.35, 1),
                             rate: rng.range(0.3, 1.1), offset: rng.range(0, 500)))
        }
        stars = list
        evening = Star(x: sunX0 + towardSun * w * rng.range(0.06, 0.16), y: h * rng.range(0.36, 0.44),
                       bright: 1, rate: 0.5, offset: rng.range(0, 500))

        // The moon goes down on a long slant toward the sunset side; it takes most of an hour, is gone a
        // while, and comes round again high on the other side.
        let radius = max(3.5, 4.4 * unit)
        moonRadius = radius
        let start = Vec2(sunX0 - towardSun * w * rng.range(0.18, 0.3), h * rng.range(0.1, 0.16))
        moonStart = start
        let end = Vec2(sunX0 - towardSun * w * rng.range(0.0, 0.08), horizon + radius * 2)
        let path = start.distance(to: end)
        moonPath = path
        moonDir = (end - start) * (1 / max(1, path))
        let speed = 0.085 * unit
        moonCycle = path + speed * rng.range(240, 420)
        moonOffset = rng.range(0, path * 0.7)

        horizonCut = Horizon(width: width, height: height, unit: unit, hill: bare, land: top,
                             ends: (keepLo, keepHi), rng: &rng)
        update(time: 0)
    }

    func update(time t: Double) {
        time = t
        let w = Double(width)
        // The stipple drifts toward the sunset a pixel at a time, the haze moving on the wind: every
        // pixel meets a whole row of the tile's thresholds in turn (burn-in), and the scatter stays an
        // even blue noise at every step. (Turning the ranks instead pairs the last-placed pixels with the
        // first and the glow breaks into dashes.)
        let step = Int((t / DuskSky.stepSeconds).rounded(.down))
        let ox = ((towardSunset > 0 ? -step : step) % Stipple.side + Stipple.side) & Stipple.mask
        // Every lap of the tile it also steps down a few rows, so a pixel meets many rows over time.
        let oy = (((step >> Stipple.shift) &* 29) % Stipple.side + Stipple.side) & Stipple.mask
        let off = oy << Stipple.shift | ox
        if off != tileOffset {
            tileOffset = off
            Stipple.ranks.withUnsafeBufferPointer { r in
                turned.withUnsafeMutableBufferPointer { o in
                    for y in 0..<Stipple.side {
                        let row = y << Stipple.shift, from = ((y + oy) & Stipple.mask) << Stipple.shift
                        for x in 0..<Stipple.side { o[row | x] = r[from | ((x + ox) & Stipple.mask)] }
                    }
                }
            }
        }
        sunX = sunX0 + 0.03 * w * Noise.wander(t * 0.0015, seed: seedSun)
        let breath = 1 + 0.05 * Noise.wander(t * 0.011, seed: seedBreath)
        let spread = 0.36 * w
        // The waver: the glow's contours rise and fall slowly along the skyline.
        let waveLen = 120 * unit
        for x in 0..<width {
            let fx = Double(x)
            let d = (fx - sunX) / spread
            let a = 0.8 + 0.2 * exp(-d * d)
            gain[x] = Float(DuskSky.peak * breath * a)
            let wv = Noise.wander(fx / waveLen + t * 0.004, seed: seedWaver)
                + 0.35 * Noise.wander(fx / (waveLen * 0.31) - t * 0.007, seed: seedWaver &+ 1)
            shift[x] = Int32((waverDepth * wv / 1.35).rounded())
        }
        drift = driftVelocity * t
        // The moon.
        let speed = 0.085 * unit
        var s = (t * speed + moonOffset).truncatingRemainder(dividingBy: moonCycle)
        if s < 0 { s += moonCycle }
        moonAt = moonStart + moonDir * s
        moonShown = s < moonPath ? clamp(s / (14 * unit), 0, 1) : 0
    }

    /// The light of the glow at a pixel this frame (0 on the land).
    @inline(__always)
    func light(_ x: Int, _ y: Int) -> Float {
        guard x >= 0, x < width, y >= 0, y < height, y < landTop[x] else { return 0 }
        let i = y + Int(shift[x]) + pad
        return gain[x] * fall[clamp(i, 0, fall.count - 1)]
    }

    func draw(into canvas: Canvas) {
        guard canvas.width == width, canvas.height == height, let p = canvas.pixels.baseAddress else { return }
        let w = width
        let top = bandTop, bottom = min(height, landMax), padding = pad
        turned.withUnsafeBufferPointer { ranks in
            gain.withUnsafeBufferPointer { g in
                shift.withUnsafeBufferPointer { sh in
                    fall.withUnsafeBufferPointer { f in
                        landTop.withUnsafeBufferPointer { land in
                            // `fall` is padded past the waver's reach, so no index needs clamping.
                            let fb = f.baseAddress!, gb = g.baseAddress!, sb = sh.baseAddress!
                            // Each copy of the tile across the picture is set a different way down
                            // it, so where the light is faint (a few pixels a tile) its copies never
                            // line up into a dotted row.
                            for y in top..<bottom {
                                let dst = p + y * w
                                let row = fb + (y + padding)
                                let open = y < landMin
                                var x0 = 0, copy = 0
                                while x0 < w {
                                    let tile = ranks.baseAddress!
                                        + (((y + copy &* DuskSky.copyStagger) & Stipple.mask) << Stipple.shift)
                                    let x1 = min(w, x0 + Stipple.side)
                                    var x = x0
                                    while x < x1 {
                                        if (open || y < land[x]), gb[x] * row[Int(sb[x])] > tile[x - x0] {
                                            dst[x] = 1
                                        }
                                        x += 1
                                    }
                                    x0 = x1
                                    copy += 1
                                }
                            }
                        }
                    }
                }
            }
        }
        drawStars(into: canvas)
        drawMoon(into: canvas)
        horizonCut.draw(into: p)
    }

    private func drawStars(into canvas: Canvas) {
        let w = Double(width)
        let band = 0.5 * Double(height)
        for (k, s) in stars.enumerated() {
            var fx = (s.x + drift.x).truncatingRemainder(dividingBy: w)
            if fx < 0 { fx += w }
            var fy = (s.y + drift.y).truncatingRemainder(dividingBy: band)
            if fy < 0 { fy += band }
            let x = Int(fx), y = Int(fy)
            // It shows where the sky is dark enough, and twinkles.
            let tw = 0.62 + 0.38 * Noise.wander(time * s.rate + s.offset, seed: starSeed &+ UInt64(k))
            if s.bright * tw - 6 * Double(light(x, y)) > 0.42 { canvas.plot(x, y, 1) }
        }
        // The evening star sinks with the sky; when it reaches the glow it fades into it.
        let ex = Int((evening.x + drift.x).rounded()), ey = Int((evening.y + drift.y).rounded())
        guard ex >= 1, ex < width - 1, ey >= 1, ey < landTop[ex] - 2 else { return }
        let dim = 4 * Double(light(ex, ey))
        let tw = 0.7 + 0.3 * Noise.wander(time * 0.9 + evening.offset, seed: starSeed)
        if tw - dim > 0.3 {
            canvas.plot(ex, ey, 1)
            if tw - dim > 0.78 {
                canvas.plot(ex - 1, ey, 1); canvas.plot(ex + 1, ey, 1)
                canvas.plot(ex, ey - 1, 1); canvas.plot(ex, ey + 1, 1)
            }
        }
    }

    private func drawMoon(into canvas: Canvas) {
        guard moonShown > 0 else { return }
        let r = moonRadius
        let c = moonAt
        // The lit limb faces the sun, below the skyline toward the sunset.
        var toSun = Vec2(sunX, horizon + 0.3 * Double(height)) - c
        toSun = toSun * (1 / max(1e-6, toSun.length))
        let dark = c - toSun * (0.5 * r)
        let x0 = Int((c.x - r - 1).rounded(.down)), x1 = Int((c.x + r + 1).rounded(.up))
        let y0 = Int((c.y - r - 1).rounded(.down)), y1 = Int((c.y + r + 1).rounded(.up))
        for y in y0...y1 where y >= 0 && y < height {
            for x in x0...x1 where x >= 0 && x < width && y < landTop[x] {
                let q = Vec2(Double(x) + 0.5, Double(y) + 0.5)
                guard q.distance(to: c) <= r, q.distance(to: dark) > r * 0.97 else { continue }
                // Rising out of nothing: it comes in pixel by pixel.
                if moonShown < 1, Noise.hash(x &* 7 &+ 3, y, starSeed &+ 99) > moonShown { continue }
                canvas.plot(x, y, 1)
            }
        }
    }
}
