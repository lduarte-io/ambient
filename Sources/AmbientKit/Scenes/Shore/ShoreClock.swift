import Foundation

// The shore's clock: the wall clock (`AmbientEnvironment.now`) broken into local parts by hand (no
// Calendar in the frame path), and what follows from it — how high the sun stands and where, for a beach
// at mid-northern latitude looking out to sea with the sun rising on the left and setting on the right;
// the moon's age, and when and where it stands in the night.

struct ShoreClock: Equatable {
    /// Local time as decimal hours, 0 ..< 24.
    var hours = 12.0
    var dayOfYear = 172
    var sunrise = 6.0
    var sunset = 18.0
    /// 0 = new, 0.5 = full, towards 1 = new again.
    var moonPhase = 0.5

    init() {}

    init(date: Date, timeZone: TimeZone) {
        self.init(date: date, secondsFromGMT: timeZone.secondsFromGMT(for: date),
                  daylightSaving: timeZone.daylightSavingTimeOffset(for: date))
    }

    /// With the zone's offsets already looked up (the scene asks the zone once a minute, not every frame).
    init(date: Date, secondsFromGMT: Int, daylightSaving: TimeInterval) {
        let t = date.timeIntervalSince1970
        guard t.isFinite, abs(t) < 4e10 else { return }
        let whole = t.rounded(.down)
        let local = Int(whole) + secondsFromGMT
        let days = Int((Double(local) / 86400).rounded(.down))
        let secs = local - days * 86400
        hours = (Double(secs) + (t - whole)) / 3600
        let years = Double(days) / 365.2425
        dayOfYear = Int((years - years.rounded(.down)) * 365.2425) + 1
        // The day is 12 h ± 2.7 h over the year; solar noon sits near the clock's (an hour later under
        // summer time).
        let noon = 12.1 + daylightSaving / 3600
        let half = (12 + 2.7 * sin(2 * .pi * Double(dayOfYear - 80) / 365.25)) / 2
        sunrise = noon - half
        sunset = noon + half
        // The moon's age from a known new moon (2000-01-06 18:14 UTC), over the synodic month.
        let age = (t - 947_182_440) / 86400 / 29.530_588_853
        moonPhase = age - age.rounded(.down)
    }

    var dayLength: Double { sunset - sunrise }

    /// The sun's height at noon today, degrees.
    var noonElevation: Double { 50 + 22 * sin(2 * .pi * Double(dayOfYear - 80) / 365.25) }

    /// The sun's height now, degrees: an arc through the day, a mirrored one under the horizon at night.
    var sunElevation: Double {
        let track = (hours - sunrise) / dayLength
        if track >= 0, track <= 1 { return noonElevation * sin(.pi * track) }
        var h = hours - sunset
        if h < 0 { h += 24 }
        return -40 * sin(.pi * clamp(h / (24 - dayLength), 0, 1))
    }

    /// Past solar noon (the twilight before midnight is dusk's, after it dawn's).
    var isEvening: Bool { hours > (sunrise + sunset) / 2 }

    /// Where the sun is across the sky: −1 rising (left) … 0 noon (straight out to sea) … +1 setting
    /// (right).
    var sunAzimuth: Double { clamp((hours - sunrise) / dayLength, 0, 1) * 2 - 1 }

    /// 0 half an hour after sunset … 1 half an hour before sunrise; outside 0…1 the moon is down.
    var moonTrack: Double {
        let start = sunset + 0.5, length = 24 - dayLength - 1
        var h = hours - start
        if h < -1 { h += 24 }
        return h / length
    }

    /// The lit fraction of the moon's disc, 0 new … 1 full.
    var moonIllumination: Double { 0.5 - 0.5 * cos(2 * .pi * moonPhase) }

    /// How much moonlight there is, 0 … 1: the phase, and how high it stands.
    var moonLight: Double {
        let m = moonTrack
        guard m > 0, m < 1 else { return 0 }
        return moonIllumination * pow(sin(.pi * m), 0.5)
    }

    /// −1 (left) … +1 (right), across the night.
    var moonAzimuth: Double { clamp(moonTrack, 0, 1) * 2 - 1 }
}
