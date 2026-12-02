import Foundation

// The high country's weather, its own system over the year (the valley's is the model): a temperature
// curve, wind with calms and gusts, and events by the season — a spring snow squall that whitens the
// meadow for a morning, showers; summer afternoons that build from cumulus to a thunderstorm with a rain
// curtain, lightning, a burst of hail, then the sun under the cloud and a rainbow; autumn gusts that
// strip the aspens, the first snow on the peaks; winter snowfalls and wind. Snow settles and melts, the
// pond freezes, frost whitens the dawn. Every year draws its own dates and its own events.

struct HCParticle {
    enum Kind: UInt8 { case rain, snow, hail, leaf, spray }
    var kind: Kind
    var p: Vec2
    var v: Vec2
    var landY: Double
    var ink: UInt8
    var phase: Double
    var life: Double
}

final class HCWeather {
    enum Event: Equatable { case none, shower, storm, squall, snowfall, gusts, drizzle }

    let geo: HCGeometry
    var rng: SplitMix64
    let seed: UInt64

    var wind = 6.0
    var gust = 0.0
    var temperature = 10.0
    var rain = 0.0
    var snowfall = 0.0
    var hail = 0.0
    var overcast = 0.0
    var mist = 0.0
    var steam = 0.0
    var cloudTarget = 4
    var snowCover = 0.0
    var peakDust = 0.0
    var ice = 0.0
    var frost = 0.0
    var rainbowWanted = false
    /// The rain curtain's centre as a storm crosses (nil: it rains everywhere it rains).
    var curtain: Double?

    var event: Event = .none
    var eventAge = 0.0
    var eventLength = 0.0
    var nextEvent: Double
    var stormGrowth = 0.0
    var stormBuilt = false
    var nextBolt = 0.0
    var stormToday = false
    var lastDay = -1
    /// This year's own dates: when the first snow dusts the peaks, how fast the thaw runs.
    var firstSnow = 0.57
    var thaw = 1.0
    var yearIndex = -1

    var warming = false
    var particles: [HCParticle] = []
    static let maxParticles = 1400
    var cursor = 0
    /// Where something came down on open water this step.
    var splashes: [Vec2] = []
    var floaters: [(p: Vec2, ink: UInt8)] = []

    init(geo: HCGeometry, seed: UInt64) {
        self.geo = geo
        self.seed = seed
        rng = SplitMix64(seed: seed)
        nextEvent = rng.range(8, 26)
        particles.reserveCapacity(Self.maxParticles)
        splashes.reserveCapacity(64)
        floaters.reserveCapacity(64)
    }

    static func temperature(year yp: Double, day dp: Double) -> Double {
        13 * cos(2 * .pi * (yp - 0.375)) + 3 + 3 * sin(2 * .pi * (dp - 0.3))
    }

    /// 0 spring, 1 summer, 2 autumn, 3 winter.
    static func season(_ yp: Double) -> Int { Int(yp * 4) % 4 }

    /// The snow line on the peaks by the calendar: down to the trees all winter, climbing week by week
    /// through spring to a few couloirs in high summer, the first snow of autumn, then creeping down.
    func peaks(_ yp: Double) -> Double {
        let line: Double
        if yp < 0.42 { line = 1 - 0.84 * smoothstep(0.03, 0.38, yp) }
        else { line = 0.16 + 0.3 * smoothstep(firstSnow, firstSnow + 0.02, yp) + 0.54 * smoothstep(firstSnow + 0.05, 0.8, yp) }
        return clamp(line + peakDust, 0, 1)
    }

    static let windBase = [1.0, 0.75, 1.3, 1.15]
    static let cloudBase = [5, 3, 4, 5]

    func update(dt: Double, time: Double, year yp: Double, day dp: Double, dayIndex: Int, yearIndex yi: Int, sunUp: Bool, light: Double) {
        let season = Self.season(yp)
        if yi != yearIndex {
            yearIndex = yi
            var r = SplitMix64(seed: seed &+ UInt64(truncatingIfNeeded: yi) &* 977)
            firstSnow = r.range(0.535, 0.6); thaw = r.range(0.8, 1.3)
        }
        if dayIndex != lastDay { lastDay = dayIndex; stormToday = false }
        let wb = Self.windBase[season]
        let windy = event == .gusts ? 1.9 : (event == .storm && stormBuilt ? 1.8 : 1)
        wind = 7 * wb * windy * (0.45 + 1.1 * Noise.smooth(time / 47, seed: seed &+ 3))
        gust = clamp((Noise.smooth(time / 5.5, seed: seed &+ 4) * 1.3 - 0.25) * (0.5 + 0.5 * wb) * windy, 0, 1)
        temperature = Self.temperature(year: yp, day: dp) - (event == .squall ? 7 : 0)

        eventAge += dt
        if event == .none {
            nextEvent -= dt
            // A summer afternoon builds its storm by the sun, not by chance alone.
            if season == 1, !stormToday, dp > 0.34, dp < 0.4 {
                stormToday = true
                if rng.chance(0.78) { start(.storm, rng.range(30, 36)) }
            } else if nextEvent <= 0 { begin(season: season, yp: yp, dp: dp) }
        } else if eventAge >= eventLength { finish(sunUp: sunUp) }

        let f = eventLength > 0 ? eventAge / eventLength : 0
        let swell = smoothstep(0, 0.2, f) * (1 - smoothstep(0.8, 1, f))
        rain = 0; snowfall = 0; stormGrowth = 0; hail = 0; curtain = nil
        var o = 0.0
        switch event {
        case .none: break
        case .shower:
            rain = 0.55 * swell; o = 0.55 * swell
            curtain = Double(geo.width) * (-0.2 + 1.4 * f)
        case .drizzle:
            rain = 0.3 * swell; o = 0.7 * swell
        case .storm:
            // Build (cumulus to thunderhead), break (the curtain crosses, lightning, hail), clear.
            stormGrowth = smoothstep(0, 0.4, f) * (1 - smoothstep(0.86, 1, f))
            stormBuilt = f > 0.38 && f < 0.82
            o = smoothstep(0.2, 0.42, f) * (1 - smoothstep(0.78, 0.97, f))
            if stormBuilt {
                let g = (f - 0.38) / 0.44
                rain = 0.4 + 0.6 * sin(.pi * g)
                curtain = Double(geo.width) * (-0.25 + 1.5 * g)
                if g > 0.42, g < 0.56 { hail = 1 }
                nextBolt -= dt
            }
            if f > 0.8 { steam = min(1, steam + dt / 4) }
        case .squall:
            snowfall = swell; o = 0.85 * swell
        case .snowfall:
            snowfall = 0.75 * swell; o = 0.8 * swell
        case .gusts:
            o = 0.2 * swell
        }
        overcast += (o - overcast) * approach(dt, 2.5)
        steam = max(0, steam - dt / 9)
        let mistBase = season == 2 ? 0.5 : (season == 0 ? 0.3 : 0.12)
        // Mist gathers in the dawn twilight (and lingers into the morning as it fades).
        let dawn = light > 0.55 && light < 1.75 && dp < 0.5 ? 1.0 : 0.0
        mist += (max(steam * 0.6, mistBase * dawn * (1 - gust)) - mist) * approach(dt, 5)
        // Summer mornings are clear; cumulus pile up over the range toward the storm hour.
        let summerMorning = season == 1 && dp > 0.2 && dp < 0.34
        cloudTarget = Self.cloudBase[season] + (overcast > 0.4 ? 4 : 0) + (summerMorning ? Int((dp - 0.2) * 30) - 2 : 0)

        // What lies: snow on the meadow, the dusting on the peaks, the ice, the frost.
        let cold = temperature < -2
        snowCover += dt * (snowfall * 0.03 + (cold ? 0.0016 : 0))
        if temperature > 1 { snowCover -= dt * (temperature - 1) * 0.0024 * thaw * (sunUp && season == 0 ? 3 : 1) }
        if rain > 0, snowCover > 0 { snowCover -= dt * rain * 0.01 }
        snowCover = clamp(snowCover, 0, 1)
        if snowfall > 0.2 || hail > 0 { peakDust = min(0.45, peakDust + dt * 0.03) }
        else { peakDust = max(0, peakDust - dt * (temperature > 4 ? 0.006 : 0.0015)) }
        ice = clamp(ice + dt * (temperature < -1 ? 0.012 : (temperature > 1 ? -0.014 : 0)), 0, 1)
        let frosty = temperature < 2.5 && snowCover < 0.3 && light > 0.55 && (dp < 0.5 || light > 1.5)
        frost += ((frosty ? clamp((3 - temperature) / 4, 0, 1) : 0) - frost) * approach(dt, frosty ? 6 : 2.5)

        if !warming { fall(dt: dt, time: time) }
    }

    func start(_ e: Event, _ length: Double) {
        event = e; eventAge = 0; eventLength = length
        stormBuilt = false; nextBolt = 0.6
    }

    private func begin(season: Int, yp: Double, dp: Double) {
        let r = rng.unit()
        switch season {
        case 0:
            // A squall comes in the small hours so the morning wakes white.
            if r < 0.3, yp > 0.05, yp < 0.2, dp < 0.3 || dp > 0.9 { start(.squall, rng.range(16, 22)) }
            else if r < 0.75 { start(.shower, rng.range(16, 26)) }
            else { nextEvent = rng.range(6, 14) }
        case 1:
            if r < 0.25, dp < 0.35 { start(.shower, rng.range(12, 18)) } else { nextEvent = rng.range(10, 20) }
        case 2:
            if r < 0.5 { start(.gusts, rng.range(10, 18)) }
            else if r < 0.7 { start(.drizzle, rng.range(14, 24)) }
            else if r < 0.85, yp > firstSnow { start(.snowfall, rng.range(12, 20)) }
            else { nextEvent = rng.range(6, 14) }
        default:
            if r < 0.55 { start(.snowfall, rng.range(22, 42)) }
            else if r < 0.8 { start(.gusts, rng.range(12, 22)) }
            else { nextEvent = rng.range(8, 18) }
        }
    }

    private func finish(sunUp: Bool) {
        if (event == .shower || event == .storm), sunUp { rainbowWanted = true }
        event = .none; eventLength = 0; stormBuilt = false
        nextEvent = rng.range(10, 34)
    }

    // MARK: The falling things

    /// A new thing in the air. The pool is bounded: when it is full the oldest makes room.
    func emit(_ p: HCParticle) {
        if particles.count < Self.maxParticles { particles.append(p) }
        else { particles[cursor] = p; cursor = (cursor + 1) % Self.maxParticles }
    }

    func landingRow(_ x: Double) -> Double {
        rng.range(geo.meadowLine + 2, Double(geo.height) + 6)
    }

    private func fall(dt: Double, time: Double) {
        let W = Double(geo.width), H = Double(geo.height), u = geo.unit
        let scale = W / 576
        if rain > 0.02 {
            var n = rain * (curtain == nil ? 170 : 820) * dt * scale
            while n > 0 {
                if n < 1, !rng.chance(n) { break }
                n -= 1
                let x: Double
                if let c = curtain { x = c + rng.range(-0.3, 0.3) * W } else { x = rng.range(-20, W + 20) }
                let land = landingRow(x)
                emit(HCParticle(kind: .rain, p: Vec2(x, land - rng.range(0.25, 1) * H), v: Vec2(wind * 4 * u, 260 * u), landY: land, ink: HInk.rain, phase: 0, life: 4))
            }
        }
        if hail > 0 {
            var n = 60 * dt * scale
            while n > 0 {
                if n < 1, !rng.chance(n) { break }
                n -= 1
                let land = landingRow(0)
                emit(HCParticle(kind: .hail, p: Vec2(rng.range(0, W), land - rng.range(0.2, 0.7) * H), v: Vec2(wind * 2 * u, 300 * u), landY: land, ink: HInk.hail, phase: 0, life: 3))
            }
        }
        if snowfall > 0.02 {
            var n = snowfall * 90 * dt * scale
            while n > 0 {
                if n < 1, !rng.chance(n) { break }
                n -= 1
                let land = landingRow(0)
                emit(HCParticle(kind: .snow, p: Vec2(rng.range(-40, W + 40), -3), v: Vec2(0, rng.range(16, 34) * u), landY: land,
                                ink: rng.chance(0.35) ? HInk.snowGlint : HInk.snow, phase: rng.range(0, 6.28), life: 30))
            }
        }
        splashes.removeAll(keepingCapacity: true)
        var i = 0
        while i < particles.count {
            var q = particles[i]
            q.life -= dt
            switch q.kind {
            case .rain, .hail:
                q.p += q.v * dt
            case .snow:
                q.p.x += (wind * 2.4 * u + sin(time * 1.3 + q.phase) * 7 * u) * dt
                q.p.y += q.v.y * dt
            case .leaf:
                q.p.x += (wind * 3.2 * (0.6 + gust) * u + sin(time * 3 + q.phase) * 14 * u) * dt
                q.p.y += (q.v.y + cos(time * 3 + q.phase) * 6 * u) * dt
            case .spray:
                q.v.y += 160 * u * dt
                q.p += q.v * dt
            }
            var done = q.life <= 0 || q.p.x < -60 || q.p.x > W + 60
            if q.p.y >= q.landY {
                done = true
                if geo.inPond(q.p.x, q.p.y) || geo.inCreek(q.p.x, q.p.y) {
                    if q.kind == .leaf { floaters.append((q.p, q.ink)) } else if q.kind != .snow, splashes.count < 60 { splashes.append(q.p) }
                } else if q.kind == .hail, q.phase == 0 {
                    q.phase = 1; q.v = Vec2(q.v.x * 0.4, -q.v.y * 0.22); q.landY += 1; q.kind = .spray; q.life = 0.5; done = false
                }
            }
            if done {
                particles[i] = particles[particles.count - 1]
                particles.removeLast()
                if cursor >= particles.count { cursor = 0 }
            } else { particles[i] = q; i += 1 }
        }
    }

    func draw(_ f: HCFrame, time: Double) {
        let u = geo.unit
        for q in particles {
            let x = Int(q.p.x), y = Int(q.p.y)
            switch q.kind {
            case .rain:
                let n = u > 1.1 ? 6 : 4
                for k in 0..<n { f.plot(x - Int(q.v.x * 0.008 * Double(k)), y - k, q.ink) }
            case .snow:
                f.plot(x, y, q.ink)
                if q.phase > 4.2 { f.plot(x + 1, y, q.ink); if q.phase > 5.4 { f.plot(x, y + 1, q.ink); f.plot(x + 1, y + 1, q.ink) } }
            case .hail, .spray:
                f.plot(x, y, q.ink); if q.kind == .hail { f.plot(x, y - 1, q.ink) }
            case .leaf:
                f.plot(x, y, q.ink)
                if sin(time * 6 + q.phase) > 0 { f.plot(x + 1, y, q.ink) } else { f.plot(x, y + 1, q.ink) }
            }
        }
    }
}
