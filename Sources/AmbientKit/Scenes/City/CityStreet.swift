import Foundation

// The street's traffic: cars, vans, taxis and the bus in two lanes (the far lane runs left, the near
// lane right), each keeping its distance from the one ahead; the bus pulls in at its stop. People walk
// the far sidewalk both ways on two lines, stop at a shop window now and then, walk a dog, and open
// umbrellas when it rains. How busy it is follows the hour.

struct CityVehicle {
    enum Kind: UInt8 { case sedan, hatch, van, pickup, taxi, bus, bike, plough }
    var kind: Kind
    /// 0 the far lane (moving left), 1 the near lane (moving right).
    var lane: Int
    /// The left edge, in scene pixels.
    var x: Double
    var speed: Double
    var cruise: Double
    var body: RGB
    var length: Int
    /// The bus: seconds left at the stop, and whether it has stopped on this pass.
    var dwell = 0.0
    var served = false
    var seed: UInt32
    var dir: Double { lane == 0 ? -1 : 1 }
    /// The front bumper's x.
    var front: Double { lane == 0 ? x : x + Double(length) }
    var rear: Double { lane == 0 ? x + Double(length) : x }
}

struct CityWalker {
    var x: Double
    var dir: Int
    var speed: Double
    /// 0 walks the line nearer the buildings, 1 the line nearer the curb.
    var line: Int
    var hair: RGB, skin: RGB, shirt: RGB, pants: RGB, shoe: RGB
    var umbrella: RGB?
    /// 0 … 1, how far the umbrella is open.
    var open = 0.0
    var stride = 0.0
    var pause = 0.0
    var paused = false
    var dog: RGB?
    var bag: Bool
    var seed: UInt32
    /// Waiting at the bus stop (seconds waited so far; nil when not waiting).
    var waiting: Double? = nil
    /// Dressed for the season: 1 a scarf, 2 a knit hat, 4 shorts, 8 a long coat, 16 an ice-cream cone,
    /// 32 a sun cap; `accent` is the scarf's and the hat's colour.
    var outfit: UInt8 = 0
    var accent = RGB.white
}

struct CityStreet {
    var vehicles: [CityVehicle] = []
    var walkers: [CityWalker] = []
    var nextCar: (Double, Double)
    var nextWalker: Double
    /// A lane lies deep in snow: the next thing into it is the plough.
    var wantPlough = [false, false]

    static let bodies: [UInt32] = [0xB8302A, 0x2A8A7E, 0xE0B84A, 0x24465A, 0xE4E4E0, 0x2A2A2E, 0x5A9AD0,
                                   0x5E8A44, 0xD86A44, 0x8A7AD0, 0x9AA0A8, 0x7A2A4A]
    static let skins: [UInt32] = [0xF1C27D, 0xE0AC69, 0xC68642, 0x8D5524, 0xFFDBAC, 0x6B4423]
    static let hairs: [UInt32] = [0x2C1B10, 0x5A3825, 0xA0522D, 0xE6C27A, 0x1A1A1A, 0x9A9A9A, 0xB83A2A]
    static let shirts: [UInt32] = [0xC0392B, 0x2E86C1, 0x27AE60, 0xF39C12, 0x8E44AD, 0xE8E4DC, 0x34495E,
                                   0xE84393, 0x16A085, 0xD8C04A, 0x6A4A3A]
    static let pants: [UInt32] = [0x2C3E50, 0x34495E, 0x7F8C8D, 0x5D4037, 0x1B2631, 0x6D4C41, 0x283593, 0x3A3A3A]
    static let shoes: [UInt32] = [0x1A1A1A, 0x4E342E, 0xF0F0F0, 0x8A2A2A]
    static let umbrellas: [UInt32] = [0xC8302A, 0xE8C040, 0x2A3A6A, 0x1E1E22, 0x3A8A5A, 0xE070A0, 0xF0F0F0]
    static let dogs: [UInt32] = [0xC89A5A, 0x3A2A22, 0xE8E0D0, 0x8A6A4A]
    static let knits: [UInt32] = [0xD8382E, 0xE8B83A, 0x2E8A6A, 0x3A6AC8, 0xE8E4DC, 0xC84A9A, 0xE87A2A]
    static let coats: [UInt32] = [0x3A3A44, 0x5A4632, 0x2E4A5E, 0x6A2E36, 0x4A5A3A, 0x8A7A62, 0x2A2A30]
    /// The air the next walker dresses for: how cold (0 … 1), how hot, and whether it is autumn.
    var chill = 0.0, heat = 0.0, autumn = false

    init(rng: inout SplitMix64) {
        nextCar = (rng.range(0.5, 3), rng.range(0.5, 3))
        nextWalker = rng.range(0.5, 2)
    }

    /// How busy the street is at this hour: 0.15 in the small hours … 1 at the rush.
    static func traffic(_ h: Double) -> Double {
        switch h {
        case ..<5: return 0.18
        case ..<6.5: return 0.18 + (h - 5) / 1.5 * 0.4
        case ..<9.5: return 1.0
        case ..<16: return 0.7
        case ..<19: return 1.0
        case ..<22: return 0.6
        default: return 0.6 - (h - 22) / 2 * 0.4
        }
    }

    static func footfall(_ h: Double) -> Double {
        switch h {
        case ..<5: return 0.12
        case ..<7: return 0.12 + (h - 5) / 2 * 0.5
        case ..<20: return h > 11.5 && h < 14 ? 1.0 : 0.8
        case ..<23: return 0.55
        default: return 0.3
        }
    }

    mutating func update(_ dt: Double, layout L: CityLayout, hour: Double, raining: Double, rng: inout SplitMix64) {
        let W = Double(L.W)
        // Spawning.
        let busy = CityStreet.traffic(hour)
        for lane in 0..<2 {
            var left = lane == 0 ? nextCar.0 : nextCar.1
            left -= dt
            if left <= 0 {
                if spawnVehicle(lane: lane, W: W, rng: &rng) {
                    left = rng.range(2.5, 9) / busy
                } else {
                    left = 0.7
                }
            }
            if lane == 0 { nextCar.0 = left } else { nextCar.1 = left }
        }
        nextWalker -= dt
        if nextWalker <= 0 {
            nextWalker = rng.range(2.5, 9) / CityStreet.footfall(hour)
            if walkers.count < 14 { spawnWalker(W: W, raining: raining, rng: &rng) }
        }

        // Driving: keep a distance from the one ahead; the bus pulls in at its stop.
        let stopFront = Double(L.busStopX) - 2
        var alight = 0
        for i in vehicles.indices {
            let v = vehicles[i]
            var gap = Double.greatestFiniteMagnitude, aheadSpeed = 0.0
            for j in vehicles.indices where j != i && vehicles[j].lane == v.lane {
                let o = vehicles[j]
                let d = v.lane == 0 ? v.front - o.rear : o.rear - v.front
                if d > -4, d < gap { gap = d; aheadSpeed = o.speed }
            }
            var target = v.cruise
            if gap < 60 { target = min(target, aheadSpeed + max(0, gap - 10) * 0.6) }
            if gap < 9 { target = 0 }
            var dwell = v.dwell, served = v.served
            if v.kind == .bus, v.lane == 0, !served {
                let toStop = v.front - stopFront
                if toStop > 0, toStop < 70 { target = min(target, 4 + toStop * 0.55) }
                if toStop <= 0.5 {
                    served = true
                    dwell = rng.range(4, 8)
                    // Someone gets off, now and then two.
                    if rng.chance(0.75) { alight += rng.chance(0.3) ? 2 : 1 }
                }
            }
            if dwell > 0 { dwell -= dt; target = 0 }
            let tau = target < v.speed ? 0.35 : 0.9
            var nv = v
            nv.speed += (target - v.speed) * approach(dt, tau)
            nv.speed = max(0, nv.speed)
            nv.x += nv.speed * v.dir * dt
            nv.dwell = dwell
            nv.served = served
            vehicles[i] = nv
        }
        vehicles.removeAll { ($0.lane == 0 && $0.x < -Double($0.length) - 8) || ($0.lane == 1 && $0.x > W + 8) }
        // While the bus stands at the stop, whoever was waiting gets on, one at a time.
        if vehicles.contains(where: { $0.kind == .bus && $0.dwell > 0.5 }),
           rng.chance(dt * 1.3), let i = walkers.firstIndex(where: { $0.waiting != nil }) {
            walkers.remove(at: i)
        }
        for k in 0..<alight where walkers.count < 16 {
            spawnWalker(W: W, raining: raining, rng: &rng, at: Double(L.busStopX) + 8 + Double(k) * 7)
        }

        // Walking.
        let stop = Double(L.busStopX)
        var waitingNow = walkers.reduce(0) { $0 + ($1.waiting != nil ? 1 : 0) }
        for i in walkers.indices {
            var w = walkers[i]
            if var waited = w.waiting {
                // Waiting for the bus: looking up the street for it now and then; giving up after a while.
                waited += dt
                if rng.chance(dt * 0.15) { w.dir = -w.dir }
                w.waiting = waited < 100 ? waited : nil
                walkers[i] = w
                continue
            }
            let wantOpen = raining > 0.22 && w.umbrella != nil
            w.open += ((wantOpen ? 1 : 0) - w.open) * approach(dt, 0.5)
            if w.paused {
                w.pause -= dt
                if w.pause <= 0 { w.paused = false }
            } else {
                let hurry = raining > 0.22 && w.umbrella == nil ? 1.35 : 1
                let step = w.speed * hurry * dt
                let before = w.x
                w.x += Double(w.dir) * step
                w.stride += step
                // Passing the shelter, some stop to wait for the bus.
                let spot = stop + 4 + Double(w.seed % 20)
                if (before - spot) * (w.x - spot) <= 0, waitingNow < 3, CityHash.unit(w.seed, 77) < 0.3 {
                    w.waiting = 0
                    w.line = 0
                    waitingNow += 1
                }
                // Now and then someone stops at a shop window.
                if w.pause == 0, rng.chance(dt * 0.01) {
                    for s in L.shopWindows where Int(w.x) > s.rect.x + 2 && Int(w.x) < s.rect.maxX - 8 {
                        w.paused = true
                        w.pause = rng.range(3, 9)
                        break
                    }
                }
            }
            walkers[i] = w
        }
        walkers.removeAll { $0.x < -30 || $0.x > W + 30 }
    }

    @discardableResult
    mutating func spawnVehicle(lane: Int, W: Double, rng: inout SplitMix64) -> Bool {
        let r = rng.unit()
        var kind: CityVehicle.Kind = r < 0.32 ? .sedan : r < 0.51 ? .hatch : r < 0.62 ? .van : r < 0.71 ? .pickup
            : r < 0.84 ? .taxi : r < 0.94 ? .bus : .bike
        // One bus on a lane at a time.
        if kind == .bus, vehicles.contains(where: { $0.lane == lane && $0.kind == .bus }) { kind = .sedan }
        if wantPlough[lane] { kind = .plough }
        let length: Int
        switch kind {
        case .sedan, .taxi: length = CityArt.sedan.w
        case .hatch: length = CityArt.hatch.w
        case .van: length = CityArt.van.w
        case .pickup, .plough: length = CityArt.pickup.w
        case .bus: length = CityBus.length
        case .bike: length = CityBike.length
        }
        let x = lane == 0 ? W + 2 : -Double(length) - 2
        // Room at the edge it comes in from?
        for o in vehicles where o.lane == lane {
            let clear = lane == 0 ? (W + 2) - (o.x + Double(o.length)) : o.x - (-2)
            if clear < 14 { return false }
        }
        if kind == .plough { wantPlough[lane] = false }
        let body = kind == .taxi ? RGB(hex: 0xE8B830) : kind == .plough ? RGB(hex: 0xE07A20)
            : kind == .bus ? RGB(hex: [0x2A6AB8, 0xC8402A, 0x3A8A5A][rng.int(0, 2)])
            : RGB(hex: CityStreet.bodies[rng.int(0, CityStreet.bodies.count - 1)])
        let cruise = kind == .bus ? rng.range(20, 26) : kind == .bike ? rng.range(13, 18) : kind == .plough ? 21 : rng.range(26, 42)
        vehicles.append(CityVehicle(kind: kind, lane: lane, x: x, speed: cruise, cruise: cruise, body: body,
                                    length: length, seed: UInt32(truncatingIfNeeded: rng.next())))
        return true
    }

    /// A walker coming in from an edge, or stepping off the bus at `at`.
    mutating func spawnWalker(W: Double, raining: Double, rng: inout SplitMix64, at: Double? = nil) {
        let dir = rng.chance(0.5) ? 1 : -1
        func pick(_ list: [UInt32]) -> RGB { RGB(hex: list[rng.int(0, list.count - 1)]) }
        let hasUmbrella = rng.chance(raining > 0.2 ? 0.85 : 0.18)
        let w = CityWalker(x: at ?? (dir == 1 ? -10 : W + 10), dir: dir, speed: rng.range(7.5, 13),
                           line: at != nil ? 1 : rng.chance(0.5) ? 0 : 1,
                           hair: pick(CityStreet.hairs), skin: pick(CityStreet.skins), shirt: pick(CityStreet.shirts),
                           pants: pick(CityStreet.pants), shoe: pick(CityStreet.shoes),
                           umbrella: hasUmbrella ? pick(CityStreet.umbrellas) : nil,
                           open: raining > 0.22 && hasUmbrella ? 1 : 0, stride: rng.range(0, 16), pause: 0,
                           paused: false, dog: rng.chance(0.12) ? pick(CityStreet.dogs) : nil, bag: rng.chance(0.3),
                           seed: UInt32(truncatingIfNeeded: rng.next()))
        var dressed = w
        var outfit: UInt8 = 0
        if chill > 0.4 {
            if rng.chance(0.85) { outfit |= 8; dressed.shirt = pick(CityStreet.coats) }
            if rng.chance(0.6) { outfit |= 1 }
            if rng.chance(0.65) { outfit |= 2 }
        } else if autumn || chill > 0.1 {
            if rng.chance(0.45) { outfit |= 8; dressed.shirt = pick(CityStreet.coats) }
            if rng.chance(0.42) { outfit |= 1 }
            if rng.chance(0.14) { outfit |= 2 }
        } else if heat > 0.3 {
            if rng.chance(0.6) { outfit |= 4 }
            if rng.chance(0.25) { outfit |= 32 }
            if rng.chance(0.16), dressed.dog == nil { outfit |= 16 }
        }
        dressed.outfit = outfit
        dressed.accent = pick(CityStreet.knits)
        walkers.append(dressed)
    }
}

// MARK: The bus and the train, drawn in code

enum CityBus {
    static let length = 60
    static let height = 21

    /// Facing right with its left edge at `x` and its wheels' bottom row at `base`.
    static func draw(into c: ColorCanvas, x: Int, base: Int, flip: Bool, body: RGB, shade: RGB, glass: RGB,
                     lit: RGB?, tyre: RGB, hub: RGB, head: RGB, tail: RGB, seed: UInt32) {
        let top = base - height + 1
        @inline(__always) func px(_ dx: Int) -> Int { flip ? x + length - 1 - dx : x + dx }
        @inline(__always) func rect(_ dx: Int, _ dy: Int, _ w: Int, _ h: Int, _ col: RGB) {
            for yy in 0..<h { for xx in 0..<w { c.plot(px(dx + xx), top + dy + yy, col) } }
        }
        rect(2, 0, length - 5, 1, shade)
        rect(1, 1, length - 2, 15, body)
        rect(0, 3, length, 12, body)
        rect(1, 13, length - 2, 2, shade)
        rect(0, 15, length, 2, shade)
        // Windows along the side, the windscreen at the front, the door just behind it.
        var wx = 4
        var k: UInt32 = 0
        while wx + 7 <= 44 {
            rect(wx, 3, 7, 7, lit ?? glass)
            if lit != nil, CityHash.unit(seed, k) < 0.55 { // a passenger
                rect(wx + 2 + Int(CityHash.u32(seed, k + 9) % 3), 6, 2, 2, shade)
                rect(wx + 2 + Int(CityHash.u32(seed, k + 9) % 3), 8, 2, 2, shade)
            }
            wx += 9
            k += 1
        }
        rect(46, 3, 5, 13, lit ?? glass)
        rect(48, 3, 1, 13, shade)
        rect(53, 2, 6, 9, lit ?? glass)
        rect(53, 1, 6, 1, shade)
        // The route board over the windscreen.
        rect(53, 0, 6, 1, lit != nil ? RGB(hex: 0xFFB030) : shade)
        // Wheels.
        for wx0 in stride(from: 8, through: 43, by: 35) {
            rect(wx0, 16, 8, 4, tyre)
            rect(wx0 + 1, 20, 6, 1, tyre)
            rect(wx0 + 3, 17, 2, 2, hub)
        }
        rect(length - 1, 12, 1, 2, head)
        rect(0, 12, 1, 2, tail)
    }
}

enum CityBike {
    static let length = 15
    static let ring: [(Int, Int)] = [(-1, -3), (0, -3), (1, -3), (2, -2), (2, -1), (2, 0), (1, 1), (0, 1), (-1, 1),
                                     (-2, 0), (-2, -1), (-2, -2)]

    /// A cyclist, facing right, left edge `x`, wheels' bottom row at `base`; `crank` turns the pedals.
    static func draw(into c: ColorCanvas, x: Int, base: Int, flip: Bool, frame: RGB, tyre: RGB, skin: RGB, shirt: RGB,
                     pants: RGB, hair: RGB, crank: Double) {
        @inline(__always) func p(_ dx: Int, _ dy: Int, _ col: RGB) { c.plot(flip ? x + length - 1 - dx : x + dx, base + dy, col) }
        // Wheels: two little rings.
        for (dx, dy) in CityBike.ring { p(3 + dx, dy - 1, tyre); p(12 + dx, dy - 1, tyre) }
        // The frame: rear hub, crank, seat post, top tube to the bars, the fork.
        for k in 0..<5 { p(3 + k, -2, frame) }
        for k in 0..<4 { p(7 - k / 2, -3 - k, frame) }
        for k in 0..<5 { p(6 + k, -6 - (k > 2 ? 1 : 0), frame) }
        for k in 0..<4 { p(12 - k / 3, -2 - k, frame) }
        p(11, -7, frame); p(12, -8, frame)
        // The rider: legs on the pedals, a back bent to the bars, a head.
        let a = crank
        let footA = (7 + Int((cos(a) * 2).rounded()), -2 + Int((sin(a) * 2).rounded()))
        let footB = (7 - Int((cos(a) * 2).rounded()), -2 - Int((sin(a) * 2).rounded()))
        for k in 0..<2 {
            let f = k == 0 ? footB : footA
            p(6, -8, pants); p((6 + f.0) / 2, (-8 + f.1) / 2 - 1, pants); p(f.0, f.1 - 1, pants)
        }
        p(6, -9, pants); p(7, -10, shirt); p(8, -11, shirt); p(9, -11, shirt); p(8, -10, shirt)
        p(10, -10, skin); p(11, -9, skin)
        p(9, -13, skin); p(10, -13, skin); p(9, -12, skin); p(10, -12, skin); p(9, -14, hair); p(10, -14, hair); p(8, -13, hair)
    }
}

enum CityTrain {
    static let carLength = 44
    static let height = 11

    /// One car, left edge `x`, its wheels on the rail at `rail`. `lit` is the windows' light at night.
    static func drawCar(into c: ColorCanvas, x: Int, rail: Int, body: RGB, shade: RGB, stripe: RGB, glass: RGB,
                        lit: RGB?, clipTop: [Int16], seed: UInt32, index: Int) {
        let top = rail - height
        @inline(__always) func plot(_ px: Int, _ py: Int, _ col: RGB) {
            guard px >= 0, px < clipTop.count, py < Int(clipTop[px]) else { return }
            c.plot(px, py, col)
        }
        for yy in 0..<height {
            for xx in 0..<carLength {
                let px = x + xx, py = top + yy
                var col = body
                if yy == 0 || xx == 0 || xx == carLength - 1 { col = shade }
                if yy == 7 { col = stripe }
                if yy >= 9 { col = shade }
                if yy >= 2, yy <= 5, xx >= 3, xx < carLength - 3 {
                    let k = (xx - 3) % 6
                    if k < 4 { col = lit ?? glass }
                    // A rider, now and then, at a lit window.
                    if let _ = lit, k == 1 || k == 2, yy >= 3,
                       CityHash.unit(seed, UInt32(index * 16 + (xx - 3) / 6)) < 0.4 { col = shade }
                }
                if yy == 10, xx % 11 == 3 || xx % 11 == 7 { col = RGB(hex: 0x1A1A1E) }
                plot(px, py, col)
            }
        }
    }
}
