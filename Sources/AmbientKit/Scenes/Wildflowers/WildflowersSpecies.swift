import Foundation

// The bed's species: eleven Colorado wildflowers and the grass between them, each a few lines of data.
// A bloom is drawn the way it is written here — rows of characters, top row first, the middle of the
// bottom row sitting on the stem — beside a second picture of the same shape that names each
// character's ink (a = the first ink, b = the second, c = the third).

struct WildflowersSpecies {
    /// How a bloom opens: a spire from the bottom up, a disc from its heart out, an umbel from the middle.
    enum Opening { case spire, disc, umbel }
    enum Habit { case straight, slender, prickly, grass }

    /// One character of a bloom: where it sits (cells right of the stem, cells above its top), and the
    /// share of the opening (0…1) at which it appears.
    struct Cell {
        let dx: Int
        let up: Int
        let glyph: UInt8
        let ink: WildflowersInk
        let at: Double
    }

    let name: String
    let cells: [Cell]
    /// Rows the bloom stands above the stem.
    let crown: Int
    /// What a side branch carries: one row of the same kind.
    let sprig: [Cell]
    let forks: Int
    /// Stem rows when full grown, for a picture 26 rows of air high.
    let height: ClosedRange<Double>
    /// The year's phase at which it sprouts, flowers and fades.
    let sprout: Double, flower: Double, fade: Double
    let leafL: UInt8, leafR: UInt8
    let leafEvery: Int
    /// The share of the stem that carries leaves.
    let leafSpan: ClosedRange<Double>
    let habit: Habit
    /// Its share of a bed with no favourites.
    let share: Double
    /// Hummingbirds sip here.
    let nectar: Bool

    init(_ name: String, bloom: [String], paint: [String], inks: [WildflowersInk], opening: Opening,
         sprig: String = "", sprigPaint: String = "", forks: Int = 0, height: ClosedRange<Double>,
         sprout: Double, flower: Double, fade: Double, leaves: (Character, Character), every: Int,
         span: ClosedRange<Double>, habit: Habit = .straight, share: Double, nectar: Bool = false) {
        self.name = name
        cells = WildflowersSpecies.compile(bloom, paint, inks, opening)
        crown = bloom.count
        self.sprig = sprig.isEmpty ? [] : WildflowersSpecies.compile([sprig], [sprigPaint], inks, .disc)
        self.forks = forks
        self.height = height
        self.sprout = sprout
        self.flower = flower
        self.fade = fade
        leafL = leaves.0.asciiValue ?? 60
        leafR = leaves.1.asciiValue ?? 62
        leafEvery = max(1, every)
        leafSpan = span
        self.habit = habit
        self.share = share
        self.nectar = nectar
    }

    static func compile(_ bloom: [String], _ paint: [String], _ inks: [WildflowersInk], _ opening: Opening) -> [Cell] {
        var out: [Cell] = []
        let rows = bloom.count
        for (r, line) in bloom.enumerated() {
            let glyphs = Array(line.utf8), keys = Array(paint[r].utf8)
            let mid = glyphs.count / 2
            let up = rows - 1 - r
            for (c, g) in glyphs.enumerated() where g > 32 {
                let key = c < keys.count ? Int(keys[c]) - 97 : 0
                let dx = c - mid
                let at: Double
                switch opening {
                case .spire: at = 0.12 + 0.8 * Double(up) / Double(max(1, rows - 1))
                case .disc:
                    let d = max(abs(dx), abs(up - (rows - 1) / 2))
                    at = 0.12 + 0.35 * Double(d) + 0.1 * Double(abs(dx + up) % 2)
                case .umbel: at = up == 0 ? 0.12 : 0.2 + 0.3 * Double(abs(dx))
                }
                out.append(Cell(dx: dx, up: up, glyph: g, ink: inks[clamp(key, 0, inks.count - 1)], at: min(0.95, at)))
            }
        }
        return out
    }

    // MARK: The bed

    static let pasque = WildflowersSpecies(
        "pasque", bloom: ["(o)"], paint: ["aba"], inks: [.pasque, .pollen], opening: .disc,
        height: 2...3, sprout: 0.012, flower: 0.045, fade: 0.19,
        leaves: ("\"", "\""), every: 1, span: 0...0.5, share: 0.07)

    static let goldenBanner = WildflowersSpecies(
        "banner", bloom: [",", "d", "b", "d", "b"], paint: ["b", "a", "a", "b", "a"],
        inks: [.bannerYellow, .bannerGold], opening: .spire,
        height: 4...7, sprout: 0.05, flower: 0.17, fade: 0.43,
        leaves: ("{", "}"), every: 2, span: 0.15...0.8, share: 0.08)

    static let columbine = WildflowersSpecies(
        "columbine", bloom: [" % ", "%*%"], paint: [" a ", "aba"],
        inks: [.columbineBlue, .columbineWhite], opening: .disc,
        sprig: "%*%", sprigPaint: "aba", forks: 1,
        height: 6...9, sprout: 0.06, flower: 0.21, fade: 0.47,
        leaves: ("{", "}"), every: 3, span: 0.05...0.5, habit: .slender, share: 0.11, nectar: true)

    static let blueFlax = WildflowersSpecies(
        "flax", bloom: ["*"], paint: ["a"], inks: [.flaxSky, .flaxPale], opening: .disc,
        sprig: "*", sprigPaint: "b", forks: 3,
        height: 6...9, sprout: 0.07, flower: 0.22, fade: 0.50,
        leaves: ("`", "'"), every: 2, span: 0.1...0.7, habit: .slender, share: 0.09)

    static let lupine = WildflowersSpecies(
        "lupine", bloom: ["'", "8", "&", "8", "&", "8"], paint: ["c", "b", "b", "a", "a", "a"],
        inks: [.lupinePurple, .lupineViolet, .lupinePale], opening: .spire,
        height: 5...8, sprout: 0.05, flower: 0.24, fade: 0.50,
        leaves: ("*", "*"), every: 2, span: 0.1...0.7, share: 0.11, nectar: true)

    static let paintbrush = WildflowersSpecies(
        "paintbrush", bloom: ["^", "W", "W"], paint: ["b", "a", "a"],
        inks: [.brushScarlet, .brushOrange], opening: .spire,
        height: 4...7, sprout: 0.08, flower: 0.26, fade: 0.55,
        leaves: ("<", ">"), every: 2, span: 0.1...0.85, share: 0.11, nectar: true)

    static let yarrow = WildflowersSpecies(
        "yarrow", bloom: ["+:+:+", " \\|/ "], paint: ["ababa", " ccc "],
        inks: [.yarrowWhite, .yarrowCream, .stemGreen], opening: .umbel,
        height: 5...8, sprout: 0.08, flower: 0.28, fade: 0.58,
        leaves: ("<", ">"), every: 1, span: 0.05...0.55, share: 0.10)

    static let fireweed = WildflowersSpecies(
        "fireweed", bloom: [".", ":", "x", "X", "x", "X", "X"], paint: ["c", "c", "b", "a", "b", "a", "a"],
        inks: [.firePink, .fireMagenta, .fireBud], opening: .spire,
        height: 7...10, sprout: 0.09, flower: 0.31, fade: 0.56,
        leaves: ("\\", "/"), every: 1, span: 0.2...0.95, share: 0.10, nectar: true)

    static let thistle = WildflowersSpecies(
        "thistle", bloom: ["\\W/", "(#)"], paint: ["aaa", "bbb"],
        inks: [.thistlePink, .thistleBulb], opening: .disc,
        sprig: "(W)", sprigPaint: "bab", forks: 1,
        height: 8...12, sprout: 0.07, flower: 0.33, fade: 0.58,
        leaves: ("<", ">"), every: 2, span: 0.05...0.85, habit: .prickly, share: 0.07)

    static let sunflower = WildflowersSpecies(
        "sunflower", bloom: ["***", "*@*", "***"], paint: ["aba", "bcb", "aba"],
        inks: [.sunGold, .sunDeep, .sunDisc], opening: .disc,
        height: 11...16, sprout: 0.08, flower: 0.35, fade: 0.60,
        leaves: ("{", "}"), every: 2, span: 0.1...0.8, share: 0.08)

    static let aster = WildflowersSpecies(
        "aster", bloom: ["\\|/", "-#-", "/|\\"], paint: ["aaa", "aba", "aaa"],
        inks: [.asterLavender, .pollen], opening: .disc,
        sprig: "(#)", sprigPaint: "aba", forks: 2,
        height: 5...8, sprout: 0.10, flower: 0.40, fade: 0.64,
        leaves: ("<", ">"), every: 2, span: 0.1...0.7, share: 0.10)

    static let grass = WildflowersSpecies(
        "grass", bloom: ["'", "\"", "^", "\""], paint: ["a", "a", "a", "a"],
        inks: [.grassHead], opening: .spire,
        sprig: "'", sprigPaint: "a", forks: 2,
        height: 5...11, sprout: 0.03, flower: 0.30, fade: 0.55,
        leaves: ("'", "'"), every: 99, span: 0...0, habit: .grass, share: 0.20)

    static let all: [WildflowersSpecies] = [
        pasque, goldenBanner, columbine, blueFlax, lupine, paintbrush,
        yarrow, fireweed, thistle, sunflower, aster, grass,
    ]
    static let sunflowerIndex = 9
    static let grassIndex = 11
}
