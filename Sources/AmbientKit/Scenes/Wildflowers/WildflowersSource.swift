import Foundation

// The soil's strata: lines of this scene's own Swift, word for word — the clock, a seed going in, a
// stem climbing, a bloom opening and going to seed — pressed end to end into the earth the bed grows
// from. `WildflowersTests` checks each one against the sources it came from.

enum WildflowersSource {
    static let lines: [String] = [
        "public func update(dt: Double) {",
        "clock += dt",
        "readClock()",
        "year = t - whole",
        "topUpBed()",
        "updateWind()",
        "stepPlants(dt)",
        "static let yearSeconds = 1200.0",
        "var plants: [Plant]",
        "func seedBed() {",
        "func sow(_ s: Int, x: Double, vigor: Double, when: Sowing, planted: Bool) -> Int {",
        "let sp = Wildflowers.species[s]",
        "p.sprouted = true",
        "case seed, sprout, stem, bud, bloom, seedHead, dry",
        "p.grow = min(full, p.grow + p.rate * dt)",
        "p.open = min(1, p.open + dt / 20)",
        "p.fade = min(1, p.fade + dt / 50)",
        "p.seeds -= 1",
        "letSeedGo(from: i)",
        "p.dry = min(1, p.dry + dt / 90)",
        "shedLeaves(i, &p)",
        "p.wakeYear = yearIndex + 1",
        "if p.fall >= 1 { p.live = false }",
        "func wither(_ i: Int) {",
        "plants[i].live = false",
        "func pick(_ i: Int) {",
        "pickedCount += 1",
        "plants[i].rebud = 5",
        "sownCount += 1",
        "func wind(_ x: Double) -> Double {",
        "gust = pow(Noise.smooth(clock * 0.05, seed: noiseSeed &+ 3), 2.0)",
        "snowCover = Wildflowers.snowDepth(y)",
        "func strike() {",
        "flash = 1",
        "strikes += 1",
        "func stepMotes(_ dt: Double) {",
        "m.phase += f * 2.6",
        "moteCount -= 1",
        "let w = wind(p.x)",
        "pen.glyph(g, x, y, sc)",
        "func drawSoil(_ pen: WildflowersPen) {",
    ]

    /// Every line end to end, two spaces between, as glyph bytes: what the strata are made of.
    static let stream: [UInt8] = Array(lines.joined(separator: "  ").utf8) + [32, 32]
}
