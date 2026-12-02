import Foundation

// The bonsai's leaves and its year, and everything that falls.
//
// Each limb ends in a pad: an ellipse of cells with a flattened underside (bonsai foliage is layered in
// clouds), filled from its heart outward as the shoot grows. Every cell is a leaf — one of & * @ % that
// changes now and then, so a pad shimmers — lit on top and shaded below, its colour from the year:
// blossom pinks and fresh greens in spring, greens in summer, each leaf turning gold, orange or red at its
// own moment in autumn and falling when the year's density drops below its own hold. Fallen leaves,
// petals, pruned wood and snow are motes: they fall (leaves flutter, wood drops), land on the soil, the
// stand or the table, rest a while and fade.

extension Bonsai {
    static let leafGlyphs: [UInt8] = Array("&*@%".utf8)
    static let snowGlyphs: [UInt8] = Array(".'.,.'+.*".utf8)
    static let petalGlyphs: [UInt8] = Array("'.,*".utf8)

    // MARK: The year

    /// How much of the crown is in leaf at this point of the year (0 bare … 1 full).
    static func density(_ y: Double) -> Double {
        if y < 0.03 { return 0 }
        if y < 0.15 { return smoothstep(0.03, 0.15, y) }
        if y < 0.62 { return 1 }
        if y < 0.82 { return 1 - smoothstep(0.62, 0.82, y) }
        return 0
    }

    /// How hard the tree is growing: a flush in spring, steady in summer, slowing in autumn, resting in winter.
    var seasonVigor: Double {
        let y = year
        if y < 0.03 { return 0 }
        if y < 0.1 { return smoothstep(0.03, 0.1, y) * 1.3 }
        if y < 0.28 { return 1.3 }
        if y < 0.5 { return 1.0 }
        if y < 0.7 { return 1 - 0.9 * smoothstep(0.5, 0.7, y) }
        if y < 0.78 { return 0.1 }
        return 0
    }

    /// How much of a spring pad is blossom.
    var blossom: Double {
        let y = year
        if y < 0.04 || y > 0.22 { return 0 }
        return smoothstep(0.04, 0.08, y) * (1 - smoothstep(0.13, 0.22, y)) * 0.9
    }

    var isWinter: Bool { year > 0.82 || year < 0.02 }

    // MARK: Pads

    /// Lay out limb `i`'s pad: every cell of its ellipse, the underside flattened, the rim ragged.
    func makePad(_ i: Int) {
        let rx = limbs[i].padRX, ry = limbs[i].padRY
        let base = i * Bonsai.leavesPerPad
        let hx = Int((rx / Double(Bonsai.cw)).rounded(.up))
        let up = max(1, Int((ry / Double(Bonsai.ch)).rounded(.up)))
        let down = max(1, Int((ry * 0.62 / Double(Bonsai.ch)).rounded(.up)))
        var k = 0
        // Heart first, so a crowded pad drops rim cells, never its middle.
        for ring in 0...max(hx, up) {
            for dy in -up...down {
                for dx in -hx...hx where max(abs(dx), abs(dy)) == ring {
                    let ex = Double(dx) * Double(Bonsai.cw) / rx
                    let ey = Double(dy) * Double(Bonsai.ch) / (dy < 0 ? ry : ry * 0.62)
                    let r = (ex * ex + ey * ey).squareRoot()
                    let edge = 1 + rng.range(-0.24, 0.1)
                    guard r <= edge, k < Bonsai.leavesPerPad else { continue }
                    leaves[base + k] = BonsaiLeaf(dx: Int8(dx), dy: Int8(dy),
                                                  order: Float(min(1, r * 0.85 + rng.range(0, 0.15))),
                                                  keep: Float(rng.range(0.02, 0.98)),
                                                  hash: UInt32(truncatingIfNeeded: rng.next()), on: false, born: -100)
                    k += 1
                }
            }
        }
        limbs[i].leafCount = k
        limbs[i].padGrow = 0
    }

    /// The pad's heart at rest: just beyond and above the tip.
    @inline(__always)
    func padCenter(_ i: Int) -> Vec2 {
        let t = limbs[i].nodes[limbs[i].nodes.count - 1]
        if i == 0 { return Vec2(t.x, t.y - limbs[i].padRY * 0.45) }
        return Vec2(t.x + limbs[i].side * limbs[i].padRX * 0.12, t.y - limbs[i].padRY * 0.35)
    }

    @inline(__always)
    func padCell(_ i: Int) -> (x: Int, y: Int) {
        let c = padCenter(i)
        return (Int(((c.x - Double(ox)) / Double(Bonsai.cw)).rounded(.down)),
                Int(((c.y - Double(oy)) / Double(Bonsai.ch)).rounded(.down)))
    }

    /// Every quarter second: pads grow with their shoots, and leaves come and go with the year.
    func tickLeaves() {
        let dens = Float(Bonsai.density(year))
        let vig = pregrowing ? 1.0 : seasonVigor
        let now = pregrowing ? Float(-100) : Float(time)
        for i in 0..<Bonsai.maxLimbs where limbs[i].alive {
            let n = limbs[i].nodes.count
            guard n >= 3 else { continue }
            let limit = 0.2 + 0.8 * Double(n) / Double(max(n, limbs[i].target))
            if limbs[i].padGrow < limit {
                limbs[i].padGrow = min(limit, limbs[i].padGrow + 0.25 * max(0.12, vig) / 40)
            }
            let grow = Float(limbs[i].padGrow)
            let base = i * Bonsai.leavesPerPad
            for k in 0..<limbs[i].leafCount {
                let want = leaves[base + k].order <= grow && dens > leaves[base + k].keep
                guard want != leaves[base + k].on else { continue }
                if !want, !pregrowing { dropLeaf(i, k, delay: 0) }
                leaves[base + k].on = want
                if want { leaves[base + k].born = now }
            }
        }
    }

    /// A leaf lets go: it becomes a mote, in the colour and shape it had.
    func dropLeaf(_ i: Int, _ k: Int, delay: Float) {
        let cell = padCell(i)
        let l = leaves[i * Bonsai.leavesPerPad + k]
        let x = cell.x + Int(l.dx), y = cell.y + Int(l.dy)
        let px = Double(ox + x * Bonsai.cw) + swayAt(x, y), py = Double(oy + y * Bonsai.ch)
        let (g, c) = leafLook(i, k)
        spawnMote(x: Float(px), y: Float(py), glyph: g, kind: blossom > 0.3 ? .petal : .leaf, color: c, delay: delay)
    }

    /// Everything on limb `i`'s pad falls (it was cut).
    func shedPad(_ i: Int, delayed: Bool) {
        let base = i * Bonsai.leavesPerPad
        for k in 0..<limbs[i].leafCount where leaves[base + k].on {
            dropLeaf(i, k, delay: delayed ? Float(rng.range(0.05, 0.6)) : 0)
            leaves[base + k].on = false
        }
        limbs[i].padGrow = 0
    }

    // MARK: How a leaf looks

    /// A leaf's glyph now: a bud for a moment after it breaks, then one of & * @ %, changing now and then.
    @inline(__always)
    func leafGlyph(_ l: BonsaiLeaf) -> UInt8 {
        let age = Float(time) - l.born
        if age >= 0, age < 0.7 { return UInt8(ascii: ".") }
        let rate = 0.09 + Double(l.hash & 0xFF) / 255 * 0.26
        let k = Int(time * rate + Double((l.hash >> 8) & 0xFF) / 41)
        return Bonsai.leafGlyphs[Int(bonsaiHash(Int(l.hash >> 4), k) & 3)]
    }

    /// The shade a leaf sits in on its pad: lit on top and to the left, shaded below.
    @inline(__always)
    func leafLevel(_ l: BonsaiLeaf, back: Bool) -> Int {
        var level = Int(l.dy) + 1
        if l.dx <= -3 { level -= 1 } else if l.dx >= 4 { level += 1 }
        if (l.hash >> 20) & 7 == 0 { level += 1 }
        if back { level += 2 }
        return clamp(level, 0, 3)
    }

    /// A leaf's colour now: its family by the year (each leaf turning at its own moment), its shade by place.
    func leafColor(_ l: BonsaiLeaf, level: Int) -> UInt32 {
        let h = l.hash
        let f1 = Double(h & 0x3FF) / 1023
        let f2 = Double((h >> 10) & 0x3FF) / 1023
        let y = year
        let pal: [UInt32]
        if y < 0.3 {
            if f2 < blossom { pal = BonsaiPalette.blossom }
            else if y < 0.17 + f1 * 0.12 { pal = BonsaiPalette.fresh }
            else { pal = BonsaiPalette.summer }
        } else if y >= 0.5 {
            let turnAt = 0.52 + f1 * 0.14
            if y > turnAt + 0.13 { pal = BonsaiPalette.brown }
            else if y > turnAt {
                pal = f2 < autumnRed * 0.7 ? BonsaiPalette.red
                    : f2 < autumnRed ? BonsaiPalette.orange : BonsaiPalette.gold
            } else if y > turnAt - 0.04 { pal = BonsaiPalette.turning }
            else { pal = BonsaiPalette.summer }
        } else {
            pal = BonsaiPalette.summer
        }
        return pal[level]
    }

    func leafLook(_ i: Int, _ k: Int) -> (UInt8, UInt32) {
        let l = leaves[i * Bonsai.leavesPerPad + k]
        return (leafGlyph(l), leafColor(l, level: leafLevel(l, back: limbs[i].back)))
    }

    // MARK: The sky: snow and petals

    func updateSky(_ dt: Double) {
        let spell = Noise.smooth(time * 0.011, seed: noiseSeed &+ 21)
        snowing = isWinter ? smoothstep(0.3, 0.55, spell) : 0
        if snowing > 0 {
            skyCarry += dt * snowing * 5 * W / 576
            while skyCarry >= 1 {
                skyCarry -= 1
                let g = Bonsai.snowGlyphs[rng.int(0, Bonsai.snowGlyphs.count - 1)]
                let c = rng.chance(0.45) ? BonsaiPalette.snow[0] : rng.chance(0.6) ? BonsaiPalette.snow[1] : BonsaiPalette.snow[2]
                spawnMote(x: Float(rng.range(-30, W + 30)), y: -8, glyph: g, kind: .snow, color: c, delay: 0)
            }
            snowCover = min(1, snowCover + dt * snowing / 80)
        } else if !isWinter {
            snowCover = max(0, snowCover - dt / 30)
        }
        // Petals let go of the blossom.
        let b = blossom
        if b > 0.15, rng.chance(dt * b * 1.6) {
            for _ in 0..<4 {
                let i = rng.int(0, Bonsai.maxLimbs - 1)
                guard limbs[i].alive, limbs[i].leafCount > 0 else { continue }
                let k = rng.int(0, limbs[i].leafCount - 1)
                let l = leaves[i * Bonsai.leavesPerPad + k]
                guard l.on, Double((l.hash >> 10) & 0x3FF) / 1023 < b else { continue }
                let cell = padCell(i)
                let x = cell.x + Int(l.dx), y = cell.y + Int(l.dy)
                spawnMote(x: Float(Double(ox + x * Bonsai.cw) + swayAt(x, y)), y: Float(oy + y * Bonsai.ch),
                          glyph: Bonsai.petalGlyphs[rng.int(0, Bonsai.petalGlyphs.count - 1)], kind: .petal,
                          color: BonsaiPalette.blossom[rng.int(0, 1)], delay: 0)
                break
            }
        }
    }

    // MARK: Motes

    func spawnMote(x: Float, y: Float, glyph: UInt8, kind: BonsaiMote.Kind, color: UInt32, delay: Float) {
        var i = moteCount
        if moteCount >= Bonsai.maxMotes {
            // The oldest thing lying on the ground makes room.
            var best = -1
            var least = Float.infinity
            for k in 0..<moteCount where motes[k].resting && motes[k].life < least {
                least = motes[k].life
                best = k
            }
            guard best >= 0 else { return }
            i = best
        } else {
            moteCount += 1
        }
        let vy: Float = kind == .bark ? Float(rng.range(-14, -2)) : Float(rng.range(-3, 5))
        let vx: Float = kind == .bark ? Float(rng.range(-8, 8)) : Float(rng.range(-8, 8))
        // Each falling thing keeps its own pace (a leaf its own terminal speed and flutter).
        motes[i] = BonsaiMote(x: x, y: y, vx: vx, vy: vy, glyph: glyph, kind: kind, resting: false, color: color,
                              life: delay, phase: Float(rng.range(0, 6.28)), pace: Float(rng.range(0.65, 1.5)))
    }

    /// Where something falling at `x` comes to rest: the soil in the pot, the stand, or the table.
    func surfaceY(_ x: Float) -> (y: Float, onTable: Bool) {
        let c = Int(((Double(x) - Double(ox)) / Double(Bonsai.cw)).rounded(.down))
        if c > potL, c < potR { return (Float(soilY) + 1, false) }
        if c >= slabL, c <= slabR { return (Float(oy + slabRow * Bonsai.ch) + 1, false) }
        return (Float(oy + tableRow * Bonsai.ch) + 5, true)
    }

    func updateMotes(_ dt: Double) {
        let f = Float(dt)
        let wind = Float(windBase + Noise.wander(windT * 0.7, seed: noiseSeed &+ 31) * windAmp) * 4
        var i = 0
        while i < moteCount {
            var m = motes[i]
            if m.resting {
                m.life -= f
                if m.life <= 0 {
                    moteCount -= 1
                    motes[i] = motes[moteCount]
                    continue
                }
            } else if m.life > 0 {
                m.life -= f
            } else {
                m.phase += f * (m.kind == .bark ? 1 : 2.4)
                switch m.kind {
                case .bark:
                    m.vy = min(m.vy + 150 * f, 120)
                    m.vx += (wind * 0.3 - m.vx) * min(1, f * 0.8)
                case .leaf, .petal:
                    let term: Float = (m.kind == .petal ? 10 : 17) * m.pace
                    m.vy += (term + sin(m.phase * 1.3) * 5 - m.vy) * min(1, f * 2.5)
                    m.vx += (wind + sin(m.phase) * (m.kind == .petal ? 9 : 14) * m.pace - m.vx) * min(1, f * 1.2)
                    if m.kind == .leaf, Int(m.phase * 1.5) != Int((m.phase - f * 2.4) * 1.5) {
                        m.glyph = Bonsai.leafGlyphs[Int(bonsaiHash(Int(m.phase * 100), i) & 3)]
                    }
                case .snow:
                    m.vy += (12 + sin(m.phase * 0.7) * 3 - m.vy) * min(1, f * 2)
                    m.vx += (wind * 0.8 + sin(m.phase) * 4 - m.vx) * min(1, f * 1.5)
                }
                m.x += m.vx * f
                m.y += m.vy * f
                let s = surfaceY(m.x)
                if m.y + 7 >= s.y {
                    m.resting = true
                    let scatter: Float = s.onTable ? Float(rng.range(0, 18)) : Float(rng.range(-1, 2))
                    m.y = s.y - 7 + scatter
                    m.vx = 0
                    m.vy = 0
                    switch m.kind {
                    case .leaf: m.life = Float(rng.range(35, 95))
                    case .petal: m.life = Float(rng.range(18, 40))
                    case .bark: m.life = Float(rng.range(30, 75))
                    case .snow: m.life = Float(rng.range(2.5, 7) + snowCover * 10)
                    }
                }
                if m.x < -40 || m.x > Float(W) + 40 || m.y > Float(H) + 10 {
                    moteCount -= 1
                    motes[i] = motes[moteCount]
                    continue
                }
            }
            motes[i] = m
            i += 1
        }
    }
}

/// The scene's inks: a small palette per thing, ordered lit → deep.
enum BonsaiPalette {
    @inline(__always) static func c(_ hex: UInt32) -> UInt32 { 0xFF00_0000 | hex }
    /// A leaf family: lit, mid, shade, deep, and the rim (the deep tone halfway to the wall).
    static func family(_ lit: UInt32, _ mid: UInt32, _ shade: UInt32, _ deep: UInt32) -> [UInt32] {
        let rim = RGB(hex: deep).mixed(RGB(hex: 0x0F0D15), 0.5)
        return [c(lit), c(mid), c(shade), c(deep), rim.packed | 0xFF00_0000]
    }
    // Every family's middle shade sits under half brightness; only the lit shade, which a leaf wears while
    // a patch of light passes over it, is brighter.
    static let summer = family(0x72AC4C, 0x4C8A3C, 0x2F6332, 0x1F4528)
    static let fresh = family(0xA6CF68, 0x648C36, 0x4A7A32, 0x30562A)
    static let blossom = family(0xF4B6C8, 0xC06A8A, 0x944E6A, 0x683650)
    static let gold = family(0xE8C24E, 0xA47A24, 0x7C5C22, 0x54401E)
    static let orange = family(0xE68A3C, 0xC4652C, 0x8E4426, 0x5C2C20)
    static let red = family(0xD24E3C, 0xA8352E, 0x74242A, 0x4A1A22)
    static let brown = family(0xA07040, 0x7A5432, 0x573C28, 0x3A281E)
    static let turning = family(0xB8BC4A, 0x7A8632, 0x5A6A2C, 0x3C4A22)
    static let snow: [UInt32] = [c(0xE8EEF6), c(0xB4C2D6), c(0x6A7892)]
    /// Wood: 0 (unused: code), 1 shadow, 2 mid, 3 lit, 4 twig, 5 a fresh cut, 6 under the shears.
    static let bark: [UInt32] = [c(0x6A4424), c(0x5A3622), c(0x7A4C2C), c(0xA06A3C), c(0x8A6A4A), c(0xD0A878), c(0xD8A060)]
    static let code: [UInt32] = [c(0x6E4626), c(0x8C5C30), c(0xB07A3C)]
    static let soil: [UInt32] = [c(0x2E2018), c(0x4A3424), c(0x5E4430), c(0x4A5A2A), c(0x667634)]
    static let wall: [UInt32] = [c(0x0B0A10), c(0x0F0D15), c(0x14111B), c(0x19141F)]
    static let table: [UInt32] = [c(0x110C0B), c(0x1A1210), c(0x261A14), c(0x342418)]
    static let stand: [UInt32] = [c(0x24160E), c(0x3E2616), c(0x5A3820), c(0x7A4E2C)]
    /// Four glazes, each dark → mid → light (every one under half brightness: the pot never moves).
    static let glazes: [[UInt32]] = [
        [c(0x22403C), c(0x34605A), c(0x4E8076)], // celadon
        [c(0x182650), c(0x283E78), c(0x3E5C9E)], // cobalt
        [c(0x403C34), c(0x625C4E), c(0x867C66)], // nanban, a grey cream
        [c(0x3A1414), c(0x5E201C), c(0x863A2E)], // oxblood
    ]
    /// The visitors: body, eye, beak.
    static let whiteEye: [UInt32] = [c(0xA8BC48), c(0xF0F0E4), c(0xD89A48)]
    static let sparrow: [UInt32] = [c(0xA87A4E), c(0xE8DECC), c(0xD89A48)]
    static let steel: [UInt32] = [c(0x5A6470), c(0x9AA4B0), c(0xD8E0E8), c(0xFFFFFF)]
}
