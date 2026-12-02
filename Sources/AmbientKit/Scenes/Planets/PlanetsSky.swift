import Foundation

// The sky behind the giant: deep blue-violet space, a veil of nebula in two colours (violet-magenta and
// teal), and three layers of stars. The whole sky drifts slowly sideways, each layer at its own pace
// (the far stars slowest, the near ones fastest), as if the view were circling the giant — so over an
// hour new stretches of nebula and new constellations come round, and no star sits on one pixel for long.
//
// The nebula is found a column at a time, in world coordinates, as the drift brings each new column in
// (one every few seconds), into a ring buffer one copy from the canvas; its dither is fixed to the world,
// so it never shimmers as it drifts. The stars are hashed per world cell every frame: nothing is stored.

final class PlanetsSky {
    let width: Int
    let height: Int
    let unit: Double
    let seed: UInt64

    /// The layers' drift so far, in pixels.
    var panFar = 0.0
    var panNeb = 0.0
    var panMid = 0.0
    var panNear = 0.0
    static let farSpeed = 1.0 / 16
    static let nebSpeed = 1.0 / 11
    static let midSpeed = 1.0 / 8
    static let nearSpeed = 1.0 / 4

    // The nebula's ring buffer: `bufW` columns, row-major; world column c lives in slot c mod bufW.
    let bufW: Int
    let neb: UnsafeMutablePointer<UInt8>
    /// World columns up to (not including) this one are in the buffer (the last `bufW` of them).
    private var filledTo = 0
    private let nebSeed: UInt64
    private let hueSeed: UInt64
    private let bandPhase: Double
    private let bandPhase2: Double

    /// The pointer, when it is near: stars around it brighten.
    var hand: Vec2?
    var handGlow = 0.0

    init(size: PixelSize, unit: Double, seed: UInt64) {
        width = size.width
        height = size.height
        self.unit = unit
        self.seed = seed
        var dice = PlanetsDice(seed: seed ^ 0x5_C1E5)
        nebSeed = dice.next()
        hueSeed = dice.next()
        bandPhase = dice.range(0, 2 * Double.pi)
        bandPhase2 = dice.range(0, 2 * Double.pi)
        // Each seed starts somewhere else along the drift.
        let start = dice.range(0, 4000)
        panFar = start * 0.3
        panNeb = start * 0.55
        panMid = start * 0.7
        panNear = start
        bufW = width + 2
        neb = .allocate(capacity: bufW * height)
        neb.initialize(repeating: PlanetsInk.space0, count: bufW * height)
        let base = Int(panNeb.rounded(.down))
        filledTo = base
        fillNebula(through: base + width + 1)
    }

    deinit { neb.deallocate() }

    func update(dt: Double) {
        panFar += Self.farSpeed * dt
        panNeb += Self.nebSpeed * dt
        panMid += Self.midSpeed * dt
        panNear += Self.nearSpeed * dt
    }

    // MARK: The nebula

    /// Make sure world columns up to `last` (inclusive) are in the buffer.
    private func fillNebula(through last: Int) {
        // Only the last bufW columns can show: a drift that has run far ahead since the last draw skips
        // straight to them.
        if last - filledTo >= bufW { filledTo = last - bufW + 1 }
        while filledTo <= last {
            let c = filledTo
            let slot = ((c % bufW) + bufW) % bufW
            for y in 0..<height { neb[y * bufW + slot] = nebulaInk(c, y) }
            filledTo += 1
        }
    }

    /// The nebula at a world pixel: space, or a step of one of the two veils.
    func nebulaInk(_ xw: Int, _ y: Int) -> UInt8 {
        let u = max(0.2, unit)
        let X = Double(xw) / u, Y = Double(y) / u, H = Double(height) / u
        let b = PlanetsDither.at(xw & 3, y)
        // The veil keeps to a band that wanders up and down the sky as it drifts by.
        let centre = H * (0.5 + 0.3 * sin(X / 230 + bandPhase) + 0.12 * sin(X / 83 + bandPhase2))
        let t = (Y - centre) / (H * 0.36)
        let band = exp(-t * t)
        // Billows: four octaves, each turned a different way so no grid shows, bent by a slow warp so
        // they curl; and filaments where a ridged octave peaks.
        let wx = (octave(X, Y, 64, 0.4, nebSeed &+ 7) - 0.5) * 70
        let wy = (octave(X + 13.7, Y + 4.1, 64, 1.3, nebSeed &+ 8) - 0.5) * 50
        let qx = X + wx, qy = Y + wy
        let f = octave(qx, qy, 110, 0.0, nebSeed) * 0.5
            + octave(qx, qy, 48, 0.9, nebSeed &+ 1) * 0.28
            + octave(qx, qy, 21, 2.1, nebSeed &+ 2) * 0.14
            + octave(qx, qy, 9, 3.3, nebSeed &+ 4) * 0.08
        let rdg = 1 - abs(2 * octave(qx, qy, 58, 1.7, nebSeed &+ 5) - 1)
        let d = ((f - 0.38) * 2.5 + rdg * rdg * rdg * 0.42) * band
        let level = clamp(Int((d * 5.6 + (b - 0.5) * 0.7).rounded(.down)), 0, 6)
        if level <= 0 {
            // Space: two blues, the lighter in broad soft patches.
            let s = octave(X, Y, 180, 2.6, nebSeed &+ 3) + (b - 0.5) * 0.08
            return s > 0.62 ? PlanetsInk.space1 : PlanetsInk.space0
        }
        // The veils' colour: violet or teal, its border curling with the billows (warped, the grid turned).
        let h = octave(qx + 40, qy, 150, 0.7, hueSeed) * 0.8 + octave(qx, qy, 61, 2.3, hueSeed &+ 1) * 0.2 + (b - 0.5) * 0.1
        return h > 0.46 ? Self.violet[level - 1] : Self.teal[level - 1]
    }

    /// One octave of value noise at `scale`, its grid turned by `angle`.
    @inline(__always)
    private func octave(_ x: Double, _ y: Double, _ scale: Double, _ angle: Double, _ seed: UInt64) -> Double {
        let c = cos(angle), s = sin(angle)
        return Noise.smooth((x * c - y * s) / scale, (x * s + y * c) / scale, seed: seed)
    }

    static let violet: [UInt8] = [PlanetsInk.nebV1, PlanetsInk.nebV2, PlanetsInk.nebV3, PlanetsInk.nebV4, PlanetsInk.nebV5, PlanetsInk.nebV6]
    static let teal: [UInt8] = [PlanetsInk.nebT1, PlanetsInk.nebT2, PlanetsInk.nebT3, PlanetsInk.nebT4, PlanetsInk.nebT4, PlanetsInk.nebT5]

    /// The nebula into the canvas: two contiguous runs a row.
    func drawNebula(into c: PlanetsCanvas) {
        let base = Int(panNeb.rounded(.down))
        if base + width + 1 >= filledTo { fillNebula(through: base + width + 1) }
        let start = ((base % bufW) + bufW) % bufW
        let first = min(width, bufW - start)
        for y in 0..<height {
            let src = neb + y * bufW
            let dst = c.px + y * width
            dst.update(from: src + start, count: first)
            if first < width { (dst + first).update(from: src, count: width - first) }
        }
    }

    // MARK: Stars

    /// One frame of all three layers of stars, at `time` (seconds; drives the twinkle).
    func drawStars(into c: PlanetsCanvas, time: Double) {
        drawLayer(c, time: time, pan: panFar, cell: 5, density: 0.16, salt: 1, kind: 0)
        drawLayer(c, time: time, pan: panMid, cell: 13, density: 0.42, salt: 2, kind: 1)
        drawLayer(c, time: time, pan: panNear, cell: 38, density: 0.55, salt: 3, kind: 2)
    }

    /// A star's twinkle, 0 … 1: a triangle wave at its own pace and phase.
    @inline(__always)
    static func twinkle(_ time: Double, _ h: UInt64) -> Double {
        let rate = 0.12 + Double((h >> 40) & 0xFF) / 255 * 0.5
        let phase = Double((h >> 48) & 0xFF) / 255
        var f = time * rate + phase
        f -= f.rounded(.down)
        return abs(f * 2 - 1)
    }

    private func drawLayer(_ c: PlanetsCanvas, time: Double, pan: Double, cell: Int, density: Double, salt: UInt64, kind: Int) {
        let x0 = Int(pan.rounded(.down))
        let i0 = x0 / cell - 1, i1 = (x0 + width) / cell + 1
        let rows = height / cell + 1
        let layerSeed = seed &+ salt &* 0x9E37_79B9
        let threshold = UInt64(density * 65536)
        let hand = self.hand
        let reach = 40 * unit, reach2 = reach * reach
        let glow = handGlow
        for j in 0...rows {
            for i in i0...i1 {
                let h = PlanetsHash.word(i, j, layerSeed)
                guard h & 0xFFFF < threshold else { continue }
                let x = i * cell + Int((h >> 16) % UInt64(cell)) - x0
                let y = j * cell + Int((h >> 24) % UInt64(cell))
                guard x >= -2, x < width + 2, y >= -2, y < height + 2 else { continue }
                var v = Self.twinkle(time, h)
                if let hand, glow > 0 {
                    let dx = Double(x) - hand.x, dy = Double(y) - hand.y
                    let d2 = dx * dx + dy * dy
                    if d2 < reach2 { v += glow * (1 - d2.squareRoot() / reach) * 1.2 }
                }
                let family = Int((h >> 32) & 7)
                switch kind {
                case 0:
                    c.plot(x, y, v > 0.82 ? PlanetsInk.starDim : PlanetsInk.starFaint)
                case 1:
                    let grade = Double((h >> 36) & 15) / 15
                    let b = v * 0.6 + grade * 0.5
                    if b > 0.92 { c.plot(x, y, Self.familyInk(family)) }
                    else if b > 0.62 { c.plot(x, y, PlanetsInk.starMid) }
                    else if b > 0.3 { c.plot(x, y, PlanetsInk.starDim) }
                    else { c.plot(x, y, PlanetsInk.starFaint) }
                default:
                    let big = (h >> 56) & 3 == 0
                    if v > 0.86 {
                        c.sparkle(x, y, core: PlanetsInk.white, arm: Self.familyInk(family), reach: big ? 2 : 1,
                                  tip: PlanetsInk.starDim)
                    } else if v > 0.55 {
                        c.sparkle(x, y, core: Self.familyInk(family), arm: PlanetsInk.starDim, reach: big ? 1 : 0)
                    } else {
                        c.plot(x, y, v > 0.25 ? PlanetsInk.starMid : PlanetsInk.starDim)
                    }
                }
            }
        }
    }

    /// A star's colour family: mostly white, then gold, cyan and pink.
    @inline(__always)
    static func familyInk(_ f: Int) -> UInt8 {
        switch f {
        case 0, 1, 2: PlanetsInk.white
        case 3, 4: PlanetsInk.gold
        case 5, 6: PlanetsInk.cyan
        default: PlanetsInk.pink
        }
    }
}
