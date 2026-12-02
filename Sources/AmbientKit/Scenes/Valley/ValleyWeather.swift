import Foundation

// The valley's weather and the things that fall through it. A temperature curve runs with the year (and
// a little with the day); the wind has calms and gusts; and events come by the season — spring showers
// (a curtain of rain crossing the valley, a rainbow after if the sun is out), summer thunderstorms (a
// thunderhead builds, the light goes, it breaks with lightning, then clears), autumn drizzle and mist,
// winter snowfalls. Snow settles while it is cold and melts in the thaw; the pond freezes from its edges.
// The falling things are one pool: rain streaks, snowflakes in three sizes, blossom petals, leaves.

struct ValleyParticle {
    enum Kind: UInt8 { case rain, snow, petal, leaf }
    var kind: Kind
    var p: Vec2
    var v: Vec2
    /// The row it comes to rest on (its depth in the valley).
    var landY: Double
    var size: UInt8
    var ink: UInt8
    var phase: Double
}

final class ValleyWeather {
    enum Event: Equatable { case none, shower, storm, snowfall, drizzle }

    let geo: ValleyGeometry
    var rng: SplitMix64
    let seed: UInt64

    // The state the rest of the valley reads.
    var wind = 6.0
    var gust = 0.0
    var temperature = 10.0
    var rain = 0.0
    var snowfall = 0.0
    var overcast = 0.0
    var mist = 0.0
    var cloudTarget = 4
    /// Rain falls only between these columns (a passing shower), or everywhere.
    var curtain: (center: Double, half: Double)?
    /// The row a shower's rain falls from (its cloud's belly), when it has one.
    var curtainTop: Double?
    var snowCover = 0.0
    var ice = 0.0
    var rainbowWanted = false

    // The event under way.
    var event: Event = .none
    var eventAge = 0.0
    var eventLength = 0.0
    var eventIntensity = 1.0
    var nextEvent: Double
    var stormBuilt = false
    var nextBolt = 0.0
    /// A thunderhead's growth this frame (0 none), for the sky.
    var stormGrowth = 0.0

    /// While the valley warms up before it opens, nothing falls (it would be thrown away).
    var warming = false
    var particles: [ValleyParticle] = []
    static let maxParticles = 700
    /// Where a falling thing touched the pond this step (the pond rings for them).
    var splashes: [Vec2] = []
    /// Where a petal or leaf came down on the pond (it floats) or on the land (litter).
    var floaters: [(p: Vec2, ink: UInt8)] = []
    var petalLitter = 0.0
    var leafLitter = 0.0

    init(geo: ValleyGeometry, seed: UInt64) {
        self.geo = geo
        self.seed = seed
        rng = SplitMix64(seed: seed)
        nextEvent = rng.range(8, 30)
        particles.reserveCapacity(Self.maxParticles)
        splashes.reserveCapacity(64)
        floaters.reserveCapacity(64)
    }

    // MARK: The climate

    /// Degrees: coldest in deep winter, warmest in high summer, a little warmer in the afternoon.
    static func temperature(year yp: Double, day dp: Double) -> Double {
        12 * cos(2 * .pi * (yp - 0.35)) + 4.2 + 2.2 * sin(2 * .pi * (dp - 0.3))
    }

    /// Snow on the far mountains, by the season alone: it comes in late autumn and goes in late spring.
    static func peaks(_ yp: Double) -> Double {
        yp > 0.45 ? smoothstep(0.6, 0.74, yp) : 1 - smoothstep(0.1, 0.26, yp)
    }

    /// 0 spring, 1 summer, 2 autumn, 3 winter.
    static func season(_ yp: Double) -> Int { Int(yp * 4) % 4 }

    static let windBase = [1.0, 0.7, 1.35, 1.05]
    static let mistBase = [0.45, 0.2, 0.9, 0.35]
    static let cloudBase = [5, 3, 4, 6]

    // MARK: Update

    func update(dt: Double, time: Double, year yp: Double, day dp: Double, sunUp: Bool) {
        let season = Self.season(yp)
        let windBase = Self.windBase[season]
        wind = 7 * windBase * (0.45 + 1.1 * Noise.smooth(time / 47, seed: seed &+ 3)) + (event == .storm && stormBuilt ? 6 : 0)
        gust = clamp(Noise.smooth(time / 5.5, seed: seed &+ 4) * 1.3 - 0.25, 0, 1) * (0.5 + 0.5 * windBase)
        temperature = Self.temperature(year: yp, day: dp)

        // Events.
        eventAge += dt
        switch event {
        case .none:
            nextEvent -= dt
            if nextEvent <= 0 { begin(season: season, yp: yp) }
        default:
            if eventAge >= eventLength { finish(sunUp: sunUp) }
        }
        let f = eventLength > 0 ? eventAge / eventLength : 0
        let swell = smoothstep(0, 0.2, f) * (1 - smoothstep(0.8, 1, f))
        rain = 0; snowfall = 0; stormGrowth = 0
        var o = 0.0, m = 0.0
        let cold = temperature < 1
        switch event {
        case .none: break
        case .shower:
            if cold { snowfall = 0.5 * swell } else { rain = 0.75 * swell * eventIntensity }
            o = 0.38 * swell
            if var c = curtain {
                c.center += wind * 0.9 * geo.unit * dt
                curtain = c
            }
        case .storm:
            let build = 0.55
            if f < build {
                stormGrowth = f / build
                o = 0.85 * smoothstep(0, build, f)
            } else {
                stormBuilt = true
                stormGrowth = 1
                o = 0.85 * (1 - smoothstep(0.86, 1, f))
                rain = (1 - smoothstep(0.8, 1, f)) * smoothstep(build, build + 0.06, f)
                nextBolt -= dt
            }
        case .snowfall:
            // A snowfall caught by the thaw turns to rain.
            if cold { snowfall = swell * eventIntensity } else { rain = 0.5 * swell * eventIntensity }
            o = 0.48 * swell
        case .drizzle:
            if cold { snowfall = 0.35 * swell } else { rain = 0.32 * swell }
            o = 0.42 * swell
            m = 0.5 * swell
        }
        overcast += (o - overcast) * approach(dt, 3)

        // Mist lies in the low ground at dawn, thickest in autumn, and after rain.
        let dawn = max(0, 1 - abs(dp - 0.27) / 0.09)
        let seasonal = Self.mistBase[season]
        let wander = Noise.smooth(time / 70, seed: seed &+ 5)
        m = max(m, seasonal * dawn * (0.4 + 0.8 * wander))
        mist += (clamp(m, 0, 1) - mist) * approach(dt, 4)

        // Clouds: a few fair-weather ones in summer, more in spring and winter, many under weather.
        let base = Self.cloudBase[season]
        let more = Int(4 * Noise.smooth(time / 90, seed: seed &+ 6))
        cloudTarget = min(ValleySky.slots - 1, base + more + (overcast > 0.2 ? 3 : 0))

        // Snow settles while it is cold and melts in the thaw; the pond freezes after a cold spell.
        let melt = max(0, temperature - 0.3) * 0.0042 + (sunUp && temperature > 0 ? 0.0025 : 0)
        snowCover = clamp(snowCover + snowfall * 0.014 * dt - melt * dt, 0, 1)
        if temperature < -1 { ice = min(1, ice + (-temperature - 1) * 0.0016 * dt) }
        else if temperature > 0.5 { ice = max(0, ice - (temperature - 0.5) * 0.0042 * dt) }

        if !warming { updateParticles(dt: dt, time: time) }
        petalLitter = max(0, petalLitter - dt * 0.004)
        leafLitter = max(0, leafLitter - dt * (snowCover > 0.5 ? 0.004 : 0.0009))
    }

    func begin(season: Int, yp: Double) {
        eventAge = 0
        stormBuilt = false
        curtain = nil
        let r = rng.unit()
        let cold = temperature < 1.5
        switch season {
        case 0: event = r < 0.72 ? .shower : (r < 0.85 ? .drizzle : .none)
        case 1: event = r < 0.36 ? .storm : (r < 0.62 ? .shower : .none)
        case 2: event = r < 0.4 ? .drizzle : (r < 0.6 ? .shower : .none)
        default: event = cold ? (r < 0.78 ? .snowfall : .none) : (r < 0.5 ? .drizzle : .none)
        }
        eventIntensity = rng.range(0.55, 1)
        switch event {
        case .none: eventLength = rng.range(14, 30)
        case .shower:
            eventLength = rng.range(20, 34)
            let w = Double(geo.width)
            curtain = (wind >= 0 ? -w * 0.15 : w * 1.15, w * rng.range(0.16, 0.26))
        case .storm: eventLength = rng.range(70, 95); nextBolt = rng.range(1, 3)
        case .snowfall: eventLength = rng.range(40, 85)
        case .drizzle: eventLength = rng.range(28, 50)
        }
    }

    func finish(sunUp: Bool) {
        if (event == .shower || event == .storm) && temperature > 4 && sunUp && rng.chance(event == .storm ? 0.7 : 0.6) {
            rainbowWanted = true
        }
        event = .none
        eventAge = 0
        eventLength = 0
        curtain = nil
        curtainTop = nil
        nextEvent = rng.range(10, 40)
    }

    // MARK: Falling things

    func emit(_ q: ValleyParticle) {
        guard particles.count < Self.maxParticles else { return }
        particles.append(q)
    }

    /// The row a thing falling at column x comes to rest on: somewhere in the valley's depth.
    func landingRow(_ x: Double) -> Double {
        let H = Double(geo.height)
        let xi = clamp(Int(x), 0, geo.width - 1)
        let top = Double(max(geo.midTop[xi], geo.eye))
        return top + (H + 4 - top) * pow(rng.unit(), 0.75)
    }

    private func updateParticles(dt: Double, time: Double) {
        let u = geo.unit
        let W = Double(geo.width)
        splashes.removeAll(keepingCapacity: true)
        // New rain and snow.
        if rain > 0.01 {
            let count = rain * (event == .storm ? 260 : 150) * dt
            var n = Int(count) + (rng.chance(count - Double(Int(count))) ? 1 : 0)
            while n > 0 {
                n -= 1
                var x = rng.range(-40, W + 40)
                var top = rng.range(-20, 0)
                if let c = curtain {
                    // A curtain, thickest in its middle, hanging from the cloud.
                    x = c.center + (rng.unit() + rng.unit() - 1) * c.half
                    if let t = curtainTop { top = t + rng.range(-2, 4) }
                }
                emit(ValleyParticle(kind: .rain, p: Vec2(x, top), v: Vec2(wind * 2.2 * u, rng.range(190, 260) * u),
                                    landY: landingRow(x), size: rng.chance(0.25) ? 1 : 0, ink: VInk.rain, phase: 0))
            }
        }
        if snowfall > 0.01 {
            let count = snowfall * 70 * dt
            var n = Int(count) + (rng.chance(count - Double(Int(count))) ? 1 : 0)
            while n > 0 {
                n -= 1
                let x = rng.range(-60, W + 20)
                let size: UInt8 = rng.chance(0.06) ? 2 : (rng.chance(0.35) ? 1 : 0)
                emit(ValleyParticle(kind: .snow, p: Vec2(x, rng.range(-12, 0)),
                                    v: Vec2(0, (12 + 10 * Double(size)) * u * rng.range(0.8, 1.3)),
                                    landY: landingRow(x), size: size, ink: size == 0 ? VInk.snowShade : VInk.snow,
                                    phase: rng.range(0, 2 * .pi)))
            }
        }
        var i = 0
        while i < particles.count {
            var q = particles[i]
            var gone = false
            switch q.kind {
            case .rain:
                q.p += q.v * dt
            case .snow:
                q.p.x += (wind * 0.9 + sin(time * 1.3 + q.phase) * 4) * u * dt
                q.p.y += q.v.y * dt
            case .petal, .leaf:
                let flutter = sin(time * (q.kind == .petal ? 3.1 : 2.2) + q.phase)
                q.v.x += ((wind * (0.9 + 1.4 * gust)) * u - q.v.x) * approach(dt, 1.2)
                q.v.y += ((q.kind == .petal ? 9 : 16) * u - q.v.y) * approach(dt, 1.5)
                q.p.x += (q.v.x + flutter * 6 * u) * dt
                q.p.y += (q.v.y + cos(time * 2 + q.phase) * 5 * u) * dt
                q.phase += dt * 0.4
            }
            if q.p.y >= q.landY {
                gone = true
                let xi = Int(q.p.x), yi = Int(q.landY)
                let onPond = geo.inPond(xi, yi)
                switch q.kind {
                case .rain: if onPond, splashes.count < 60, ice < 0.5 { splashes.append(Vec2(q.p.x, q.landY)) }
                case .snow: break
                case .petal, .leaf:
                    if onPond {
                        if floaters.count < 60 { floaters.append((Vec2(q.p.x, q.landY), q.ink)) }
                    } else if q.kind == .petal { petalLitter = min(1, petalLitter + 0.004) }
                    else { leafLitter = min(1, leafLitter + 0.003) }
                }
            }
            if q.p.x < -80 || q.p.x > W + 80 { gone = true }
            if gone {
                particles[i] = particles[particles.count - 1]
                particles.removeLast()
            } else {
                particles[i] = q
                i += 1
            }
        }
    }

    // MARK: Drawing

    func drawParticles(_ f: ValleyFrame) {
        let u = geo.unit
        for q in particles {
            let x = Int(q.p.x), y = Int(q.p.y)
            switch q.kind {
            case .rain:
                // A streak along its fall, longer for the nearer drops.
                let len = (q.size == 1 ? 6.0 : 3.5) * u
                let d = q.v.normalized
                for k in 0..<Int(len) { f.plot(Int(q.p.x - d.x * Double(k)), Int(q.p.y - d.y * Double(k)), q.ink) }
            case .snow:
                switch q.size {
                case 2: f.glyph(.star, large: u > 0.8, x - 2, y - 2, q.ink)
                case 1: f.glyph(.plus, large: false, x - 1, y - 1, q.ink)
                default: f.plot(x, y, q.ink)
                }
            case .petal:
                f.plot(x, y, q.ink)
                if sin(q.phase * 6) > 0 { f.plot(x + 1, y, VInk.bloom0) }
            case .leaf:
                // A leaf tumbling: turned one way it is a stroke, the other a fleck.
                let s = sin(q.phase * 5)
                f.plot(x, y, q.ink)
                if s > 0.3 { f.plot(x + 1, y, q.ink); f.plot(x + 2, y - 1, VInk.gold0) }
                else if s < -0.3 { f.plot(x, y + 1, q.ink) }
            }
        }
    }
}
