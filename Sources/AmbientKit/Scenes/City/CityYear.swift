import Foundation

// The city's own year: about twenty minutes of it, a pure function of the time the scene has been given
// (`elapsed`, the sum of every `dt`), starting wherever the seed says. It never reads a clock and never
// counts frames, so at any speed the same seconds of scene time are the same day of the year. The year
// starts with the first day of spring: 0 ..< 0.25 spring, ..< 0.5 summer, ..< 0.75 autumn, ..< 1 winter.
// Everything seasonal in the city asks one of the curves below, each a smooth function of the phase, so
// the turns between seasons are gradual: buds before blossom, blossom before leaf, the leaves turning
// in stages before they let go, the first snow before the deep of winter, the thaw before the buds.

struct CityYear {
    static let length = 1200.0

    /// Where in the year the scene opened (0 ..< 1).
    var start: Double
    /// Scene seconds lived so far.
    var elapsed = 0.0
    /// 1 runs the year; a test sets 0 to hold a day of the year still while everything else runs.
    var rate = 1.0

    init(start: Double) { self.start = CityYear.wrap(start) }

    var phase: Double { CityYear.wrap(start + elapsed / CityYear.length) }

    /// 0 spring, 1 summer, 2 autumn, 3 winter.
    var season: Int { min(3, Int(phase * 4)) }

    mutating func advance(_ dt: Double) { elapsed += dt * rate }

    @inline(__always)
    static func wrap(_ p: Double) -> Double {
        let f = p - p.rounded(.down)
        return f >= 1 ? 0 : f
    }

    /// A curve that rises over `a … b` and falls over `c … d` (phases; none of the four wraps).
    @inline(__always)
    static func bump(_ p: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
        smoothstep(a, b, p) * (1 - smoothstep(c, d, p))
    }

    /// The phase with early spring carried on past the end of winter (0.75 … 1.25), so a winter curve
    /// can run through the turn of the year without a seam.
    @inline(__always)
    static func late(_ p: Double) -> Double { p < 0.25 ? p + 1 : p }

    // MARK: The climate

    /// Degrees: coldest in the middle of winter (about −6), warmest at midsummer (about 20).
    static func temperature(_ p: Double) -> Double { 13 * cos(2 * .pi * (p - 0.385)) + 7.5 }

    /// Half the day's length in hours: long evenings in summer, early dusk in winter.
    static func halfDay(_ p: Double) -> Double { (12 + 2.9 * sin(2 * .pi * (p - 0.08))) / 2 }

    /// The city's summer time, in hours on noon: 1 from early spring to the middle of autumn, eased
    /// over a few days at each end, so its summer evenings are long and golden.
    static func summerTime(_ p: Double) -> Double { bump(p, 0.03, 0.045, 0.61, 0.625) }

    /// 0 … 1, how much of summer's heat is in the air.
    static func heat(_ p: Double) -> Double { bump(p, 0.27, 0.34, 0.44, 0.5) }

    /// 0 … 1, how deep in the cold the year is: what falls is snow, and what has settled stays.
    static func frost(_ p: Double) -> Double { bump(late(p), 0.735, 0.78, 0.985, 1.03) }

    // MARK: The trees

    /// Buds on the bare twigs, before anything opens.
    static func bud(_ p: Double) -> Double { bump(p, 0.012, 0.05, 0.1, 0.17) }

    /// Blossom: out in the second week of spring, down by the middle of it.
    static func blossom(_ p: Double) -> Double { bump(p, 0.04, 0.085, 0.14, 0.205) }

    /// How much of the crown is in leaf: filling through spring, thinning through late autumn.
    static func leaf(_ p: Double) -> Double { bump(p, 0.075, 0.2, 0.585, 0.715) }

    /// 1 the pale green of new leaves … 0 the deep green of summer.
    static func fresh(_ p: Double) -> Double { 1 - smoothstep(0.15, 0.3, p) }

    /// How far the turning has gone: 0 green … 1 every leaf turned, and the first to turn long since rust.
    static func turned(_ p: Double) -> Double { smoothstep(0.48, 0.65, p) }

    /// How fast the leaves are coming down (0 … 1), strongest as the crowns thin.
    static func leafFall(_ p: Double) -> Double { bump(p, 0.54, 0.62, 0.69, 0.735) }

    /// How fast the petals are coming down (0 … 1).
    static func petalFall(_ p: Double) -> Double { bump(p, 0.075, 0.12, 0.17, 0.215) }
}
