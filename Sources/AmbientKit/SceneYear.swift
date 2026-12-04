import Foundation

// A scene that keeps a year of its own — the Seasons group: where it stands in its year and in a day of its
// own, and the same place built standing at a point of them (VX-1155; notes/vx-1152-plan.md, R-A1).
//
// The one home of what a scene's year is. Each scene conforms in its own folder, beside its own clock, and
// nothing outside a scene reads or places its year but through this: the Director's rebuild
// (`Director.rebuilt` — a new pixel size on the Mac, `remake` on the web page) and the web glue's turn of the
// year (`WebShow.seekYear`). What faces the web page — the page's phase as quarters from spring, where each
// season reads as itself, which road a turn takes — is WebYear.swift's.

protocol SeasonalScene: AmbientScene {
    /// Seconds of the scene's own time in one of its years.
    static var yearSeconds: Double { get }
    /// Where it stands in its own year, 0 ..< 1, on its own calendar: the first day of spring at 0, but for the
    /// bonsai, whose 0 is late winter.
    var sceneYear: Double { get }
    /// Where it stands in a day of its own, 0 ..< 1 (0.5 is noon); nil where it keeps none (the city's sky
    /// follows the scenes' clock; the bonsai has no day).
    var sceneDay: Double? { get }
    /// This size and seed, built standing at `year` of its own year and at `day` of its own day (nil: the seed's
    /// own; a scene with no day reads no `day`). The plain `init(size:seed:)` IS this one asked for nothing, so
    /// the two cannot drift apart: every draw is made the same way either way, and the same seed builds the same
    /// place wherever it stands.
    init(size: PixelSize, seed: UInt64, year: Double?, day: Double?)
}
