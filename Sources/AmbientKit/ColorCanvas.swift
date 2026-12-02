import Foundation

// The colour drawing surface (plan §3.1): what a colour scene paints into. Hard pixels, one opaque
// colour each, at the scene's small logical resolution; the Director copies it to the 32-bit frame as it
// is, with no dithering. Coordinates are pixels, y down, origin top-left, exactly like `Canvas`.

public struct RGB: Sendable, Equatable {
    public var r: UInt8, g: UInt8, b: UInt8

    @inline(__always)
    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8) { self.r = r; self.g = g; self.b = b }

    /// `0xRRGGBB`; any higher bits are ignored.
    @inline(__always)
    public init(hex: UInt32) {
        self.init(UInt8((hex >> 16) & 0xFF), UInt8((hex >> 8) & 0xFF), UInt8(hex & 0xFF))
    }

    /// This colour moved `t` of the way to `other` (0 = this, 1 = other; clamped, a NaN reads as 0).
    @inline(__always)
    public func mixed(_ other: RGB, _ t: Float) -> RGB {
        let k = t >= 0 ? min(1, t) : 0
        @inline(__always) func mix(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8((Float(a) + (Float(b) - Float(a)) * k).rounded())
        }
        return RGB(mix(r, other.r), mix(g, other.g), mix(b, other.b))
    }

    /// Perceived brightness, 0 (black) … 1 (white): the Rec. 709 weights over the stored values. The
    /// burn-in bar calls a pixel bright when this is over 0.5.
    @inline(__always)
    public var luminance: Float {
        (0.2126 * Float(r) + 0.7152 * Float(g) + 0.0722 * Float(b)) / 255
    }

    public static let black = RGB(0, 0, 0)
    public static let white = RGB(255, 255, 255)

    /// The frame's pixel layout: `0xFFRRGGBB` (opaque; B, G, R, A in memory on this little-endian Mac).
    @inline(__always)
    var packed: UInt32 { 0xFF00_0000 | UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b) }

    @inline(__always)
    init(packed p: UInt32) {
        self.init(UInt8((p >> 16) & 0xFF), UInt8((p >> 8) & 0xFF), UInt8(p & 0xFF))
    }
}

public final class ColorCanvas {
    public let size: PixelSize
    public var width: Int { size.width }
    public var height: Int { size.height }
    /// Row-major pixels, `width * height` of them, each `0xFFRRGGBB` — the Director's frame layout, so a
    /// colour frame is one copy. Scenes inside the package may write it directly for a full-canvas pass
    /// (use `RGB.packed`); the alpha byte is forced opaque on the way to the frame either way.
    let pixels: UnsafeMutableBufferPointer<UInt32>

    public init(size: PixelSize) {
        self.size = size
        pixels = .allocate(capacity: size.count)
        pixels.initialize(repeating: RGB.black.packed)
    }

    deinit { pixels.deallocate() }

    public func clear(_ c: RGB) {
        pixels.update(repeating: c.packed)
    }

    /// The whole canvas into a 32-bit frame, every pixel opaque.
    func copy(into frame: UnsafeMutableBufferPointer<UInt32>) {
        precondition(frame.count >= size.count)
        for i in 0..<size.count { frame[i] = pixels[i] | 0xFF00_0000 }
    }

    /// The colour at a pixel; off the canvas reads black.
    @inline(__always)
    public func color(_ x: Int, _ y: Int) -> RGB {
        guard x >= 0, y >= 0, x < width, y < height else { return .black }
        return RGB(packed: pixels[y * width + x])
    }

    /// Opaque paint, clipped to the canvas.
    @inline(__always)
    public func plot(_ x: Int, _ y: Int, _ c: RGB) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        pixels[y * width + x] = c.packed
    }

    /// `c` over what is there at `alpha` (0 leaves the pixel, 1 replaces it; clamped).
    @inline(__always)
    public func blend(_ x: Int, _ y: Int, _ c: RGB, _ alpha: Float) {
        guard x >= 0, y >= 0, x < width, y < height, alpha > 0 else { return }
        let i = y * width + x
        pixels[i] = RGB(packed: pixels[i]).mixed(c, alpha).packed
    }

    /// Additive light: adds `c × amount` to what is there, each channel clamped at full.
    @inline(__always)
    public func add(_ x: Int, _ y: Int, _ c: RGB, _ amount: Float) {
        guard x >= 0, y >= 0, x < width, y < height, amount > 0 else { return }
        let i = y * width + x
        let p = RGB(packed: pixels[i])
        let k = min(amount, 4)
        @inline(__always) func lit(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8(min(255, (Float(a) + Float(b) * k).rounded()))
        }
        pixels[i] = RGB(lit(p.r, c.r), lit(p.g, c.g), lit(p.b, c.b)).packed
    }

    /// The rectangle of pixels `x ..< x + w`, `y ..< y + h`, clipped.
    public func fillRect(x: Int, y: Int, w: Int, h: Int, _ c: RGB) {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(width, x.addingReportingOverflow(w).overflow ? width : x + w)
        let y1 = min(height, y.addingReportingOverflow(h).overflow ? height : y + h)
        guard x0 < x1, y0 < y1 else { return }
        let p = c.packed
        for yy in y0..<y1 {
            let row = yy * width
            for xx in x0..<x1 { pixels[row + xx] = p }
        }
    }

    /// Every pixel whose centre lies within `radius` of `center` (the same rule as `Canvas.fillDisc`).
    public func fillDisc(center c: Vec2, radius r: Double, _ color: RGB) {
        guard r >= 0, c.isFinite, r.isFinite else { return }
        let ya = max(0, ifloor(c.y - r)), yb = min(height - 1, ifloor(c.y + r))
        let xa = max(0, ifloor(c.x - r)), xb = min(width - 1, ifloor(c.x + r))
        guard ya <= yb, xa <= xb else { return }
        let r2 = r * r, p = color.packed
        for y in ya...yb {
            let dy = Double(y) + 0.5 - c.y
            let row = y * width
            for x in xa...xb {
                let dx = Double(x) + 0.5 - c.x
                if dx * dx + dy * dy <= r2 { pixels[row + x] = p }
            }
        }
    }

    /// A one-pixel line, sampled densely enough to leave no gaps (the same rule as `Canvas.line`).
    public func line(from a: Vec2, to b: Vec2, _ c: RGB) {
        guard a.isFinite, b.isFinite else { return }
        let d = b - a
        let steps = max(1, Int(min(1e6, max(abs(d.x), abs(d.y)) * 1.5)))
        for k in 0...steps {
            let p = a + d * (Double(k) / Double(steps))
            plot(ifloor(p.x), ifloor(p.y), c)
        }
    }
}
