import Foundation

// The reef's palette and its pixel tools. Every colour on screen is one of these inks, looked up through
// a table for the present light (day, cloud, dusk, night), so the whole scene dims and turns blue
// together and the corals' inks swap to their fluorescent night colours by the same road. A sprite is a
// picture typed in code: each character is an ink ('.' is clear).

enum ReefInk {
    /// (character, day colour, night colour or 0 = the day colour sunk into blue).
    static let list: [(Character, UInt32, UInt32)] = [
        (".", 0x000000, 0),
        ("k", 0x0A1A2E, 0x050C1C), ("K", 0x24405E, 0),
        ("w", 0xF4F8F0, 0), ("W", 0xBCD4D8, 0),
        ("y", 0xF6D03C, 0), ("Y", 0xC08A18, 0),
        ("o", 0xF08030, 0), ("O", 0xB84A1C, 0),
        ("r", 0xD83A34, 0), ("R", 0x8E1E2A, 0),
        ("p", 0xF07AA8, 0), ("P", 0xB83A78, 0),
        ("v", 0x9A66D8, 0), ("V", 0x5A3496, 0),
        ("b", 0x3E8CF0, 0), ("B", 0x2450B0, 0),
        ("c", 0x38C8D0, 0), ("C", 0x1E8088, 0),
        ("g", 0x38A85E, 0), ("G", 0x1E6842, 0),
        ("l", 0xA4DC48, 0), ("L", 0x58902A, 0),
        ("t", 0xC08A54, 0), ("T", 0x74482A, 0),
        ("e", 0x93A0B0, 0), ("E", 0x5C6A7C, 0),
        ("n", 0x1E2634, 0), ("m", 0xF2DEAC, 0),
        // The floor and the rock.
        ("s", 0x8A7E62, 0), ("S", 0x6C6452, 0), ("u", 0x4E7E8C, 0),
        ("h", 0x4A3F5A, 0), ("H", 0x30284A, 0), ("i", 0x6A5C80, 0),
        // The corals' inks: mid-tones by day (the caustic net is what lifts them), fluorescent by night.
        ("1", 0xE0642C, 0xF05F14), ("2", 0xA03C22, 0x8A2C10),
        ("3", 0xE85A8C, 0xFF3CB4), ("4", 0xA8306A, 0x9A1E78),
        ("5", 0x8E5AC8, 0x7A46FF), ("6", 0x5A3090, 0x4420A8),
        ("7", 0x2C9458, 0x12A064), ("8", 0x1A5E3C, 0x0C5A40),
        ("9", 0x9E781C, 0x968214), ("0", 0x6A4E14, 0x5A4A10),
        ("d", 0x269494, 0x1296BE), ("D", 0x176464, 0x0E5A80),
        ("x", 0xC83C3C, 0xF02828), ("X", 0x842030, 0x8A1420),
        // Light that glows in the dark.
        ("q", 0x7CF0E0, 0x7CF0E0), ("z", 0xB6F06A, 0xB6F06A),
        // The octopus's skin: two slots repainted to match what it crosses.
        ("A", 0x8A5A50, 0), ("a", 0x5E3A3A, 0),
        // The water, surface to deep, and the far reef's blues.
        ("α", 0x208EB4, 0), ("β", 0x1A80AC, 0), ("γ", 0x1672A4, 0), ("δ", 0x12649A, 0), ("ε", 0x105890, 0),
        ("ζ", 0x0E4C84, 0), ("η", 0x0C4076, 0), ("θ", 0x0A3668, 0), ("ι", 0x092C5A, 0),
        // Deeper still: a far reef is painted as the water one or two bands deeper than where it stands.
        ("λ", 0x08244C, 0), ("μ", 0x071C3E, 0), ("ν", 0x061632, 0),
    ]
    static let count = 72
    static let index: [Character: UInt8] = {
        var d: [Character: UInt8] = [:]
        for (i, e) in list.enumerated() { d[e.0] = UInt8(i) }
        return d
    }()
    static func of(_ ch: Character) -> UInt8 {
        guard let i = index[ch] else { preconditionFailure("no reef ink '\(ch)'") }
        return i
    }
    static let water0 = of("α")
    static let waterBands = 9
    static let skin = of("A"), skinShade = of("a")
    /// The inks the caustic net lights: everything solid (the floor, the rock, the corals).
    static func isSolid(_ i: UInt8) -> Bool { i >= of("s") && i <= of("X") }
}

/// The ink tables for every light the reef passes through. `level` = dark notch × cloud notches + cloud.
final class ReefLight {
    static let darkNotches = 9, cloudNotches = 3
    static let levels = darkNotches * cloudNotches
    /// As painted; under the caustic net; inside a light shaft; far off in the blue.
    let base: [UInt32], lit: [UInt32], shaft: [UInt32], far: [UInt32]

    static func level(dark: Double, cloud: Double) -> Int {
        let d = Int((clamp(dark, 0, 1) * Double(darkNotches - 1)).rounded())
        let c = Int((clamp(cloud, 0, 1) * Double(cloudNotches - 1)).rounded())
        return d * cloudNotches + c
    }

    init() {
        let n = ReefInk.count
        var base = [UInt32](repeating: 0xFF00_0000, count: ReefLight.levels * n)
        var lit = base, shaft = base, far = base
        func rgb(_ h: UInt32) -> (Double, Double, Double) {
            (Double((h >> 16) & 0xFF), Double((h >> 8) & 0xFF), Double(h & 0xFF))
        }
        func pack(_ c: (Double, Double, Double)) -> UInt32 {
            let r = UInt32(clamp(c.0.rounded(), 0, 255)), g = UInt32(clamp(c.1.rounded(), 0, 255))
            let b = UInt32(clamp(c.2.rounded(), 0, 255))
            return 0xFF00_0000 | r << 16 | g << 8 | b
        }
        func mix(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
            (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
        }
        for dn in 0..<ReefLight.darkNotches {
            for cn in 0..<ReefLight.cloudNotches {
                let level = dn * ReefLight.cloudNotches + cn
                let d = Double(dn) / Double(ReefLight.darkNotches - 1)
                let cl = Double(cn) / Double(ReefLight.cloudNotches - 1)
                let sun = (1 - d) * (1 - 0.65 * cl)
                // The open water at this light, for the far table.
                var haze = rgb(ReefInk.list[Int(ReefInk.water0) + 3].1)
                haze = mix(haze, (6, 14, 40), d * 0.86)
                haze = (haze.0 * (1 - 0.2 * cl), haze.1 * (1 - 0.2 * cl), haze.2 * (1 - 0.16 * cl))
                for (i, e) in ReefInk.list.enumerated() {
                    var day = rgb(e.1)
                    let grey = 0.2126 * day.0 + 0.7152 * day.1 + 0.0722 * day.2
                    day = mix(day, (grey, grey, grey * 1.04), 0.28 * cl)
                    day = (day.0 * (1 - 0.2 * cl), day.1 * (1 - 0.2 * cl), day.2 * (1 - 0.16 * cl))
                    let night: (Double, Double, Double)
                    if e.2 != 0 {
                        night = rgb(e.2)
                    } else {
                        let src = rgb(e.1)
                        night = (src.0 * 0.24 + 3, src.1 * 0.3 + 8, src.2 * 0.46 + 22)
                    }
                    // Dusk passes through a warm violet before the blue.
                    let duskGlow = sin(d * .pi) * 0.22
                    var c = mix(day, night, d * d * (3 - 2 * d))
                    c = mix(c, (150, 80, 120), duskGlow * (e.2 != 0 ? 0.3 : 1))
                    base[level * n + i] = pack(c)
                    lit[level * n + i] = ReefInk.isSolid(UInt8(i))
                        ? pack(mix(c, (255, 244, 196), 0.5 * sun + 0.07 * d)) : pack(c)
                    shaft[level * n + i] = pack(mix(c, (170, 236, 232), 0.3 * sun + 0.05 * d))
                    far[level * n + i] = pack(mix(c, haze, 0.72))
                }
            }
        }
        self.base = base; self.lit = lit; self.shaft = shaft; self.far = far
    }
}

/// The frame being painted and the ink table in force.
struct ReefPen {
    let px: UnsafeMutableBufferPointer<UInt32>
    let W: Int, H: Int
    var ink: UnsafePointer<UInt32>

    @inline(__always) func plot(_ x: Int, _ y: Int, _ i: UInt8) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        px[y * W + x] = ink[Int(i)]
    }
    @inline(__always) func put(_ x: Int, _ y: Int, _ c: UInt32) {
        guard x >= 0, y >= 0, x < W, y < H else { return }
        px[y * W + x] = c
    }
    /// A one-pixel line.
    func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ i: UInt8) {
        let dx = x1 - x0, dy = y1 - y0
        guard dx.isFinite, dy.isFinite else { return }
        let steps = max(1, Int(min(4000, max(abs(dx), abs(dy)).rounded(.up))))
        for k in 0...steps {
            let t = Double(k) / Double(steps)
            plot(ifloor(x0 + dx * t), ifloor(y0 + dy * t), i)
        }
    }
    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ i: UInt8) {
        guard w > 0, h > 0 else { return }
        for yy in y..<(y + h) { for xx in x..<(x + w) { plot(xx, yy, i) } }
    }
}

struct ReefSprite {
    let w: Int, h: Int
    /// Row-major inks; 0 = clear.
    let cells: [UInt8]

    /// A short row is padded with clear, so a miscounted picture never traps.
    init(_ art: [String]) {
        let rows = art.map { Array($0) }
        w = rows.map(\.count).max() ?? 0
        h = rows.count
        var out = [UInt8](repeating: 0, count: w * h)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() { out[y * w + x] = ReefInk.of(ch) }
        }
        cells = out
    }

    init(w: Int, h: Int, cells: [UInt8]) {
        self.w = w; self.h = h; self.cells = cells
    }

    /// Top-left at (x, y); `flip` mirrors it left to right (every animal is drawn facing right).
    func draw(_ p: ReefPen, x: Int, y: Int, flip: Bool = false) {
        guard x < p.W, y < p.H, x + w > 0, y + h > 0 else { return }
        for sy in 0..<h {
            let yy = y + sy
            guard yy >= 0, yy < p.H else { continue }
            let row = sy * w, out = yy * p.W
            for sx in 0..<w {
                let v = cells[row + (flip ? w - 1 - sx : sx)]
                let xx = x + sx
                if v != 0, xx >= 0, xx < p.W { p.px[out + xx] = p.ink[Int(v)] }
            }
        }
    }

    /// The same, swimming: each column rides a wave that grows toward the tail (the left of the art).
    func draw(_ p: ReefPen, x: Int, y: Int, flip: Bool, wave phase: Double, amp: Double, k: Double = 0.42) {
        guard x < p.W, y < p.H + 4, x + w > 0, y + h > -4 else { return }
        for sx in 0..<w {
            let tailward = 1 - Double(sx) / Double(max(1, w - 1))
            let dy = Int((amp * tailward * tailward * sin(phase + Double(sx) * k)).rounded())
            let xx = x + (flip ? w - 1 - sx : sx)
            guard xx >= 0, xx < p.W else { continue }
            for sy in 0..<h {
                let v = cells[sy * w + sx]
                let yy = y + sy + dy
                if v != 0, yy >= 0, yy < p.H { p.px[yy * p.W + xx] = p.ink[Int(v)] }
            }
        }
    }

    /// Does the picture cover this point (in its own pixels)?
    func covers(_ sx: Int, _ sy: Int) -> Bool {
        sx >= 0 && sy >= 0 && sx < w && sy < h && cells[sy * w + sx] != 0
    }
}

/// A small scratch picture for building shapes in code: paint, then `outlined` rings it in the dark ink.
struct ReefStamp {
    let w: Int, h: Int
    var cells: [UInt8]

    init(w: Int, h: Int) {
        self.w = max(1, w); self.h = max(1, h)
        cells = [UInt8](repeating: 0, count: self.w * self.h)
    }

    @inline(__always) mutating func set(_ x: Int, _ y: Int, _ i: UInt8) {
        guard x >= 0, y >= 0, x < w, y < h else { return }
        cells[y * w + x] = i
    }
    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt8 {
        guard x >= 0, y >= 0, x < w, y < h else { return 0 }
        return cells[y * w + x]
    }
    mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ i: UInt8) {
        guard rx > 0, ry > 0 else { return }
        for y in ifloor(cy - ry)...ifloor(cy + ry) {
            for x in ifloor(cx - rx)...ifloor(cx + rx) {
                let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1 { set(x, y, i) }
            }
        }
    }
    /// A line `thick` pixels wide.
    mutating func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ i: UInt8, thick: Double = 1) {
        let dx = x1 - x0, dy = y1 - y0
        let steps = max(1, Int((max(abs(dx), abs(dy)) * 1.5).rounded(.up)))
        for k in 0...steps {
            let t = Double(k) / Double(steps)
            let x = x0 + dx * t, y = y0 + dy * t
            if thick <= 1 {
                set(ifloor(x), ifloor(y), i)
            } else {
                ellipse(x, y, thick / 2, thick / 2, i)
            }
        }
    }
    mutating func triangle(_ a: Vec2, _ b: Vec2, _ c: Vec2, _ i: UInt8) {
        let minX = ifloor(min(a.x, b.x, c.x)), maxX = ifloor(max(a.x, b.x, c.x))
        let minY = ifloor(min(a.y, b.y, c.y)), maxY = ifloor(max(a.y, b.y, c.y))
        func edge(_ p: Vec2, _ q: Vec2, _ r: Vec2) -> Double { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
        let area = edge(a, b, c)
        guard abs(area) > 1e-9, minX <= maxX, minY <= maxY else { return }
        for y in minY...maxY {
            for x in minX...maxX {
                let p = Vec2(Double(x) + 0.5, Double(y) + 0.5)
                let e0 = edge(a, b, p) / area, e1 = edge(b, c, p) / area, e2 = edge(c, a, p) / area
                if e0 >= -0.02, e1 >= -0.02, e2 >= -0.02 { set(x, y, i) }
            }
        }
    }
    /// Every clear cell that touches paint becomes `ink` (leave a one-cell margin for it).
    func outlined(_ ink: UInt8) -> ReefStamp {
        var out = self
        for y in 0..<h {
            for x in 0..<w where cells[y * w + x] == 0 {
                if get(x - 1, y) != 0 || get(x + 1, y) != 0 || get(x, y - 1) != 0 || get(x, y + 1) != 0 {
                    out.cells[y * w + x] = ink
                }
            }
        }
        return out
    }
    var sprite: ReefSprite { ReefSprite(w: w, h: h, cells: cells) }
}

/// A small fast hash for everything that must look random but repeat exactly.
enum ReefHash {
    @inline(__always)
    static func u32(_ a: Int, _ b: Int) -> UInt32 {
        var h = UInt32(truncatingIfNeeded: a) &* 0x9E37_79B1 ^ (UInt32(truncatingIfNeeded: b) &+ 0x7F4A_7C15) &* 0x85EB_CA6B
        h ^= h >> 15
        h = h &* 0xC2B2_AE35
        h ^= h >> 13
        h = h &* 0x27D4_EB2F
        return h ^ (h >> 16)
    }
    /// Uniform in [0, 1).
    @inline(__always)
    static func unit(_ a: Int, _ b: Int) -> Double { Double(u32(a, b) >> 8) / 16_777_216 }
}
