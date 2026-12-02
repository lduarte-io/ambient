import Foundation

// The life in it. Far off on the ridge a cabin keeps a lamp in its window, smoke going up from the chimney
// and leaning with the wind; the lamp goes out for a while now and then, and comes back. Now and again a
// hare or a fox crosses the open snow in front of the stand: the hare in hops, stopping to sit up and
// listen; the fox at a trot, stopping to listen too, and sometimes leaping to dive nose-first after a
// mouse under the snow. Both leave tracks, and the falling snow fills them in.

extension SnowPines {
    struct Cabin {
        let x: Int, y: Int
        let w: Int, wall: Int, roof: Int
        let window: Int
        var lampOn: Bool
        var lampLeft: Double
        /// The firelight this instant, 0…1.
        var flicker = 1.0
        var smokeDebt = 0.0

        init(x: Int, y: Int, unit: Double, rng: inout SplitMix64) {
            self.x = x
            self.y = y
            w = max(11, Int((14 * unit).rounded()))
            wall = max(5, Int((6.5 * unit).rounded()))
            roof = max(4, Int((5.5 * unit).rounded()))
            window = max(2, Int((2.2 * unit).rounded()))
            lampOn = rng.chance(0.85)
            lampLeft = lampOn ? rng.range(200, 700) : rng.range(60, 200)
        }

        /// The chimney's top (land coordinates), where the smoke comes from.
        var chimney: Vec2 { Vec2(Double(x + w / 4), Double(y - wall - roof - 2)) }

        mutating func update(dt: Double, rng: inout SplitMix64) {
            lampLeft -= dt
            if lampLeft <= 0 {
                lampOn.toggle()
                lampLeft = lampOn ? rng.range(360, 840) : rng.range(90, 300)
            }
            // Firelight: mostly steady, now and then a dip.
            flicker = rng.chance(0.07) ? rng.range(0.3, 0.7) : 1
        }

        /// The cabin: dark walls against the snow, a snow-laden roof, the lit window (and the lamplight it
        /// throws on the snow below), a chimney.
        func draw(into canvas: Canvas, shift: (x: Int, y: Int), thresholds: UnsafeMutableBufferPointer<Float>,
                  roofLight: Float, visibility: Float) {
            let thr = thresholds.baseAddress!
            let gm = Grain.mask
            let left = x - w / 2 + shift.x, base = y + shift.y
            func put(_ px: Int, _ py: Int, _ v: Float) {
                guard px >= 0, py >= 0, px < canvas.width, py < canvas.height else { return }
                canvas.pixels[py * canvas.width + px] = v > thr[((py - shift.y) & gm) << 6 | ((px - shift.x) & gm)] ? 1 : 0
            }
            // Walls, and a little snow banked against them.
            for py in (base - wall)..<base {
                for px in left..<(left + w) { put(px, py, 0) }
            }
            for px in (left - 2)...(left + w + 1) {
                let edge = px < left || px >= left + w
                put(px, base - (edge ? 0 : 1), roofLight * 0.55)
            }
            // The roof: two slopes meeting at the ridge, overhanging the walls, thick with snow — its outline
            // a clean line, the snow on its face a little sparser, the eaves' shadow under it dark.
            let eave = 2
            let mid = left + w / 2, odd = w % 2 == 0 ? 1 : 0
            for k in 0...roof {
                let py = base - wall - k
                let reach = (w / 2 + eave) - (k * (w / 2 + eave)) / max(1, roof + 1)
                let a = mid - reach, b = mid + reach - odd
                guard a <= b else { continue }
                for px in a...b {
                    let edge = k == roof || px <= a + 1 || px >= b - 1
                    put(px, py, k == 0 ? 0 : edge ? roofLight * 1.15 : roofLight * 0.72)
                }
            }
            // The chimney stands through the roof, a cap of snow on it.
            let ch = chimney
            let cx = Int(ch.x) + shift.x
            for py in (Int(ch.y) + shift.y)...(base - wall - roof / 2) { put(cx, py, 0); put(cx + 1, py, 0) }
            put(cx, Int(ch.y) + shift.y - 1, roofLight * 1.1)
            put(cx + 1, Int(ch.y) + shift.y - 1, roofLight * 1.1)
            // The window, lamplit, and its light on the snow below.
            let wx = left + w - 2 - window - w / 6, wy = base - wall + 2
            let lit = lampOn ? Float(flicker) * (0.25 + 0.75 * visibility) : 0
            for py in wy..<(wy + window) {
                for px in wx..<(wx + window) {
                    guard px >= 0, py >= 0, px < canvas.width, py < canvas.height else { continue }
                    canvas.pixels[py * canvas.width + px] = lit > 0.2 ? 1 : 0
                }
            }
            if lit > 0.2 {
                let reach = Int(7 * Double(window))
                for d in 1...reach {
                    let py = base + d / 3
                    let half = 1 + d / 2
                    for px in (wx + window / 2 - half)...(wx + window / 2 + half) {
                        let f = 1 - Float(d) / Float(reach)
                        put(px, py, 0.55 * lit * f * f * (1 - Float(abs(px - wx - window / 2)) / Float(half + 1)))
                    }
                }
            }
        }
    }

    /// A footprint in the snow (land coordinates), filling in as the snow falls.
    struct Print {
        var x: Float, y: Float
        /// Pixels wide.
        var wide: Int8
        /// 0 fresh … 1 gone.
        var fill: Float
        /// When in its filling it goes (each print fades at its own moment).
        let goes: Float
    }

    struct Visitor {
        enum Kind { case hare, fox }
        enum Act: Equatable { case go, pause, sit, listen, crouch, leap, buried }
        let kind: Kind
        /// Its feet, land coordinates; the way it is heading (+1 right).
        var x: Double, y: Double
        let dir: Double
        var act: Act = .go
        var actLeft = 0.0
        var actLength = 1.0
        /// Within a hop or a stride: 0…1.
        var gait = 0.0
        /// How far off the snow it is (a hop, a leap).
        var lift = 0.0
        let laneSeed: UInt64
        let laneY: Double
        var travelled = 0.0
        var nextPrint = 0.0
        var flip = false
        var pounced = false
        /// A fox that has heard a mouse: its listening ends in a pounce.
        var stalking = false
        /// Whether its head is turned to look back the way it came.
        var lookBack = false

        init(kind: Kind, from x: Double, dir: Double, laneY: Double, seed: UInt64) {
            self.kind = kind
            self.x = x
            self.dir = dir
            self.laneY = laneY
            y = laneY
            laneSeed = seed
        }

        var speed: Double { kind == .hare ? 34 : 15 }
    }
}

extension SnowPines {
    /// A visitor's shapes, laid down before it is drawn: 0 nothing · 1 body · 2 white · 4 a dark detail.
    final class SpriteMask {
        static let w = 76, h = 46
        private var cells = [UInt8](repeating: 0, count: w * h)
        private(set) var ox = 0, oy = 0

        func reset(originX: Int, originY: Int) {
            cells.withUnsafeMutableBufferPointer { $0.update(repeating: 0) }
            ox = originX
            oy = originY
        }

        @inline(__always) func mark(_ x: Int, _ y: Int, _ code: UInt8) {
            let mx = x - ox, my = y - oy
            guard mx >= 1, my >= 1, mx < SpriteMask.w - 1, my < SpriteMask.h - 1 else { return }
            let i = my * SpriteMask.w + mx
            if code > cells[i] { cells[i] = code }
        }

        func dot(_ x: Double, _ y: Double, _ code: UInt8) { mark(ifloor(x), ifloor(y), code) }

        func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ code: UInt8) {
            let x0 = ifloor(cx - rx - 1), x1 = ifloor(cx + rx + 1), y0 = ifloor(cy - ry - 1), y1 = ifloor(cy + ry + 1)
            for iy in y0...y1 {
                for ix in x0...x1 {
                    let ex = (Double(ix) + 0.5 - cx) / rx, ey = (Double(iy) + 0.5 - cy) / ry
                    if ex * ex + ey * ey <= 1 { mark(ix, iy, code) }
                }
            }
        }

        func line(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double, _ code: UInt8) {
            let n = max(1, Int(max(abs(bx - ax), abs(by - ay)) * 1.5))
            for k in 0...n {
                let t = Double(k) / Double(n)
                dot(ax + (bx - ax) * t, ay + (by - ay) * t, code)
            }
        }

        /// Onto the canvas: a black halo round the whole, white parts lit, dark details dark, and the body
        /// either dark with its outline lit (`outlined`) or dark throughout.
        func compose(into canvas: Canvas, outlined: Bool) {
            let w = SpriteMask.w
            let cw = canvas.width, ch = canvas.height
            let px = canvas.pixels.baseAddress!
            cells.withUnsafeBufferPointer { c in
                for my in 1..<(SpriteMask.h - 1) {
                    let y = oy + my
                    guard y >= 0, y < ch else { continue }
                    for mx in 1..<(w - 1) {
                        let x = ox + mx
                        guard x >= 0, x < cw else { continue }
                        let i = my * w + mx
                        let v = c[i]
                        if v == 0 {
                            let near = c[i - 1] | c[i + 1] | c[i - w] | c[i + w] | c[i - w - 1] | c[i - w + 1] | c[i + w - 1] | c[i + w + 1]
                            if near != 0 { px[y * cw + x] = 0 }
                        } else if v == 1 {
                            let edge = c[i - 1] == 0 || c[i + 1] == 0 || c[i - w] == 0 || c[i + w] == 0
                            // Inside the outline, a sparse fur of dots that travel with the animal.
                            let fur = (mx + 2 * my) % 4 == 0 && my % 2 == 0
                            px[y * cw + x] = outlined && (edge || fur) ? 1 : 0
                        } else {
                            px[y * cw + x] = v == 2 ? 1 : 0
                        }
                    }
                }
            }
        }
    }
}

extension SnowPines {
    // MARK: Visitors: who comes, and how they go

    func updateVisitors(_ dt: Double) {
        nextVisitor -= dt
        if visitor == nil, nextVisitor <= 0 {
            let fromLeft = rng.chance(0.5)
            let kind: Visitor.Kind = rng.chance(0.58) ? .hare : .fox
            let lane = land.laneY + rng.range(-0.035, 0.035) * Double(H)
            visitor = Visitor(kind: kind, from: fromLeft ? -24 * unit : Double(W) + 24 * unit,
                              dir: fromLeft ? 1 : -1, laneY: lane, seed: rng.next())
            visitor?.actLeft = 0
            nextVisitor = rng.range(170, 420)
        }
        if var v = visitor {
            step(&v, dt)
            if v.x < -40 * unit || v.x > Double(W) + 40 * unit { visitor = nil } else { visitor = v }
        }
        // The snow fills the tracks.
        let fillRate = Float(dt * (0.0025 + 0.012 * weather.snowfall))
        var i = prints.count - 1
        while i >= 0 {
            prints[i].fill += fillRate
            if prints[i].fill >= prints[i].goes {
                prints.swapAt(i, prints.count - 1)
                prints.removeLast()
            }
            i -= 1
        }
    }

    private func step(_ v: inout Visitor, _ dt: Double) {
        v.actLeft -= dt
        let u = unit
        switch v.kind {
        case .hare:
            switch v.act {
            case .go:
                // A hop: off the snow and down again a little way on.
                v.gait += dt / 0.32
                v.lift = sin(.pi * min(1, v.gait)) * 4 * u
                v.x += v.dir * v.speed * u * dt
                if v.gait >= 1 {
                    v.gait = 0
                    v.lift = 0
                    hareLands(v)
                    let r = rng.unit()
                    if r < 0.08 { v.act = .sit; v.actLength = rng.range(2.5, 6); v.lookBack = rng.chance(0.4) }
                    else if r < 0.55 { v.act = .pause; v.actLength = rng.range(0.15, 0.7) }
                    v.actLeft = v.actLength
                }
            case .pause, .sit:
                if v.actLeft <= 0 { v.act = .go; v.lookBack = false }
            default:
                v.act = .go
            }
        case .fox:
            switch v.act {
            case .go:
                v.gait += dt * 2.6
                if v.gait >= 1 { v.gait -= 1 }
                let d = v.speed * u * dt
                v.x += v.dir * d
                v.nextPrint -= d
                if v.nextPrint <= 0 {
                    v.nextPrint = 4.2 * u
                    v.flip.toggle()
                    addPrint(x: v.x + v.dir * 2 * u, y: v.y + (v.flip ? 0.6 : -0.6) * u, wide: 1)
                }
                if v.actLeft <= 0 {
                    let r = rng.unit()
                    if !v.pounced, r < 0.45, v.travelled > 0.3 * Double(W) {
                        // It has heard something under the snow.
                        v.act = .listen; v.stalking = true; v.pounced = true; v.lookBack = false
                        v.actLength = rng.range(1.6, 2.6)
                    } else if r < 0.6 {
                        v.act = .listen; v.lookBack = rng.chance(0.3)
                        v.actLength = rng.range(1.5, 4)
                    } else {
                        v.actLength = rng.range(2, 6)
                    }
                    v.actLeft = v.actLength
                }
            case .listen:
                if v.actLeft <= 0 {
                    if v.stalking {
                        v.stalking = false
                        v.act = .crouch; v.actLength = 0.8
                    } else {
                        v.act = .go; v.actLength = rng.range(2, 6)
                    }
                    v.lookBack = false
                    v.actLeft = v.actLength
                }
            case .crouch:
                if v.actLeft <= 0 { v.act = .leap; v.actLength = 0.6; v.actLeft = 0.6; v.gait = 0 }
            case .leap:
                v.gait = min(1, 1 - v.actLeft / v.actLength)
                v.lift = sin(.pi * v.gait) * 13 * u
                v.x += v.dir * 26 * u * dt
                if v.actLeft <= 0 {
                    v.lift = 0
                    v.act = .buried
                    v.actLength = rng.range(1.0, 1.6)
                    v.actLeft = v.actLength
                    addPrint(x: v.x + v.dir * 3 * u, y: v.y, wide: 3)
                    addPrint(x: v.x + v.dir * 3 * u, y: v.y + 1, wide: 2)
                    burst(at: Vec2(v.x + v.dir * 3 * u, v.y - 1), count: 14, spread: 7 * u, group: -1)
                }
            case .buried:
                if v.actLeft <= 0 {
                    v.act = .go; v.actLength = rng.range(3, 6); v.actLeft = v.actLength; v.lookBack = false
                    burst(at: Vec2(v.x, v.y - 3), count: 8, spread: 5 * u, group: -1)
                }
            default:
                v.act = .go
            }
        }
        if v.act == .go || v.act == .leap {
            v.travelled += v.speed * u * dt
            let target = v.laneY + 5 * u * Noise.wander(v.travelled / (90 * u), seed: v.laneSeed)
            v.y += (target - v.y) * approach(dt, 1.2)
        }
    }

    private func hareLands(_ v: Visitor) {
        // Hind feet side by side, landed ahead of the fore feet: the hare's Y.
        let s = unit
        addPrint(x: v.x + v.dir * 2.5 * s, y: v.y - 1.0 * s, wide: 2)
        addPrint(x: v.x + v.dir * 2.5 * s, y: v.y + 1.0 * s, wide: 2)
        addPrint(x: v.x - v.dir * 1.5 * s, y: v.y + 0.2 * s, wide: 1)
        addPrint(x: v.x - v.dir * 3.5 * s, y: v.y + 0.6 * s, wide: 1)
    }

    func addPrint(x: Double, y: Double, wide: Int8) {
        guard prints.count < SnowPines.printCap else { return }
        prints.append(Print(x: Float(x), y: Float(y), wide: wide, fill: 0, goes: Float(rng.range(0.55, 1))))
    }

    // MARK: Drawing

    /// The tracks: each print a dark notch with its far rim catching the light.
    func drawPrints(into canvas: Canvas, rim: Float) {
        let w = W, h = H
        let px = canvas.pixels.baseAddress!
        for p in prints {
            let x0 = Int(p.x.rounded(.down)) + shift.x, y0 = Int(p.y.rounded(.down)) + shift.y
            guard y0 >= 1, y0 < h, x0 >= 0, x0 + Int(p.wide) <= w else { continue }
            let fresh = p.fill / p.goes
            for k in 0..<Int(p.wide) {
                px[y0 * w + x0 + k] = 0
                if fresh < 0.75 || k == 0 { px[(y0 - 1) * w + x0 + k] = rim > 0.25 || fresh < 0.4 ? 1 : 0 }
            }
        }
    }

    /// The visitor in hard pixels: a white hare with black ear tips, or a dark fox drawn round in light,
    /// its chest and the tip of its tail white. Its shapes are laid into a small mask first, so it is drawn
    /// as one animal: a black halo round the whole of it parts the snow's dots, and the fox's outline is
    /// the outline of all of it (legs and ears are lines of light).
    func drawVisitor(into canvas: Canvas) {
        guard let v = visitor else { return }
        let s = max(1.2, unit * 1.5)
        let fx = v.x + Double(shift.x), fy = v.y + Double(shift.y) - v.lift
        let d = v.dir
        let m = sprite
        m.reset(originX: ifloor(fx) - SpriteMask.w / 2, originY: ifloor(fy) - SpriteMask.h + 8)
        let body: UInt8 = 1, white: UInt8 = 2, dark: UInt8 = 4

        switch v.kind {
        case .hare:
            let hop = v.act == .go ? sin(.pi * v.gait) : 0
            if v.act == .sit {
                // Sitting up, ears high, listening.
                m.ellipse(fx, fy - 3.6 * s, 2.6 * s, 3.4 * s, white)
                m.ellipse(fx + d * 1.2 * s, fy - 7.6 * s, 1.8 * s, 1.6 * s, white)
                let hx = fx + d * (v.lookBack ? -0.2 : 1.0) * s
                m.line(hx, fy - 9 * s, hx - d * 0.6 * s, fy - 13.5 * s, white)
                m.line(hx + d * 1.1 * s, fy - 9 * s, hx + d * 0.9 * s, fy - 13.2 * s, white)
                m.dot(hx - d * 0.6 * s, fy - 13.5 * s, dark)
                m.dot(hx + d * 0.9 * s, fy - 13.2 * s, dark)
                m.dot(fx + d * (v.lookBack ? 0.2 : 2.0) * s, fy - 7.9 * s, dark)
            } else {
                let stretch = 1 + 0.3 * hop
                m.ellipse(fx, fy - 2.6 * s, 3.8 * s * stretch, 2.4 * s / stretch, white)
                m.ellipse(fx + d * 3.6 * s * stretch, fy - 3.9 * s, 1.8 * s, 1.6 * s, white)
                // Ears laid back along the spine, black-tipped.
                let ex = fx + d * 3.3 * s * stretch
                m.line(ex, fy - 4.9 * s, ex - d * 3.3 * s, fy - 7.4 * s, white)
                m.line(ex + d * 0.8 * s, fy - 5.0 * s, ex - d * 2.4 * s, fy - 7.6 * s, white)
                m.dot(ex - d * 3.3 * s, fy - 7.4 * s, dark)
                m.dot(ex - d * 2.4 * s, fy - 7.6 * s, dark)
                m.dot(fx + d * 4.4 * s * stretch, fy - 4.2 * s, dark)
                // Feet stretched out fore and aft mid-hop.
                if hop > 0.3 {
                    m.line(fx + d * 2.5 * s, fy - 1.2 * s, fx + d * 5.5 * s, fy + 0.5 * s, white)
                    m.line(fx - d * 2.5 * s, fy - 1.5 * s, fx - d * 6.2 * s, fy - 0.2 * s, white)
                }
            }
            m.compose(into: canvas, outlined: false)
        case .fox:
            let bury = v.act == .buried
            let crouch = v.act == .crouch ? 1.4 * s : 0
            let by = fy - 4.6 * s + crouch
            let tilt = v.act == .leap ? (v.gait - 0.5) * 2 : bury ? 1.6 : 0
            // Tail: long and full, its tip white.
            for k in 0...9 {
                let t = Double(k) / 9
                let tx = fx - d * (4.6 + 7.4 * t) * s, ty = by + (0.4 + 1.8 * t * t - 2.2 * tilt * t) * s
                let r = (0.8 + 1.25 * sin(.pi * min(1, 0.1 + t))) * s
                m.ellipse(tx, ty, r, r * 0.85, k >= 8 ? white : body)
            }
            if !bury {
                // Legs, swinging with the trot.
                let swing = v.act == .go ? sin(2 * .pi * v.gait) * 1.4 * s : 0
                let toe = fy - (v.lift > 0 ? 1.5 * s : 0)
                for end in 0..<2 {
                    let ph: Double = end == 0 ? 1 : -1
                    let hx = fx + d * 3.6 * ph * s
                    m.line(hx, by + 1.2 * s, hx + d * swing * ph, toe, body)
                    m.line(hx - d * 1.6 * s, by + 1.2 * s, hx - d * 1.6 * s - d * swing * ph, toe, body)
                }
            }
            m.ellipse(fx, by - tilt * 1.2 * s, 5.4 * s, 2.2 * s, body)
            if !bury {
                let hx = fx + d * 6.6 * s, hy = by - 1.3 * s - (v.act == .listen ? 0.8 * s : 0) - tilt * 2.6 * s
                m.ellipse(hx, hy, 1.9 * s, 1.7 * s, body)
                // Ears, the snout (or a look back over its shoulder), the white chest, the eye.
                let look = v.lookBack ? -1.0 : 1.0
                m.line(hx - d * 0.7 * s, hy - 1.2 * s, hx - d * 1.0 * s, hy - 3.6 * s, body)
                m.line(hx + d * 0.6 * s, hy - 1.2 * s, hx + d * 0.4 * s, hy - 3.6 * s, body)
                // The snout: a narrowing wedge.
                for k in 0...4 {
                    let t = Double(k) / 4
                    m.ellipse(hx + d * look * (1.2 + 2.2 * t) * s, hy + (0.3 + 0.5 * t) * s, (0.9 - 0.5 * t) * s, (0.9 - 0.5 * t) * s, body)
                }
                m.ellipse(fx + d * 4.6 * s, by + 0.4 * s, 1.1 * s, 1.3 * s, white)
                m.dot(hx + d * look * 0.6 * s, hy - 0.4 * s, dark)
            } else {
                // Head and shoulders down in the snow: only the hindquarters and tail show, and the snow
                // thrown up round the hole.
                m.line(fx + d * 3 * s, fy - 1 * s, fx + d * 7 * s, fy - 1 * s, white)
            }
            m.compose(into: canvas, outlined: true)
        }
    }

    // MARK: Smoke

    func updateSmoke(_ dt: Double) {
        guard cabin.lampOn else { return }
        cabin.smokeDebt += dt / 0.45
        while cabin.smokeDebt >= 1 {
            cabin.smokeDebt -= 1
            guard puffs.count < SnowPines.puffCap else { break }
            let c = cabin.chimney
            puffs.append(Puff(x: Float(c.x + fxRNG.range(-0.5, 1.5)), y: Float(c.y), vx: Float(fxRNG.range(-1, 1) * unit),
                              vy: Float(-fxRNG.range(4, 6.5) * unit), age: 0, life: Float(fxRNG.range(9, 15)),
                              group: -2, carry: 0.35))
        }
    }
}
