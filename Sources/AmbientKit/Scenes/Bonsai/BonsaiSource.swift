import Foundation

// The bonsai's sap: lines of this package's own Swift, word for word (the koi pond, the noise, the
// canvas, and the bonsai's own growing), short enough to read on a trunk a few characters wide. The trunk
// shows them in order, each set against its left edge and indented as code is; a branch runs them end to
// end. `BonsaiTests` checks each one against the sources it came from.

enum BonsaiSource {
    static let lines: [String] = [
        "import Foundation",
        "final class Koi {",
        "let n = Self.joints",
        "var spine: [Vec2]",
        "var heading: Double",
        "var speed = 0.0",
        "func follow() {",
        "time += dt",
        "for p in pads {",
        "let d = b - a",
        "let dist = d.length",
        "if e > 0 {",
        "steer += edge * 2.6",
        "k.heading += turn * dt",
        "k.modeLeft -= dt",
        "switch k.mode {",
        "case .cruise, .drift:",
        "k.mode = .cruise",
        "let r = rng.unit()",
        "var z = state",
        "return z ^ (z >> 31)",
        "h ^= h >> 32",
        "return n * 2 - 1",
        "public enum Noise {",
        "let values: [Float]",
        "values = v",
        "let m = size - 1",
        "struct Leaf {",
        "var l = leaves[i]",
        "l.angle += l.spin * dt",
        "l.sink += dt / 14",
        "leaves[i] = l",
        "nextLeaf -= dt",
        "if nextLeaf <= 0 {",
        "leafIDs += 1",
        "updatePads(dt)",
        "updateLeaves(dt)",
        "var p = pads[i]",
        "p.angle += p.spin * dt",
        "pads[i] = p",
        "struct Ripple {",
        "let rings: Int",
        "for k in 0..<rings {",
        "let r2 = r * r",
        "for y in ys {",
        "for x in xs {",
        "plot(x, y, v, blend)",
        "let i = y * width + x",
        "case .set: pixels[i] = v",
        "let row = y * w",
        "let by = (y & 3) << 2",
        "last = (x, y)",
        "var rng: SplitMix64",
        "seed = rng.next()",
        "var age = 0.0",
        "while t <= 1 {",
        "let fwd = k.forward",
        "var steer = fwd",
        "let water: Water",
        "k.draw(into: canvas)",
        "self.seed = seed &+ 41",
        "veins = rng.int(9, 13)",
        "var velocity = Vec2.zero",
        "let margin = 0.42 * L",
        // And the tree's own: the bark carries the code that grows it.
        "func growTree(_ dt: Double, vigor: Double) {",
        "limbs[i].carry -= 1",
        "func thicken(_ dt: Double) {",
        "acc += scratch[j] + 0.35",
        "func bud() {",
        "woodDirty = true",
        "year += dt / Bonsai.yearSeconds",
        "sap += dt * Bonsai.sapRate",
        "limbs[i].scar = true",
        "pruneCount += 1",
        "func regrow(_ i: Int) {",
        "snowCover = max(0, snowCover - dt / 30)",
    ]

    /// The lines as glyph bytes, ready for the blitter.
    static let bytes: [[UInt8]] = lines.map { Array($0.utf8) }

    /// Every line end to end, two spaces between: what runs out along a branch.
    static let stream: [UInt8] = Array(lines.joined(separator: "  ").utf8) + [32, 32]
}
