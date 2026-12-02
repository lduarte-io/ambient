import Foundation

// The city's clock and its light. `CityClock` breaks the wall clock into local parts by hand (no
// Calendar in the frame path) and works out the day's sunrise and sunset for a mid-northern city.
// `CityLight` is the palette that follows from it: six sky bands, the tint every painted surface takes,
// how far the stars and the street lamps are up. Five hand-picked keys (night, dawn, day, golden hour,
// dusk) are mixed along the day; weather then greys the result.

struct CityClock: Equatable {
    var epochSecond = 0
    var year = 2026, month = 1, day = 1
    /// 0 = Sunday.
    var weekday = 0
    var dayOfYear = 1
    var hour = 0, minute = 0, second = 0
    /// Local time as decimal hours, 0 ..< 24.
    var hours = 0.0
    var sunrise = 6.5, sunset = 18.5
    /// 0 = new, 0.5 = full, towards 1 = new again.
    var moonPhase = 0.0

    init() {}

    init(date: Date, timeZone: TimeZone) {
        let t = date.timeIntervalSince1970
        guard t.isFinite, abs(t) < 4e10 else { return }
        epochSecond = Int(t.rounded(.down))
        let local = epochSecond + timeZone.secondsFromGMT(for: date)
        let days = Int((Double(local) / 86400).rounded(.down))
        let secs = local - days * 86400
        hour = secs / 3600
        minute = secs % 3600 / 60
        second = secs % 60
        hours = Double(secs) / 3600
        weekday = ((days + 4) % 7 + 7) % 7

        // Days since 1970 to a civil date (Hinnant's algorithm).
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        day = doy - (153 * mp + 2) / 5 + 1
        month = mp < 10 ? mp + 3 : mp - 9
        year = yoe + era * 400 + (month <= 2 ? 1 : 0)
        let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
        let before = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]
        dayOfYear = before[month - 1] + day + (leap && month > 2 ? 1 : 0)

        // The sun, for a city around 40° north: the day is 12 h ± 2.7 h over the year, and solar noon
        // sits a little before the clock's (an hour later under summer time).
        let noon = 11.75 + timeZone.daylightSavingTimeOffset(for: date) / 3600
        let half = (12 + 2.7 * sin(2 * .pi * Double(dayOfYear - 80) / 365)) / 2
        sunrise = noon - half
        sunset = noon + half

        // The moon's age from a known new moon (2000-01-06 18:14 UTC), over the synodic month.
        let age = (t - 947_182_440) / 86400 / 29.530_588_853
        moonPhase = age - age.rounded(.down)
    }

    /// 0 at sunrise … 1 at sunset; outside 0…1 the sun is down.
    var sunTrack: Double { (hours - sunrise) / (sunset - sunrise) }

    /// 0 half an hour after sunset … 1 half an hour before the next sunrise; outside 0…1 the moon is down.
    var moonTrack: Double {
        let start = sunset + 0.5, length = 24 - (sunset - sunrise) - 1
        var h = hours - start
        if h < -1 { h += 24 }
        return h / length
    }

    /// 1 = the leaves are turning (October, November), 2 = bare (December … February), 0 = green.
    var season: Int { month == 10 || month == 11 ? 1 : (month == 12 || month <= 2 ? 2 : 0) }
}

struct CityLight: Equatable {
    var sky0 = RGB.black, sky1 = RGB.black, sky2 = RGB.black, sky3 = RGB.black, sky4 = RGB.black, sky5 = RGB.black
    var tintR: Float = 1, tintG: Float = 1, tintB: Float = 1
    /// How much colour painted surfaces keep (weather drains it).
    var saturation: Float = 1
    var stars: Float = 0
    /// 0 = full day, 1 = the city's lights are all on.
    var lamps: Float = 0
    /// How many of the windows whose turn it is are actually lit (1 = all of them, an evening).
    var windowShare: Float = 0
    var cloudTop = RGB.white, cloudBody = RGB.white, cloudShade = RGB.white
    var farA = RGB.black, farB = RGB.black
    var sun = RGB.white

    @inline(__always)
    func sky(_ i: Int) -> RGB {
        switch i {
        case ...0: return sky0
        case 1: return sky1
        case 2: return sky2
        case 3: return sky3
        case 4: return sky4
        default: return sky5
        }
    }

    var lampsOn: Bool { lamps > 0.5 }

    // MARK: The five keys

    static func key(sky: [UInt32], tint: (Float, Float, Float), stars: Float, lamps: Float, windows: Float,
                    clouds: [UInt32], far: [UInt32], sun: UInt32) -> CityLight {
        var l = CityLight()
        l.sky0 = RGB(hex: sky[0]); l.sky1 = RGB(hex: sky[1]); l.sky2 = RGB(hex: sky[2])
        l.sky3 = RGB(hex: sky[3]); l.sky4 = RGB(hex: sky[4]); l.sky5 = RGB(hex: sky[5])
        (l.tintR, l.tintG, l.tintB) = tint
        l.stars = stars
        l.lamps = lamps
        l.windowShare = windows
        l.cloudTop = RGB(hex: clouds[0]); l.cloudBody = RGB(hex: clouds[1]); l.cloudShade = RGB(hex: clouds[2])
        l.farA = RGB(hex: far[0]); l.farB = RGB(hex: far[1])
        l.sun = RGB(hex: sun)
        return l
    }

    // At night the far towers stand dark against the city's glow low in the sky.
    static let night = key(sky: [0x05071A, 0x080B22, 0x0C102C, 0x121638, 0x1C1A48, 0x2C2256],
                           tint: (0.30, 0.34, 0.56), stars: 1, lamps: 1, windows: 1,
                           clouds: [0x3A4068, 0x2A3058, 0x1C2044], far: [0x10132E, 0x0A0C22], sun: 0xFFF4C0)
    static let dawn = key(sky: [0x263870, 0x45508C, 0x6E5C96, 0x9A648C, 0xB86C6C, 0xC07048],
                          tint: (0.80, 0.68, 0.78), stars: 0.15, lamps: 0.6, windows: 0.4,
                          clouds: [0xFFC8B0, 0xE09898, 0x8A6A98], far: [0x8A5C74, 0x5C4468], sun: 0xFFB868)
    static let day = key(sky: [0x2A62B4, 0x3069B8, 0x3771BC, 0x3D79BE, 0x4480BC, 0x4A86B6],
                         tint: (1, 1, 1), stars: 0, lamps: 0, windows: 0.06,
                         clouds: [0xF4F6FA, 0xD4DCEA, 0xA8B4CC], far: [0x41709E, 0x345A84], sun: 0xFFF4C0)
    static let golden = key(sky: [0x34528E, 0x4C5896, 0x72629A, 0x9C6A8C, 0xB86C64, 0xC07030],
                            tint: (1.0, 0.80, 0.62), stars: 0, lamps: 0.3, windows: 0.35,
                            clouds: [0xFFD8A0, 0xF0A880, 0xB07088], far: [0x9A6460, 0x6C4A58], sun: 0xFFB060)
    static let dusk = key(sky: [0x141A4C, 0x26215E, 0x45296C, 0x6C3270, 0x963E68, 0xB85058],
                          tint: (0.62, 0.45, 0.66), stars: 0.35, lamps: 1, windows: 0.8,
                          clouds: [0xE890A0, 0xA86090, 0x5A3A70], far: [0x7A3C60, 0x4A2A54], sun: 0xFF7848)

    static func mix(_ a: CityLight, _ b: CityLight, _ t: Float) -> CityLight {
        @inline(__always) func f(_ x: Float, _ y: Float) -> Float { x + (y - x) * t }
        var l = CityLight()
        l.sky0 = a.sky0.mixed(b.sky0, t); l.sky1 = a.sky1.mixed(b.sky1, t); l.sky2 = a.sky2.mixed(b.sky2, t)
        l.sky3 = a.sky3.mixed(b.sky3, t); l.sky4 = a.sky4.mixed(b.sky4, t); l.sky5 = a.sky5.mixed(b.sky5, t)
        l.tintR = f(a.tintR, b.tintR); l.tintG = f(a.tintG, b.tintG); l.tintB = f(a.tintB, b.tintB)
        l.stars = f(a.stars, b.stars)
        l.lamps = f(a.lamps, b.lamps)
        l.windowShare = f(a.windowShare, b.windowShare)
        l.cloudTop = a.cloudTop.mixed(b.cloudTop, t)
        l.cloudBody = a.cloudBody.mixed(b.cloudBody, t)
        l.cloudShade = a.cloudShade.mixed(b.cloudShade, t)
        l.farA = a.farA.mixed(b.farA, t); l.farB = a.farB.mixed(b.farB, t)
        l.sun = a.sun.mixed(b.sun, t)
        return l
    }

    /// The light at this clock under this much weather (`gloom` 0 clear … 1 a downpour). Both are taken
    /// in steps, so the picture's palette changes a notch at a time and the cached layers hold between.
    static func at(_ clock: CityClock, gloom: Double) -> CityLight {
        let h = clock.hours, rise = clock.sunrise, set = clock.sunset
        // The marks along the day (no array: this runs every step).
        let m0 = rise - 1.5, m1 = rise - 0.35, m2 = rise + 1.0, m3 = set - 1.4, m4 = set - 0.25
        let m5 = set + 0.4, m6 = set + 1.35
        @inline(__always) func between(_ a: Double, _ b: Double, _ ka: CityLight, _ kb: CityLight) -> CityLight {
            let raw = (h - a) / (b - a)
            let t = (smoothstep(0, 1, raw) * 40).rounded() / 40
            return mix(ka, kb, Float(t))
        }
        var l = night
        if h >= m0, h < m1 { l = between(m0, m1, night, dawn) }
        else if h >= m1, h < m2 { l = between(m1, m2, dawn, day) }
        else if h >= m2, h < m3 { l = day }
        else if h >= m3, h < m4 { l = between(m3, m4, day, golden) }
        else if h >= m4, h < m5 { l = between(m4, m5, golden, dusk) }
        else if h >= m5, h < m6 { l = between(m5, m6, dusk, night) }
        // Late at night the city goes to bed: from 22:30 to 01:30 the lit windows thin out.
        var late = 0.0
        if h >= 22.5 { late = (h - 22.5) / 3 } else if h < rise { late = min(1, (h + 1.5) / 3) }
        if h < rise - 1.5 || h >= set + 1.35 {
            l.windowShare *= Float(1 - 0.72 * (late * 16).rounded() / 16)
        }

        let g = Float((clamp(gloom, 0, 1) * 24).rounded() / 24)
        if g > 0 {
            @inline(__always) func grey(_ c: RGB, _ k: Float, _ amount: Float = 0.85) -> RGB {
                let v = c.luminance * 255 * k
                return c.mixed(RGB(UInt8(min(255, v * 0.92)), UInt8(min(255, v * 0.98)), UInt8(min(255, v * 1.08))), min(1, g * amount))
            }
            // The sky goes over to grey well before the street does: a snowy or a rainy sky is never blue.
            let s = Float(1.6)
            l.sky0 = grey(l.sky0, 0.8, s); l.sky1 = grey(l.sky1, 0.82, s); l.sky2 = grey(l.sky2, 0.84, s)
            l.sky3 = grey(l.sky3, 0.86, s); l.sky4 = grey(l.sky4, 0.88, s); l.sky5 = grey(l.sky5, 0.9, s)
            l.cloudTop = grey(l.cloudTop, 0.5); l.cloudBody = grey(l.cloudBody, 0.48); l.cloudShade = grey(l.cloudShade, 0.5)
            l.farA = grey(l.farA, 0.8); l.farB = grey(l.farB, 0.8)
            let dim = 1 - 0.22 * g
            l.tintR *= dim; l.tintG *= dim; l.tintB *= dim
            l.saturation = 1 - 0.4 * g
            l.stars *= max(0, 1 - 1.6 * g)
            // A dark afternoon brings the lamps and the lights on early.
            l.lamps = max(l.lamps, min(1, g * 0.75))
            l.windowShare = max(l.windowShare, min(0.6, g * 0.6))
        }
        return l
    }

    // MARK: The season's air

    /// The season laid over the hour: `pale` (winter, 0 … 1) washes the sky and the far towers out
    /// towards a cold grey-white, the low sun's sky of the cold months; `haze` (a summer's day) warms the
    /// sky's lower bands and the far towers with heat haze. Both come in steps, so the cached backdrop
    /// repaints only a handful of times across a turn of the season.
    mutating func season(pale: Double, haze: Double, fog: Double = 0) {
        let w = Float((clamp(pale, 0, 1) * 10).rounded() / 10), h = Float((clamp(haze, 0, 1) * 10).rounded() / 10)
        let f = Float((clamp(fog, 0, 1) * 10).rounded() / 10)
        guard w > 0 || h > 0 || f > 0 else { return }
        // Never brighter than it was, past the burn-in line: the sky is still, so it stays "not bright".
        @inline(__always) func held(_ c: RGB, _ was: RGB) -> RGB {
            let v = c.luminance, top = max(0.46, was.luminance)
            guard v > top else { return c }
            let k = top / v
            return RGB(UInt8(Float(c.r) * k), UInt8(Float(c.g) * k), UInt8(Float(c.b) * k))
        }
        @inline(__always) func wash(_ c: RGB, _ k: Float) -> RGB {
            let v = c.luminance * 255
            return held(c.mixed(RGB(UInt8(min(255, v * 1.02 + 14)), UInt8(min(255, v * 1.06 + 16)), UInt8(min(255, v * 1.12 + 20))), k), c)
        }
        if w > 0 {
            sky0 = wash(sky0, 0.3 * w); sky1 = wash(sky1, 0.36 * w); sky2 = wash(sky2, 0.42 * w)
            sky3 = wash(sky3, 0.48 * w); sky4 = wash(sky4, 0.54 * w); sky5 = wash(sky5, 0.6 * w)
            farA = wash(farA, 0.34 * w); farB = wash(farB, 0.22 * w)
        }
        if h > 0 {
            let warm = RGB(hex: 0xC8B48C)
            sky3 = held(sky3.mixed(warm, 0.12 * h), sky3); sky4 = held(sky4.mixed(warm, 0.22 * h), sky4)
            sky5 = held(sky5.mixed(warm, 0.32 * h), sky5)
            farA = held(farA.mixed(warm, 0.22 * h), farA); farB = held(farB.mixed(warm, 0.12 * h), farB)
        }
        if f > 0 {
            // A fog morning: one milky grey (as lit as the hour) swallows the sky and the far towers,
            // and drains the colour from everything nearer.
            let tone = (tintR + tintG + tintB) / 3
            let milk = CityLight.capped(RGB(UInt8(min(255, 172 * tone)), UInt8(min(255, 176 * tone)), UInt8(min(255, 184 * tone))))
            sky0 = sky0.mixed(milk, 0.55 * f); sky1 = sky1.mixed(milk, 0.6 * f); sky2 = sky2.mixed(milk, 0.66 * f)
            sky3 = sky3.mixed(milk, 0.72 * f); sky4 = sky4.mixed(milk, 0.78 * f); sky5 = sky5.mixed(milk, 0.84 * f)
            farA = farA.mixed(milk, 0.82 * f); farB = farB.mixed(milk, 0.62 * f)
            cloudTop = cloudTop.mixed(milk, 0.5 * f); cloudBody = cloudBody.mixed(milk, 0.5 * f)
            cloudShade = cloudShade.mixed(milk, 0.5 * f)
            saturation *= 1 - 0.35 * f
        }
    }

    // MARK: Painting through the light

    /// A daylight colour as it looks now: drained by the weather, then tinted by the hour.
    @inline(__always)
    func lit(_ c: RGB) -> RGB {
        var r = Float(c.r), g = Float(c.g), b = Float(c.b)
        if saturation < 1 {
            let v = 0.2126 * r + 0.7152 * g + 0.0722 * b
            r = v + (r - v) * saturation; g = v + (g - v) * saturation; b = v + (b - v) * saturation
        }
        return RGB(UInt8(min(255, r * tintR)), UInt8(min(255, g * tintG)), UInt8(min(255, b * tintB)))
    }

    /// `lit`, with the hour's tint pulled `b` of the way towards a lamp's warm light (someone under a
    /// street lamp at night).
    @inline(__always)
    func lit(_ c: RGB, warm b: Float) -> RGB {
        guard b > 0.001 else { return lit(c) }
        let k = min(1, b)
        let tr = tintR + (1.0 - tintR) * k, tg = tintG + (0.80 - tintG) * k, tb = tintB + (0.60 - tintB) * k
        var r = Float(c.r), g = Float(c.g), bl = Float(c.b)
        if saturation < 1 {
            let v = 0.2126 * r + 0.7152 * g + 0.0722 * bl
            r = v + (r - v) * saturation; g = v + (g - v) * saturation; bl = v + (bl - v) * saturation
        }
        return RGB(UInt8(min(255, r * tr)), UInt8(min(255, g * tg)), UInt8(min(255, bl * tb)))
    }

    /// `lit`, and never bright: the colour anything that stands still is painted in. Bright is for what
    /// moves or changes (the burn-in rule), so a still surface tops out just under half luminance.
    @inline(__always)
    func still(_ c: RGB) -> RGB { CityLight.capped(lit(c)) }

    /// The colour scaled down, if need be, to sit just under the burn-in bar's "bright".
    @inline(__always)
    static func capped(_ c: RGB) -> RGB {
        let v = c.luminance
        guard v > 0.46 else { return c }
        let k = 0.46 / v
        return RGB(UInt8(Float(c.r) * k), UInt8(Float(c.g) * k), UInt8(Float(c.b) * k))
    }
}
