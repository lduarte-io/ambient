import Foundation

// The app icon, drawn from code (no asset files, like every scene): a pixel koi curving round a ripple
// ring in a dark pond, inside the macOS icon's rounded square. The picture is pixel art on a 64-cell
// grid (one cell = 16 px at 1024); the rounded square's edge is smooth, as a Mac icon's is. Pure: the
// AmbientIcon tool writes these pixels to an .iconset and `iconutil` makes the .icns.

public enum AppIcon {
    /// The pixel grid the picture is drawn on, across the whole 1024 canvas.
    public static let grid = 64

    /// The sizes an .iconset holds, with their file names.
    public static let iconset: [(file: String, size: Int)] = [
        ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
    ]

    /// The icon at `size` × `size`, as premultiplied RGBA bytes, row-major, top row first.
    public static func render(size: Int) -> [UInt8] {
        let size = max(1, size)
        // Sizes that divide the canvas evenly are drawn directly; the small ones are averaged down from a
        // larger drawing, so the koi survives as a few soft pixels rather than a broken one.
        if size >= grid, 1024 % size == 0 { return draw(size: size) }
        let big = 256
        let factor = max(1, big / size)
        return downsample(draw(size: size * factor), from: size * factor, by: factor)
    }

    // MARK: The picture, in cells

    static let deep = RGB(hex: 0x081A1F)
    static let mid = RGB(hex: 0x0C252B)
    static let light = RGB(hex: 0x113139)
    static let glint = RGB(hex: 0x2C5C5F)
    static let ring = RGB(hex: 0x9ED8CC)
    static let ringMid = RGB(hex: 0x5FA59C)
    static let ringFaint = RGB(hex: 0x2F6863)
    static let white = RGB(hex: 0xF4F0E6)
    static let whiteShade = RGB(hex: 0xCBC3B3)
    static let red = RGB(hex: 0xE0452E)
    static let redShade = RGB(hex: 0xA9301F)
    static let fin = RGB(hex: 0xC9D9D3)
    static let finRay = RGB(hex: 0x9FB9B3)
    static let outline = RGB(hex: 0x05100F)
    static let floorShadow = RGB(hex: 0x030C0C)

    /// The ripple's centre, which the koi curls round. Cell coordinates, y down.
    static let center = Vec2(34.5, 33)
    static let spineRadius = 12.0
    static let headAngle = -52.0 * .pi / 180
    static let sweep = -186.0 * .pi / 180 // head to tail, anticlockwise on screen

    /// The koi's spine, head first.
    static func spine(_ s: Double) -> Vec2 {
        let a = headAngle + sweep * s
        // The tail swings out a little, as a koi's does mid-turn.
        let r = spineRadius + (s > 0.72 ? pow((s - 0.72) / 0.28, 2) * 1.8 : 0)
        return Vec2(center.x + r * cos(a), center.y + r * sin(a))
    }

    /// Half the body's width at `s` (0 = snout, 1 = tail tip), in cells.
    static func bodyHalfWidth(_ s: Double) -> Double {
        switch s {
        case ..<0.12: return 1.1 + 1.9 * sqrt(max(0, s) / 0.12)
        case ..<0.34: return 3.0 + 0.4 * sin((s - 0.12) / 0.22 * .pi / 2)
        case ..<0.8: return 3.5 - 2.8 * pow((s - 0.34) / 0.46, 1.1)
        default: return 0
        }
    }

    /// Half the tail fin's width at `s`, in cells; it forks at the tip.
    static func tailHalfWidth(_ s: Double) -> Double {
        guard s >= 0.78, s <= 1 else { return 0 }
        return 0.7 + 1.9 * (s - 0.78) / 0.22
    }

    enum Part { case water, body, red, shade, redShade, fin, finRay }

    /// A unit vector along the spine at `s`, pointing towards the head.
    static func heading(_ s: Double) -> Vec2 {
        let a = spine(max(0, s - 0.02)), b = spine(min(1, s + 0.02))
        let l = max(1e-9, ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot())
        return Vec2((a.x - b.x) / l, (a.y - b.y) / l)
    }

    /// The 64 × 64 picture, before the rounded square is cut out of it.
    static func picture() -> ColorCanvas {
        let n = grid
        let canvas = ColorCanvas(size: PixelSize(width: n, height: n))
        let samples = 400
        let points = (0...samples).map { spine(Double($0) / Double(samples)) }

        func classify(_ x: Double, _ y: Double) -> Part {
            var best = Double.infinity, bi = 0
            for (i, p) in points.enumerated() {
                let d = (p.x - x) * (p.x - x) + (p.y - y) * (p.y - y)
                if d < best { best = d; bi = i }
            }
            let s = Double(bi) / Double(samples)
            let p = points[bi], q = points[min(samples, bi + 1)], o = points[max(0, bi - 1)]
            let dx = q.x - o.x, dy = q.y - o.y
            let side = ((x - p.x) * dy - (y - p.y) * dx) / max(1e-9, (dx * dx + dy * dy).squareRoot())
            let dist = best.squareRoot()
            let w = bodyHalfWidth(s)
            if w > 0, dist <= w {
                // Kohaku: a red cap on the head, a big saddle mid-body, a small spot before the tail.
                let isRed = (s > 0.06 && s < 0.19 && abs(side) < w - 0.8)
                    || (s > 0.3 && s < 0.56 && side > -1.6)
                    || (s > 0.63 && s < 0.7 && side < 0.3)
                // The flank away from the light is a shade darker.
                let shaded = side < -(w - 1.05) && s > 0.1
                return isRed ? (shaded ? .redShade : .red) : (shaded ? .shade : .body)
            }
            let f = tailHalfWidth(s)
            if f > 0, dist <= f, !(s > 0.94 && abs(side) < (s - 0.94) / 0.06 * 1.3) {
                return Int((abs(side) * 1.4).rounded(.down)) % 2 == 0 ? .fin : .finRay
            }
            return .water
        }

        var part = [Part](repeating: .water, count: n * n)
        for y in 0..<n { for x in 0..<n { part[y * n + x] = classify(Double(x) + 0.5, Double(y) + 0.5) } }
        func solid(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < n, y < n else { return false }
            return part[y * n + x] != .water
        }

        // Water: depth bands round a lighter middle, dithered at each band's edge.
        for y in 0..<n {
            for x in 0..<n {
                let dx = Double(x) + 0.5 - 28, dy = Double(y) + 0.5 - 26
                let d = (dx * dx + dy * dy).squareRoot() + ((x + y) & 1 == 0 ? 0.9 : -0.9)
                canvas.plot(x, y, d < 16 ? light : d < 28 ? mid : deep)
            }
        }
        for (x, y) in [(14, 15), (15, 15), (47, 12), (11, 41), (12, 41), (50, 49), (22, 52), (44, 22), (53, 31), (19, 25)] {
            canvas.plot(x, y, glint)
        }
        // The ripple: a bright ring the koi curls round, and a fainter one spreading away from it.
        for y in 0..<n {
            for x in 0..<n {
                let dx = Double(x) + 0.5 - center.x, dy = Double(y) + 0.5 - center.y
                let d = (dx * dx + dy * dy).squareRoot()
                let away = dx / max(1e-9, d) // 1 = straight away from the koi, on the right
                if abs(d - 5.2) < 0.5 { canvas.plot(x, y, ring) }
                else if abs(d - 18.5) < 0.5, away > 0.15 { canvas.plot(x, y, away > 0.45 ? ringMid : ringFaint) }
            }
        }
        // The koi's shadow on the pond floor, down and to the right.
        for y in 0..<n {
            for x in 0..<n where solid(x - 1, y - 2) && !solid(x, y) { canvas.blend(x, y, floorShadow, 0.7) }
        }
        // The koi.
        for y in 0..<n {
            for x in 0..<n {
                switch part[y * n + x] {
                case .water: break
                case .body: canvas.plot(x, y, white)
                case .red: canvas.plot(x, y, red)
                case .shade: canvas.plot(x, y, whiteShade)
                case .redShade: canvas.plot(x, y, redShade)
                case .fin: canvas.plot(x, y, fin)
                case .finRay: canvas.plot(x, y, finRay)
                }
            }
        }
        // A one-cell outline round it all, so it reads at any size.
        for y in 0..<n {
            for x in 0..<n where !solid(x, y) && (solid(x + 1, y) || solid(x - 1, y) || solid(x, y + 1) || solid(x, y - 1)) {
                canvas.plot(x, y, outline)
            }
        }
        // Eyes, either side of the head.
        let e = spine(0.06), h = heading(0.06)
        for side in [-1.0, 1.0] {
            let w = bodyHalfWidth(0.06) * 0.5
            canvas.plot(Int((e.x + side * -h.y * w).rounded(.down)), Int((e.y + side * h.x * w).rounded(.down)), outline)
        }
        return canvas
    }

    // MARK: Pixels

    /// The macOS icon's rounded square on a 1024 canvas: 824 across, 100 in from each edge, corners of
    /// about 185. Coverage 0…1 of the point (x, y), in 1024-canvas units.
    static func inside(_ x: Double, _ y: Double) -> Bool {
        let lo = 100.0, hi = 924.0, r = 185.0
        let cx = min(max(x, lo + r), hi - r), cy = min(max(y, lo + r), hi - r)
        let dx = x - cx, dy = y - cy
        return x >= lo && x <= hi && y >= lo && y <= hi && dx * dx + dy * dy <= r * r
    }

    static func draw(size: Int) -> [UInt8] {
        let pic = picture()
        var out = [UInt8](repeating: 0, count: size * size * 4)
        let unit = 1024.0 / Double(size)
        let sub = size >= 512 ? 2 : 4 // subsamples per axis for the smooth edge
        for y in 0..<size {
            for x in 0..<size {
                var hits = 0
                for j in 0..<sub {
                    for i in 0..<sub {
                        let px = (Double(x) + (Double(i) + 0.5) / Double(sub)) * unit
                        let py = (Double(y) + (Double(j) + 0.5) / Double(sub)) * unit
                        if inside(px, py) { hits += 1 }
                    }
                }
                let o = (y * size + x) * 4
                // A soft shadow under the square, as the system's own icons have.
                if hits == 0 {
                    let cx = (Double(x) + 0.5) * unit, cy = (Double(y) + 0.5) * unit - 10
                    let shadow = inside(cx, cy) ? 0.22 : inside(cx, cy - 8) ? 0.12 : 0
                    out[o + 3] = UInt8(shadow * 255)
                    continue
                }
                let alpha = Double(hits) / Double(sub * sub)
                let cell = pic.color(Int(Double(x) * unit / 16), Int(Double(y) * unit / 16))
                out[o] = UInt8((Double(cell.r) * alpha).rounded())
                out[o + 1] = UInt8((Double(cell.g) * alpha).rounded())
                out[o + 2] = UInt8((Double(cell.b) * alpha).rounded())
                out[o + 3] = UInt8((alpha * 255).rounded())
            }
        }
        return out
    }

    /// A box average by `factor` (premultiplied, so averaging is right).
    static func downsample(_ src: [UInt8], from big: Int, by factor: Int) -> [UInt8] {
        let size = big / factor
        var out = [UInt8](repeating: 0, count: size * size * 4)
        let area = factor * factor
        for y in 0..<size {
            for x in 0..<size {
                var sum = [0, 0, 0, 0]
                for j in 0..<factor {
                    for i in 0..<factor {
                        let o = ((y * factor + j) * big + x * factor + i) * 4
                        for k in 0..<4 { sum[k] += Int(src[o + k]) }
                    }
                }
                let o = (y * size + x) * 4
                for k in 0..<4 { out[o + k] = UInt8((sum[k] + area / 2) / area) }
            }
        }
        return out
    }
}
