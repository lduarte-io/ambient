import Foundation

// Fog, as pixel art: BANKS, not noise. Three banks stand on the far water behind the headland — a low one
// lying on the horizon, a taller one behind it, a far wall behind that in the thickest fog — each a flat
// fill with a billowing top and an ordered-dither fringe, drifting along the horizon at its own pace,
// rising as the fog comes in and sinking as it thins; their skirts dither out over the far water. The far
// wall is a darker tone than the nearer banks, so a nearer bank's pale rim lies on a real edge — a lit top
// against the bank behind it or the sky — and never runs as a line through a bank of its own tone. The
// tower and the headland are painted after them, so they always stand crisp in front (a thick bank behind
// the tower is what makes it read). In front, low lenses of mist drift over the near water, bigger and
// quicker the nearer they lie. The beam's tables light whatever fog it passes through.

final class CoastFog {
    struct Bank {
        /// The bank's foot, rows above the horizon (design pixels); how tall it stands at full fog.
        var base: Double
        var height: Double
        /// It appears once the fog is this thick.
        var from: Double
        var speed: Double
        var stretch: Double
        /// Its body's ink, and its rim's (none: no rim).
        var body: UInt8
        var rim: UInt8?
        var drift = 0.0
    }

    /// A lens of mist low over the near water: thickest in its middle, a lumpy top, a flatter underside.
    struct Wisp {
        /// Its row, as a fraction of the sea's height below the horizon (nearer = lower = bigger).
        var row: Double
        var length: Double
        var thick: Double
        var speed: Double
        /// It shows once the fog is this thick.
        var from: Double
        var x: Double
        var lump: Double
    }

    let cam: CoastCamera
    static let period = 1024
    /// A billowing profile, 0 … 1, periodic: rounded heads of several sizes with sharp valleys between.
    let profile: [Float]
    var banks: [Bank]
    var wisps: [Wisp] = []
    var rng: SplitMix64
    // Scratch, reused every frame: a bank's top per column, and whether its rim shows there.
    private var tops: [Int32]
    private var rimOK: [Bool]

    init(cam: CoastCamera, seed: UInt64) {
        self.cam = cam
        var rng = SplitMix64(seed: seed)
        var p = [Float](repeating: 0, count: Self.period)
        var ph = [Double]()
        for _ in 0..<4 { ph.append(rng.range(0, 2 * .pi)) }
        for k in 0..<Self.period {
            let x = Double(k) / Double(Self.period) * .pi
            let v = 0.46 * abs(sin(x * 3 + ph[0])) + 0.28 * abs(sin(x * 7 + ph[1]))
                + 0.17 * abs(sin(x * 17 + ph[2])) + 0.09 * abs(sin(x * 41 + ph[3]))
            p[k] = Float(v)
        }
        profile = p
        banks = [
            Bank(base: 26, height: 86, from: 0.5, speed: 1.1, stretch: 0.55, body: CoastInk.fog0, rim: nil),
            Bank(base: 9, height: 50, from: 0.22, speed: 2.0, stretch: 0.8, body: CoastInk.fog1, rim: CoastInk.fog2),
            Bank(base: -3, height: 26, from: 0.02, speed: 3.4, stretch: 1.25, body: CoastInk.fog1, rim: CoastInk.fog2),
        ]
        for i in banks.indices { banks[i].drift = rng.range(0, 1024) }
        let u = cam.unit, W = Double(cam.width)
        for k in 0..<6 {
            let row = 0.14 + 0.13 * Double(k) + rng.range(-0.04, 0.04)
            let near = 0.45 + row
            let length = rng.range(70, 170) * u * near
            wisps.append(Wisp(row: row, length: length, thick: rng.range(4, 7) * u * near,
                              speed: rng.range(2.5, 6) * u * near, from: 0.14 + 0.08 * Double((k * 5) % 6),
                              x: rng.range(-0.3, 1.2) * W, lump: rng.range(0, 1024)))
        }
        tops = [Int32](repeating: 0, count: cam.width)
        rimOK = [Bool](repeating: true, count: cam.width)
        self.rng = rng
    }

    func update(dt: Double, wind: Double) {
        for i in banks.indices { banks[i].drift += dt * banks[i].speed * (0.6 + 1.4 * wind) }
        let W = Double(cam.width)
        for i in wisps.indices {
            wisps[i].x += dt * wisps[i].speed * (0.5 + 1.5 * wind)
            // Gone off the far side: a new one drifts in from the near side a while later.
            if wisps[i].x - wisps[i].length / 2 > W {
                wisps[i].x = -wisps[i].length / 2 - rng.range(0, 0.6) * W
                wisps[i].lump = rng.range(0, 1024)
            }
        }
    }

    /// How high the fog stands over the horizon at a column, in rows (for what it hides: the ship).
    func farHeight(level: Double) -> Double {
        (4 + 20 * smoothstep(0.02, 0.4, level)) * cam.unit
    }

    /// The banks on the far water, back to front. Painted before the land.
    func drawFar(into f: CoastFrame, level: Double) {
        guard level > 0.02 else { return }
        let W = cam.width, H = cam.height, hz = cam.horizon, u = cam.unit
        let dst = f.ink
        let bay = CoastSea.bayerP
        let P = Self.period
        let bottom = min(hz + 1, H)
        profile.withUnsafeBufferPointer { prof in
        tops.withUnsafeMutableBufferPointer { top in
        rimOK.withUnsafeMutableBufferPointer { rimHere in
            for b in banks {
                let a = smoothstep(b.from, b.from + 0.4, level)
                guard a > 0.01 else { continue }
                let foot = hz - Int((b.base * u).rounded())
                let tall = b.height * a * u
                let scale = b.stretch / u
                var first = Int32(H), last = Int32(0)
                for x in 0..<W {
                    let k = Int((Double(x) * scale + b.drift).rounded(.down)) & (P - 1)
                    let t = Int32(foot) - Int32(tall * (0.3 + 0.7 * Double(prof[k])))
                    top[x] = t
                    if t < first { first = t }
                    if t > last { last = t }
                }
                // Its rim shows where it stands against the sky or a bank of another tone, never inside
                // a bank of its own (the fringe reaches two rows up, so three rows up is still what lay
                // behind it).
                let body = b.body
                let rim = b.rim ?? body
                if b.rim != nil {
                    for x in 0..<W {
                        let yy = Int(top[x]) - 3
                        if yy < 0 { rimHere[x] = true; continue }
                        let behind = dst[yy * W + x]
                        rimHere[x] = behind != body && behind != rim
                    }
                }
                // The billowing top: two rows of ordered-dither fringe, the rim (a solid row, then half
                // of the next), then the body.
                let y0 = max(0, Int(first) - 2)
                let yEdge = min(bottom, Int(last) + 2)
                if y0 < yEdge {
                    for y in y0..<yEdge {
                        let row = y * W
                        let bRow = (y & 3) << 2
                        for x in 0..<W {
                            let d = Int32(y) - top[x]
                            if d < -2 { continue }
                            if d < 0 {
                                if bay[bRow | (x & 3)] < (d == -1 ? 0.5 : 0.22) { dst[row + x] = body }
                            } else if d < 2, b.rim != nil, rimHere[x] {
                                dst[row + x] = d == 0 || bay[bRow | (x & 3)] < 0.5 ? rim : body
                            } else {
                                dst[row + x] = body
                            }
                        }
                    }
                }
                // Below every column's top: the flat body, a row at a time.
                if yEdge < bottom {
                    for y in max(0, yEdge)..<bottom { (dst + y * W).update(repeating: body, count: W) }
                }
            }
        }
        }
        }
        // The skirt: the fog lying on the far water, dithering out toward the viewer.
        let skirt = Int((6 + 54 * level) * u)
        let lv = Float(0.55 + 0.6 * level)
        for dy in 0..<min(skirt, H - hz - 1) {
            let y = hz + 1 + dy
            let dens = lv * (1 - Float(dy) / Float(skirt))
            let row = y * W, bRow = (y & 3) << 2
            // Ordered dither in bands: each band a fixed pattern, so the fade is steps, not grain.
            let q = (dens * 5).rounded(.down) / 5
            guard q > 0 else { break }
            for x in 0..<W where bay[bRow | (x & 3)] < q { dst[row + x] = CoastInk.fog1 }
        }
    }

    /// Lenses of mist low over the near water, in front of everything: a solid core and a half-tone
    /// fringe, thickest in its middle with a lumpy top and a flatter underside, a quarter-tone at its
    /// edges; it only lightens what lies under it (`CoastInk.mistOver`); more of them, longer, as the fog
    /// comes in.
    func drawNear(into f: CoastFrame, level: Double) {
        guard level > 0.12 else { return }
        let W = cam.width, H = cam.height, hz = cam.horizon
        let dst = f.ink
        let bay = CoastSea.bayerP
        let P = Self.period
        let seaH = Double(H - hz)
        profile.withUnsafeBufferPointer { prof in
        CoastInk.mistOver.withUnsafeBufferPointer { mist in
            for w in wisps {
                let a = smoothstep(w.from, w.from + 0.25, level)
                guard a > 0.01 else { continue }
                let yc = hz + Int(seaH * w.row)
                // It comes in by lengthening (a thin lens of mist would only be a dotted line).
                let half = w.length * (0.3 + 0.7 * a) / 2
                let T = w.thick * (0.75 + 0.35 * level)
                let x0 = max(0, Int(w.x - half)), x1 = min(W - 1, Int(w.x + half))
                // Too thin to read as mist (it would be a dotted line): not yet.
                guard x0 <= x1, T >= 3 * cam.unit else { continue }
                let scale = 9 / max(1, w.length) * Double(P) / 8
                for x in x0...x1 {
                    let s = (Double(x) + 0.5 - w.x) / half
                    let s2 = s * s
                    // A full middle and short tapers.
                    let env = 1 - s2 * s2
                    guard env > 0 else { continue }
                    let lump = Double(prof[Int((Double(x) * scale + w.lump).rounded(.down)) & (P - 1)])
                    let up = Int(T * env * (0.55 + 0.65 * lump))
                    let down = Int(T * env * 0.35)
                    guard up + down >= 2 else { continue }
                    let ya = max(hz + 1, yc - up), yb = min(H - 1, yc + down)
                    guard ya <= yb else { continue }
                    // A solid core, a half-tone fringe, a quarter-tone outermost row (top and bottom).
                    let coreTop = yc - up / 2, coreBottom = yc + down / 2
                    for y in ya...yb {
                        let tone: Float = y >= coreTop && y <= coreBottom && up >= 3 ? 1
                            : y == yc - up || y == yc + down ? 0.25 : 0.5
                        if tone >= 1 || bay[((y & 3) << 2) | (x & 3)] < tone {
                            let i = y * W + x
                            dst[i] = mist[Int(dst[i])]
                        }
                    }
                }
            }
        }
        }
    }
}
