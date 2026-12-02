import Foundation

// The snow in the air: flakes at four depths (far specks, small flakes, near flakes, and now and then a
// big out-of-focus one drifting past close to the eye), each fluttering on its own and carried by the wind
// — near ones more than far, so gusts shear the fall — and landing at their own depth on the slope. Then
// the snow that moves after it has landed: lumps sliding off a bough, the powder they trail, spindrift
// blown along the ground in a squall, and the cabin's smoke. The pointer is a breath of wind among them.

extension SnowPines {
    struct Flake {
        var x: Float, y: Float
        /// The breath's push, dying away.
        var px: Float, py: Float
        var fall: Float
        /// How much of the wind it takes (near flakes more: they cross the view faster).
        var drift: Float
        var sway: Float
        var swayRate: Float
        var phase: Float
        /// Where on the slope it settles (0 the crest … 1 the foreground).
        var deep: Float
        /// 0 far · 1 small · 2 near · 3 out of focus.
        var layer: UInt8
        var size: UInt8
    }

    /// The breath of wind the pointer is.
    struct Breath {
        var position = Vec2.zero
        private var last = Vec2.zero
        /// Scene pixels a second, smoothed.
        private(set) var velocity = Vec2.zero
        var present = false
        /// 0…1: how strongly it blows and shows (fades in as it comes, out after it leaves).
        private(set) var glow = 0.0
        /// The curl's turn.
        private(set) var spin = 0.0

        mutating func moved(to p: Vec2) {
            if !present, glow <= 0 {
                last = p
                velocity = .zero
            }
            position = p
            present = true
        }

        mutating func update(dt: Double) {
            glow = present ? min(1, glow + dt / 0.35) : max(0, glow - dt / 1.2)
            let step = position - last
            last = position
            velocity = Vec2.lerp(velocity, step * (1 / max(dt, 1e-3)), approach(dt, 0.15))
            spin += dt * (2.2 + min(9, velocity.length / 25))
        }
    }

    // MARK: The wind

    /// The wind at a canvas column, from this step's bands (scene pixels a second).
    @inline(__always) func windAt(_ x: Double) -> Double {
        let b = clamp(Int((x + 8) / 8), 0, windBands.count - 1)
        return windBands[b]
    }

    func updateWind() {
        for b in windBands.indices {
            windBands[b] = weather.wind(atX: Double(b * 8 - 4), width: Double(W), unit: unit, time: time)
        }
    }

    // MARK: Flakes

    func makeFlake(anywhere: Bool) -> Flake {
        let r = fxRNG.unit()
        let layer: UInt8 = r < 0.42 ? 0 : r < 0.76 ? 1 : r < 0.965 ? 2 : 3
        let u = Float(unit)
        var f = Flake(x: 0, y: 0, px: 0, py: 0, fall: 0, drift: 0, sway: 0, swayRate: Float(fxRNG.range(0.5, 1.3)),
                      phase: Float(fxRNG.range(0, 2 * .pi)), deep: Float(fxRNG.unit()), layer: layer, size: 1)
        switch layer {
        case 0: f.fall = Float(fxRNG.range(6.5, 10)) * u; f.drift = 0.45; f.sway = 0.35 * u
        case 1: f.fall = Float(fxRNG.range(12, 18)) * u; f.drift = 0.75; f.sway = 1.1 * u
            f.size = fxRNG.chance(0.45) ? 2 : 1
        case 2: f.fall = Float(fxRNG.range(21, 30)) * u; f.drift = 1.05; f.sway = 2.0 * u
            let r = fxRNG.unit()
            f.size = r < 0.45 ? 2 : r < 0.8 ? 4 : 3
        default: f.fall = Float(fxRNG.range(38, 52)) * u; f.drift = 1.35; f.sway = 3.2 * u
            f.size = UInt8(clamp(Int((Double(fxRNG.range(3.2, 5.2)) * unit).rounded()), 3, 6))
        }
        if anywhere {
            f.x = Float(fxRNG.range(-4, Double(W) + 4))
            f.y = Float(fxRNG.range(-4, Double(H)))
        } else {
            // In through the top, or — in a strong wind — in from the upwind side.
            let wind = Float(windAt(Double(W) / 2)) * f.drift
            let sideFlux = abs(wind) * Float(H), topFlux = f.fall * Float(W)
            if fxRNG.unit() < Double(sideFlux / (sideFlux + topFlux)) {
                f.x = wind > 0 ? -3 : Float(W) + 3
                f.y = Float(fxRNG.range(-4, Double(H) * 0.9))
            } else {
                f.x = Float(fxRNG.range(-6, Double(W) + 6))
                f.y = Float(-fxRNG.range(2, 10))
            }
        }
        return f
    }

    /// The row a flake settles on, at its depth, under where it is now (canvas y).
    @inline(__always) func landingRow(_ f: Flake) -> Float {
        let lx = Int(f.x) - shift.x
        switch f.layer {
        case 0: return Float(land.landing(lx: lx, deep: f.deep, far: true) + shift.y)
        case 1: return Float(land.landing(lx: lx, deep: 0.04 + 0.5 * f.deep, far: false) + shift.y)
        case 2: return Float(land.landing(lx: lx, deep: 0.45 + 0.75 * f.deep, far: false) + shift.y)
        default: return Float(H + 8)
        }
    }

    func updateFlakes(_ dt: Double) {
        let target = Int((Double(SnowPines.flakesAtFull) * areaScale * weather.snowfall).rounded())
        let fdt = Float(dt)
        let decay = Float(exp(-dt / 0.9))
        let b = breath
        let blowing = b.glow > 0.01
        let reach = Float(36 * unit), reach2 = reach * reach
        let bx = Float(b.position.x), by = Float(b.position.y)
        let bvx = Float(b.velocity.x), bvy = Float(b.velocity.y)
        let swirl = Float(35 * unit) * Float(b.glow)
        var i = flakes.count - 1
        while i >= 0 {
            var f = flakes[i]
            f.phase += f.swayRate * fdt
            let wind = Float(windAt(Double(f.x)))
            f.x += (wind * f.drift + f.sway * cos(f.phase) + f.px) * fdt
            f.y += (f.fall + f.py) * fdt
            f.px *= decay
            f.py *= decay
            if blowing {
                let dx = f.x - bx, dy = f.y - by
                let d2 = dx * dx + dy * dy
                if d2 < reach2 {
                    let d = max(0.5, d2.squareRoot())
                    let k = (1 - d / reach) * (1 - d / reach) * Float(b.glow) * fdt * 5
                    // Carried along with the breath, swirled round it, and blown a little outward.
                    f.px += (bvx * 0.8 - dy / d * swirl + dx / d * 20 * Float(unit)) * k
                    f.py += (bvy * 0.8 + dx / d * swirl + dy / d * 20 * Float(unit)) * k
                    let m = (f.px * f.px + f.py * f.py).squareRoot(), cap = Float(140 * unit)
                    if m > cap { f.px *= cap / m; f.py *= cap / m }
                }
            }
            let out = f.x < -14 || f.x > Float(W) + 14 || f.y < -40
            if out || f.y >= landingRow(f) {
                if flakes.count > target {
                    flakes.swapAt(i, flakes.count - 1)
                    flakes.removeLast()
                } else {
                    flakes[i] = makeFlake(anywhere: false)
                }
            } else {
                flakes[i] = f
            }
            i -= 1
        }
        // New snow comes in from above, a little at a time.
        if flakes.count < target {
            spawnDebt += Double(target) * dt / 5
            while spawnDebt >= 1, flakes.count < target {
                spawnDebt -= 1
                flakes.append(makeFlake(anywhere: false))
            }
        } else {
            spawnDebt = 0
        }
    }

    // MARK: The boughs

    static let boughStiffness = 140.0
    static let boughDamping = 3.0

    func updateBoughs(_ dt: Double) {
        let snow = weather.snowfall
        let w = Double(W)
        for p in pines.indices {
            let pine = pines[p]
            let cx = pine.x + Double(shift.x)
            let g = weather.gust(atX: cx, width: w, unit: unit, time: time)
            let wind = windAt(cx)
            // The tree leans with the wind, the top most, and is buffeted in the gusts.
            let buffet = g > 0.4 ? (g - 0.4) * Noise.wander(time * 1.7 + Double(p) * 3.1, seed: pine.seed) * 0.6 : 0
            let lean = clamp(wind / (28 * unit), -1.6, 1.6) * pine.height * 0.01 + buffet * pine.height * 0.008
            var left = dt
            while left > 1e-9 {
                let h = min(left, 1.0 / 30)
                left -= h
                pine.swayV += ((lean - pine.sway) * 10 - pine.swayV * 2.6) * h
                pine.sway += pine.swayV * h
            }
            for j in pine.boughs.indices {
                var b = pine.boughs[j]
                let t = pine.tiers[j / 2]
                b.load += dt * snow * b.exposure / 550
                if g > 1.2 { b.load -= dt * (g - 1.2) * 0.012 }
                b.load = clamp(b.load, 0, 1.3)
                b.sinceShed += dt
                var shedNow = false
                if b.pending >= 0 {
                    b.pending -= dt
                    shedNow = b.pending < 0
                } else if b.load >= b.capacity, b.sinceShed > 6 {
                    b.pending = fxRNG.range(0, 2.5)
                } else if g > 1.0, b.load > 0.4, b.sinceShed > 20, fxRNG.chance(dt * (g - 1.0) * b.load * 0.035) {
                    b.pending = fxRNG.range(0, 0.4)
                }
                // The spring: bent down by its load, fluttering in a gust.
                let flutter = g > 0.6 ? (g - 0.6) * Noise.wander(time * 2.9 + Double(j) * 1.7, seed: pine.seed &+ 1) * 0.7 : 0
                let rest = b.load * t.maxSag + flutter
                var sl = dt
                while sl > 1e-9 {
                    let h = min(sl, 1.0 / 30)
                    sl -= h
                    b.sagV += (-SnowPines.boughStiffness * (b.sag - rest) - SnowPines.boughDamping * b.sagV) * h
                    b.sag += b.sagV * h
                }
                pine.boughs[j] = b
                if shedNow { shed(pine: p, bough: j, kick: 0.25) }
            }
        }
    }

    /// The bough lets go: its snow slides off in lumps and a cloud of powder, and it springs up.
    func shed(pine p: Int, bough j: Int, kick: Double) {
        let pine = pines[p]
        var b = pine.boughs[j]
        let k = j / 2
        let side: Double = j % 2 == 0 ? -1 : 1
        let t = pine.tiers[k]
        let load = b.load
        let n = load < 0.04 ? 0 : clamp(Int((load * t.width * 0.48 / unit).rounded()) + 2, 2, 34)
        let mass = load * t.width / Double(max(1, n))
        for _ in 0..<n where lumps.count < SnowPines.lumpCap {
            let u = fxRNG.range(0.3, 1.0)
            let line = pine.snowLine(bough: j, u: u)
            lumps.append(Lump(x: line.x, y: line.y + line.depth * 0.5,
                              vx: side * fxRNG.range(2, 11) * unit * (0.4 + u), vy: fxRNG.range(-9, 5) * unit,
                              mass: mass * fxRNG.range(0.6, 1.4), pine: p, tier: k, size: fxRNG.chance(0.4) ? 2 : 1))
        }
        for _ in 0..<(n * 3 + (load > 0.04 ? 6 : 0)) where puffs.count < SnowPines.puffCap {
            let line = pine.snowLine(bough: j, u: fxRNG.range(0.25, 1))
            puffs.append(Puff(x: Float(line.x), y: Float(line.y), vx: Float(side * fxRNG.range(2, 12) * unit),
                              vy: Float(fxRNG.range(-6, 8) * unit), age: 0, life: Float(fxRNG.range(1.0, 3.2)),
                              group: Int16(p), carry: 0.6))
        }
        b.load = load * 0.05
        b.capacity = fxRNG.range(0.72, 1.0)
        b.sinceShed = 0
        b.pending = -1
        // Freed of its weight it springs up past where it rests, and bobs.
        b.sagV -= b.sag * 11 + kick * 16 + load * 10
        pine.boughs[j] = b
        sheds += 1
    }

    func updateLumps(_ dt: Double) {
        var i = lumps.count - 1
        while i >= 0 {
            var l = lumps[i]
            let prevY = l.y
            l.vy += 150 * unit * dt
            l.vx += (windAt(l.x + Double(shift.x)) * 0.3 - l.vx) * approach(dt, 0.9)
            l.x += l.vx * dt
            l.y += l.vy * dt
            var gone = false
            let pine = pines[l.pine]
            if fxRNG.chance(dt * 7), puffs.count < SnowPines.puffCap {
                puffs.append(Puff(x: Float(l.x), y: Float(l.y), vx: Float(l.vx * 0.3), vy: Float(l.vy * 0.2), age: 0,
                                  life: Float(fxRNG.range(0.5, 1.4)), group: Int16(l.pine), carry: 0.6))
            }
            // A lower bough of its tree may catch it.
            var k = l.tier + 1
            while k < pine.tiers.count {
                let t = pine.tiers[k]
                let dx = l.x - (pine.x + pine.swayAt(k))
                if abs(dx) <= t.width {
                    let j = 2 * k + (dx < 0 ? 0 : 1)
                    let surface = pine.snowLine(bough: j, u: abs(dx) / t.width).y
                    if prevY <= surface + 0.5, l.y >= surface {
                        var b = pine.boughs[j]
                        b.load = min(1.3, b.load + l.mass / t.width * 0.8)
                        b.sagV += l.mass * 0.5 / max(1, unit)
                        if b.load >= b.capacity, b.pending < 0, b.sinceShed > 1.5 { b.pending = fxRNG.range(0.12, 0.6) }
                        pine.boughs[j] = b
                        burst(at: Vec2(l.x, surface), count: 3, spread: 2 * unit, group: Int16(l.pine))
                        if fxRNG.chance(0.55) {
                            gone = true
                        } else {
                            l.y = surface
                            l.vy *= -0.12
                            l.vx += (dx < 0 ? -1 : 1) * fxRNG.range(3, 8) * unit
                            l.tier = k
                        }
                        break
                    }
                }
                k += 1
            }
            if !gone, l.y >= pine.foot - fxRNG.range(0, 3) * unit {
                burst(at: Vec2(l.x, l.y), count: 4, spread: 3 * unit, group: Int16(l.pine))
                gone = true
            }
            if gone || l.y > Double(H + 30) {
                lumps.swapAt(i, lumps.count - 1)
                lumps.removeLast()
            } else {
                lumps[i] = l
            }
            i -= 1
        }
    }

    /// A little burst of powder (land coordinates).
    func burst(at p: Vec2, count: Int, spread: Double, group: Int16) {
        for _ in 0..<count where puffs.count < SnowPines.puffCap {
            let a = fxRNG.range(.pi, 2 * .pi)
            let s = fxRNG.range(0.3, 1) * spread * 3
            puffs.append(Puff(x: Float(p.x), y: Float(p.y), vx: Float(cos(a) * s), vy: Float(sin(a) * s * 0.7),
                              age: 0, life: Float(fxRNG.range(0.5, 1.5)), group: group, carry: 0.6))
        }
    }

    func updatePuffs(_ dt: Double) {
        let fdt = Float(dt)
        let u = Float(unit)
        let b = breath
        let blowing = b.glow > 0.01
        let reach = Float(36 * unit), reach2 = reach * reach
        let bx = Float(b.position.x) - Float(shift.x), by = Float(b.position.y) - Float(shift.y)
        var i = puffs.count - 1
        while i >= 0 {
            var p = puffs[i]
            p.age += fdt
            if p.age >= p.life {
                puffs.swapAt(i, puffs.count - 1)
                puffs.removeLast()
                i -= 1
                continue
            }
            let wind = Float(windAt(Double(p.x) + Double(shift.x)))
            p.vx += (wind * p.carry - p.vx) * Float(approach(dt, 0.7))
            if p.group == -2 {
                p.vy += (-2.2 * u - p.vy) * Float(approach(dt, 5))
            } else {
                p.vy += (7 * u - p.vy) * Float(approach(dt, 0.9))
            }
            if blowing {
                let dx = p.x - bx, dy = p.y - by
                if dx * dx + dy * dy < reach2 {
                    p.vx += Float(b.velocity.x) * 0.5 * fdt * 4
                    p.vy += Float(b.velocity.y) * 0.5 * fdt * 4
                }
            }
            p.x += p.vx * fdt
            p.y += p.vy * fdt
            puffs[i] = p
            i -= 1
        }
    }

    /// In a squall the wind lifts the snow off the ground and streams it along.
    func updateSpindrift(_ dt: Double) {
        guard weather.squalling(time: time, width: Double(W), unit: unit) else { return }
        for _ in 0..<3 {
            let x = fxRNG.range(0, Double(W))
            let g = weather.gust(atX: x, width: Double(W), unit: unit, time: time)
            guard g > 1.3, fxRNG.chance(dt * (g - 1.3) * 14), puffs.count < SnowPines.puffCap else { continue }
            let lx = Int(x) - shift.x
            let top = Double(land.nearTop(lx))
            let y = top + fxRNG.range(0, 1) * fxRNG.range(0, 1) * (Double(H) - top) - fxRNG.range(0, 3) * unit
            puffs.append(Puff(x: Float(Double(lx)), y: Float(y), vx: Float(windAt(x) * 1.4), vy: Float(-fxRNG.range(0, 4) * unit),
                              age: 0, life: Float(fxRNG.range(0.8, 2.2)), group: -1, carry: 1.5))
        }
    }

    // MARK: The pointer

    /// Boughs the breath passes through bob, and a heavily laden one may let go.
    func breathOnBoughs() {
        guard breath.glow > 0.3 else { return }
        let speed = breath.velocity.length
        guard speed > 50 * unit else { return }
        let reach = 30 * unit
        for p in pines.indices {
            let pine = pines[p]
            let px = pine.x + Double(shift.x)
            guard abs(px - breath.position.x) < pine.tiers.last!.width + reach else { continue }
            for j in pine.boughs.indices {
                let line = pine.snowLine(bough: j, u: 0.7)
                let d = Vec2(line.x + Double(shift.x), line.y + Double(shift.y)).distance(to: breath.position)
                guard d < reach else { continue }
                var b = pine.boughs[j]
                b.sagV += (1 - d / reach) * min(3, speed / (80 * unit)) * 2.5
                if b.load > 0.82 * b.capacity, b.pending < 0, b.sinceShed > 4, fxRNG.chance(0.04) {
                    b.pending = fxRNG.range(0, 0.25)
                }
                pine.boughs[j] = b
            }
        }
    }

    /// The bough nearest a point (canvas), by the snow lying along it.
    func nearestBough(to q: Vec2) -> (pine: Int, bough: Int, distance: Double)? {
        var best: (Int, Int, Double)?
        for p in pines.indices {
            let pine = pines[p]
            for j in pine.boughs.indices {
                for u in stride(from: 0.3, through: 1.0, by: 0.35) {
                    let line = pine.snowLine(bough: j, u: u)
                    let d = Vec2(line.x + Double(shift.x), line.y + Double(shift.y)).distance(to: q)
                    if best == nil || d < best!.2 { best = (p, j, d) }
                }
            }
        }
        return best.map { (pine: $0.0, bough: $0.1, distance: $0.2) }
    }

    // MARK: Drawing

    func drawFlakes(layer: UInt8, into canvas: Canvas, thresholds: UnsafeMutableBufferPointer<Float>) {
        let w = W, h = H
        let px = canvas.pixels.baseAddress!
        let thr = thresholds.baseAddress!
        let gm = Grain.mask
        for f in flakes where f.layer == layer {
            let x = Int(f.x.rounded(.down)), y = Int(f.y.rounded(.down))
            switch layer {
            case 0:
                guard x >= 0, y >= 0, x < w, y < h else { continue }
                px[y * w + x] = 1
            case 1:
                // A small flake, a little drawn out by its fall.
                guard x >= 0, x < w else { continue }
                if y >= 0, y < h { px[y * w + x] = 1 }
                if f.size > 1, y + 1 >= 0, y + 1 < h { px[(y + 1) * w + x] = 1 }
            case 2:
                // A near flake: a clot of three or four pixels, or a little star of five.
                for dy in -1...1 {
                    for dx in -1...1 {
                        let keep = f.size == 3 ? dx == 0 || dy == 0 : dx >= 0 && dy >= 0 && (f.size == 4 || dx + dy < 2)
                        guard keep else { continue }
                        let ix = x + dx, iy = y + dy
                        guard ix >= 0, iy >= 0, ix < w, iy < h else { continue }
                        px[iy * w + ix] = 1
                    }
                }
            default:
                // Out of focus, close to the eye: a soft disc of dots that travel with it, its rim fuller.
                let r = Int(f.size)
                let r2 = Float(r * r) + 0.5
                for dy in -r...r {
                    for dx in -r...r {
                        let d2 = Float(dx * dx + dy * dy)
                        guard d2 <= r2 else { continue }
                        let ix = x + dx, iy = y + dy
                        guard ix >= 0, iy >= 0, ix < w, iy < h else { continue }
                        // Soft: densest in a ring a little in from the edge, thin at the middle and the rim.
                        let f = d2.squareRoot() / Float(r)
                        let k: Float = 0.12 + 0.38 * max(0, 1 - abs(f - 0.72) / 0.3)
                        if k > thr[((dy + 17) & gm) << 6 | ((dx + 23) & gm)] { px[iy * w + ix] = 1 }
                    }
                }
            }
        }
    }

    func drawLumps(pine p: Int, into canvas: Canvas) {
        for l in lumps where l.pine == p {
            let x = ifloor(l.x) + shift.x, y = ifloor(l.y) + shift.y
            canvas.plot(x, y, 1)
            if l.size > 1 { canvas.plot(x + 1, y, 1); canvas.plot(x, y + 1, 1); canvas.plot(x + 1, y + 1, 1) }
            // A lump falling fast is drawn out a little along its fall.
            let trail = min(3, Int(l.vy / (35 * unit)))
            if trail > 0 { for k in 1...trail { canvas.plot(x, y - k, 1) } }
        }
    }

    func drawPuffs(group: Int16, into canvas: Canvas, visibility: Float) {
        for p in puffs where p.group == group {
            // Each speck goes at its own moment toward the end of its life.
            let fade = p.age / p.life
            let id = Int(p.life.bitPattern & 0xFFFF)
            let mine = Float(Noise.hash(id, 1, 0x9F)) * 0.6 + 0.4
            guard fade < mine else { continue }
            if group == -2, Float(Noise.hash(id, 3, 0x51)) > visibility * 0.9 + 0.1 { continue }
            canvas.plot(ifloor(Double(p.x)) + shift.x, ifloor(Double(p.y)) + shift.y, 1)
        }
    }

    /// The breath, drawn: a small curl of air turning where the pointer is, a few dots trailing behind it.
    func drawBreath(into canvas: Canvas) {
        guard breath.glow > 0 else { return }
        let c = breath.position
        let u = max(0.9, unit)
        // The curl: a turning spiral of dots, tightening inward.
        let n = 14
        for i in 0..<n {
            let order = (Double(i) * 0.618_034).truncatingRemainder(dividingBy: 1)
            guard order < breath.glow else { continue }
            let t = Double(i) / Double(n - 1)
            let a = breath.spin + t * 2.6 * .pi
            let r = (5.2 - 4.2 * t) * u
            canvas.plot(ifloor(c.x + cos(a) * r), ifloor(c.y + sin(a) * r * 0.75), 1, .lighten)
        }
        // Moving, it streams two wavering wisps behind it.
        let v = breath.velocity
        let speed = v.length
        guard speed > 25 * unit, breath.glow > 0.4 else { return }
        let back = v * (-1 / speed), side = back.perpendicular
        let length = min(22, 6 + speed / (14 * unit)) * u
        for wisp in 0..<2 {
            let offset = (wisp == 0 ? -2.2 : 2.6) * u
            var s = 5.0 * u + Double(wisp) * 1.5
            while s < length {
                let wave = sin(s / (3.2 * u) - breath.spin * 1.7 + Double(wisp)) * 1.2 * u
                let p = c + back * s + side * (offset + wave)
                canvas.plot(ifloor(p.x), ifloor(p.y), 1, .lighten)
                s += 2.1 * u
            }
        }
    }
}
