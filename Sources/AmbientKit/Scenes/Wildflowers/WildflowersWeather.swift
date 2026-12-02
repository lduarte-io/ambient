import Foundation

// The year's weather and the day, read from the clock. Nearly all of it is a pure function of the
// year's phase (and, for the spells of rain and snow, of the seconds run): how deep the snow lies, when
// the frost comes, when the two summer storms break. Only two things carry over from step to step: how
// wet the soil is, and the fading light of a lightning strike.

extension Wildflowers {
    /// Settled snow, 0…1, by the year alone: the late snow melting off through the first days of
    /// spring, nothing until the first falls of winter, deep by midwinter, sinking in the thaw.
    static func snowDepth(_ y: Double) -> Double {
        if y < 0.045 { return 0.55 * (1 - smoothstep(0, 0.045, y)) }
        if y < 0.765 { return 0 }
        if y < 0.86 { return smoothstep(0.765, 0.86, y) }
        if y < 0.955 { return 1 }
        return 1 - 0.45 * smoothstep(0.955, 1, y)
    }

    /// First frost: the weeks between the last seed heads and the first snow.
    static func frostAt(_ y: Double) -> Double {
        smoothstep(0.675, 0.715, y) * (1 - smoothstep(0.775, 0.82, y))
    }

    /// The share of the day the sun is up: long in high summer, short at midwinter.
    static func dayLength(_ y: Double) -> Double {
        0.5 + 0.06 * cos(2 * .pi * (y - 0.375))
    }

    /// Where this year's two thunderstorms fall (each year its own).
    func stormAt(_ k: Int) -> Double {
        let h = Double(wildflowersHash(yearIndex &* 2 &+ k, Int(truncatingIfNeeded: noiseSeed)) & 0xFFFF) / 65535
        return (k == 0 ? 0.325 : 0.425) + h * 0.035
    }

    func readWeather(_ dt: Double) {
        let y = year
        snowCover = Wildflowers.snowDepth(y)
        frost = Wildflowers.frostAt(y)
        let half = Wildflowers.dayLength(y) / 2
        light = 1 - smoothstep(half - 0.035, half + 0.035, abs(day - 0.5))

        // A summer storm: cloud builds, it breaks, it clears to a rainbow.
        storm = 0
        rainbow = 0
        for k in 0..<2 {
            let at = stormAt(k)
            let d = y - at
            storm = max(storm, smoothstep(-0.03, -0.012, d) * (1 - smoothstep(0.012, 0.024, d)))
            rainbow = max(rainbow, smoothstep(0.016, 0.026, d) * (1 - smoothstep(0.05, 0.062, d)))
        }
        // Spells of rain in spring, a drizzle or two in autumn; snow through the winter.
        // (A spell: a slow swell that comes round every minute or so, roughened so no two are alike.)
        let swell = 0.5 + 0.5 * sin(clock * 2 * .pi / 78 + Double(noiseSeed & 0xFF))
        let spell = 0.6 * swell + 0.4 * Noise.smooth(clock * 0.011, seed: noiseSeed &+ 21)
        let wetSeason = smoothstep(0.045, 0.075, y) * (1 - smoothstep(0.23, 0.28, y))
            + 0.6 * smoothstep(0.52, 0.56, y) * (1 - smoothstep(0.64, 0.68, y))
        rain = max(wetSeason * smoothstep(0.56, 0.72, spell), smoothstep(0.45, 0.8, storm))
        let building = smoothstep(0.755, 0.775, y) * (1 - smoothstep(0.85, 0.88, y))
        let winter = smoothstep(0.85, 0.88, y) * (1 - smoothstep(0.95, 0.975, y))
        let lateSnow = y < 0.03 ? 0.45 * (1 - y / 0.03) : 0
        snowing = max(building * (0.55 + 0.45 * spell), winter * smoothstep(0.42, 0.62, spell), lateSnow)
        overcast = max(max(rain, snowing * 0.8), smoothstep(0.1, 0.6, storm))

        guard dt > 0 else { return }
        wet = clamp(wet + (rain > 0.08 ? dt * rain / 10 : -dt / 75), 0, 1)
        flash *= exp(-dt * 5.5)
        if flash < 0.02 { flash = 0 }
        if storm > 0.55 {
            boltTimer -= dt
            if boltTimer <= 0 {
                boltTimer = rng.range(2.2, 6.5)
                strike()
            }
        }
    }

    /// Lightning: a jagged run of / and \ from the cloud to somewhere above the bed, and for a moment
    /// every character in the picture is lit.
    func strike() {
        flash = 1
        strikes += 1
        var c = rng.int(cols / 8, max(cols / 8, cols * 7 / 8))
        let from = min(max(2, groundRow / 7), groundRow)
        let to = max(from, groundRow - rng.int(3, max(3, groundRow / 3)))
        boltCount = 0
        var r = from
        while r <= to, boltCount + 3 <= bolt.count {
            let step = rng.int(0, 2) - 1
            bolt[boltCount] = Int16(clamp(c, 0, cols - 1))
            bolt[boltCount + 1] = Int16(r)
            bolt[boltCount + 2] = Int16(step)
            boltCount += 3
            c += step
            r += 1
        }
    }

    /// The snow's depth at a column, in rows: the cover, heaped into drifts.
    @inline(__always)
    func driftRows(_ c: Int) -> Double {
        guard snowCover > 0.01 else { return 0 }
        let heap = Noise.smooth(Double(c) * 0.11, seed: noiseSeed &+ 51)
        let fine = Noise.smooth(Double(c) * 0.43, seed: noiseSeed &+ 52)
        return snowCover * (0.6 + 3.6 * heap * heap + 0.8 * fine) * min(1.3, max(0.45, unit * 0.7))
    }
}
