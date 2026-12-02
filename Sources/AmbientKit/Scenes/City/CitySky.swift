import Foundation

// Above and around the city: the weather (clear, fair, cloudy, rain, a storm now and then, snow when it
// is cold), pixel clouds that drift and come and go with it, the stars wheeling slowly, the moon in its
// real phase crossing the night, the sun low in the morning and the evening, a plane's lights, the odd
// shooting star. Rain falls in streaks and splashes on the pavement; snow drifts.

struct CityWeather {
    enum Kind { case clear, fair, cloudy, rain, storm, snow, fog }
    var kind = Kind.fair
    var left = 60.0
    /// How long this spell is, and how far into it.
    var length = 60.0
    var age = 0.0
    /// How hard this spell's rain or snow comes down (a flurry … a heavy fall).
    var intensity = 0.7
    var cloudiness = 0.4
    var gloom = 0.0
    var rain = 0.0
    var snow = 0.0
    var fog = 0.0
    /// How wet the street is (it dries slowly after the rain).
    var wet = 0.0
    var flash = 0.0
    var nextFlash = 12.0
    var bolt: UInt32 = 0
    /// The wind along the street: its side (±1, kept for a spell), its gusts (0 … 1) and its push in
    /// pixels a second.
    var windSide = 1.0
    var gust = 0.0
    var wind = 0.0
    /// A rainbow after a shower: seconds left, and how much of it shows.
    var bowLeft = 0.0
    var bow = 0.0

    init(rng: inout SplitMix64, season: Int, frost: Double) {
        kind = CityWeather.pick(&rng, season: season, frost: frost, after: nil, calm: true)
        begin(&rng)
        age = rng.range(0, length * 0.5)
        left = length - age
        let t = targets
        cloudiness = t.cloud; gloom = t.gloom; rain = t.rain; snow = t.snow; fog = t.fog; wet = t.rain > 0 ? 0.8 : 0
    }

    /// The next spell, by the season: spring's showers between bright spells, summer's clear days and
    /// its thunderstorm, autumn's grey, drizzle and fog, winter's snow. In the frost what falls is snow.
    static func pick(_ rng: inout SplitMix64, season: Int, frost: Double, after: Kind?, calm: Bool = false) -> Kind {
        let r = rng.unit()
        var k: Kind
        switch season {
        case 0:
            if after == .rain { k = r < 0.55 ? .fair : .clear }
            else { k = r < 0.18 ? .clear : r < 0.42 ? .fair : r < 0.54 ? .cloudy : .rain }
        case 1:
            if after == .storm { k = .clear }
            else { k = r < 0.36 ? .clear : r < 0.66 ? .fair : r < 0.73 ? .cloudy : calm ? .fair : .storm }
        case 2:
            k = r < 0.18 ? .clear : r < 0.42 ? .fair : r < 0.62 ? .cloudy : r < 0.84 ? .rain : .fog
        default:
            if after == .snow { k = r < 0.5 ? .fair : r < 0.8 ? .cloudy : .clear }
            else { k = r < 0.12 ? .clear : r < 0.3 ? .fair : r < 0.46 ? .cloudy : .snow }
        }
        if frost > 0.5, k == .rain || k == .storm || k == .fog { k = .snow }
        if frost <= 0.5, k == .snow { k = .rain }
        return k
    }

    private mutating func begin(_ rng: inout SplitMix64) {
        switch kind {
        case .clear, .fair, .cloudy: length = rng.range(32, 70)
        case .rain: length = rng.range(40, 72)
        case .storm: length = rng.range(78, 104)
        case .snow: length = rng.range(55, 100)
        case .fog: length = rng.range(45, 75)
        }
        left = length
        age = 0
        intensity = rng.range(0.3, 1)
        if rng.chance(0.4) { windSide = -windSide }
        nextFlash = rng.range(2, 6)
    }

    /// A storm builds before it breaks: the first third only darkens, flickering far off.
    var building: Bool { kind == .storm && age < length * 0.32 }

    var targets: (cloud: Double, gloom: Double, rain: Double, snow: Double, fog: Double) {
        switch kind {
        case .clear: return (0.12, 0, 0, 0, 0)
        case .fair: return (0.45, 0.04, 0, 0, 0)
        case .cloudy: return (0.85, 0.32, 0, 0, 0)
        case .rain: return (1, 0.54 + 0.14 * intensity, 0.3 + 0.35 * intensity, 0, 0)
        case .storm:
            let p = age / max(1, length)
            if p < 0.32 { return (1, 0.2 + 0.5 * p / 0.32, 0, 0, 0) }
            return p < 0.88 ? (1, 0.9, 1, 0, 0) : (1, 0.6, 0.35, 0, 0)
        case .snow: return (0.95, 0.4 + 0.16 * intensity, 0, 0.25 + 0.75 * intensity, 0)
        case .fog: return (0.7, 0.26, 0, 0, 1)
        }
    }

    static let gustiness = [0.8, 0.5, 1.2, 0.9]

    mutating func update(_ dt: Double, time: Double, season: Int, frost: Double, day: Bool, heat: Double,
                         rng: inout SplitMix64) {
        left -= dt
        age += dt
        if left <= 0 {
            let was = kind
            kind = CityWeather.pick(&rng, season: season, frost: frost, after: was)
            begin(&rng)
            // The sun on the last of the rain: a rainbow, most often in spring.
            if was == .rain || was == .storm, kind == .clear || kind == .fair, day, frost < 0.2,
               rng.chance(season == 0 ? 0.85 : 0.6) { bowLeft = rng.range(24, 36) }
        }
        // A spell caught by the turn of the season changes what falls.
        if frost > 0.5, kind == .rain { kind = .snow } else if frost <= 0.5, kind == .snow { kind = .rain }
        let t = targets
        cloudiness += (t.cloud - cloudiness) * approach(dt, 12)
        gloom += (t.gloom - gloom) * approach(dt, 9)
        rain += (t.rain - rain) * approach(dt, 7)
        snow += (t.snow - snow) * approach(dt, 9)
        fog += (t.fog - fog) * approach(dt, 12)
        if rain > 0.15 { wet += (1 - wet) * approach(dt, 14) } else { wet = max(0, wet - dt / (95 - 50 * heat)) }
        let g = clamp(Noise.smooth(time / 6.5, seed: 77) * 1.5 - 0.35, 0, 1)
        gust = min(1, g * CityWeather.gustiness[season] + (kind == .storm ? 0.35 : 0))
        wind = windSide * (3 + 30 * gust)
        if bowLeft > 0 {
            bowLeft -= dt
            bow = bowLeft < 6 ? max(0, bowLeft / 6) : min(1, bow + dt / 4)
            if !day { bowLeft = min(bowLeft, 3) }
        } else { bow = 0 }
        flash = max(0, flash - dt)
        if kind == .storm {
            nextFlash -= dt
            if nextFlash <= 0 {
                if building {
                    // Sheet lightning far off, no bolt.
                    nextFlash = rng.range(4, 9)
                    flash = 0.1
                    bolt = 0
                } else if rain > 0.5 {
                    nextFlash = rng.range(4, 13)
                    flash = 0.24
                    bolt = UInt32(truncatingIfNeeded: rng.next()) | 1
                }
            }
        }
    }
}

struct CityCloud {
    var x: Double
    var y: Double
    var speed: Double
    var width: Double
    /// Lit when the weather wants this many clouds or more (0 … 1); only changes while it is off screen.
    var need: Double
    var on: Bool
    var puffs: [(dx: Double, dy: Double, r: Double)]
    /// The cloud's picture, worked out once from its puffs (it never changes shape): per pixel 0 none,
    /// 1 its shaded underside, 2 its body, 3 its lit top; `mx`, `my` place the picture's top-left
    /// against the cloud's own (x, y).
    var mask: [UInt8] = []
    var mw = 0, mh = 0, mx = 0, my = 0

    /// Paint the puffs once into `mask`: the shaded underside first, then the body, then the lit top,
    /// each flattened along the cloud's base.
    mutating func shape() {
        var x0 = Int.max, x1 = Int.min, y0 = Int.max
        for p in puffs {
            x0 = min(x0, Int((p.dx - p.r).rounded(.down)) - 2); x1 = max(x1, Int((p.dx + p.r).rounded(.up)) + 2)
            y0 = min(y0, Int((p.dy - p.r).rounded(.down)) - 2)
        }
        let base = 5
        mx = x0; my = y0; mw = x1 - x0 + 1; mh = base + 3 - y0
        mask = [UInt8](repeating: 0, count: mw * mh)
        for pass in 0..<3 {
            for p in puffs {
                let cx = p.dx + (pass == 2 ? -1 : 0), cy = p.dy + (pass == 0 ? 2 : pass == 2 ? -1 : 0)
                let r = pass == 2 ? p.r - 2.6 : p.r
                guard r > 0 else { continue }
                let ya = Int(cy - r), yb = min(Int(cy + r), base + (pass == 0 ? 2 : 0))
                let xa = Int(cx - r), xb = Int(cx + r)
                guard ya <= yb else { continue }
                for y in ya...yb {
                    if pass == 2, Double(y) > cy - 0.5 { break }
                    let dy = Double(y) + 0.5 - cy
                    for x in xa...xb {
                        let dx = Double(x) + 0.5 - cx
                        let lx = x - mx, ly = y - my
                        if dx * dx + dy * dy <= r * r, lx >= 0, ly >= 0, lx < mw, ly < mh { mask[ly * mw + lx] = UInt8(pass + 1) }
                    }
                }
            }
        }
    }
}

struct CityStar { var x: Double; var y: Int; var base: Float; var rate: Float; var phase: Float; var warm: Bool }

struct CitySky {
    var clouds: [CityCloud] = []
    var stars: [CityStar] = []
    var drops: [(x: Double, y: Double, vy: Double, floor: Double)] = []
    var splashes: [(x: Int, y: Int, t: Double)] = []
    /// Snow in three weights: `big` 0 a speck, 1 a flake, 2 a heavy clump.
    var flakes: [(x: Double, y: Double, vy: Double, phase: Double, big: UInt8)] = []
    var plane: (x: Double, y: Double, dir: Double)?
    var nextPlane: Double
    var meteor: (x: Double, y: Double, t: Double)?
    var nextMeteor: Double
    var splashCursor = 0

    init(layout L: CityLayout, cloudiness: Double, rng: inout SplitMix64) {
        let W = Double(L.W)
        for i in 0..<9 {
            let n = rng.int(3, 6)
            var puffs: [(dx: Double, dy: Double, r: Double)] = []
            var px = 0.0
            for k in 0..<n {
                let r = rng.range(6, 12) * (k == n / 2 ? 1.3 : 1)
                puffs.append((px, rng.range(-3, 2) - (k == n / 2 ? 3 : 0), r))
                px += r * rng.range(0.9, 1.3)
            }
            var cloud = CityCloud(x: rng.range(-60, W), y: rng.range(14, Double(L.skyBottom) * 0.62),
                                  speed: rng.range(0.9, 2.6), width: px + 12, need: Double(i) / 9 * 0.95,
                                  on: cloudiness > Double(i) / 9 * 0.95, puffs: puffs)
            cloud.shape()
            clouds.append(cloud)
        }
        for _ in 0..<150 {
            let bright = rng.chance(0.12)
            stars.append(CityStar(x: rng.range(0, W + 60), y: rng.int(2, max(3, L.skyBottom - 6)),
                                  base: Float(bright ? rng.range(0.75, 1) : rng.range(0.18, 0.45)),
                                  rate: Float(rng.range(0.3, 1.6)), phase: Float(rng.range(0, 6.3)), warm: rng.chance(0.3)))
        }
        drops = Array(repeating: (0, -1, 0, 0), count: 240)
        flakes = Array(repeating: (0, -1, 0, 0, 0), count: 260)
        splashes = Array(repeating: (0, 0, 1), count: 48)
        nextPlane = rng.range(60, 200)
        nextMeteor = rng.range(120, 400)
    }

    mutating func update(_ dt: Double, layout L: CityLayout, weather: CityWeather, night: Bool, rng: inout SplitMix64) {
        let W = Double(L.W)
        for i in clouds.indices {
            var c = clouds[i]
            c.x += c.speed * dt * (1 + weather.gloom)
            if c.x > W + 4 {
                c.x = -c.width - rng.range(0, 80)
                c.y = rng.range(12, Double(L.skyBottom) * 0.62)
            }
            // A cloud comes or goes only while it is out of sight.
            if c.x + c.width < 0 || c.x > W { c.on = weather.cloudiness > c.need }
            clouds[i] = c
        }
        // Rain.
        let wantDrops = Int(weather.rain * Double(drops.count))
        for i in drops.indices {
            var d = drops[i]
            if d.y >= 0 {
                d.y += d.vy * dt
                d.x -= (0.18 - 0.002 * weather.wind) * d.vy * dt
                if d.y >= d.floor {
                    splashes[splashCursor] = (Int(d.x), Int(d.floor), 0)
                    splashCursor = (splashCursor + 1) % splashes.count
                    d.y = -1
                }
            }
            if d.y < 0, i < wantDrops, rng.chance(dt * 3) {
                let floor = rng.chance(0.5) ? Double(L.groundY) + rng.range(1, 16) : Double(L.roadTop) + rng.range(0, 34)
                d = (rng.range(0, W + 60), rng.range(-30, Double(L.groundY) * 0.8), rng.range(230, 300), floor)
            }
            drops[i] = d
        }
        for i in splashes.indices where splashes[i].t < 1 { splashes[i].t += dt / 0.25 }
        // Snow: a flurry is a few slow specks; a heavy fall is many, bigger and faster, slanting in the wind.
        let wantFlakes = Int(weather.snow * Double(flakes.count))
        let heavy = weather.snow
        for i in flakes.indices {
            var f = flakes[i]
            if f.y >= 0 {
                f.y += f.vy * dt
                f.x += (sin(f.phase + f.y * 0.05) * 9 + weather.wind * (0.25 + 0.2 * Double(f.big))) * dt
                if f.y > Double(L.H) { f.y = -1 }
                if f.x < -6 { f.x += W + 10 } else if f.x > W + 6 { f.x -= W + 10 }
            }
            if f.y < 0, i < wantFlakes, rng.chance(dt * 1.5) {
                let big: UInt8 = heavy > 0.75 && i % 7 == 0 ? 2 : heavy > 0.45 && i % 3 == 0 ? 1 : 0
                f = (rng.range(0, W), rng.range(-4, Double(L.H) * 0.6), rng.range(12, 24) * (1 + 0.45 * Double(big)) * (0.7 + 0.6 * heavy),
                     rng.range(0, 6.3), big)
            }
            flakes[i] = f
        }
        // A plane, a shooting star.
        nextPlane -= dt
        if plane == nil, nextPlane <= 0 {
            nextPlane = rng.range(150, 420)
            let dir = rng.chance(0.5) ? 1.0 : -1.0
            plane = (dir > 0 ? -12 : W + 12, rng.range(10, Double(L.skyBottom) * 0.4), dir)
        }
        if let p = plane {
            let nx = p.x + p.dir * 14 * dt
            plane = (nx < -20 || nx > W + 20) ? nil : (nx, p.y - 0.4 * dt, p.dir)
        }
        nextMeteor -= dt
        if night, meteor == nil, nextMeteor <= 0, weather.cloudiness < 0.5 {
            nextMeteor = rng.range(150, 600)
            meteor = (rng.range(W * 0.2, W * 0.9), rng.range(6, Double(L.skyBottom) * 0.35), 0)
        }
        if let m = meteor { meteor = m.t > 0.9 ? nil : (m.x, m.y, m.t + dt) }
    }
}
