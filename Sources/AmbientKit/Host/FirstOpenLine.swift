import CoreGraphics
import Foundation

// The first-open line's look (D3; notes/vx-1152-plan.md, Unit E, R-E1): one line in the scenes' own pixel
// face — the bonsai's 5x7 character-LCD face, copied here as the wildflowers copied it, so the scenes stay
// independent — one font pixel to one picture pixel, warm white with a one-pixel dark outline all round,
// centred, its ink 20 picture pixels below the picture's top edge. It fades in 1.5 s after the show is up,
// holds 4 s and is gone 8 s after the show came up. It is a layer of the show's window above the picture,
// never drawn into the Director's frame, so no clip and no thumbnail can carry it. FirstOpen decides
// whether a launch shows it.

public enum FirstOpenLine {
    /// The words: the ruling's own example (R-E4: PROVISIONAL, hers to word).
    public static let words = "Esc ends the show \u{00B7} Tab for scenes"

    // MARK: The timeline, in seconds after the show is up

    public static let delay = 1.5
    public static let fadeIn = 1.0
    public static let hold = 4.0
    public static let fadeOut = 1.5
    /// Fully in: the moment the showing is spent.
    public static var fullyIn: Double { delay + fadeIn }
    /// Gone.
    public static var gone: Double { delay + fadeIn + hold + fadeOut }

    /// The line's opacity `t` seconds after the show is up.
    public static func opacity(at t: Double) -> Double {
        if t < delay { return 0 }
        if t < fullyIn { return (t - delay) / fadeIn }
        if t < fullyIn + hold { return 1 }
        if t < gone { return 1 - (t - fullyIn - hold) / fadeOut }
        return 0
    }

    /// The same envelope as Core Animation keyframes over the line's visible span (`delay` to `gone`):
    /// opacity values and their key times, 0…1.
    public static var keyframes: (values: [Double], keyTimes: [Double]) {
        let span = gone - delay
        return ([0, 1, 1, 0], [0, fadeIn / span, (fadeIn + hold) / span, 1])
    }

    // MARK: The raster

    /// The line at one cell per picture pixel, row 0 at the top: each cell clear, outline or ink.
    public struct Raster: Equatable, Sendable {
        public enum Cell: UInt8, Sendable { case clear = 0, outline = 1, ink = 2 }
        public let width: Int
        public let height: Int
        public let cells: [Cell]
        public subscript(x: Int, y: Int) -> Cell { cells[y * width + x] }
    }

    /// Advance between glyphs, in pixels: five columns and one blank.
    public static let advance = 6
    /// From the picture's top edge to the ink's top, in picture pixels.
    public static let topMargin = 20

    /// `text` set in the face, with a one-cell outline round every ink cell (the raster's border is that
    /// outline). Seven rows of ink, eight when a glyph uses the face's descender row.
    public static func raster(_ text: String = words) -> Raster {
        let glyphs = text.map(columns(for:))
        let rows = glyphs.contains { $0.contains { $0 & 0x80 != 0 } } ? 8 : 7
        let inkWidth = max(0, glyphs.count * advance - 1)
        let width = inkWidth + 2, height = rows + 2
        var ink = [Bool](repeating: false, count: width * height)
        for (i, cols) in glyphs.enumerated() {
            for (c, bits) in cols.enumerated() {
                for r in 0..<rows where bits & (1 << UInt8(r)) != 0 {
                    ink[(r + 1) * width + 1 + i * advance + c] = true
                }
            }
        }
        var cells = [Raster.Cell](repeating: .clear, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                if ink[y * width + x] { cells[y * width + x] = .ink; continue }
                var near = false
                for dy in -1...1 {
                    for dx in -1...1 where !(dx == 0 && dy == 0) {
                        let nx = x + dx, ny = y + dy
                        if nx >= 0, nx < width, ny >= 0, ny < height, ink[ny * width + nx] { near = true }
                    }
                }
                if near { cells[y * width + x] = .outline }
            }
        }
        return Raster(width: width, height: height, cells: cells)
    }

    /// Where the raster sits in the show's view (points, y up): centred on the picture, its ink
    /// `topMargin` picture pixels below the picture's top edge, on the picture's own pixel grid.
    /// `picture` is the picture's frame at rest (ShowGeometry.pictureFrame).
    public static func frame(picture: CGRect, pixelScale: Double, raster: Raster) -> CGRect {
        let s = pixelScale.isFinite && pixelScale > 0 ? pixelScale : 1
        let across = Int((picture.width / s).rounded())
        let left = Double(max(0, (across - raster.width) / 2)) * s
        let top = Double(topMargin - 1) * s // the outline's row sits just above the ink
        return CGRect(x: picture.minX + left, y: picture.maxY - top - Double(raster.height) * s,
                      width: Double(raster.width) * s, height: Double(raster.height) * s)
    }

    // MARK: The image

    /// The ink: warm white at 92 %. The outline: black at 45 %. sRGB.
    public static let ink: (red: Double, green: Double, blue: Double, alpha: Double) = (0.957, 0.933, 0.875, 0.92)
    public static let outlineAlpha = 0.45

    /// The raster as an image, one image pixel a cell (the layer scales it up nearest-neighbour).
    public static func image(_ raster: Raster = raster()) -> CGImage? {
        var bytes = [UInt8](repeating: 0, count: raster.width * raster.height * 4)
        func premultiplied(_ v: Double, _ a: Double) -> UInt8 { UInt8((v * a * 255).rounded()) }
        for (i, cell) in raster.cells.enumerated() {
            switch cell {
            case .clear: continue
            case .outline:
                bytes[i * 4 + 3] = UInt8((outlineAlpha * 255).rounded())
            case .ink:
                bytes[i * 4] = premultiplied(ink.red, ink.alpha)
                bytes[i * 4 + 1] = premultiplied(ink.green, ink.alpha)
                bytes[i * 4 + 2] = premultiplied(ink.blue, ink.alpha)
                bytes[i * 4 + 3] = UInt8((ink.alpha * 255).rounded())
            }
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: raster.width, height: raster.height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: raster.width * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    // MARK: The face

    /// A glyph's five column bytes, bit 0 the top row, bit 7 the descender row. Printable ASCII is the
    /// face's; the middle dot is one pixel in the middle row; anything else is a space.
    static func columns(for ch: Character) -> [UInt8] {
        if ch == "\u{00B7}" { return [0x00, 0x00, 0x08, 0x00, 0x00] }
        guard let v = ch.asciiValue, v >= 32, v < 127 else { return [0, 0, 0, 0, 0] }
        let i = Int(v - 32) * 5
        return Array(face[i..<i + 5])
    }

    /// The bonsai's face, byte for byte (BonsaiFont): five column bytes per glyph, ASCII 32 to 126. Its
    /// slash, backslash and bar are the bonsai's own, cut to join from cell to cell.
    static let face: [UInt8] = [
        0x00, 0x00, 0x00, 0x00, 0x00, // space
        0x00, 0x00, 0x5F, 0x00, 0x00, // !
        0x00, 0x07, 0x00, 0x07, 0x00, // "
        0x14, 0x7F, 0x14, 0x7F, 0x14, // #
        0x24, 0x2A, 0x7F, 0x2A, 0x12, // $
        0x23, 0x13, 0x08, 0x64, 0x62, // %
        0x36, 0x49, 0x56, 0x20, 0x50, // &
        0x00, 0x00, 0x07, 0x00, 0x00, // '
        0x00, 0x1C, 0x22, 0x41, 0x00, // (
        0x00, 0x41, 0x22, 0x1C, 0x00, // )
        0x2A, 0x1C, 0x7F, 0x1C, 0x2A, // *
        0x08, 0x08, 0x3E, 0x08, 0x08, // +
        0x00, 0x80, 0x70, 0x30, 0x00, // ,
        0x08, 0x08, 0x08, 0x08, 0x08, // -
        0x00, 0x00, 0x60, 0x60, 0x00, // .
        0x60, 0x10, 0x08, 0x04, 0x03, // /
        0x3E, 0x51, 0x49, 0x45, 0x3E, // 0
        0x00, 0x42, 0x7F, 0x40, 0x00, // 1
        0x72, 0x49, 0x49, 0x49, 0x46, // 2
        0x21, 0x41, 0x49, 0x4D, 0x33, // 3
        0x18, 0x14, 0x12, 0x7F, 0x10, // 4
        0x27, 0x45, 0x45, 0x45, 0x39, // 5
        0x3C, 0x4A, 0x49, 0x49, 0x31, // 6
        0x41, 0x21, 0x11, 0x09, 0x07, // 7
        0x36, 0x49, 0x49, 0x49, 0x36, // 8
        0x46, 0x49, 0x49, 0x29, 0x1E, // 9
        0x00, 0x00, 0x14, 0x00, 0x00, // :
        0x00, 0x40, 0x34, 0x00, 0x00, // ;
        0x00, 0x08, 0x14, 0x22, 0x41, // <
        0x14, 0x14, 0x14, 0x14, 0x14, // =
        0x00, 0x41, 0x22, 0x14, 0x08, // >
        0x02, 0x01, 0x59, 0x09, 0x06, // ?
        0x3E, 0x41, 0x5D, 0x59, 0x4E, // @
        0x7C, 0x12, 0x11, 0x12, 0x7C, // A
        0x7F, 0x49, 0x49, 0x49, 0x36, // B
        0x3E, 0x41, 0x41, 0x41, 0x22, // C
        0x7F, 0x41, 0x41, 0x41, 0x3E, // D
        0x7F, 0x49, 0x49, 0x49, 0x41, // E
        0x7F, 0x09, 0x09, 0x09, 0x01, // F
        0x3E, 0x41, 0x41, 0x51, 0x73, // G
        0x7F, 0x08, 0x08, 0x08, 0x7F, // H
        0x00, 0x41, 0x7F, 0x41, 0x00, // I
        0x20, 0x40, 0x41, 0x3F, 0x01, // J
        0x7F, 0x08, 0x14, 0x22, 0x41, // K
        0x7F, 0x40, 0x40, 0x40, 0x40, // L
        0x7F, 0x02, 0x1C, 0x02, 0x7F, // M
        0x7F, 0x04, 0x08, 0x10, 0x7F, // N
        0x3E, 0x41, 0x41, 0x41, 0x3E, // O
        0x7F, 0x09, 0x09, 0x09, 0x06, // P
        0x3E, 0x41, 0x51, 0x21, 0x5E, // Q
        0x7F, 0x09, 0x19, 0x29, 0x46, // R
        0x26, 0x49, 0x49, 0x49, 0x32, // S
        0x03, 0x01, 0x7F, 0x01, 0x03, // T
        0x3F, 0x40, 0x40, 0x40, 0x3F, // U
        0x1F, 0x20, 0x40, 0x20, 0x1F, // V
        0x3F, 0x40, 0x38, 0x40, 0x3F, // W
        0x63, 0x14, 0x08, 0x14, 0x63, // X
        0x03, 0x04, 0x78, 0x04, 0x03, // Y
        0x61, 0x59, 0x49, 0x4D, 0x43, // Z
        0x00, 0x7F, 0x41, 0x41, 0x41, // [
        0x03, 0x04, 0x08, 0x10, 0x60, // backslash
        0x00, 0x41, 0x41, 0x41, 0x7F, // ]
        0x04, 0x02, 0x01, 0x02, 0x04, // ^
        0x40, 0x40, 0x40, 0x40, 0x40, // _
        0x00, 0x03, 0x07, 0x08, 0x00, // `
        0x20, 0x54, 0x54, 0x78, 0x40, // a
        0x7F, 0x28, 0x44, 0x44, 0x38, // b
        0x38, 0x44, 0x44, 0x44, 0x28, // c
        0x38, 0x44, 0x44, 0x28, 0x7F, // d
        0x38, 0x54, 0x54, 0x54, 0x18, // e
        0x00, 0x08, 0x7E, 0x09, 0x02, // f
        0x18, 0xA4, 0xA4, 0x9C, 0x78, // g
        0x7F, 0x08, 0x04, 0x04, 0x78, // h
        0x00, 0x44, 0x7D, 0x40, 0x00, // i
        0x20, 0x40, 0x40, 0x3D, 0x00, // j
        0x7F, 0x10, 0x28, 0x44, 0x00, // k
        0x00, 0x41, 0x7F, 0x40, 0x00, // l
        0x7C, 0x04, 0x78, 0x04, 0x78, // m
        0x7C, 0x08, 0x04, 0x04, 0x78, // n
        0x38, 0x44, 0x44, 0x44, 0x38, // o
        0xFC, 0x18, 0x24, 0x24, 0x18, // p
        0x18, 0x24, 0x24, 0x18, 0xFC, // q
        0x7C, 0x08, 0x04, 0x04, 0x08, // r
        0x48, 0x54, 0x54, 0x54, 0x24, // s
        0x04, 0x04, 0x3F, 0x44, 0x24, // t
        0x3C, 0x40, 0x40, 0x20, 0x7C, // u
        0x1C, 0x20, 0x40, 0x20, 0x1C, // v
        0x3C, 0x40, 0x30, 0x40, 0x3C, // w
        0x44, 0x28, 0x10, 0x28, 0x44, // x
        0x4C, 0x90, 0x90, 0x90, 0x7C, // y
        0x44, 0x64, 0x54, 0x4C, 0x44, // z
        0x00, 0x08, 0x36, 0x41, 0x00, // {
        0x00, 0x00, 0x7F, 0x00, 0x00, // |
        0x00, 0x41, 0x36, 0x08, 0x00, // }
        0x02, 0x01, 0x02, 0x04, 0x02, // ~
    ]
}
