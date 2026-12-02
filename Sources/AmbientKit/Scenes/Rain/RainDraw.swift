import Foundation

// Painting the pane. Everything here writes exact black or white: the mist is dithered against the
// blue-noise grain (which turns over slowly, so no grain of it stays lit), and the drops are drawn as
// hard little lenses on top, on the pixel grid, so every size of drop is one clean glyph. The
// Director's own ordered dither then passes it through untouched.

/// Where a running drop's wet line breaks first as it dries: along each column a slow wobble, so the line
/// goes to dashes, then to beads, then to nothing.
enum RainFilm {
    static let side = 64
    static let breakup: [Float] = {
        var out = [Float](repeating: 0, count: side * side)
        for x in 0..<side {
            for y in 0..<side {
                // Noise down the column that repeats every 64 rows, about five pixels a bead.
                let t = Double(y) * 12 / Double(side)
                let i = Int(t.rounded(.down))
                let a = Noise.hash(i % 12, x, 0xF11A), b = Noise.hash((i + 1) % 12, x, 0xF11A)
                let f = Noise.fade(t - Double(i))
                out[y * side + x] = Float(0.04 + 0.9 * (a + (b - a) * f))
            }
        }
        return out
    }()
}

/// How a drop at some spot is lit: which side the brighter light is on (−1, 0, 1), and how much light
/// is behind it (the misted night at that spot, 0…1): the lamp's halo and the skyline gather in a drop.
struct RainLight {
    var side: Int
    var back: Double
    /// Which way the light is, from the drop (unit length; straight up when it is right overhead).
    var towardX: Double = 0
    var towardY: Double = -1
}

extension RainWindow {
    public func draw(into canvas: Canvas) {
        paintPane(into: canvas)
        paintFallingRain(into: canvas)
        let lamp = lampInScene
        let carLit = carLight
        for b in beads { paint(b, lamp: lamp, car: carLit, into: canvas) }
        for r in runners { paint(r, lamp: lamp, car: carLit, into: canvas) }
        paintCarLamps(into: canvas)
        paintFinger(into: canvas)
    }

    // MARK: The pane: the night, through mist or through clear glass, and the wet lines on it

    func paintPane(into canvas: Canvas) {
        let w = W, h = H
        let side = RainGrain.side
        // This frame's thresholds: the grain slid on by the clock, and scaled by the lamp's flicker.
        let phase = Float((time / RainWindow.grainSeconds).truncatingRemainder(dividingBy: 1))
        let dim = 1 / Float(max(0.05, gain))
        RainGrain.tile.withUnsafeBufferPointer { tile in
            for i in 0..<(side * side) {
                var t = tile[i] + phase
                if t >= 1 { t -= 1 }
                thresholds[i] = t * dim
            }
        }
        let bw = outside.bw
        let out = canvas.pixels.baseAddress!
        let glare = prepareGlare()
        let lightning = Float(flash)
        let swell = Float(self.swell)
        let fside = RainFilm.side
        RainFilm.breakup.withUnsafeBufferPointer { brk in
            for y in 0..<h {
                let c = clarity.baseAddress! + y * w
                let fr = frost.baseAddress! + y * w
                let f = outside.fog.baseAddress! + (y + panIY) * bw + panIX
                let g = outside.halo.baseAddress! + (y + panIY) * bw + panIX
                let s = outside.sharp.baseAddress! + (y + panIY) * bw + panIX
                let t = thresholds.baseAddress! + (y & (side - 1)) * side
                let o = out + y * w
                var x0 = 0
                if lightning > 0.01 {
                    // The sky behind the trees lights up: through clear glass the treeline stands black
                    // against it, through mist the whole pane goes pale.
                    let kc = outside.skyClear.baseAddress! + (y + panIY) * bw + panIX
                    let km = outside.skyMist.baseAddress! + (y + panIY) * bw + panIX
                    let lc = 0.75 * lightning, lm = 0.4 * lightning
                    while x0 < w {
                        let n = min(side, w - x0)
                        for k in 0..<n {
                            let x = x0 + k
                            let cv = min(1, c[x])
                            let fv = f[x] + g[x] * swell + fr[x] + km[x] * lm
                            o[x] = fv + (s[x] + kc[x] * lc - fv) * cv > t[k] ? 1 : 0
                        }
                        x0 += side
                    }
                } else if glare {
                    let gy = glareY[y]
                    let gx = glareX.baseAddress!
                    while x0 < w {
                        let n = min(side, w - x0)
                        for k in 0..<n {
                            let x = x0 + k
                            let cv = min(1, c[x])
                            let fv = f[x] + g[x] * swell + fr[x]
                            let v = fv + (s[x] - fv) * cv + gx[x] * gy * (1 - 0.8 * cv)
                            o[x] = v > t[k] ? 1 : 0
                        }
                        x0 += side
                    }
                } else {
                    while x0 < w {
                        let n = min(side, w - x0)
                        for k in 0..<n {
                            let x = x0 + k
                            let cv = min(1, c[x])
                            let fv = f[x] + g[x] * swell + fr[x]
                            o[x] = fv + (s[x] - fv) * cv > t[k] ? 1 : 0
                        }
                        x0 += side
                    }
                }
                // The wet lines: a fresh one is a clean bright thread with the cleared glass dark either
                // side of it; as it dries it breaks into beads.
                let m = film.baseAddress! + y * w
                let b = brk.baseAddress! + (y & (fside - 1)) * fside
                for x in 0..<w where m[x] > 0 {
                    let v = m[x]
                    if v > b[x & (fside - 1)] { o[x] = 1 }
                    if v > 0.45 {
                        if x > 0, m[x - 1] <= 0 { o[x - 1] = 0 }
                        if x + 1 < w, m[x + 1] <= 0 { o[x + 1] = 0 }
                    }
                }
            }
        }
    }

    /// A passing car's lights flood the mist: a soft bloom that crosses the pane. Returns false when no
    /// car is passing.
    func prepareGlare() -> Bool {
        guard let (center, strength) = carLight, strength > 0.01 else { return false }
        let sx = 0.17 * Double(W), sy = 0.24 * Double(H)
        for x in 0..<W {
            let d = (Double(x) + 0.5 - center.x) / sx
            glareX[x] = Float(0.5 * strength * exp(-d * d))
        }
        for y in 0..<H {
            let d = (Double(y) + 0.5 - center.y) / sy
            glareY[y] = Float(exp(-d * d))
        }
        return true
    }

    /// The car's two headlamps, seen only where the glass is clear.
    func paintCarLamps(into canvas: Canvas) {
        guard let c = car, let (center, _) = carLight else { return }
        let r = 1.7 * unit
        for k in 0..<2 {
            let p = Vec2(center.x + c.direction * Double(k) * 9 * unit, center.y)
            guard clearEnough(p.x, p.y) else { continue }
            canvas.fillDisc(center: p, radius: r, 1)
        }
    }

    @inline(__always)
    func clearEnough(_ x: Double, _ y: Double) -> Bool {
        let ix = ifloor(x), iy = ifloor(y)
        guard ix >= 0, iy >= 0, ix < W, iy < H else { return false }
        return clarity[iy * W + ix] > 0.55
    }

    /// Rain falling through the lamp's light, outside. Through clear glass every streak shows; through the
    /// mist only a heavy shower's, faint and broken, where the halo is neither dark nor blinding.
    func paintFallingRain(into canvas: Canvas) {
        var r = SplitMix64(seed: weatherSeed ^ UInt64(time * 12))
        let lamp = lampInScene
        let count = Int(150 * pow(intensity, 0.6) * areaScale)
        let slant = gust * 0.45
        let ground = outside.groundY - Double(panIY)
        let misty = clamp((intensity - 0.3) * 1.6, 0, 0.85)
        let bw = outside.bw
        let fog = outside.fog.baseAddress!
        for _ in 0..<count {
            let a = r.range(0, 2 * .pi), d = r.unit().squareRoot() * 130 * unit
            let x = lamp.x + cos(a) * d, y = lamp.y + sin(a) * d * 1.25
            let light = exp(-d / (55 * unit)) * (sin(a) > -0.2 ? 1 : 0.45) * gain
            guard r.unit() < light * 1.5, y < ground else { continue }
            let len = Int(r.range(4, 9) * unit)
            let throughMist = r.unit() < misty
            for k in 0..<len {
                let px = x + Double(k) * slant, py = y + Double(k)
                guard py < ground else { break }
                let ix = ifloor(px), iy = ifloor(py)
                guard ix >= 0, iy >= 0, ix < W, iy < H else { continue }
                if clarity[iy * W + ix] > 0.55 {
                    canvas.plot(ix, iy, 1)
                } else if throughMist, k & 1 == 0 {
                    let at = (iy + panIY) * bw + ix + panIX
                    let fv = fog[at] + outside.halo[at] * Float(swell)
                    if fv > 0.1, fv < 0.55 { canvas.plot(ix, iy, 1) }
                }
            }
        }
    }

    // MARK: Drops

    /// How a drop at this spot is lit: which side the brighter light (the lamp, or a passing car) is on,
    /// and how much light the misted night puts behind it there.
    @inline(__always)
    func lighting(atX x: Double, y: Double, lamp: Vec2, car: (center: Vec2, strength: Double)?) -> RainLight {
        let reach = 0.2 * Double(H)
        var dx = lamp.x - x
        var dy = lamp.y - y
        let glow = gain / (1 + (dx * dx + dy * dy) / (reach * reach))
        let ix = clamp(ifloor(x), 0, W - 1), iy = clamp(ifloor(y), 0, H - 1)
        let at = (iy + panIY) * outside.bw + ix + panIX
        var back = (Double(outside.fog[at]) + Double(outside.halo[at]) * swell) * gain
        if let car {
            let cx = car.center.x - x, cy = car.center.y - y
            let sx = 0.17 * Double(W), sy = 0.24 * Double(H)
            let g = 0.5 * car.strength * exp(-(cx * cx) / (sx * sx) - (cy * cy) / (sy * sy))
            if g > 0.6 * glow { dx = cx; dy = cy }
            back += g
        }
        let side = abs(dx) < 0.08 * Double(H) ? 0 : (dx > 0 ? 1 : -1)
        let l = (dx * dx + dy * dy).squareRoot()
        return RainLight(side: side, back: min(1, back), towardX: l > 1 ? dx / l : 0, towardY: l > 1 ? dy / l : -1)
    }

    func paint(_ b: RainBead, lamp: Vec2, car: (center: Vec2, strength: Double)?, into canvas: Canvas) {
        let x = Double(b.x), y = Double(b.y)
        let light = lighting(atX: x, y: y, lamp: lamp, car: car)
        let fresh = b.age < 0.1
        paintLens(at: Vec2(x, y), r: Double(b.r), light: light, shine: Double(b.shine), fresh: fresh,
                  tail: 0, tailX: 0, into: canvas)
        if fresh, b.r >= 1.2 { splash(ifloor(x), ifloor(y), Int(Double(b.r) + 2.5), into: canvas) }
    }

    func paint(_ r: RainRunner, lamp: Vec2, car: (center: Vec2, strength: Double)?, into canvas: Canvas) {
        let light = lighting(atX: r.x, y: r.y, lamp: lamp, car: car)
        let speed = (r.vx * r.vx + r.vy * r.vy).squareRoot()
        let tx = speed > 1 ? -r.vx / speed : 0
        paintLens(at: Vec2(r.x, r.y), r: r.r, light: light, shine: 1, fresh: false,
                  tail: r.tail, tailX: tx, into: canvas)
    }

    /// Four ticks around a drop the rain has just struck.
    func splash(_ ix: Int, _ iy: Int, _ d: Int, into canvas: Canvas) {
        canvas.plot(ix - d, iy - d + 1, 1)
        canvas.plot(ix + d, iy - d + 1, 1)
        canvas.plot(ix - d, iy + d - 1, 1)
        canvas.plot(ix + d, iy + d - 1, 1)
    }

    /// A drop as a lens, drawn as a pixel-art circle (an even width sits on a pixel corner, an odd one on
    /// a pixel's middle), read as water at a glance:
    /// - a black margin parts it from the mist, and a crisp bright rim rings it;
    /// - its belly is dark — the night behind it, turned over, is mostly road and trees — but along the
    ///   bottom the low glow of the sky behind gathers in a bright crescent, thicker the more light there
    ///   is, leaning away from the lamp; in front of the lamp's glow the lower belly fills with that light;
    /// - a highlight on its upper side, toward the lamp, a pixel in from the rim;
    /// - and a large one holds the lamp itself, tiny and upside down: a glint on the side AWAY from the
    ///   lamp (a lens turns the world over), which moves round the drop as the drop moves past the lamp.
    /// A running drop's body tapers up into a bright thread.
    func paintLens(at p: Vec2, r rawR: Double, light: RainLight, shine: Double, fresh: Bool,
                   tail: Double, tailX: Double, into canvas: Canvas) {
        let w = W, h = H
        let px = canvas.pixels.baseAddress!
        let diameter = Int((2 * rawR).rounded())
        let back = light.back
        let ix = ifloor(p.x), iy = ifloor(p.y)
        if diameter <= 2 {
            // A speck: it clears a fleck of mist, and where there is light behind it, it glints.
            let lit = fresh || back > 0.10 + 0.30 * shine
            canvas.plot(ix - 1, iy, 0)
            canvas.plot(ix + 1, iy, 0)
            canvas.plot(ix, iy - 1, 0)
            canvas.plot(ix, iy + 1, 0)
            canvas.plot(ix, iy, lit ? 1 : 0)
            return
        }
        if diameter == 3, tail <= 0.5 {
            // The smallest bead, in a black margin: a dark middle cupped by the light it gathers below,
            // closed over the top only where there is light behind it (in the dark it is a glint, not a
            // ring, so a pane of them reads as water, never as grain).
            for (dx, dy) in [(-1, -1), (1, -1), (-1, 1), (1, 1), (-2, 0), (2, 0), (0, -2), (0, 2), (0, -1)] {
                canvas.plot(ix + dx, iy + dy, 0)
            }
            canvas.plot(ix, iy, 0)
            canvas.plot(ix - 1, iy, 1)
            canvas.plot(ix + 1, iy, 1)
            canvas.plot(ix, iy + 1, 1)
            if fresh || back > 0.08 + 0.2 * shine { canvas.plot(ix, iy - 1, 1) }
            return
        }
        let r = Double(diameter) / 2
        let side = Double(light.side)
        // The crescent's middle: straight down, leaning away from the lamp.
        let lean = -side * 0.3
        let cn = 1 / (1 + lean * lean).squareRoot()
        let cx = lean * cn, cy = cn
        // The highlight's direction: up, leaning toward the lamp.
        let hn = 1 / (1 + 0.7 * 0.7 * side * side).squareRoot()
        let hx = side * 0.7 * hn, hy = -hn
        // The crescent: how far round it reaches (the cosine of its half-angle), and how thick it is at
        // the bottom (a 4-wide bead's bottom row; two rows from 6 wide; more in front of light).
        let cosReach = 0.15
        let lightBehind = clamp((back - 0.12) / 0.5, 0, 1)
        let thick = diameter == 4 ? 1.7 : min(0.45 * r + 0.4, 1.2 + 0.18 * r + 1.4 * lightBehind)
        let margin = 1.2
        let span = tail > 0.5 ? tail : 0
        let tx = tailX, ty = -(1 - min(0.9, tailX * tailX)).squareRoot()
        let ox = diameter % 2 == 0 ? p.x.rounded() : Double(ix) + 0.5
        let oy = diameter % 2 == 0 ? p.y.rounded() : Double(iy) + 0.5
        let ex = ox + tx * span, ey = oy + ty * span
        let fill = Float(min(0.7, max(0, back - 0.16) * 2.2))
        let grain = thresholds.baseAddress!
        let gs = RainGrain.side, gm = RainGrain.side - 1
        let pad = r + margin + 1
        let x0 = max(0, ifloor(min(ox, ex) - pad)), x1 = min(w - 1, ifloor(max(ox, ex) + pad))
        let y0 = max(0, ifloor(min(oy, ey) - pad)), y1 = min(h - 1, ifloor(max(oy, ey) + pad))
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 {
            let dy0 = Double(y) + 0.5 - oy
            for x in x0...x1 {
                let dx0 = Double(x) + 0.5 - ox
                let d2 = dx0 * dx0 + dy0 * dy0
                // Up the tail the body narrows to a thread; its flanks catch the light as the rim does.
                if span > 0, dy0 < 0, d2 > r * r {
                    let along = clamp((dx0 * tx + dy0 * ty) / span, 0, 1)
                    let ax = dx0 - tx * span * along, ay = dy0 - ty * span * along
                    let across = (ax * ax + ay * ay).squareRoot()
                    let half = 0.5 + (r - 0.5) * pow(1 - along, 1.8)
                    if along > 0, across <= half + margin * (1 - along) * 0.8 {
                        px[y * w + x] = across < 0.55 || (across > half - 1 && across <= half) ? 1 : 0
                        continue
                    }
                }
                let outer = r + margin
                guard d2 <= outer * outer else { continue }
                var v: Float = 0
                if d2 <= r * r {
                    let d = d2.squareRoot()
                    let cosT = d > 1e-6 ? (dx0 * cx + dy0 * cy) / d : 0
                    if d > r - 1 {
                        v = 1
                    } else if cosT > cosReach, r - d < thick * ((cosT - cosReach) / (1 - cosReach)).squareRoot() {
                        v = 1
                    } else if fill > 0, dy0 > -0.25 * r,
                              fill * Float(0.5 + 0.5 * dy0 / r) > grain[(y & gm) * gs + (x & gm)] {
                        // In front of the lamp's halo the lower belly fills with the light it gathers.
                        v = 1
                    }
                }
                px[y * w + x] = v
            }
        }
        guard diameter >= 5, fill < 0.5 else { return }
        // The highlight: a point of the lamp on the drop's skin, on the upper side, a dark pixel in from
        // the rim; a big drop's is two pixels.
        let k = max(0.7, r - 2.2)
        let gx = ifloor(ox + hx * k), gy = ifloor(oy + hy * k)
        canvas.plot(gx, gy, 1)
        if diameter >= 8 { canvas.plot(gx + (light.side >= 0 ? -1 : 1), gy, 1) }
        if diameter >= 10 { canvas.plot(gx, gy + 1, 1) }
        // The lamp seen through it, upside down and swapped side for side: a glint across the belly from
        // the light, stepped in toward the middle until it sits in the dark, clear of rim and crescent.
        guard diameter >= 7, span < 0.5 else { return }
        var qx = ox - light.towardX * 0.5 * r, qy = oy - light.towardY * 0.5 * r
        for _ in 0..<4 {
            let jx = ifloor(qx), jy = ifloor(qy)
            if canvas.value(jx, jy) == 0, canvas.value(jx, jy + 1) == 0, canvas.value(jx, jy - 1) == 0,
               canvas.value(jx - 1, jy) == 0, canvas.value(jx + 1, jy) == 0, abs(jx - gx) + abs(jy - gy) > 2 {
                canvas.plot(jx, jy, 1)
                break
            }
            qx += (ox - qx) * 0.4
            qy += (oy - qy) * 0.4
        }
    }

    // MARK: The fingertip and the tap

    /// The pointer's stand-in: the print of a fingertip on the glass, while it moves and a moment after.
    func paintFinger(into canvas: Canvas) {
        for t in taps {
            let e = t.age / 0.45
            let radius = (4 + 20 * e) * unit
            let steps = max(12, Int(2 * .pi * radius * 1.4))
            for k in 0..<steps where e < 0.5 || k % 2 == 0 {
                let a = Double(k) / Double(steps) * 2 * .pi
                canvas.plot(ifloor(t.center.x + radius * cos(a)), ifloor(t.center.y + radius * sin(a)), 1)
            }
        }
        guard let p = finger, sinceMove < 1.5 else { return }
        let rx = fingerRadius * 0.82, ry = fingerRadius
        let steps = max(16, Int(2 * .pi * ry * 1.6))
        var last = (Int.min, Int.min)
        var n = 0
        for k in 0..<steps {
            let a = Double(k) / Double(steps) * 2 * .pi
            let q = (ifloor(p.x + rx * cos(a)), ifloor(p.y + ry * sin(a)))
            if q == last { continue }
            last = q
            n += 1
            // Lifting off: the print breaks up before it goes.
            if sinceMove > 0.9, n % 2 == 0 { continue }
            if sinceMove > 1.25, n % 4 != 1 { continue }
            canvas.plot(q.0, q.1, 1)
        }
    }
}
