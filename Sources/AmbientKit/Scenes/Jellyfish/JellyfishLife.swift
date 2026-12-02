import Foundation

// The rest of the water's life: the marine snow and the sparks a moving pointer stirs up. Each draws
// straight into the frame's pixels in the scene's own palette.

extension JellyPalette {
    /// Marine snow: a dim fleck and a pale one.
    static let snowDim = RGB(hex: 0x4F6A86).packed
    static let snowPale = RGB(hex: 0x91A8BC).packed
}

// MARK: The upside-down jelly

/// Cassiopea, the upside-down jelly: it lies on the sand bell-down, its frilly oral arms held up to the
/// light like a little plant, and pulses in place, shuffling slowly along the sand over the minutes. It
/// wears dim colours at rest (it lies still, so it must never be a bright spot) and lights up when a
/// pulse passes. A pointer close by makes it draw its arms in and creep a little away.
struct FloorJelly {
    var x: Double
    /// Where along the sand it shuffles about, px, and its own wander.
    let home: Double
    let wanderOffset: Double
    var y: Double
    let radius: Double
    let ramp: JellyRamp
    var phase: Double
    let period: Double
    var c = 0.0
    var flash = 0.0
    var litBy = -1
    /// 0 open … 1 drawn in.
    var curl = 0.0
    let seed: UInt64
    /// Eight arms: their lean from upright, length (in radii) and sway phase.
    var armAngle = [Double](repeating: 0, count: 8)
    var armLength = [Double](repeating: 0, count: 8)
    var armPhase = [Double](repeating: 0, count: 8)

    init(x: Double, floorY: Double, unit: Double, rng: inout SplitMix64) {
        self.x = x
        home = x
        wanderOffset = rng.range(0, 1000)
        y = floorY
        radius = rng.range(11, 14) * unit
        ramp = rng.chance(0.6) ? JellyPalette.ice : JellyPalette.rose
        phase = rng.unit()
        period = rng.range(1.6, 2.4)
        seed = rng.next()
        for k in 0..<8 {
            armAngle[k] = (Double(k) - 3.5) / 3.5 * 1.05 + rng.range(-0.08, 0.08)
            armLength[k] = rng.range(0.65, 1.0)
            armPhase[k] = rng.range(0, 2 * .pi)
        }
    }

    var centre: Vec2 { Vec2(x, y - radius * 0.3) }

    mutating func update(dt: Double, time: Double, hand: Vec2?, unit: Double, width: Double) {
        phase += dt / period
        phase -= phase.rounded(.down)
        c = Jelly.pulse(phase)
        flash = max(0, flash - dt / 2.4)
        // It shuffles about its stretch of sand, never resting long on one spot.
        let want = clamp(home + 0.22 * width * Noise.wander(time * 0.006 + wanderOffset, seed: seed), radius, width - radius)
        x += clamp(want - x, -1.3 * unit * dt, 1.3 * unit * dt)
        var near = 0.0
        if let hand {
            let d = hand.distance(to: centre)
            near = 1 - smoothstep(radius * 1.5, radius * 4, d)
            if near > 0, d > 1e-6 {
                // It creeps, slowly, away along the sand.
                x += (x - hand.x) / d * near * 2.5 * unit * dt
                x = clamp(x, radius, width - radius)
            }
        }
        curl += (near - curl) * approach(dt, near > curl ? 0.4 : 2.5)
    }

    func draw(_ px: UnsafeMutableBufferPointer<UInt32>, width w: Int, height h: Int, time: Double, floor: Double) {
        // At rest a dim thing (body and deep, a few lit vesicles); a passing pulse lights it up.
        let lit = flash > 0.3
        let c0 = lit ? ramp.rim : ramp.mid, c1 = lit ? ramp.rim : ramp.body, c2 = lit ? ramp.mid : ramp.body
        let c3 = lit ? ramp.body : ramp.deep
        let R = radius
        let base = floor
        // The arms first: stalks up from the bell's middle, frilled along their outer half.
        let reach = 1 - 0.55 * curl
        for k in 0..<8 {
            let sway = 0.1 * sin(time * 0.8 + armPhase[k]) * reach
            let a = armAngle[k] * (0.55 + 0.45 * reach) + sway
            let len = armLength[k] * R * reach * (1 + 0.08 * c)
            let root = Vec2(x + R * 0.38 * (Double(k) - 3.5) / 3.5, base - R * 0.32)
            let dir = Vec2(sin(a), -cos(a))
            let tip = root + dir * len
            Jelly.line(px, w, h, root, tip, c3, dotted: false)
            Jelly.line(px, w, h, root + Vec2(1, 0), tip + Vec2(1, 0), c2, dotted: true)
            // The frills: little branching tufts, a bright vesicle here and there.
            var t = 0.45
            var n = 0
            while t <= 1.0 {
                let q = root + dir * (len * t)
                let side = dir.perpendicular * ((n & 1 == 0 ? 1.4 : -1.4) * (0.6 + t))
                let fx = ifloor(q.x + side.x), fy = ifloor(q.y + side.y)
                Jelly.plot(px, w, h, fx, fy, c1)
                Jelly.plot(px, w, h, fx + 1, fy, c2)
                Jelly.plot(px, w, h, fx, fy - 1, c3)
                if Noise.hash(k, n, seed) < 0.22 { Jelly.plot(px, w, h, ifloor(q.x), ifloor(q.y), c0) }
                t += 0.16
                n += 1
            }
            Jelly.plot(px, w, h, ifloor(tip.x), ifloor(tip.y), c1)
        }
        // The bell: a flat saucer on the sand, its rim lifting as it squeezes.
        let hw = R * (1 - 0.1 * c), hh = R * 0.3
        let cy = base - hh * 0.55
        let x0 = max(0, ifloor(x - hw - 1)), x1 = min(w - 1, ifloor(x + hw + 1))
        let y0 = max(0, ifloor(cy - hh - R * 0.25 - 1)), y1 = min(h - 1, ifloor(base))
        guard x0 <= x1, y0 <= y1 else { return }
        let xi = ifloor(x)
        for yy in y0...y1 {
            let dy = Double(yy) + 0.5
            for xx in x0...x1 {
                let u = (Double(xx) + 0.5 - x) / hw
                guard abs(u) <= 1 else { continue }
                let lift = R * 0.25 * c * u * u
                let top = cy - hh * (1 - u * u).squareRoot() * 0.9 - lift
                let bottom = cy + hh * 0.55 * (1 - u * u).squareRoot() - lift * 0.4
                guard dy >= top, dy <= bottom else { continue }
                let colour: UInt32
                if dy - top < 1.1 || abs(u) > 0.92 { colour = c1 }
                else if dy > bottom - 1 { colour = c2 }
                else if (xx ^ yy) & 1 == 0 { colour = Noise.hash((xx - xi) >> 1, yy, seed) < 0.12 ? c0 : c2 }
                else { colour = c3 }
                px[yy * w + xx] = colour
            }
        }
    }
}

// MARK: Marine snow

/// Flecks of the life above, always sinking: a fixed pool, each fleck wrapping to the top once it falls
/// out of the bottom.
struct MarineSnow {
    var x: [Double], y: [Double], fall: [Double], sway: [Double], phase: [Double]
    var big: [Bool], pale: [Bool]
    var lit: [Float]
    let count: Int

    init(width: Int, height: Int, unit: Double, rng: inout SplitMix64) {
        count = max(40, width * height / 1150)
        x = (0..<count).map { _ in rng.range(0, Double(width)) }
        y = (0..<count).map { _ in rng.range(0, Double(height)) }
        fall = (0..<count).map { _ in rng.range(1.2, 4.2) * unit }
        sway = (0..<count).map { _ in rng.range(0.4, 2.2) * unit }
        phase = (0..<count).map { _ in rng.range(0, 2 * .pi) }
        big = (0..<count).map { _ in rng.chance(0.12) }
        pale = (0..<count).map { _ in rng.chance(0.35) }
        lit = Array(repeating: 0, count: count)
    }

    mutating func update(dt: Double, time: Double, width: Int, height: Int, current: Double,
                         hand: Vec2?, unit: Double, rng: inout SplitMix64) {
        let w = Double(width), h = Double(height)
        let reach = 26 * unit, reach2 = reach * reach
        for i in 0..<count {
            x[i] += (current + sway[i] * sin(time * 0.35 + phase[i])) * dt
            y[i] += fall[i] * dt
            if let hand {
                // The pointer's wake parts them.
                let dx = x[i] - hand.x, dy = y[i] - hand.y
                let d2 = dx * dx + dy * dy
                if d2 < reach2, d2 > 1e-6 {
                    let d = d2.squareRoot()
                    let k = (1 - d / reach) * 14 * unit * dt / d
                    x[i] += dx * k
                    y[i] += dy * k
                }
            }
            lit[i] = max(0, lit[i] - Float(dt) / 1.6)
            if y[i] > h + 2 {
                y[i] = -2
                x[i] = rng.range(0, w)
            }
            if x[i] < -3 { x[i] += w + 6 } else if x[i] > w + 3 { x[i] -= w + 6 }
        }
    }

    func draw(_ px: UnsafeMutableBufferPointer<UInt32>, width w: Int, height h: Int) {
        let bright = JellyPalette.teal.rim, glow = JellyPalette.teal.mid
        for i in 0..<count {
            let xi = ifloor(x[i]), yi = ifloor(y[i])
            let c = lit[i] > 0.55 ? bright : lit[i] > 0.12 ? glow : pale[i] ? JellyPalette.snowPale : JellyPalette.snowDim
            Jelly.plot(px, w, h, xi, yi, c)
            if big[i] { Jelly.plot(px, w, h, xi + 1, yi, lit[i] > 0.12 ? glow : JellyPalette.snowDim) }
        }
    }
}

// MARK: Sparks

/// The water's own light, stirred: a moving pointer leaves a wake of sparks, and a pulse's front throws
/// a few. A fixed pool, reused oldest first.
struct Sparks {
    static let capacity = 160
    var x = [Double](repeating: 0, count: capacity)
    var y = [Double](repeating: 0, count: capacity)
    var vx = [Double](repeating: 0, count: capacity)
    var vy = [Double](repeating: 0, count: capacity)
    var age = [Double](repeating: 1, count: capacity)
    var life = [Double](repeating: 1, count: capacity)
    var next = 0

    mutating func spawn(_ p: Vec2, _ v: Vec2, life l: Double) {
        x[next] = p.x; y[next] = p.y
        vx[next] = v.x; vy[next] = v.y
        age[next] = 0; life[next] = l
        next = (next + 1) % Self.capacity
    }

    mutating func update(dt: Double) {
        let damp = exp(-dt * 1.8)
        for i in 0..<Self.capacity where age[i] < life[i] {
            age[i] += dt
            x[i] += vx[i] * dt
            y[i] += vy[i] * dt
            vx[i] *= damp
            vy[i] *= damp
        }
    }

    var alive: Int { (0..<Self.capacity).reduce(0) { $0 + (age[$1] < life[$1] ? 1 : 0) } }

    func draw(_ px: UnsafeMutableBufferPointer<UInt32>, width w: Int, height h: Int) {
        let ramp = JellyPalette.teal
        for i in 0..<Self.capacity where age[i] < life[i] {
            let t = age[i] / life[i]
            let c = t < 0.25 ? ramp.rim : t < 0.6 ? ramp.mid : ramp.body
            Jelly.plot(px, w, h, ifloor(x[i]), ifloor(y[i]), c)
        }
    }
}
