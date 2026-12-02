import Foundation

// The stones: three big ones the garden is composed around, and the pebbles a click sets down. A stone
// is an irregular outline, a steep-sided dome cut into a few tilted facets, and a sprite of its surface
// normals made once. On the sand it is baked into the sand's own fields (so it is shaded, and casts its
// shadow, in the same pass); in the air (being set down, lifted away, or carried by the pointer) it is
// drawn over the picture, a little larger, with its shadow apart from it.

extension SandGarden {
    /// A stone's outline: an ellipse with a few lumps.
    struct Shape {
        var radius: Double
        var a: Double, b: Double, rot: Double
        var lumps: (Double, Double, Double, Double, Double, Double)

        init(radius: Double, rng: inout SplitMix64) {
            self.radius = radius
            let aspect = rng.range(1.0, 1.45)
            a = aspect.squareRoot(); b = 1 / aspect.squareRoot()
            rot = rng.range(0, .pi)
            lumps = (rng.range(0.02, 0.07), rng.range(0, 2 * .pi), rng.range(0.03, 0.08), rng.range(0, 2 * .pi),
                     rng.range(0.01, 0.045), rng.range(0, 2 * .pi))
        }

        var maxRadius: Double { radius * a * 1.2 }

        func outline(_ phi: Double) -> Double {
            let c = cos(phi - rot) / a, s = sin(phi - rot) / b
            let e = 1 / (c * c + s * s).squareRoot()
            return radius * e * (1 + lumps.0 * cos(2 * phi + lumps.1) + lumps.2 * cos(3 * phi + lumps.3)
                + lumps.4 * cos(5 * phi + lumps.5))
        }

        /// Distance outside the outline along the ray from the centre (negative inside). The rings
        /// follow it, so they keep the stone's shape.
        func rho(_ dx: Double, _ dy: Double) -> Double {
            (dx * dx + dy * dy).squareRoot() - outline(atan2(dy, dx))
        }
    }

    /// A stone's surface, rendered once: where it is, its normal (times its albedo) and its albedo at
    /// each pixel. The outermost pixel all round is the dark seam where it meets the sand.
    final class Sprite {
        let half: Int
        let side: Int
        /// 0 outside, 1 inside, 2 inside the narrower crown.
        let mask: [UInt8]
        let nx: [Float], ny: [Float], nz: [Float]
        /// How pale the rock is here, 0 (the seam, a crack) … 1.
        let albedo: [Float]

        init(shape: Shape, pebble: Bool, rng: inout SplitMix64) {
            half = Int(shape.maxRadius.rounded(.up)) + 2
            side = 2 * half + 1
            var mask = [UInt8](repeating: 0, count: side * side)
            var nx = [Float](repeating: 0, count: side * side), ny = nx, nz = nx, alb = nx
            // A few broad planes, each tilting its patch of the dome a little: weathered, not cut.
            var facets: [(x: Double, y: Double, tx: Double, ty: Double)] = []
            for _ in 0..<(pebble ? rng.int(2, 3) : rng.int(3, 5)) {
                let p = Vec2.angle(rng.range(0, 2 * .pi)) * (rng.unit().squareRoot() * 0.75)
                let t = Vec2.angle(rng.range(0, 2 * .pi)) * rng.range(0.18, 0.5)
                facets.append((p.x, p.y, t.x, t.y))
            }
            // A low, rounded dome: most of it leans one way or another, so the light on it turns as
            // the moon goes round instead of resting on a flat top.
            let height = pebble ? rng.range(0.8, 1.0) : rng.range(0.85, 1.1)
            let speckle = rng.next(), mottle = rng.next()
            for sy in 0..<side {
                for sx in 0..<side {
                    let dx = Double(sx - half), dy = Double(sy - half)
                    let r = (dx * dx + dy * dy).squareRoot()
                    let rs = shape.outline(atan2(dy, dx))
                    guard r <= rs + 1 else { continue }
                    let i = sy * side + sx
                    mask[i] = r < 0.7 * rs ? 2 : 1
                    guard r < rs else { continue } // the seam: dark
                    let t = r / rs
                    let qx = dx / rs, qy = dy / rs
                    var best = Double.infinity, second = Double.infinity, tx = 0.0, ty = 0.0
                    for f in facets {
                        let d = (qx - f.x) * (qx - f.x) + (qy - f.y) * (qy - f.y)
                        if d < best { second = best; best = d; tx = f.tx; ty = f.ty } else if d < second { second = d }
                    }
                    let slope = min(3.2, height * t / max(0.2, (1 - t * t).squareRoot()))
                    let vx = (r > 1e-6 ? dx / r : 0) * slope + tx, vy = (r > 1e-6 ? dy / r : 0) * slope + ty
                    let l = (vx * vx + vy * vy + 1).squareRoot()
                    // Granite: a fine speckle over a slow mottle, and hairline cracks between the planes.
                    // (A pebble is pale quartz, so it shows small.)
                    var a = (0.62 + 0.38 * Noise.hash(sx, sy, speckle))
                        * (0.78 + 0.22 * Noise.smooth(Double(sx) * 0.22, Double(sy) * 0.22, seed: mottle))
                        * (pebble ? 1.15 : 1)
                    if second.squareRoot() - best.squareRoot() < 0.035 { a *= 0.5 }
                    nx[i] = Float(vx / l * a); ny[i] = Float(vy / l * a); nz[i] = Float(a / l); alb[i] = Float(a)
                }
            }
            self.mask = mask; self.nx = nx; self.ny = ny; self.nz = nz; albedo = alb
        }

        /// How bright a pixel of rock is under a light, before the pool and the clouds: a little sky
        /// everywhere, and the moon where the surface turns toward it.
        @inline(__always)
        static func lit(_ nx: Float, _ ny: Float, _ nz: Float, _ albedo: Float, _ s: Shading) -> Float {
            let l = nx * s.lx + ny * s.ly + nz * s.lz
            return 0.13 * albedo + max(0, l - 0.22) * 1.6
        }

        /// The mask at an offset from the stone's centre pixel; 0 off the sprite.
        @inline(__always)
        func covers(_ dx: Int, _ dy: Int) -> UInt8 {
            let sx = dx + half, sy = dy + half
            guard sx >= 0, sy >= 0, sx < side, sy < side else { return 0 }
            return mask[sy * side + sx]
        }
    }

    struct Stone {
        enum State { case descending, resting, rising }
        let id: Int
        /// On a pixel centre, so the sprite sits on whole pixels.
        var center: Vec2
        let shape: Shape
        let sprite: Sprite
        let isPebble: Bool
        /// How many rings the rake draws around it.
        let rings: Int
        var state = State.descending
        /// Height above the sand, in "hand heights": 0 resting, 1 held by the pointer, more = out of sight.
        var altitude = 2.6
        var landedAt = 0.0
        /// The last cycle in which the rake ringed it.
        var ringedCycle = 0
        /// Lifted away the next time the rake is at rest.
        var leaving = false
        /// The rake has walked (some of) its rings since the board last smoothed the garden: lifted, it
        /// leaves rings round an empty place for the rake to comb over.
        var touched = false

        var radius: Double { shape.radius }
        var shadowLength: Double { shape.radius * (isPebble ? 0.9 : 0.7) }
    }

    func snapped(_ p: Vec2) -> Vec2 { Vec2(p.x.rounded(.down) + 0.5, p.y.rounded(.down) + 0.5) }

    func makeStone(radius: Double, pebble: Bool, at p: Vec2) -> Stone {
        stoneIDs += 1
        // Pebbles come from the pointer, so they draw on their own generator: picking one up never
        // changes what the rest of the garden does next.
        var r = pebble ? pebbleRNG : rng
        defer { if pebble { pebbleRNG = r } else { rng = r } }
        let shape = Shape(radius: radius, rng: &r)
        let rings = pebble ? r.int(2, 3) : max(3, min(6, Int((radius / unit / 4.2).rounded())))
        return Stone(id: stoneIDs, center: snapped(p), shape: shape,
                     sprite: Sprite(shape: shape, pebble: pebble, rng: &r), isPebble: pebble, rings: rings)
    }

    func makePebble(at p: Vec2) -> Stone {
        makeStone(radius: pebbleRNG.range(6, 8.5) * unit, pebble: true, at: p)
    }

    /// A stone comes to rest: into the sand's fields, with the sand pressed bare just around it.
    func bake(_ s: Stone) {
        let sp = s.sprite, w = sand.width, h = sand.height
        let cx = ifloor(s.center.x), cy = ifloor(s.center.y)
        let reach = sp.half + 3
        for y in span(cy - reach, cy + reach, h) {
            for x in span(cx - reach, cx + reach, w) {
                let i = y * w + x
                let dx = x - cx, dy = y - cy
                if sp.covers(dx, dy) > 0 {
                    let k = (dy + sp.half) * sp.side + dx + sp.half
                    sand.amp[i] = -1 - sp.albedo[k]; sand.nx[i] = sp.nx[k]; sand.ny[i] = sp.ny[k]; sand.phase[i] = sp.nz[k]
                } else if sand.amp[i] >= 0, s.shape.rho(Double(dx), Double(dy)) < 2.2 * unit {
                    sand.amp[i] = 0
                }
            }
        }
        shadeAround(s)
    }

    /// A stone is lifted: the sand where it sat is left bare and flat.
    func unbake(_ s: Stone) {
        let sp = s.sprite, w = sand.width, h = sand.height
        let cx = ifloor(s.center.x), cy = ifloor(s.center.y)
        for sy in 0..<sp.side {
            let y = cy + sy - sp.half
            guard y >= 0, y < h else { continue }
            for sx in 0..<sp.side where sp.mask[sy * sp.side + sx] > 0 {
                let x = cx + sx - sp.half
                guard x >= 0, x < w, sand.amp[y * w + x] < 0 else { continue }
                let i = y * w + x
                sand.amp[i] = 0; sand.phase[i] = 0; sand.nx[i] = 0; sand.ny[i] = 0
            }
        }
        shadeAround(s)
    }

    func shadeAround(_ s: Stone) {
        let reach = s.sprite.half + Int(s.shadowLength) + 4
        let cx = ifloor(s.center.x), cy = ifloor(s.center.y)
        shadeRect(cx - reach, cy - reach, cx + reach, cy + reach)
    }

    /// A stone in the air: drawn over the picture at `center`, `scale` times its size, thinned to
    /// `coverage` (1 = whole), over its shadow `apart` away.
    func drawAloft(_ s: Stone, at center: Vec2, scale: Double, coverage: Float, shadowOffset: Vec2, into canvas: Canvas) {
        let sp = s.sprite
        let ext = Int((Double(sp.half) * scale).rounded(.up)) + 1
        let px = canvas.pixels, w = canvas.width, h = canvas.height
        let inv = 1 / scale
        for pass in 0..<2 {
            let c = pass == 0 ? center + shadowOffset : center
            let cx = ifloor(c.x), cy = ifloor(c.y)
            for y in span(cy - ext, cy + ext, h) {
                let sy = Int(((Double(y) + 0.5 - c.y) * inv).rounded())
                for x in span(cx - ext, cx + ext, w) {
                    let sx = Int(((Double(x) + 0.5 - c.x) * inv).rounded())
                    guard sp.covers(sx, sy) > 0 else { continue }
                    let i = y * w + x
                    if pass == 0 {
                        if sand.still(x + 23, y + 41) < 0.85 * coverage { px[i] = 0 }
                    } else if sand.still(x, y) < coverage {
                        let k = (sy + sp.half) * sp.side + sx + sp.half
                        var v = Sprite.lit(sp.nx[k], sp.ny[k], sp.nz[k], sp.albedo[k], shading)
                        // Held up off the sand, its moonward edge catches the light: a crisp rim.
                        if sp.albedo[k] == 0 || sp.covers(sx - 1, sy) == 0 || sp.covers(sx + 1, sy) == 0
                            || sp.covers(sx, sy - 1) == 0 || sp.covers(sx, sy + 1) == 0 {
                            let r = max(1e-6, Double(sx * sx + sy * sy).squareRoot())
                            let face = Float((Double(sx) * shading.toward.x + Double(sy) * shading.toward.y) / r)
                            v = max(v, 0.35 + 0.75 * face)
                        }
                        px[i] = v > sand.threshold(x, y, shading.grain) ? 1 : 0
                    }
                }
            }
        }
    }
}
