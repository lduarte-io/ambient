import Foundation

// The water's answer to a touch: a train of rings travelling out from a point. Unlike the pond's own
// one-pixel `Ripple` (a gulp, a landed leaf), this is drawn as a SURFACE — each crest has a lit flank
// and a shaded one under the pond's light (upper left, the same light the lilypads are shaded by), and
// what lies under it (koi, the caustic web) is refracted a pixel or two as the slope passes over. In one
// bit that reads as relief, which is what makes a ring look like water and not a circle.

struct StoneWave {
    var center: Vec2
    /// Seconds since the wave left; negative while it is still waiting to leave (a stone's later rings).
    var age: Double
    let life: Double
    /// The front's radius at birth (a lilypad's echo starts at its rim) and how far it travels.
    let startRadius: Double
    let reach: Double
    let amp: Double
    /// Crest spacing at birth, in pixels; the train lengthens by nearly half as it goes (dispersion).
    let wavelength: Double
    let crests: Int
    /// The distance over which spreading halves the energy (amplitude falls as 1/√).
    let spread: Double
    /// False for the small waves that have nobody to frighten or rock (echoes, raindrops).
    let pushes: Bool
    /// Seconds of fading left once it gives way to newer rings (VX-1035); infinity while it runs its
    /// course. A ring that gives way fades out over `retireTime` — it never vanishes mid-ring.
    var retire = Double.infinity
    static let retireTime = 0.6

    var done: Bool { age >= life || retire <= 0 }

    var front: Double {
        guard age > 0 else { return startRadius }
        let u = min(1, age / life)
        return startRadius + reach * (1 - pow(1 - u, 1.55))
    }

    var lambda: Double { wavelength * (1 + 0.45 * clamp(age / life, 0, 1)) }

    /// The leading crest's height now, 0…1: quick to rise, fading with time and with distance travelled.
    var strength: Double {
        guard age > 0, age < life else { return 0 }
        let u = age / life
        let travelled = front - startRadius
        let s = amp * min(1, age / 0.1) * pow(1 - pow(u, 2.2), 1.5) * (spread / (spread + travelled)).squareRoot()
        return retire.isFinite ? s * max(0, retire / Self.retireTime) : s
    }

    /// The front's speed now, pixels a second.
    var speed: Double {
        guard age > 0, age < life else { return 0 }
        return reach * 1.55 * pow(1 - age / life, 0.55) / life
    }
}

enum WaveProfile {
    /// Table samples per wavelength.
    static let resolution = 40
    /// Phase ahead of the leading crest that the tables cover (its rising flank).
    static let lead = 0.5
    static let maxCrests = 6

    struct Table {
        /// The thin bright line along each crest.
        var crest: [Float]
        /// The highlight just outside each crest (the flank that leans outward) and just inside it.
        var outer: [Float]
        var inner: [Float]
        /// The surface's signed slope, positive on a crest's trailing, inward-facing flank.
        var slope: [Float]
    }

    /// For a train of `n` crests, by phase behind the front. Crests are narrow and troughs wide, as on
    /// real water; each crest behind the first is lower.
    static let tables: [Table] = (0...maxCrests).map { n in
        let count = Int((Double(max(1, n)) + lead) * Double(resolution)) + 2
        var t = Table(crest: [Float](repeating: 0, count: count), outer: [Float](repeating: 0, count: count),
                      inner: [Float](repeating: 0, count: count), slope: [Float](repeating: 0, count: count))
        guard n > 0 else { return t }
        func bump(_ x: Double, _ centre: Double, _ width: Double) -> Double {
            let d = (x - centre) / width
            return exp(-d * d)
        }
        for i in 0..<(count - 1) {
            let x = Double(i) / Double(resolution) - lead      // phase, in wavelengths behind the front
            var crest = 0.0, outer = 0.0, inner = 0.0
            for k in 0..<n {
                let height = pow(0.74, Double(k)), c = Double(k)
                crest += height * bump(x, c, 0.05)
                outer += height * bump(x, c - 0.13, 0.08)
                inner += height * bump(x, c + 0.13, 0.08)
            }
            let env = pow(0.74, max(0, x)) * smoothstep(-lead, -0.08, x)
                * (1 - smoothstep(Double(n) - 0.75, Double(n) - 0.05, x))
            t.crest[i] = Float(crest)
            t.outer[i] = Float(outer)
            t.inner[i] = Float(inner)
            t.slope[i] = Float(sin(2 * .pi * x) * env)
        }
        return t
    }
}

/// Paints waves into a canvas that already holds the water and everything under the surface.
final class WavePainter {
    /// The pond's light, as the lilypads have it.
    static let light = Vec2.angle(-2.3)

    private var scratch: UnsafeMutableBufferPointer<Float>

    init(size: PixelSize) {
        scratch = .allocate(capacity: size.count)
        scratch.initialize(repeating: 0)
    }

    deinit { scratch.deallocate() }

    func draw(_ wave: StoneWave, into canvas: Canvas, unit: Double) {
        let a = wave.strength
        guard a > 0.02, wave.crests > 0, canvas.size.count <= scratch.count else { return }
        let n = min(wave.crests, WaveProfile.maxCrests)
        let table = WaveProfile.tables[n]
        let lambda = wave.lambda
        let front = wave.front
        let outer = front + WaveProfile.lead * lambda
        let inner = max(wave.startRadius - 0.5, front - (Double(n) - 0.5) * lambda)
        let w = canvas.width, h = canvas.height
        let cx = wave.center.x, cy = wave.center.y
        guard let ys = canvas.clipped(cy - outer, cy + outer, limit: h),
              let xsAll = canvas.clipped(cx - outer, cx + outer, limit: w) else { return }

        // Refraction only shows once it moves a whole pixel; a weak wave skips the copy it would need.
        let bend = Float(a * 2.4 * unit)
        let refracts = bend >= 0.5
        let px = canvas.pixels
        if refracts {
            let span = xsAll.count
            for y in ys {
                let o = y * w + xsAll.lowerBound
                (scratch.baseAddress! + o).update(from: px.baseAddress! + o, count: span)
            }
        }

        let amp = Float(a)
        // A strong crest is a solid line; as it weakens the highlights go first, then the line breaks
        // into the dither's dots.
        let lineGain = Float(min(1.25, 0.25 + 1.9 * a))
        let glintGain = Float(min(1.2, 2.2 * a * a + 0.5 * a))
        let lx = Float(Self.light.x), ly = Float(Self.light.y)
        let invLambda = Float(1 / lambda)
        let frontF = Float(front)
        let res = Float(WaveProfile.resolution), lead = Float(WaveProfile.lead)
        let last = table.crest.count - 1
        let outer2 = outer * outer, inner2 = inner * inner
        table.crest.withUnsafeBufferPointer { crestT in
        table.outer.withUnsafeBufferPointer { outerT in
        table.inner.withUnsafeBufferPointer { innerT in
        table.slope.withUnsafeBufferPointer { slopeT in
            // One run of a row's ring pixels.
            func run(_ y: Int, _ lo: Double, _ hi: Double, _ fdy: Float) {
                guard let xs = canvas.clipped(lo, hi, limit: w) else { return }
                var i = y * w + xs.lowerBound
                for x in xs {
                    defer { i += 1 }
                    let fdx = Float(Double(x) + 0.5 - cx)
                    let r = (fdx * fdx + fdy * fdy).squareRoot()
                    guard r > 0.5 else { continue }
                    let t = Int(((frontF - r) * invLambda + lead) * res)
                    guard t >= 0, t < last else { continue }
                    let inv = 1 / r
                    let facing = (fdx * lx + fdy * ly) * inv      // 1 on the side of the ring nearest the light
                    let slope = slopeT[t]
                    var v: Float
                    if refracts {
                        let d = slope * bend * inv
                        let sx = min(w - 1, max(0, x + Int((fdx * d).rounded())))
                        let sy = min(h - 1, max(0, y + Int((fdy * d).rounded())))
                        v = scratch[sy * w + sx]
                    } else {
                        v = px[i]
                    }
                    // The flank leaning away from the light shades what is under it.
                    let lean = slope * facing
                    if lean > 0 { v *= 1 - min(0.8, lean * amp * 1.3) }
                    // Toward the light the outward flank glints; on the far side, the inward one.
                    let glint = facing > 0 ? outerT[t] * facing : innerT[t] * -facing
                    v += lineGain * crestT[t] * (0.5 + 0.5 * abs(facing)) + glintGain * glint
                    px[i] = min(1, v)
                }
            }
            for y in ys {
                let dy = Double(y) + 0.5 - cy
                let reachX = outer2 - dy * dy
                guard reachX > 0 else { continue }
                let ox = reachX.squareRoot()
                let gap = inner2 - dy * dy
                // The ring's pixels on this row: one run, or two either side of the calm middle.
                if gap > 0 {
                    let ix = gap.squareRoot()
                    run(y, cx - ox, cx - ix, Float(dy))
                    run(y, cx + ix, cx + ox, Float(dy))
                } else {
                    run(y, cx - ox, cx + ox, Float(dy))
                }
            }
        }}}}
    }
}
