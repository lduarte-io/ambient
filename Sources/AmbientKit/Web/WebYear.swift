import Foundation

// The year of a seasonal scene as the web page sees it (VX-1099): one phase, 0 ..< 1, where 0 is the first
// day of spring and the four seasons are the four quarters — and how `seekYear` turns a scene to a phase.
//
// Each seasonal scene keeps its year its own way (read 2026-11-27):
//
// - `tea-garden`, `high-country`, `valley` — a 1200 s year (`yearPhase`, its seasons the quarters from
//   spring) and a day of its own (96 s, 90 s, 90 s). Seek road: RUN ON — the scene itself runs forward
//   unseen to the phase, then on to the middle of a day (`dayPhase` 0.42 … 0.58 for the garden and the
//   high country, 0.40 … 0.60 for the valley: full daylight in every season of each). The garden and the
//   high country also have an initialiser that places the year (`init(size:seed:year:day:)`), and a
//   fresh build of the same place at the phase was tried first: it is cheaper in all (one step), but that
//   one step is the scene's whole warm-up, 24-35 ms in the module at 576 x 373 — over the 8 ms a step may
//   take — where running on costs at most a third of a second spread over steps of about 8 ms.
// - `city` — its own 1200 s year (`CityYear`, quarters from spring) beside the true time of day, and an
//   initialiser that places it (`yearPhase:`). Seek road: FRESH — the same city (the same seed builds the
//   same street) built at the phase and dissolved in: one step of 3-6 ms. Its sky keeps the visitor's own
//   hour, as it does on the Mac: the city has no day of its own to choose.
// - `bonsai` — a 600 s year (`year`) that is NOT in quarters: 0 is late winter, the blossom comes at
//   about 0.1, high summer 0.35, the turn 0.6, bare winter from 0.82. Its seasons, read off its own
//   curves (`density`, `blossom`, `leafColor`, `isWinter`): spring 0.02 ..< 0.29 (the first leaves to
//   the last fresh green), summer 0.29 ..< 0.50, autumn 0.50 ..< 0.82 (the first turning to bare),
//   winter 0.82 ..< 1.02. The page's quarters map onto these four spans linearly, each its own length.
//   No day. Seek road: RUN ON (the tree is years of growth and pruning; a fresh one would be another
//   tree).
//
// Where each season reads as itself (`seasons`, VX-1100). The quarters are the year's calendar, not its
// look: the valley lies under snow and the high country's meadow is white until well into the spring
// quarter, so a glyph that turned the year a fixed way into the quarter (0.06 for spring) landed on a
// winter picture there. Each scene names the page phase, one per season, from which that season reads
// as itself — the phase a season glyph turns the year to (a run-on seek lands a little later, at the next
// midday). Chosen by looking: the stills at the landing, over several seeds, at 288 × 187 and 293 × 633
// (the site's notes/runs/vx-1100/u3-behaviour.md has the sheets), and the snow on the ground measured
// over 250 seeds (the valley's spring from 0.12 and the high country's from 0.19 land on no snow; the
// high country's spring squalls stop starting at 0.2).

struct WebYear: @unchecked Sendable {
    /// The page's phase of the scene's year, read off a scene of this kind (nil: not this kind).
    let read: (any AmbientScene) -> Double?
    let road: Road
    /// The page phases (0 ..< 1, quarters from spring) where spring, summer, autumn and winter each read as
    /// themselves, in that order, increasing.
    let seasons: [Double]

    enum Road {
        /// Build the same place (size, seed) at a page phase.
        case fresh((PixelSize, UInt64, Double) -> any AmbientScene)
        case runOn(RunOn)
    }

    struct RunOn {
        /// Simulated seconds in one of the scene's years.
        let yearSeconds: Double
        /// The scene's own year, 0 ..< 1, read off a scene of this kind.
        let sceneYear: (any AmbientScene) -> Double?
        /// The page's phase as the scene's own year.
        let toScene: (Double) -> Double
        /// After reaching the phase, run on until this holds (the middle of a day), at most `landingCap`
        /// simulated seconds more. Nil: land at once.
        let landing: ((any AmbientScene) -> Bool)?
        let landingCap: Double
    }

    // MARK: The scenes

    static let teaGarden = WebYear(
        read: { ($0 as? TeaGarden)?.yearPhase },
        road: .runOn(RunOn(
            yearSeconds: TeaGarden.yearLength,
            sceneYear: { ($0 as? TeaGarden)?.yearPhase },
            toScene: { wrap($0) },
            landing: { scene in
                guard let t = scene as? TeaGarden else { return true }
                return t.dayPhase >= 0.42 && t.dayPhase <= 0.58
            },
            landingCap: TeaGarden.dayLength * 1.5)),
        // the cherry in blossom (full from 0.135), the hydrangeas, the maple turned red, snow (0.82 on)
        seasons: [0.12, 0.30, 0.58, 0.82])

    static let highCountry = WebYear(
        read: { ($0 as? HighCountry)?.yearPhase },
        road: .runOn(RunOn(
            yearSeconds: HighCountry.yearLength,
            sceneYear: { ($0 as? HighCountry)?.yearPhase },
            toScene: { wrap($0) },
            landing: { scene in
                guard let h = scene as? HighCountry else { return true }
                return h.dayPhase >= 0.42 && h.dayPhase <= 0.58
            },
            landingCap: HighCountry.dayLength * 1.5)),
        // the meadow green and the aspens in new leaf (the snow melted, the squalls over), high summer, the
        // aspens gold, the meadow under snow (its first snowfalls come late)
        seasons: [0.19, 0.30, 0.60, 0.85])

    static let city = WebYear(
        read: { ($0 as? CityScene)?.year.phase },
        road: .fresh { size, seed, phase in
            CityScene(size: size, seed: seed, environment: .shared, timeZone: AmbientEnvironment.shared.timeZone,
                      twelveHour: nil, yearPhase: wrap(phase))
        },
        // the street trees in blossom (full 0.085 … 0.14), in leaf, turned, snow and the lights
        seasons: [0.09, 0.30, 0.60, 0.82])

    static let valley = WebYear(
        read: { ($0 as? Valley)?.yearPhase },
        road: .runOn(RunOn(
            yearSeconds: Valley.yearLength,
            sceneYear: { ($0 as? Valley)?.yearPhase },
            toScene: { wrap($0) },
            landing: { scene in
                guard let v = scene as? Valley else { return true }
                return v.dayPhase >= 0.40 && v.dayPhase <= 0.60
            },
            landingCap: Valley.dayLength * 1.5)),
        // the tree in blossom over green grass (the snow gone), in full leaf, turned orange, snow
        seasons: [0.12, 0.30, 0.60, 0.80])

    /// Where the bonsai's four seasons begin in its own year, and where the next spring begins.
    static let bonsaiSeasons: [Double] = [0.02, 0.29, 0.50, 0.82, 1.02]

    static let bonsai = WebYear(
        read: { ($0 as? Bonsai).map { bonsaiPagePhase($0.year) } },
        road: .runOn(RunOn(
            yearSeconds: Bonsai.yearSeconds,
            sceneYear: { ($0 as? Bonsai)?.year },
            toScene: { bonsaiSceneYear($0) },
            landing: nil,
            landingCap: 0)),
        // the blossom, the full green, the leaves turned, bare and snowing (its seasons are already mapped
        // onto the quarters: bonsaiSceneYear)
        seasons: [0.06, 0.30, 0.60, 0.80])

    /// The page's phase (quarters from spring) as the bonsai's own year.
    static func bonsaiSceneYear(_ page: Double) -> Double {
        let p = wrap(page)
        let q = min(3, Int(p * 4))
        let f = p * 4 - Double(q)
        let s = bonsaiSeasons[q] + f * (bonsaiSeasons[q + 1] - bonsaiSeasons[q])
        return wrap(s)
    }

    /// The bonsai's own year as the page's phase.
    static func bonsaiPagePhase(_ year: Double) -> Double {
        var y = wrap(year)
        if y < bonsaiSeasons[0] { y += 1 }
        var q = 3
        for k in 0..<4 where y < bonsaiSeasons[k + 1] {
            q = k
            break
        }
        let f = (y - bonsaiSeasons[q]) / (bonsaiSeasons[q + 1] - bonsaiSeasons[q])
        return wrap((Double(q) + clamp(f, 0, 1)) / 4)
    }

    /// Into 0 ..< 1 (a non-number reads as 0).
    static func wrap(_ p: Double) -> Double {
        guard p.isFinite else { return 0 }
        let f = p - p.rounded(.down)
        return f >= 1 ? 0 : f
    }
}
